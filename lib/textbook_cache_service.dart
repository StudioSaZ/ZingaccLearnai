import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

class TextbookCatalogEntry {
  final String packId;
  final String assetPath;
  final String curriculum;
  final String level;
  final String medium;
  final String subject;
  final String bookTitle;
  final String chapter;
  final String exercise;

  const TextbookCatalogEntry({
    required this.packId,
    required this.assetPath,
    required this.curriculum,
    required this.level,
    required this.medium,
    required this.subject,
    required this.bookTitle,
    required this.chapter,
    required this.exercise,
  });

  factory TextbookCatalogEntry.fromJson(Map<String, dynamic> json) =>
      TextbookCatalogEntry(
        packId: (json['pack_id'] ?? json['id'] ?? '').toString(),
        assetPath: (json['asset_path'] ?? json['file'] ?? '').toString(),
        curriculum: (json['curriculum'] ?? '').toString(),
        level: (json['level'] ?? '').toString(),
        medium: (json['medium'] ?? '').toString(),
        subject: (json['subject'] ?? '').toString(),
        bookTitle: (json['book_title'] ?? '').toString(),
        chapter: (json['chapter'] ?? '').toString(),
        exercise: (json['exercise'] ?? '').toString(),
      );
}

class TextbookQuestionItem {
  final String qNo;
  final String prompt;
  final List<String> tags;
  final bool hasDiagram;

  const TextbookQuestionItem({
    required this.qNo,
    required this.prompt,
    required this.tags,
    required this.hasDiagram,
  });

  factory TextbookQuestionItem.fromJson(Map<String, dynamic> json) =>
      TextbookQuestionItem(
        qNo: (json['q_no'] ?? '').toString(),
        prompt: (json['prompt'] ?? '').toString(),
        tags: List<String>.from(json['tags'] ?? const []),
        hasDiagram: json['has_diagram'] as bool? ?? false,
      );
}

class TextbookPackData {
  final String packId;
  final String curriculum;
  final String level;
  final String medium;
  final String subject;
  final String bookTitle;
  final String chapter;
  final String exercise;
  final List<TextbookQuestionItem> questions;

  const TextbookPackData({
    required this.packId,
    required this.curriculum,
    required this.level,
    required this.medium,
    required this.subject,
    required this.bookTitle,
    required this.chapter,
    required this.exercise,
    required this.questions,
  });

  factory TextbookPackData.fromJsonString(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final list = (map['questions'] as List<dynamic>? ?? const [])
        .map((e) => TextbookQuestionItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return TextbookPackData(
      packId: (map['pack_id'] ?? map['id'] ?? '').toString(),
      curriculum: (map['curriculum'] ?? '').toString(),
      level: (map['level'] ?? '').toString(),
      medium: (map['medium'] ?? '').toString(),
      subject: (map['subject'] ?? '').toString(),
      bookTitle: (map['book_title'] ?? '').toString(),
      chapter: (map['chapter'] ?? '').toString(),
      exercise: (map['exercise'] ?? '').toString(),
      questions: list,
    );
  }
}

class TextbookCacheService {
  static const _entryPrefix = 'zing_qa_v1:';
  static const _indexKey = 'zing_qa_v1_index';
  static const _ttlDays = 30;
  static const _maxEntries = 300;

  static String normalizeText(String input) => input
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[.?!,;]+$'), '')
      .trim();

  static String buildKey({
    required String curriculum,
    required String level,
    required String medium,
    required String subject,
    required String question,
    String? bookRef,
    List<int>? imageBytes,
  }) {
    final imgHash = (imageBytes != null && imageBytes.isNotEmpty)
        ? sha256.convert(imageBytes).toString()
        : 'no_img';
    final raw = [
      curriculum.trim().toLowerCase(),
      level.trim().toLowerCase(),
      medium.trim().toLowerCase(),
      subject.trim().toLowerCase(),
      (bookRef ?? '').trim().toLowerCase(),
      normalizeText(question),
      imgHash,
    ].join('|');
    return '$_entryPrefix${sha256.convert(utf8.encode(raw))}';
  }

  Future<List<TextbookCatalogEntry>> loadCatalog({
    String catalogAssetPath = 'assets/textbooks/catalog_index.json',
  }) async {
    try {
      final raw = await rootBundle.loadString(catalogAssetPath);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final list = (map['packs'] as List<dynamic>? ?? const []);
      return list
          .map((e) => TextbookCatalogEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e, st) { print('Textbook catalog error: $e\n$st'); return const []; }
  }

  Future<TextbookPackData?> loadPack(String assetPath) async {
    try {
      final raw = await rootBundle.loadString(assetPath);
      return TextbookPackData.fromJsonString(raw);
    } catch (e, st) { print('Textbook pack error: $e\n$st'); return null; }
  }

  Future<String?> getCachedAnswer(String key, {bool hasDiagram = false}) async {
    if (hasDiagram && key.endsWith('no_img')) return null;

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null) return null;

    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = map['saved_at'] as int? ?? 0;
      final ageMs = DateTime.now().millisecondsSinceEpoch - savedAt;
      if (ageMs > Duration(days: _ttlDays).inMilliseconds) {
        await prefs.remove(key);
        return null;
      }
      return map['answer'] as String?;
    } catch (e, st) { print('Textbook pack error: $e\n$st'); return null; }
  }

  Future<void> saveAnswer(String key, String answer) async {
    if (answer.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;

    await prefs.setString(
      key,
      jsonEncode({'saved_at': now, 'answer': answer}),
    );

    final indexRaw = prefs.getString(_indexKey);
    final Map<String, dynamic> indexMap = indexRaw != null
        ? (jsonDecode(indexRaw) as Map<String, dynamic>)
        : <String, dynamic>{};
    indexMap[key] = now;

    if (indexMap.length > _maxEntries) {
      final sorted = indexMap.entries.toList()
        ..sort((a, b) => (a.value as int).compareTo(b.value as int));
      final toRemove = sorted.take(indexMap.length - _maxEntries);
      for (final item in toRemove) {
        await prefs.remove(item.key);
        indexMap.remove(item.key);
      }
    }

    await prefs.setString(_indexKey, jsonEncode(indexMap));
  }
}


