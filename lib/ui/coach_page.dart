import 'package:material_ui/material_ui.dart';

import '../models/note_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class CoachPageResult {
  const CoachPageResult({
    required this.updatedNote,
    this.insertedText,
  });

  final ReadingNote updatedNote;
  final String? insertedText;
}

class CoachPage extends StatefulWidget {
  const CoachPage({
    super.key,
    required this.controller,
    required this.note,
  });

  final AppController controller;
  final ReadingNote note;

  @override
  State<CoachPage> createState() => _CoachPageState();
}

class _CoachPageState extends State<CoachPage> {
  late ReadingNote _note;
  final TextEditingController _revisionController = TextEditingController();

  bool _includeLanguageFeedback = false;
  bool _loading = false;
  String? _errorMessage;
  CoachSession? _currentSession;

  @override
  void initState() {
    super.initState();
    _note = widget.note;
    _revisionController.text = _note.primaryText;
    if (_note.coachSessions.isNotEmpty) {
      _currentSession = _note.coachSessions.last;
    }
  }

  @override
  void dispose() {
    _revisionController.dispose();
    super.dispose();
  }

  String get _sourceText => _note.primaryText.trim();

  Future<bool> _confirmPrivacyIfRemote() async {
    final mode = widget.controller.settings.aiMode;
    if (mode.value == 'local') return true;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('傳送文字範圍確認'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '你將主動傳送以下內容給 ${mode.label} 進行思考引導（不會自動覆寫原始筆記）：',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            Container(
              constraints: const BoxConstraints(maxHeight: 140),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.canvas,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.border),
              ),
              child: SingleChildScrollView(
                child: Text(
                  _sourceText,
                  style: const TextStyle(fontSize: 12, color: AppTheme.mutedInk),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              '※ 僅包含書名、選填摘錄與這篇筆記文字。',
              style: TextStyle(fontSize: 12, color: AppTheme.mutedInk),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('同意並取得引導'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _requestFeedback() async {
    if (_sourceText.isEmpty) {
      setState(() {
        _errorMessage = '這篇筆記目前沒有文字內容，請先回到寫作頁寫下一點想法。';
      });
      return;
    }

    final ok = await _confirmPrivacyIfRemote();
    if (!ok || !mounted) return;

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final session = await widget.controller.requestCoachFeedback(
        note: _note,
        selectedText: _sourceText,
        includeLanguageFeedback: _includeLanguageFeedback,
      );

      final updated = _note.copyWith(
        coachSessions: [..._note.coachSessions, session],
      );
      await widget.controller.saveNote(updated);
      if (!mounted) return;
      setState(() {
        _note = updated;
        _currentSession = session;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _appendPromptToRevision(String text) {
    final current = _revisionController.text.trim();
    final appended = current.isEmpty ? text : '$current\n\n$text';
    setState(() {
      _revisionController.text = appended;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已帶入下方修訂區，請用自己的話修改或補充。')),
    );
  }

  Future<void> _markDecision(String decision) async {
    final session = _currentSession;
    if (session == null) return;
    final updatedSession = session.copyWith(userDecision: decision);
    final updatedSessions = _note.coachSessions
        .map((s) => s.id == session.id ? updatedSession : s)
        .toList();
    final updatedNote = _note.copyWith(coachSessions: updatedSessions);
    await widget.controller.saveNote(updatedNote);
    if (!mounted) return;
    setState(() {
      _note = updatedNote;
      _currentSession = updatedSession;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          decision == 'ignored' ? '已忽略本次建議，原始筆記不受影響。' : '已記錄你的決定。',
        ),
      ),
    );
  }

  Future<void> _saveSelfRevision() async {
    final text = _revisionController.text.trim();
    if (text.isEmpty) return;

    final originalSnapshot = widget.controller.createRevision(
      _note,
      label: _note.revisions.isEmpty ? '原始版本' : '修訂前版本',
    );
    final updatedNote = _note.copyWith(
      mode: NoteMode.free,
      freeText: text,
      revisions: _note.revisions.isEmpty
          ? [
              originalSnapshot,
              widget.controller.createRevision(
                _note.copyWith(mode: NoteMode.free, freeText: text),
                label: '自行修訂版 #1',
              ),
            ]
          : [
              ..._note.revisions,
              widget.controller.createRevision(
                _note.copyWith(mode: NoteMode.free, freeText: text),
                label: '自行修訂版 #${_note.revisions.length}',
              ),
            ],
    );
    await widget.controller.saveNote(updatedNote);
    if (!mounted) return;
    setState(() => _note = updatedNote);
    Navigator.of(context).pop(
      CoachPageResult(updatedNote: updatedNote, insertedText: text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.controller.settings;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 寫作教練'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              label: Text(
                settings.aiMode.value == 'local' ? '離線引導' : settings.aiMode.label,
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primarySoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.psychology_outlined, color: AppTheme.primary, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'AI 只負責提問與局部回饋，不會代替你思考，也不會自動覆寫原始筆記。',
                    style: TextStyle(fontSize: 13, color: AppTheme.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        '原始筆記內容（唯讀保護）',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _note.displayTitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _sourceText.isEmpty ? '（尚無內容）' : _sourceText,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: AppTheme.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: SwitchListTile(
              title: const Text(
                '同時查看文字修正與局部改寫示範',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                '預設只產生核心觀點與深入思考問題',
                style: TextStyle(fontSize: 12, color: AppTheme.mutedInk),
              ),
              value: _includeLanguageFeedback,
              onChanged: (v) => setState(() => _includeLanguageFeedback = v),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _loading ? null : _requestFeedback,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.auto_awesome_outlined),
            label: Text(
              _loading
                  ? '思考引導產生中…'
                  : (_currentSession == null ? '請 AI 教練引導' : '重新產生引導'),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.accentSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.accent.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _errorMessage!,
                    style: const TextStyle(fontSize: 13, color: AppTheme.ink),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _requestFeedback,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('重試'),
                  ),
                ],
              ),
            ),
          ],
          if (_currentSession != null) ...[
            const SizedBox(height: 20),
            _buildCoachResultCard(_currentSession!),
          ],
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '自行修訂區（儲存為修訂版本，不覆蓋原始版）',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '可以複製上方問題或局部建議來補充，或直接用自己的話重写一段。',
                    style: TextStyle(fontSize: 12, color: AppTheme.mutedInk),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _revisionController,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      hintText: '在這裡整理你的修訂版本…',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(
                            CoachPageResult(updatedNote: _note),
                          ),
                          child: const Text('返回原筆記'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: _saveSelfRevision,
                          child: const Text('存成修訂版'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoachResultCard(CoachSession session) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.lightbulb_outline_rounded,
                    color: AppTheme.accent, size: 20),
                const SizedBox(width: 6),
                const Text(
                  '教練回饋（僅供參考，非評分）',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => _markDecision('ignored'),
                  child: const Text('忽略本次'),
                ),
              ],
            ),
            const Divider(height: 18),
            const Text(
              '1. 你已經表達清楚的核心觀點',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              session.coreIdea,
              style: const TextStyle(fontSize: 14, height: 1.55),
            ),
            const SizedBox(height: 16),
            const Text(
              '2. 值得深入思考的問題',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < session.questions.length; i++) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.canvas,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Q${i + 1}. ${session.questions[i]}',
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => _appendPromptToRevision(
                          '思考問題：${session.questions[i]}\n我的回應：',
                        ),
                        icon: const Icon(Icons.add_comment_outlined, size: 16),
                        label: const Text('帶入修訂區回答'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (session.languageSuggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                '3. 文字修正與局部改寫示範',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              for (final s in session.languageSuggestions)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.accentSoft.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '原句：${s.original}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '問題：${s.issue}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      Text(
                        '原因：${s.reason}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '局部示範：${s.suggested}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _appendPromptToRevision(s.suggested),
                          child: const Text('接受並插入修訂區'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: 10),
            const Text(
              '下一步',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              session.nextStep,
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.mutedInk,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
