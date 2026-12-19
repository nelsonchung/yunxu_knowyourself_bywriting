import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/note_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'coach_page.dart';
import 'widgets/voice_input_sheet.dart';

class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    required this.controller,
    this.initialNote,
    this.initialMode = NoteMode.guided,
    this.openVoiceOnStart = false,
  });

  final AppController controller;
  final ReadingNote? initialNote;
  final NoteMode initialMode;
  final bool openVoiceOnStart;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  static final DateFormat _dateFmt = DateFormat('yyyy/MM/dd');

  late ReadingNote _note;
  late final TextEditingController _bookController;
  late final TextEditingController _pageController;
  late final TextEditingController _quoteController;
  late final TextEditingController _insightController;
  late final TextEditingController _feelingController;
  late final TextEditingController _connectionController;
  late final TextEditingController _actionController;
  late final TextEditingController _freeTextController;
  late final TextEditingController _tagController;

  Timer? _autoSaveTimer;
  bool _saving = false;
  bool _dirty = false;
  bool _sourceExpanded = false;
  String? _saveStatusText;
  String _activeVoiceTarget = 'insight';

  static const Map<String, List<String>> _starterPrompts = {
    'insight': ['讓我停下來的一句話是：', '我原本以為…，現在發現：', '最值得記住的重點是：'],
    'feeling': ['這讓我鬆了一口氣，因為…', '我有點不認同的地方是…', '看到這裡覺得很被戳中，因為…'],
    'connection': ['這讓我想起上次…', '我平常的習慣剛好是…', '在工作／生活裡遇過類似情況：'],
    'action': ['這週我想試一個小改變：', '下次遇到類似情況，我先…', '明天花五分鐘實驗：'],
  };

  @override
  void initState() {
    super.initState();
    _note =
        widget.initialNote ??
        widget.controller.createNewDraft(mode: widget.initialMode);

    _sourceExpanded =
        _note.bookTitle.trim().isNotEmpty ||
        (_note.quote?.trim().isNotEmpty ?? false) ||
        _note.tags.isNotEmpty;

    _bookController = TextEditingController(text: _note.bookTitle);
    _pageController = TextEditingController(text: _note.page ?? '');
    _quoteController = TextEditingController(text: _note.quote ?? '');
    _insightController = TextEditingController(text: _note.reflection.insight);
    _feelingController = TextEditingController(text: _note.reflection.feeling);
    _connectionController = TextEditingController(
      text: _note.reflection.connection,
    );
    _actionController = TextEditingController(text: _note.reflection.action);
    _freeTextController = TextEditingController(text: _note.freeText);
    _tagController = TextEditingController();

    for (final c in [
      _bookController,
      _pageController,
      _quoteController,
      _insightController,
      _feelingController,
      _connectionController,
      _actionController,
      _freeTextController,
    ]) {
      c.addListener(_onFieldChanged);
    }

    if (widget.openVoiceOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openVoiceInput();
      });
    }
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    for (final c in [
      _bookController,
      _pageController,
      _quoteController,
      _insightController,
      _feelingController,
      _connectionController,
      _actionController,
      _freeTextController,
      _tagController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  ReadingNote _buildCurrentNote({NoteStatus? statusOverride}) {
    final page = _pageController.text.trim();
    final quote = _quoteController.text.trim();
    return _note.copyWith(
      bookTitle: _bookController.text.trim(),
      page: page.isEmpty ? null : page,
      clearPage: page.isEmpty,
      quote: quote.isEmpty ? null : quote,
      clearQuote: quote.isEmpty,
      reflection: ReflectionData(
        insight: _insightController.text,
        feeling: _feelingController.text,
        connection: _connectionController.text,
        action: _actionController.text,
      ),
      freeText: _freeTextController.text,
      status: statusOverride ?? _note.status,
    );
  }

  void _onFieldChanged() {
    _dirty = true;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 900), () {
      _autoSave();
    });
    if (mounted) setState(() {});
  }

  Future<void> _autoSave() async {
    final current = _buildCurrentNote();
    if (!current.hasMeaningfulContent) return;
    if (mounted) {
      setState(() {
        _saving = true;
      });
    }
    await widget.controller.saveNote(current);
    _note = current;
    _dirty = false;
    if (mounted) {
      setState(() {
        _saving = false;
        _saveStatusText = '已自動暫存 ${DateFormat('HH:mm').format(DateTime.now())}';
      });
    }
  }

  Future<void> _saveExplicit({required NoteStatus status}) async {
    _autoSaveTimer?.cancel();
    var current = _buildCurrentNote(statusOverride: status);

    if (current.hasMeaningfulContent && current.revisions.isEmpty) {
      final initialRev = widget.controller.createRevision(
        current,
        label: '原始版本',
      );
      current = current.copyWith(revisions: [initialRev]);
    }

    var addedAction = false;
    final actionText = current.reflection.action.trim();
    if (status == NoteStatus.completed && actionText.isNotEmpty) {
      final exists = current.actions.any((a) => a.content == actionText);
      if (!exists) {
        current = current.copyWith(
          actions: [
            ...current.actions,
            widget.controller.createActionItem(actionText),
          ],
        );
        addedAction = true;
      }
    }

    await widget.controller.saveNote(current);
    _note = current;
    _dirty = false;

    if (!mounted) return;
    setState(() {
      _saveStatusText = status == NoteStatus.draft ? '草稿已儲存' : '筆記已完成';
    });

    if (status == NoteStatus.draft) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('草稿已安全儲存在本機')));
      return;
    }

    // Show immediate payoff summary after completing a note.
    final next = await _showCompletionSummary(
      note: current,
      addedAction: addedAction,
    );
    if (!mounted) return;
    if (next == 'coach') {
      await _openCoach();
    } else {
      Navigator.of(context).pop(true);
    }
  }

  Future<String?> _showCompletionSummary({
    required ReadingNote note,
    required bool addedAction,
  }) {
    final highlights = <String>[
      if (note.reflection.insight.trim().isNotEmpty ||
          note.freeText.trim().isNotEmpty)
        '留住了 1 個屬於自己的觀點',
      if (note.reflection.feeling.trim().isNotEmpty) '記下了當下的感受線索',
      if (note.reflection.connection.trim().isNotEmpty) '連結到自己的生活經驗',
      if (addedAction) '已將你的想法加入「行動追蹤」',
      if (note.tags.isNotEmpty) '歸類到 ${note.tags.map((t) => '#$t').join(' ')}',
    ];
    if (highlights.isEmpty) {
      highlights.add('先跨出第一步，之後隨時都能回來補充');
    }

    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: AppTheme.primary),
            SizedBox(width: 8),
            Expanded(child: Text('已完成，收進筆記庫')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '你剛幫未來的自己留下了：',
              style: TextStyle(fontSize: 13.5, color: AppTheme.mutedInk),
            ),
            const SizedBox(height: 10),
            for (final h in highlights)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.auto_awesome_outlined,
                      size: 16,
                      color: AppTheme.accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(h, style: const TextStyle(fontSize: 14)),
                    ),
                  ],
                ),
              ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop('home'),
            child: const Text('回到首頁'),
          ),
        ],
      ),
    );
  }

  void _insertStarter(TextEditingController controller, String starter) {
    final current = controller.text.trim();
    if (current.isEmpty) {
      controller.text = starter;
    } else {
      controller.text = '$current\n$starter';
    }
    controller.selection = TextSelection.fromPosition(
      TextPosition(offset: controller.text.length),
    );
    _onFieldChanged();
  }

  Future<void> _openVoiceInput({String? targetField}) async {
    final target =
        targetField ??
        (_note.mode == NoteMode.free ? 'free' : _activeVoiceTarget);
    final result = await showModalBottomSheet<VoiceInputResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const VoiceInputSheet(),
    );
    if (result == null || !mounted) return;

    final targetCtrl = switch (target) {
      'feeling' => _feelingController,
      'connection' => _connectionController,
      'action' => _actionController,
      'free' => _freeTextController,
      _ => _insightController,
    };

    final existing = targetCtrl.text.trim();
    targetCtrl.text = existing.isEmpty
        ? result.editedText
        : '$existing\n${result.editedText}';

    final existingRaw = _note.originalTranscript?.trim() ?? '';
    _note = _note.copyWith(
      originalTranscript: existingRaw.isEmpty
          ? result.rawTranscript
          : '$existingRaw\n---\n${result.rawTranscript}',
    );
    await _autoSave();
  }

  Future<void> _openCoach() async {
    _autoSaveTimer?.cancel();
    await _autoSave();
    final current = _buildCurrentNote();
    if (current.primaryText.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('請先寫下至少一個觀點或句子，再請 AI 教練引導。')),
      );
      return;
    }

    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CoachPage(
          controller: widget.controller,
          note: current,
          showLatest: false,
        ),
      ),
    );
    if (!mounted) return;
    // System back and swipe-back also need to preserve newly saved outputs.
    final latest = widget.controller.notes.firstWhere(
      (note) => note.id == current.id,
      orElse: () => current,
    );
    setState(() {
      _note = _note.copyWith(
        coachSessions: latest.coachSessions,
        revisions: latest.revisions,
      );
    });
  }

  void _addTag(String raw) {
    final tag = raw.trim().replaceAll('#', '');
    if (tag.isEmpty || _note.tags.contains(tag)) return;
    setState(() {
      _note = _note.copyWith(tags: [..._note.tags, tag]);
      _tagController.clear();
    });
    _onFieldChanged();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _note.createdAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() {
        _note = _note.copyWith(
          createdAt: DateTime(
            picked.year,
            picked.month,
            picked.day,
            _note.createdAt.hour,
            _note.createdAt.minute,
          ),
        );
      });
      _onFieldChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final remote = widget.controller.settings.aiMode.value != 'local';
    final sourceSummary = _bookController.text.trim().isNotEmpty
        ? _bookController.text.trim()
        : '書名、頁碼、摘錄與標籤（全部可留白）';

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _dirty) {
          _autoSave();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('我的輸入'),
          actions: [
            IconButton(
              tooltip: '語音輸入',
              onPressed: _openVoiceInput,
              icon: const Icon(Icons.mic_none_rounded),
            ),
            TextButton(
              onPressed: () => _saveExplicit(status: NoteStatus.draft),
              child: const Text('暫存'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          children: [
            SegmentedButton<NoteMode>(
              segments: const [
                ButtonSegment(
                  value: NoteMode.guided,
                  label: Text('四步驟引導'),
                  icon: Icon(Icons.view_agenda_outlined),
                ),
                ButtonSegment(
                  value: NoteMode.free,
                  label: Text('自由寫作'),
                  icon: Icon(Icons.edit_note_rounded),
                ),
              ],
              selected: {_note.mode},
              onSelectionChanged: (selection) {
                setState(() {
                  _note = _note.copyWith(mode: selection.first);
                });
                _onFieldChanged();
              },
            ),
            const SizedBox(height: 12),
            Text(
              _saving ? '儲存中…' : _saveStatusText ?? '有感覺的部分再寫，留白也可以。',
              style: const TextStyle(fontSize: 13, color: AppTheme.mutedInk),
            ),
            const SizedBox(height: 8),
            if (_note.mode == NoteMode.guided) ...[
              _buildPromptCard(
                fieldKey: 'insight',
                stepLabel: '1. 觸動',
                hint: '哪一句話讓你停了下來？',
                controller: _insightController,
              ),
              const SizedBox(height: 10),
              _buildPromptCard(
                fieldKey: 'feeling',
                stepLabel: '2. 感謝／感受',
                hint: '你想感謝誰？當下有什麼感受？',
                controller: _feelingController,
              ),
              const SizedBox(height: 10),
              _buildPromptCard(
                fieldKey: 'connection',
                stepLabel: '3. 連結',
                hint: '這讓你想起生活中的哪一幕？',
                controller: _connectionController,
              ),
              const SizedBox(height: 10),
              _buildPromptCard(
                fieldKey: 'action',
                stepLabel: '4. 行動',
                hint: '下次，你想試著做什麼？',
                controller: _actionController,
              ),
            ] else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            '自由寫作',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () =>
                                _openVoiceInput(targetField: 'free'),
                            icon: const Icon(Icons.mic_none_rounded, size: 18),
                            label: const Text('語音'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _freeTextController,
                        maxLines: 12,
                        minLines: 8,
                        decoration: const InputDecoration(
                          hintText: '不受問題限制，想到什麼就寫什麼…',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            // Source metadata tucked below the writing canvas so users start thinking immediately.
            Card(
              child: Column(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () =>
                        setState(() => _sourceExpanded = !_sourceExpanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.menu_book_outlined,
                            size: 19,
                            color: AppTheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '補充來源資訊（選填）',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  sourceSummary,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.mutedInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            _sourceExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            color: AppTheme.mutedInk,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_sourceExpanded)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Divider(height: 16),
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              ChoiceChip(
                                label: const Text('閱讀筆記'),
                                selected: _note.sourceType == SourceType.book,
                                onSelected: (_) {
                                  setState(() {
                                    _note = _note.copyWith(
                                      sourceType: SourceType.book,
                                    );
                                  });
                                  _onFieldChanged();
                                },
                              ),
                              ChoiceChip(
                                label: const Text('生活觀察'),
                                selected: _note.sourceType == SourceType.life,
                                onSelected: (_) {
                                  setState(() {
                                    _note = _note.copyWith(
                                      sourceType: SourceType.life,
                                    );
                                  });
                                  _onFieldChanged();
                                },
                              ),
                              TextButton.icon(
                                onPressed: _pickDate,
                                icon: const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 15,
                                ),
                                label: Text(_dateFmt.format(_note.createdAt)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: _bookController,
                                  decoration: InputDecoration(
                                    labelText:
                                        _note.sourceType == SourceType.book
                                        ? '書名'
                                        : '主題／情境',
                                    hintText:
                                        _note.sourceType == SourceType.book
                                        ? '例如：認知覺醒'
                                        : '例如：晨間散步',
                                  ),
                                ),
                              ),
                              if (_note.sourceType == SourceType.book) ...[
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 1,
                                  child: TextField(
                                    controller: _pageController,
                                    decoration: const InputDecoration(
                                      labelText: '頁碼',
                                      hintText: '選填',
                                    ),
                                    keyboardType: TextInputType.text,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _quoteController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: '原文摘錄（選填）',
                              hintText: '讓你停下來的一句話…',
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              for (final tag in _note.tags)
                                InputChip(
                                  label: Text('#$tag'),
                                  onDeleted: () {
                                    setState(() {
                                      _note = _note.copyWith(
                                        tags: _note.tags
                                            .where((t) => t != tag)
                                            .toList(),
                                      );
                                    });
                                    _onFieldChanged();
                                  },
                                ),
                              SizedBox(
                                width: 130,
                                child: TextField(
                                  controller: _tagController,
                                  decoration: const InputDecoration(
                                    hintText: '新增標籤…',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                  ),
                                  onSubmitted: _addTag,
                                ),
                              ),
                              IconButton(
                                tooltip: '加入標籤',
                                onPressed: () => _addTag(_tagController.text),
                                icon: const Icon(
                                  Icons.add_circle_outline,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (_note.originalTranscript != null &&
                _note.originalTranscript!.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              Card(
                child: ExpansionTile(
                  title: const Text(
                    '原始語音轉錄紀錄',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    '保留口說當下的原始文字，隨時可對照',
                    style: TextStyle(fontSize: 12, color: AppTheme.mutedInk),
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _note.originalTranscript!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.mutedInk,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Card(
              child: ExpansionTile(
                title: const Text('寫作小自評（選填）'),
                childrenPadding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('這篇筆記有形成我自己的觀點'),
                    value: _note.formedOwnView ?? false,
                    onChanged: (v) {
                      setState(() => _note = _note.copyWith(formedOwnView: v));
                      _onFieldChanged();
                    },
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text('我有把觀點連結到生活經驗'),
                    value: _note.linkedLifeExperience ?? false,
                    onChanged: (v) {
                      setState(
                        () => _note = _note.copyWith(linkedLifeExperience: v),
                      );
                      _onFieldChanged();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: const BoxDecoration(
              color: AppTheme.surface,
              border: Border(top: BorderSide(color: AppTheme.border)),
            ),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => _saveExplicit(status: NoteStatus.completed),
                  child: const Text('完成筆記'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _openCoach,
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                    label: Text(remote ? '下一步：產生文章' : 'AI 寫作教練'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPromptCard({
    required String fieldKey,
    required String stepLabel,
    required String hint,
    required TextEditingController controller,
  }) {
    return TextField(
      controller: controller,
      minLines: 2,
      maxLines: 6,
      onTap: () => _activeVoiceTarget = fieldKey,
      decoration: InputDecoration(
        labelText: stepLabel,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: hint,
        hintMaxLines: 2,
        hintStyle: const TextStyle(color: AppTheme.mutedInk, fontSize: 14),
        alignLabelWithHint: true,
        suffixIcon: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: '語音填入此欄位',
              onPressed: () {
                _activeVoiceTarget = fieldKey;
                _openVoiceInput(targetField: fieldKey);
              },
              icon: const Icon(Icons.mic_none_rounded, size: 20),
            ),
            PopupMenuButton<String>(
              tooltip: '插入開頭提示',
              icon: const Icon(Icons.lightbulb_outline, size: 18),
              onSelected: (starter) => _insertStarter(controller, starter),
              itemBuilder: (_) => [
                for (final starter in _starterPrompts[fieldKey]!)
                  PopupMenuItem(value: starter, child: Text(starter)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
