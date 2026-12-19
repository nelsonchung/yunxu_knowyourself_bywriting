import 'package:material_ui/material_ui.dart';

import '../models/note_models.dart';
import '../services/coach_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'settings_page.dart';

class CoachPage extends StatefulWidget {
  const CoachPage({
    super.key,
    required this.controller,
    required this.note,
    this.showLatest = true,
  });

  final AppController controller;
  final ReadingNote note;
  final bool showLatest;

  @override
  State<CoachPage> createState() => _CoachPageState();
}

enum _CoachMode {
  fable('寓言故事', StoryStyle.fable),
  story('第一人稱故事', StoryStyle.personal),
  essay('閱讀心得'),
  guide('反思引導');

  const _CoachMode(this.label, [this.style]);
  final StoryStyle? style;
  final String label;
}

class _CoachPageState extends State<CoachPage> {
  late ReadingNote _note;
  final TextEditingController _revisionController = TextEditingController();

  bool _includeLanguageFeedback = false;
  WritingLevel _level = WritingLevel.senior;
  _CoachMode _mode = _CoachMode.fable;
  bool get _article => _mode != _CoachMode.guide;
  StoryTone _tone = StoryTone.warm;
  bool _limitStoryLength = false;
  bool _loading = false;
  FableStage? _stage;
  bool _showRevision = false;
  final _scroll = ScrollController();
  String get _summary => [
    _mode.label,
    if (_mode.style != null) _tone.labelFor(_mode.style),
    if (_article) _level.label,
    if (_article)
      _mode.style != null && !_limitStoryLength ? '自然篇幅' : '600～800 字',
  ].join(' / ');
  String? _errorMessage;
  CoachSession? _currentSession;

  @override
  void initState() {
    super.initState();
    _note = widget.note;
    if (widget.controller.settings.aiMode.value == 'local') {
      _mode = _CoachMode.guide;
    }

    if (widget.showLatest && _note.coachSessions.isNotEmpty) {
      _currentSession = _note.coachSessions.last;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _revisionController.dispose();
    super.dispose();
  }

  ReadingNote get _latestNote => widget.controller.notes.firstWhere(
    (note) => note.id == _note.id,
    orElse: () => _note,
  );

  String get _sourceText => _note.primaryText.trim();

  Future<void> _requestFeedback() async {
    if (_sourceText.isEmpty) {
      setState(() {
        _errorMessage = '這篇筆記目前沒有文字內容，請先回到寫作頁寫下一點想法。';
      });
      return;
    }

    setState(() {
      _loading = true;
      _stage = null;
      _errorMessage = null;
    });

    try {
      final session = await widget.controller.requestCoachFeedback(
        note: _note,
        selectedText: _sourceText,
        onStage: (stage) {
          if (!mounted || ModalRoute.of(context)?.isCurrent == false) {
            throw const CoachException('已離開教練頁，停止後續請求。');
          }
          setState(() => _stage = stage);
        },
        limitStoryLength: _limitStoryLength,
        storyStyle: _mode.style,
        storyTone: _tone,
        articleLevel: _article ? _level : null,
        includeLanguageFeedback: !_article && _includeLanguageFeedback,
      );

      if (!mounted) return;
      final latest = _latestNote;
      final updated = latest.copyWith(
        coachSessions: [...latest.coachSessions, session],
      );
      await widget.controller.saveNote(updated);
      if (!mounted) return;
      setState(() {
        _note = updated;
        _currentSession = session;
      });
      _scroll.jumpTo(0);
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
      _showRevision = true;
      _revisionController.text = appended;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('已帶入下方修訂區，請用自己的話修改或補充。')));
  }

  Future<void> _markDecision(String decision) async {
    final session = _currentSession;
    if (session == null) return;
    final updatedSession = session.copyWith(userDecision: decision);
    final latest = _latestNote;
    final updatedSessions = latest.coachSessions
        .map((s) => s.id == session.id ? updatedSession : s)
        .toList();
    final updatedNote = latest.copyWith(coachSessions: updatedSessions);
    await widget.controller.saveNote(updatedNote);
    if (!mounted) return;
    setState(() {
      _note = updatedNote;
      _currentSession = updatedSession;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(decision == 'ignored' ? '已忽略本次建議，原始筆記不受影響。' : '已記錄你的決定。'),
      ),
    );
  }

