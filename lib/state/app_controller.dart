import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/note_repository.dart';
import '../data/settings_service.dart';
import '../models/note_models.dart';
import '../services/coach_service.dart';
import '../services/export_service.dart';

class ActionWithNote {
  const ActionWithNote({required this.note, required this.action});
  final ReadingNote note;
  final ActionItem action;
}

class WeeklyReviewSummary {
  const WeeklyReviewSummary({
    required this.weekNotes,
    required this.topTags,
    required this.highlights,
    required this.actions,
    required this.ownViewCount,
    required this.linkedExperienceCount,
  });

  final List<ReadingNote> weekNotes;
  final List<MapEntry<String, int>> topTags;
  final List<ReadingNote> highlights;
  final List<ActionWithNote> actions;
  final int ownViewCount;
  final int linkedExperienceCount;
}

class AppController extends ChangeNotifier {
  AppController({
    required NoteRepository repository,
    SettingsService? settingsService,
    CoachService? coachService,
    ExportService? exportService,
  })  : _repository = repository, // ignore: prefer_initializing_formals
        _settingsService = settingsService ?? SettingsService(),
        _coachService = coachService ?? CoachService(),
        _exportService = exportService ?? ExportService();

  final NoteRepository _repository;
  final SettingsService _settingsService;
  final CoachService _coachService;
  final ExportService _exportService;
  final Uuid _uuid = const Uuid();

  List<ReadingNote> _notes = [];
  AppSettings _settings = const AppSettings();
  bool _initialized = false;
  bool _loading = false;

  List<ReadingNote> get notes => List.unmodifiable(_notes);
  AppSettings get settings => _settings;
  bool get initialized => _initialized;
  bool get loading => _loading;

  CoachService get coachService => _coachService;
  ExportService get exportService => _exportService;
  SettingsService get settingsService => _settingsService;

  ReadingNote? get latestNote => _notes.isEmpty ? null : _notes.first;

  List<ReadingNote> get flashbackCandidates => _notes
      .where(
        (n) =>
            n.reflection.insight.trim().isNotEmpty ||
            n.freeText.trim().isNotEmpty ||
            (n.quote?.trim().isNotEmpty ?? false),
      )
      .toList();

  Future<void> completeOnboarding({bool loadSample = false}) async {
    if (loadSample && _notes.isEmpty) {
      await addSampleNote();
    }
    await updateSettings(_settings.copyWith(onboardingCompleted: true));
  }

  Future<void> reopenOnboarding() async {
    await updateSettings(_settings.copyWith(onboardingCompleted: false));
  }

  Future<ReadingNote> addSampleNote() async {
    final now = DateTime.now();
    final earlier = now.subtract(const Duration(minutes: 15));
    const initialInsight = '讀書不需要記住所有內容，只要抓住一個能讓自己停下來的觀點。';
    const revisedText =
        '【觸動】\n讀書不需要記住所有內容，只要抓住一個能讓自己停下來的觀點。\n\n'
        '【感受】\n看完鬆了一口氣，以前總覺得沒做完整摘要就是白讀。\n\n'
        '【連結】\n上個月買了三本書都卡在第二章，因為給自己太多「必須讀完記熟」的壓力。\n\n'
        '【行動】\n這週讀完一個章節後，只寫下 1 句觸動，不再強迫整理全書重點。';

    final sample = ReadingNote(
      id: _uuid.v4(),
      createdAt: earlier,
      updatedAt: now,
      sourceType: SourceType.book,
      bookTitle: '認知覺醒（範例筆記）',
      page: '42',
      quote: '閱讀不是為了記住整本書，而是讓某一句話真正走進生活。',
      mode: NoteMode.guided,
      reflection: const ReflectionData(
        insight: initialInsight,
        feeling: '看完鬆了一口氣，以前總覺得沒做完整摘要就是白讀。',
        connection: '上個月買了三本書都卡在第二章，因為給自己太多「必須讀完記熟」的壓力。',
        action: '這週讀完一個章節後，只寫下 1 句觸動，不再強迫整理全書重點。',
      ),
      tags: const ['範例', '閱讀習慣'],
      status: NoteStatus.completed,
      revisions: [
        NoteRevision(
          id: _uuid.v4(),
          createdAt: earlier,
          label: '原始版本',
          snapshotText: '【觸動】\n$initialInsight',
          reflection: const ReflectionData(insight: initialInsight),
          freeText: '',
          mode: NoteMode.guided,
        ),
        NoteRevision(
          id: _uuid.v4(),
          createdAt: now,
          label: '補充連結後版本',
          snapshotText: revisedText,
          reflection: const ReflectionData(
            insight: initialInsight,
            feeling: '看完鬆了一口氣，以前總覺得沒做完整摘要就是白讀。',
            connection: '上個月買了三本書都卡在第二章，因為給自己太多「必須讀完記熟」的壓力。',
            action: '這週讀完一個章節後，只寫下 1 句觸動，不再強迫整理全書重點。',
          ),
          freeText: '',
          mode: NoteMode.guided,
        ),
      ],
      actions: [
        ActionItem(
          id: _uuid.v4(),
          content: '這週讀完一個章節後，只寫下 1 句觸動',
          status: ActionStatus.inProgress,
          reviewDate: now.add(const Duration(days: 3)),
          createdAt: now,
          updatedAt: now,
        ),
      ],
      formedOwnView: true,
      linkedLifeExperience: true,
    );
    await saveNote(sample);
    return sample;
  }

