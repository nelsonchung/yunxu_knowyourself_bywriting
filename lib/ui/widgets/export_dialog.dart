import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/note_models.dart';
import '../../services/export_service.dart';
import '../../theme/app_theme.dart';

class ExportDialog extends StatefulWidget {
  const ExportDialog({
    super.key,
    required this.notes,
    required this.exportService,
    this.title = '匯出筆記',
  });

  final List<ReadingNote> notes;
  final ExportService exportService;
  final String title;

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  String _format = 'markdown';
  bool _sharing = false;

  String get _content => _format == 'markdown'
      ? widget.exportService.toMarkdownExport(widget.notes)
      : widget.exportService.toJsonExport(widget.notes);

  String get _filename {
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final ext = _format == 'markdown' ? 'md' : 'json';
    return 'reading_notes_$stamp.$ext';
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _content));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _format == 'markdown'
              ? '已複製 Markdown 內容'
              : '已複製 JSON 內容（schemaVersion: ${ExportService.schemaVersion}）',
        ),
      ),
    );
  }

  Future<void> _share() async {
    setState(() => _sharing = true);
    try {
      await widget.exportService.shareExport(
        content: _content,
        filename: _filename,
        subject: widget.title,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('分享檔案失敗，請改用「複製內容」。')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 560, maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                '共 ${widget.notes.length} 篇筆記（UTF-8 編碼，保留完整中文內容）',
                style: const TextStyle(fontSize: 12, color: AppTheme.mutedInk),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'markdown',
                    label: Text('Markdown'),
                    icon: Icon(Icons.article_outlined),
                  ),
                  ButtonSegment(
                    value: 'json',
                    label: Text('JSON v1'),
                    icon: Icon(Icons.data_object_rounded),
                  ),
                ],
                selected: {_format},
                onSelectionChanged: (sel) => setState(() => _format = sel.first),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.canvas,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      _content,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        height: 1.45,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _copy,
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('複製內容'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _sharing ? null : _share,
                      icon: const Icon(Icons.ios_share_rounded, size: 18),
                      label: Text(_sharing ? '準備中…' : '匯出分享'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
