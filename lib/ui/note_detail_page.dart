import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/note_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'coach_page.dart';
import 'editor_page.dart';
import 'widgets/export_dialog.dart';

class NoteDetailPage extends StatefulWidget {
  const NoteDetailPage({
    super.key,
    required this.controller,
    required this.noteId,
  });

  final AppController controller;
  final String noteId;

  @override
  State<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends State<NoteDetailPage> {
  static final DateFormat _dateFmt = DateFormat('yyyy/MM/dd HH:mm');
  int _compareIndexA = 0;
  int _compareIndexB = 1;

  ReadingNote? _findNote() {
    for (final n in widget.controller.notes) {
      if (n.id == widget.noteId) return n;
    }
    return null;
  }

  Future<void> _confirmDelete(ReadingNote note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除這篇筆記？'),
        content: Text('確定要刪除「${note.displayTitle}」嗎？此動作無法復原。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await widget.controller.deleteNote(note.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _addAction(ReadingNote note) async {
    final textCtrl = TextEditingController();
    final content = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('新增行動追蹤'),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(hintText: '例如：明天晨讀前先寫下昨天最記得的一句話'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(textCtrl.text.trim()),
            child: const Text('加入'),
          ),
        ],
      ),
    );
    textCtrl.dispose();
    if (content != null && content.isNotEmpty) {
      await widget.controller.addActionToNote(
        noteId: note.id,
        content: content,
      );
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final note = _findNote();
        if (note == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('筆記詳情')),
            body: const Center(child: Text('找不到此筆記，可能已被刪除。')),
          );
        }

        final revisions = note.revisions;
        final safeA = revisions.isEmpty
            ? 0
            : _compareIndexA.clamp(0, revisions.length - 1);
        final safeB = revisions.length < 2
            ? 0
            : _compareIndexB.clamp(0, revisions.length - 1);

        return Scaffold(
          appBar: AppBar(
            title: Text(note.displayTitle),
            actions: [
              IconButton(
                tooltip: '匯出單篇筆記',
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => ExportDialog(
                    notes: [note],
                    exportService: widget.controller.exportService,
                    title: '匯出《${note.displayTitle}》',
                  ),
                ),
                icon: const Icon(Icons.ios_share_rounded),
              ),
              IconButton(
                tooltip: '編輯',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EditorPage(
                      controller: widget.controller,
                      initialNote: note,
                    ),
                  ),
                ),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: '刪除',
                onPressed: () => _confirmDelete(note),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(label: Text(note.status.label)),
                  Chip(label: Text(note.mode.label)),
                  if (note.page != null && note.page!.isNotEmpty)
                    Chip(label: Text('p.${note.page}')),
                  Text(
                    '更新於 ${_dateFmt.format(note.updatedAt)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                ],
              ),
              if (note.tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final tag in note.tags)
                      Text(
                        '#$tag',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                '我的輸入',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              if (note.quote != null && note.quote!.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: const BoxDecoration(
                    color: AppTheme.primarySoft,
                    border: Border(
                      left: BorderSide(color: AppTheme.primary, width: 4),
                    ),
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(12),
                    ),
                  ),
                  child: Text(
                    note.quote!.trim(),
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(
                    note.primaryText.isEmpty ? '（尚無正文內容）' : note.primaryText,
                    style: const TextStyle(fontSize: 15, height: 1.65),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'AI 教練輸出',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (note.coachSessions.isEmpty)
                const Text('尚無輸出。請 AI 教練寫故事或提供引導後，結果會保存在這裡。'),
              for (final session in note.coachSessions.reversed)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ExpansionTile(
                    title: Text(
                      _dateFmt.format(session.createdAt),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      session.article == null
                          ? session.coreIdea
                          : session.draftTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (session.article != null)
                              SelectableText(session.article!)
                            else ...[
                              Text('核心觀點：${session.coreIdea}'),
                              const SizedBox(height: 6),
                              for (final q in session.questions)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Text('• $q'),
                                ),
                              const SizedBox(height: 6),
                              Text(
                                '下一步：${session.nextStep}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.mutedInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        CoachPage(controller: widget.controller, note: note),
                  ),
                ),
                icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                label: const Text('開啟 AI 寫作教練'),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Text(
                    '行動追蹤',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _addAction(note),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('新增行動'),
                  ),
                ],
              ),
              if (note.actions.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    '尚未建立行動，不一定每篇筆記都需要行動。',
                    style: TextStyle(fontSize: 13, color: AppTheme.mutedInk),
                  ),
                )
              else
                for (final action in note.actions)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(action.content),
                      subtitle: Text(
                        action.reflectionNote.isEmpty
                            ? '狀態：${action.status.label}'
                            : '${action.status.label}・心得：${action.reflectionNote}',
                      ),
                      trailing: PopupMenuButton<ActionStatus>(
                        initialValue: action.status,
                        onSelected: (status) {
                          widget.controller.updateAction(
                            noteId: note.id,
                            updatedAction: action.copyWith(status: status),
                          );
                        },
                        itemBuilder: (_) => [
                          for (final s in ActionStatus.values)
                            PopupMenuItem(value: s, child: Text(s.label)),
                        ],
                        child: Chip(label: Text(action.status.label)),
                      ),
                    ),
                  ),
              const SizedBox(height: 14),
              const Text(
                '原始版與修訂版比較',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              if (revisions.length < 2)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      revisions.isEmpty
                          ? '尚未產生版本快照。完成筆記或在 AI 教練頁修訂後，會自動保留版本。'
                          : '目前已有 1 個版本（${revisions.first.label}）。再儲存修訂版即可在此比較差異。',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.mutedInk,
                      ),
                    ),
                  ),
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                initialValue: safeA,
                                decoration: const InputDecoration(
                                  labelText: '比較版本 A',
                                ),
                                items: [
                                  for (var i = 0; i < revisions.length; i++)
                                    DropdownMenuItem(
                                      value: i,
                                      child: Text(
                                        revisions[i].label,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _compareIndexA = v);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                initialValue: safeB,
                                decoration: const InputDecoration(
                                  labelText: '比較版本 B',
                                ),
                                items: [
                                  for (var i = 0; i < revisions.length; i++)
                                    DropdownMenuItem(
                                      value: i,
                                      child: Text(
                                        revisions[i].label,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _compareIndexB = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _RevisionBox(
                          title:
                              '${revisions[safeA].label}（${_dateFmt.format(revisions[safeA].createdAt)}）',
                          text: revisions[safeA].snapshotText,
                          background: AppTheme.canvas,
                        ),
                        const SizedBox(height: 10),
                        _RevisionBox(
                          title:
                              '${revisions[safeB].label}（${_dateFmt.format(revisions[safeB].createdAt)}）',
                          text: revisions[safeB].snapshotText,
                          background: AppTheme.primarySoft,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RevisionBox extends StatelessWidget {
  const _RevisionBox({
    required this.title,
    required this.text,
    required this.background,
  });

  final String title;
  final String text;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text.isEmpty ? '（空白）' : text,
            style: const TextStyle(fontSize: 13.5, height: 1.5),
          ),
        ],
      ),
    );
  }
}