  Future<void> _saveSelfRevision() async {
    final text = _revisionController.text.trim();
    if (text.isEmpty) return;

    final latest = _latestNote;
    final versions = [
      ...latest.revisions,
      if (latest.revisions.isEmpty)
        widget.controller.createRevision(latest, label: '原始版本'),
    ];
    // Only the revision snapshot contains the edited text.
    final revision = widget.controller.createRevision(
      latest.copyWith(mode: NoteMode.free, freeText: text),
      label: '自行修訂版 #${versions.length}',
    );
    await widget.controller.saveNote(
      latest.copyWith(revisions: [...versions, revision]),
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.controller.settings;
    final remote = settings.aiMode.value != 'local';
    final preview = [
      if (_note.bookTitle.trim().isNotEmpty) '書名／來源：${_note.bookTitle}',
      if (_note.quote?.trim().isNotEmpty ?? false) '摘錄：${_note.quote}',
      _sourceText,
    ].join('\n\n');

    return Scaffold(
      appBar: AppBar(title: const Text('AI 寫作教練')),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (_currentSession != null) ...[
            const Text(
              'AI 教練輸出',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Text('已另存到筆記詳情，原文不變。'),
            const SizedBox(height: 10),
            _buildCoachResultCard(_currentSession!),
            if (_showRevision) _buildRevision(),
            const SizedBox(height: 20),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '我的輸入（唯讀）',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 10),
                  Text(preview, style: const TextStyle(height: 1.55)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!remote) ...[
            const Text('目前可離線取得反思引導。連接 AI 後，就能產生文章。'),
            OutlinedButton(
              onPressed: _loading
                  ? null
                  : () async {
                      await Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) =>
                              SettingsPage(controller: widget.controller),
                        ),
                      );
                      if (!mounted) return;
                      if (widget.controller.settings.aiMode.value != 'local') {
                        setState(() => _mode = _CoachMode.fable);
                      }
                    },
              child: const Text('設定 AI 連線'),
            ),
          ],
          Card(
            child: ExpansionTile(
              title: Text(remote ? '調整文章設定' : '引導設定'),
              subtitle: Text(
                _summary,
                style: const TextStyle(fontSize: 13, color: AppTheme.mutedInk),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              children: [
                if (remote) ...[
                  DropdownButtonFormField<_CoachMode>(
                    initialValue: _mode,
                    decoration: const InputDecoration(labelText: '想請教練怎麼幫你？'),
                    items: [
                      for (final mode in _CoachMode.values)
                        DropdownMenuItem(value: mode, child: Text(mode.label)),
                    ],
                    onChanged: _loading
                        ? null
                        : (values) => setState(() {
                            _mode = values!;
                            _errorMessage = null;
                          }),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_mode == _CoachMode.fable) ...[
                  const Text('保留你的感受，虛構角色與情節，讓讀者從故事裡自己發現寓意。'),
                  const SizedBox(height: 16),
                ] else if (_mode == _CoachMode.story) ...[
                  const Text('從你記得的一幕寫起，保留真實經歷。想像中的未來會清楚標明。'),
                  const SizedBox(height: 16),
                ],
                if (_mode.style != null) ...[
                  DropdownButtonFormField<StoryTone>(
                    initialValue: _tone,
                    decoration: InputDecoration(
                      labelText: '故事風格',
                      helperText: _tone.description,
                      helperMaxLines: 3,
                    ),
                    items: [
                      for (final tone in StoryTone.values)
                        DropdownMenuItem(
                          value: tone,
                          child: Text(tone.labelFor(_mode.style)),
                        ),
                    ],
                    onChanged: _loading
                        ? null
                        : (value) => setState(() => _tone = value!),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<bool>(
                    initialValue: _limitStoryLength,
                    decoration: const InputDecoration(labelText: '故事篇幅'),
                    items: const [
                      DropdownMenuItem(value: false, child: Text('自然篇幅（不限字數）')),
                      DropdownMenuItem(value: true, child: Text('600～800 字')),
                    ],
                    onChanged: _loading
                        ? null
                        : (value) => setState(() => _limitStoryLength = value!),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_article)
                  DropdownButtonFormField<WritingLevel>(
                    initialValue: _level,
                    decoration: InputDecoration(
                      labelText: '寫作程度',
                      helperText: _mode.style == null || _limitStoryLength
                          ? '600～800 字，含標點、不含空白'
                          : null,
                    ),
                    items: [
                      for (final level in WritingLevel.values)
                        DropdownMenuItem(
                          value: level,
                          child: Text(level.label),
                        ),
                    ],
                    onChanged: _loading
                        ? null
                        : (value) => setState(() => _level = value!),
                  )
                else
                  Card(
                    child: SwitchListTile(
                      title: const Text(
                        '同時查看文字修正與局部改寫示範',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        '預設只產生核心觀點與深入思考問題',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                      value: _includeLanguageFeedback,
                      onChanged: (v) =>
                          setState(() => _includeLanguageFeedback = v),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (CoachService.usesSolStages(settings, _mode.style)) ...[
            const Text('GPT-6.2 Sol 將分四次請求完成創作與審稿，可能增加等待時間與 API 費用。只儲存定稿。'),
            const SizedBox(height: 8),
          ],
          if (remote) ...[
            Text(
              '同意後，將透過「${settings.aiMode.label}」傳送上方「我的輸入」給 AI。結果另存，原文不變。',
              style: const TextStyle(fontSize: 13, color: AppTheme.mutedInk),
            ),
            const SizedBox(height: 10),
          ],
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
                  ? (_stage == null ? '產生中…' : '${_stage!.progress}…')
                  : remote
                  ? (_article ? '同意並產生${_mode.label}' : '同意並取得引導')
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
                border: Border.all(
                  color: AppTheme.accent.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(fontSize: 13, color: AppTheme.ink),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRevision() => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '另存修訂版',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            '修訂版會另外存入筆記詳情的版本紀錄，保留你的輸入和 AI 原稿。',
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
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('返回原筆記'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _loading ? null : _saveSelfRevision,
                  child: const Text('存成修訂版'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _buildCoachResultCard(CoachSession session) {
    final article = session.article;
    if (article != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${session.draftTitle} · ${CoachSession.articleLength(article)} 字',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              SelectableText(article, style: const TextStyle(height: 1.7)),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () async {
                  if (_revisionController.text.isNotEmpty &&
                      _revisionController.text != article) {
                    final replace = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('取代修訂區尚未儲存的文字？'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('取消'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('取代'),
                          ),
                        ],
                      ),
                    );
                    if (replace != true || !mounted) return;
                  }
                  setState(() => _showRevision = true);
                  _revisionController.text = article;
                },
                child: const Text('帶入下方修訂區'),
              ),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  color: AppTheme.accent,
                  size: 20,
                ),
                const SizedBox(width: 6),
                const Text(
                  '教練回饋（僅供參考，非評分）',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _loading ? null : () => _markDecision('ignored'),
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
