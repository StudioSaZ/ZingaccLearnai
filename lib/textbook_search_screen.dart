import 'package:flutter/material.dart';
import 'textbook_cache_service.dart';

class TextbookSelectionResult {
  final String prompt;
  final String bookRef;
  final bool hasDiagram;

  const TextbookSelectionResult({
    required this.prompt,
    required this.bookRef,
    required this.hasDiagram,
  });
}

class TextbookSearchScreen extends StatefulWidget {
  final String curriculum;
  final String level;
  final String medium;
  final String subject;
  final String language;

  const TextbookSearchScreen({
    super.key,
    required this.curriculum,
    required this.level,
    required this.medium,
    required this.subject,
    required this.language,
  });

  @override
  State<TextbookSearchScreen> createState() => _TextbookSearchScreenState();
}

class _TextbookSearchScreenState extends State<TextbookSearchScreen> {
  final TextbookCacheService _service = TextbookCacheService();
  final TextEditingController _searchCtrl = TextEditingController();

  bool _loading = true;
  bool _showAllSubjects = false;
  String _query = '';
  List<TextbookPackData> _packs = const [];

  bool get _isSi => widget.language == 'සිංහල';

  @override
  void initState() {
    super.initState();
    _loadPacks();
  }

  Future<void> _loadPacks() async {
    setState(() => _loading = true);
    final catalog = await _service.loadCatalog();
    final loaded = <TextbookPackData>[];
    for (final entry in catalog) {
      final curEntry = entry.curriculum.trim().toLowerCase();
      final curWidget = widget.curriculum.trim().toLowerCase();
      final lvlWidget = widget.level.trim().toLowerCase();
      final subEntry = entry.subject.trim().toLowerCase();
      final subWidget = widget.subject.trim().toLowerCase();
      final isLkEntry = curEntry.startsWith('sri lanka');
      final isLkWidget = curWidget.isEmpty || curWidget == 'lk' || curWidget.startsWith('sri lanka') || curWidget.startsWith('sri_lankan');
      final lvlMatches = lvlWidget.isEmpty || curEntry.contains(lvlWidget) ||
          ((lvlWidget.contains('5') || lvlWidget.contains('scholarship')) && curEntry.contains('grade 5')) ||
          ((lvlWidget.contains('o/l') || lvlWidget == 'ol') && curEntry.contains('o/l')) ||
          ((lvlWidget.contains('a/l') || lvlWidget == 'al') && curEntry.contains('a/l'));
      final curMatches = curEntry == curWidget || (isLkEntry && isLkWidget && lvlMatches);
      String normSub(String s) {
        final x = s.trim().toLowerCase()
            .replaceAll(RegExp(r'(grade 5|o/l|a/l|igcse|cambridge|sri lanka)\s*'), '')
            .replaceAll('combined mathematics', 'combined_maths')
            .replaceAll('combined maths', 'combined_maths')
            .replaceAll('mathematics', 'maths')
            .replaceAll(RegExp(r'ගණිත|ගණිතය'), 'maths')
            .replaceAll(RegExp(r'විද්‍යා|විද්‍යාව'), 'science')
            .replaceAll(RegExp(r'තොරතුරු|ict'), 'ict')
            .replaceAll(RegExp(r'ශිෂ්‍යත්ව|scholarship'), 'scholarship')
            .trim();
        return x;
      }
      final subNormW = normSub(subWidget);
      final subNormE = normSub(subEntry);
      final curMatchesFinal = curMatches;
      final subMatches = subWidget.isEmpty || subEntry == subWidget || subNormE == subNormW ||
          (subNormW.isNotEmpty && (subNormW.contains(subNormE) || subNormE.contains(subNormW)));
      final matchesContext = _showAllSubjects || (curMatchesFinal && subMatches);
      final matchesCurOnly = curMatchesFinal;
      if (!matchesContext) continue;
      final pack = await _service.loadPack(entry.assetPath);
      if (pack != null) loaded.add(pack);
    }
    if (loaded.isEmpty && catalog.isNotEmpty) {
      for (final entry in catalog) {
        final curEntry = entry.curriculum.trim().toLowerCase();
        final curWidget = widget.curriculum.trim().toLowerCase();
        final lvlWidget = widget.level.trim().toLowerCase();
        final isLkEntry = curEntry.startsWith('sri lanka');
        final isLkWidget = curWidget.isEmpty || curWidget == 'lk' || curWidget.startsWith('sri lanka') || curWidget.startsWith('sri_lankan');
        final lvlMatches = lvlWidget.isEmpty || curEntry.contains(lvlWidget) || ((lvlWidget.contains('5') || lvlWidget.contains('scholarship')) && curEntry.contains('grade 5')) || ((lvlWidget.contains('o/l') || lvlWidget == 'ol') && curEntry.contains('o/l')) || ((lvlWidget.contains('a/l') || lvlWidget == 'al') && curEntry.contains('a/l'));
        final isIgcseEntry = curEntry.contains('igcse') || curEntry.contains('cambridge');
        final isIgcseWidget = curWidget.contains('igcse') || curWidget.contains('cambridge') || lvlWidget.contains('igcse');
        if ((curEntry == curWidget) || (isLkEntry && isLkWidget && lvlMatches) || (isIgcseEntry && isIgcseWidget)) {
          final pack = await _service.loadPack(entry.assetPath);
          if (pack != null) loaded.add(pack);
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _packs = loaded;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();

    return Scaffold(
      backgroundColor: const Color(0xFF0A1C14),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A1C14),
        foregroundColor: const Color(0xFFD4AF37),
        title: Text(_isSi ? 'පෙළපොත් ප්‍රශ්න බැංකුව' : 'Textbook Question Bank'),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => _showAllSubjects = !_showAllSubjects);
              _loadPacks();
            },
            child: Text(
              _showAllSubjects
                  ? (_isSi ? 'මගේ විෂය' : 'My Subject')
                  : (_isSi ? 'සියලු විෂය' : 'All Subjects'),
              style: const TextStyle(color: Color(0xFFD4AF37)),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: TextField(
              controller: _searchCtrl,
              style: const TextStyle(color: Colors.white),
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF112A20),
                prefixIcon: const Icon(Icons.search, color: Color(0xFFD4AF37)),
                hintText: _isSi
                    ? 'ප්‍රශ්න අංකය, පරිච්ඡේදය හෝ මාතෘකාව සොයන්න...'
                    : 'Search by Q#, chapter, or topic...',
                hintStyle: const TextStyle(color: Colors.white54),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFFD4AF37)),
                  )
                : _packs.isEmpty
                    ? Center(
                        child: Text(
                          _isSi
                              ? 'මෙම filter එකට packs තවම නැත. "සියලු විෂය" ඔබන්න හෝ ඔබේ ප්‍රශ්නය ටයිප් කරන්න.'
                              : 'No packs for this filter yet. Try "All Subjects" or type your question.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        itemCount: _packs.length,
                        itemBuilder: (context, idx) {
                          final pack = _packs[idx];
                          final items = pack.questions.where((item) {
                            if (q.isEmpty) return true;
                            return item.qNo.toLowerCase().contains(q) ||
                                item.prompt.toLowerCase().contains(q) ||
                                pack.chapter.toLowerCase().contains(q) ||
                                item.tags.any(
                                  (tag) => tag.toLowerCase().contains(q),
                                );
                          }).toList();
                          if (items.isEmpty) return const SizedBox.shrink();

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  '${pack.bookTitle} � ${pack.chapter} (Ex ${pack.exercise})',
                                  style: const TextStyle(
                                    color: Color(0xFFD4AF37),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              ...items.map(
                                (item) => Card(
                                  color: const Color(0xFF112A20),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    title: Text(
                                      'Q${item.qNo}: ${item.prompt}',
                                      style:
                                          const TextStyle(color: Colors.white),
                                    ),
                                    subtitle: item.hasDiagram
                                        ? Text(
                                            _isSi
                                                ? 'පැකේජ හමු නොවීය'
                                                : 'Contains diagram',
                                            style: const TextStyle(
                                              color: Colors.amber,
                                              fontSize: 12,
                                            ),
                                          )
                                        : null,
                                    trailing: const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      color: Color(0xFFD4AF37),
                                      size: 16,
                                    ),
                                    onTap: () {
                                      Navigator.of(context).pop(
                                        TextbookSelectionResult(
                                          prompt: item.prompt,
                                          bookRef:
                                              '${pack.packId}|${pack.chapter}|${pack.exercise}|${item.qNo}',
                                          hasDiagram: item.hasDiagram,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