  List<String> get allBookTitles {
    final set = <String>{};
    for (final n in _notes) {
      if (n.bookTitle.trim().isNotEmpty) set.add(n.bookTitle.trim());
    }
    final list = set.toList()..sort();
    return list;
  }

  List<String> get allTags {
    final set = <String>{};
    for (final n in _notes) {
      for (final t in n.tags) {
        if (t.trim().isNotEmpty) set.add(t.trim());
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  List<ActionWithNote> get allActions {
    final result = <ActionWithNote>[];
    for (final note in _notes) {
      for (final action in note.actions) {
        result.add(ActionWithNote(note: note, action: action));
      }
    }
    result.sort((a, b) => b.action.updatedAt.compareTo(a.action.updatedAt));
    return result;
  }

  List<ActionWithNote> get pendingReviewActions {
    return allActions
        .where(
          (item) =>
              item.action.status == ActionStatus.pending ||
              item.action.status == ActionStatus.inProgress,
        )
        .toList();
  }

  int get thisWeekNoteCount {
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    return _notes.where((n) => n.createdAt.isAfter(weekAgo)).length;
  }

  WeeklyReviewSummary computeWeeklyReview({int days = 7}) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final weekNotes =
        _notes.where((n) => n.createdAt.isAfter(cutoff)).toList();

    final tagCounts = <String, int>{};
    final highlights = <ReadingNote>[];
    final weekActions = <ActionWithNote>[];
    var ownViewCount = 0;
    var linkedExperienceCount = 0;

    for (final note in weekNotes) {
      for (final tag in note.tags) {
        tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
      }
      if (note.reflection.insight.trim().isNotEmpty ||
          note.freeText.trim().isNotEmpty) {
        highlights.add(note);
      }
      if (note.formedOwnView == true) ownViewCount++;
      if (note.linkedLifeExperience == true ||
          note.reflection.connection.trim().isNotEmpty) {
        linkedExperienceCount++;
      }
      for (final action in note.actions) {
        weekActions.add(ActionWithNote(note: note, action: action));
      }
    }

    final sortedTags = tagCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return WeeklyReviewSummary(
      weekNotes: weekNotes,
      topTags: sortedTags,
      highlights: highlights,
      actions: weekActions,
      ownViewCount: ownViewCount,
      linkedExperienceCount: linkedExperienceCount,
    );
  }

  Future<void> initialize() async {
    _loading = true;
    notifyListeners();
    try {
      _notes = await _repository.getAllNotes();
      _settings = await _settingsService.load();
    } finally {
      _loading = false;
      _initialized = true;
      notifyListeners();
    }
  }

  Future<void> refreshNotes() async {
    _notes = await _repository.getAllNotes();
    notifyListeners();
  }

  ReadingNote createNewDraft({
    NoteMode mode = NoteMode.guided,
    SourceType sourceType = SourceType.book,
  }) {
    final now = DateTime.now();
    return ReadingNote(
      id: _uuid.v4(),
      createdAt: now,
      updatedAt: now,
      sourceType: sourceType,
      mode: mode,
      status: NoteStatus.draft,
    );
  }

  NoteRevision createRevision(
    ReadingNote note, {
    required String label,
  }) {
    return NoteRevision(
      id: _uuid.v4(),
      createdAt: DateTime.now(),
      label: label,
      snapshotText: note.primaryText,
      reflection: note.reflection,
      freeText: note.freeText,
      mode: note.mode,
    );
  }

  ActionItem createActionItem(String content, {DateTime? reviewDate}) {
    final now = DateTime.now();
    return ActionItem(
      id: _uuid.v4(),
      content: content.trim(),
      status: ActionStatus.pending,
      reviewDate: reviewDate,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> saveNote(ReadingNote note) async {
    final updated = note.copyWith(updatedAt: DateTime.now());
    await _repository.saveNote(updated);
    final index = _notes.indexWhere((n) => n.id == updated.id);
    if (index >= 0) {
      _notes[index] = updated;
    } else {
      _notes.insert(0, updated);
    }
    _notes.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    notifyListeners();
  }

  Future<void> deleteNote(String id) async {
    await _repository.deleteNote(id);
    _notes.removeWhere((n) => n.id == id);
    notifyListeners();
  }

  Future<void> deleteAllNotes() async {
    await _repository.deleteAllNotes();
    _notes.clear();
    notifyListeners();
  }

  Future<void> updateAction({
    required String noteId,
    required ActionItem updatedAction,
  }) async {
    final note = _notes.firstWhere((n) => n.id == noteId);
    final newActions = note.actions
        .map((a) => a.id == updatedAction.id ? updatedAction : a)
        .toList();
    await saveNote(note.copyWith(actions: newActions));
  }

  Future<void> addActionToNote({
    required String noteId,
    required String content,
    DateTime? reviewDate,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final note = _notes.firstWhere((n) => n.id == noteId);
    final newAction = createActionItem(trimmed, reviewDate: reviewDate);
    await saveNote(note.copyWith(actions: [...note.actions, newAction]));
  }

  Future<CoachSession> requestCoachFeedback({
    required ReadingNote note,
    void Function(FableStage)? onStage,
    bool limitStoryLength = false,
    StoryStyle? storyStyle,
    StoryTone storyTone = StoryTone.warm,
    WritingLevel? articleLevel,
    required String selectedText,
    required bool includeLanguageFeedback,
  }) async {
    String? apiKey;
    if (_settings.aiMode == AiProviderMode.byok) {
      apiKey = await _settingsService.readApiKey();
    }
    return _coachService.requestFeedback(
      request: CoachRequest(
        onStage: onStage,
        limitStoryLength: limitStoryLength,
        storyStyle: storyStyle,
        storyTone: storyTone,
        articleLevel: articleLevel,
        noteText: selectedText,
        bookTitle: note.bookTitle,
        quote: note.quote,
        includeLanguageFeedback: includeLanguageFeedback,
      ),
      settings: _settings,
      apiKey: apiKey,
    );
  }

  Future<void> updateSettings(AppSettings newSettings) async {
    _settings = newSettings;
    await _settingsService.save(newSettings);
    notifyListeners();
  }

  Future<void> saveApiKey(String apiKey) async {
    await _settingsService.saveApiKey(apiKey);
    _settings = _settings.copyWith(hasApiKey: apiKey.trim().isNotEmpty);
    notifyListeners();
  }

  Future<void> clearApiKey() async {
    await _settingsService.clearApiKey();
    _settings = _settings.copyWith(hasApiKey: false);
    notifyListeners();
  }

  Future<List<ReadingNote>> filterNotes({
    String query = '',
    String? bookTitle,
    String? tag,
    NoteStatus? status,
  }) {
    return _repository.searchNotes(
      query: query,
      bookTitle: bookTitle,
      tag: tag,
      status: status,
    );
  }
}
