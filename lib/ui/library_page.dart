import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/note_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'editor_page.dart';
import 'note_detail_page.dart';
import 'widgets/export_dialog.dart';

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  static final DateFormat _dateFmt = DateFormat('yyyy/MM/dd');

  final TextEditingController _searchController = TextEditingController();
  String? _selectedBook;
  String? _selectedTag;
  NoteStatus? _selectedStatus;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ReadingNote> _filteredNotes() {
    final q = _searchController.text.trim().toLowerCase();
    return widget.controller.notes.where((note) {
      if (q.isNotEmpty && !note.searchableText.contains(q)) return false;
      if (_selectedBook != null && note.bookTitle.trim() != _selectedBook) {
        return false;
      }
      if (_selectedTag != null && !note.tags.contains(_selectedTag)) {
        return false;
      }
      if (_selectedStatus != null && note.status != _selectedStatus) {
        return false;
      }
      return true;
    }).toList();
  }

  void _openExport(List<ReadingNote> notes) {
    showDialog(
      context: context,
      builder: (_) => ExportDialog(
        notes: notes,
        exportService: widget.controller.exportService,
        title: '匯出篩選結果',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notes = _filteredNotes();
    final books = widget.controller.allBookTitles;
    final tags = widget.controller.allTags;

    return Scaffold(
      appBar: AppBar(
        title: const Text('筆記庫'),
        actions: [
          IconButton(
            tooltip: '匯出筆記',
            onPressed: notes.isEmpty ? null : () => _openExport(notes),
            icon: const Icon(Icons.ios_share_rounded),
          ),
          IconButton(
            tooltip: '新增筆記',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => EditorPage(controller: widget.controller),
              ),
            ),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: '搜尋書名、觀點、摘錄、標籤或行動…',
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          if (books.isNotEmpty || tags.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: const Text('草稿'),
                      selected: _selectedStatus == NoteStatus.draft,
                      onSelected: (v) => setState(
                        () => _selectedStatus = v ? NoteStatus.draft : null,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: const Text('已完成'),
                      selected: _selectedStatus == NoteStatus.completed,
                      onSelected: (v) => setState(
                        () => _selectedStatus = v ? NoteStatus.completed : null,
                      ),
                    ),
                  ),
                  for (final book in books)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text('《$book》'),
                        selected: _selectedBook == book,
                        onSelected: (v) =>
                            setState(() => _selectedBook = v ? book : null),
                      ),
                    ),
                  for (final tag in tags)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilterChip(
                        label: Text('#$tag'),
                        selected: _selectedTag == tag,
                        onSelected: (v) =>
                            setState(() => _selectedTag = v ? tag : null),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: notes.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.search_off_rounded,
                            size: 40,
                            color: AppTheme.mutedInk,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            widget.controller.notes.isEmpty
                                ? '尚未建立任何筆記'
                                : '沒有符合條件的筆記',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            '試著調整搜尋關鍵字或篩選標籤。',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    itemCount: notes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final note = notes[index];
                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => NoteDetailPage(
                                controller: widget.controller,
                                noteId: note.id,
                              ),
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(15),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: note.status == NoteStatus.draft
                                            ? AppTheme.accentSoft
                                            : AppTheme.primarySoft,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        note.status.label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: note.status == NoteStatus.draft
                                              ? AppTheme.accent
                                              : AppTheme.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        note.displayTitle,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      _dateFmt.format(note.createdAt),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.mutedInk,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  note.previewText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    height: 1.5,
                                    color: AppTheme.mutedInk,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    for (final tag in note.tags.take(4))
                                      Text(
                                        '#$tag',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    if (note.revisions.length > 1)
                                      Text(
                                        '・${note.revisions.length} 個版本',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.mutedInk,
                                        ),
                                      ),
                                    if (note.coachSessions.isNotEmpty)
                                      Text(
                                        '・AI 引導 ${note.coachSessions.length} 次',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: AppTheme.accent,
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
