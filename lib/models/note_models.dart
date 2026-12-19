import 'dart:convert';

enum SourceType {
  book('book', '閱讀筆記'),
  life('life', '生活觀察');

  const SourceType(this.value, this.label);
  final String value;
  final String label;

  static SourceType fromValue(String? value) {
    return SourceType.values.firstWhere(
      (e) => e.value == value,
      orElse: () => SourceType.book,
    );
  }
}

enum NoteMode {
  guided('guided', '四步驟引導'),
  free('free', '自由寫作');

  const NoteMode(this.value, this.label);
  final String value;
  final String label;

  static NoteMode fromValue(String? value) {
    return NoteMode.values.firstWhere(
      (e) => e.value == value,
      orElse: () => NoteMode.guided,
    );
  }
}

enum NoteStatus {
  draft('draft', '草稿'),
  completed('completed', '已完成');

  const NoteStatus(this.value, this.label);
  final String value;
  final String label;

  static NoteStatus fromValue(String? value) {
    return NoteStatus.values.firstWhere(
      (e) => e.value == value,
      orElse: () => NoteStatus.draft,
    );
  }
}

enum ActionStatus {
  pending('pending', '待實踐'),
  inProgress('in_progress', '進行中'),
  completed('completed', '已完成'),
  abandoned('abandoned', '放棄');

  const ActionStatus(this.value, this.label);
  final String value;
  final String label;

  static ActionStatus fromValue(String? value) {
    return ActionStatus.values.firstWhere(
      (e) => e.value == value,
      orElse: () => ActionStatus.pending,
    );
  }
}

class ReflectionData {
  const ReflectionData({
    this.insight = '',
    this.feeling = '',
    this.connection = '',
    this.action = '',
  });

  final String insight;
  final String feeling;
  final String connection;
  final String action;

  bool get isEmpty =>
      insight.trim().isEmpty &&
      feeling.trim().isEmpty &&
      connection.trim().isEmpty &&
      action.trim().isEmpty;

  ReflectionData copyWith({
    String? insight,
    String? feeling,
    String? connection,
    String? action,
  }) {
    return ReflectionData(
      insight: insight ?? this.insight,
      feeling: feeling ?? this.feeling,
      connection: connection ?? this.connection,
      action: action ?? this.action,
    );
  }

  String toFormattedText() {
    final parts = <String>[];
    if (insight.trim().isNotEmpty) {
      parts.add('【觸動】\n${insight.trim()}');
    }
    if (feeling.trim().isNotEmpty) {
      parts.add('【感謝／感受】\n${feeling.trim()}');
    }
    if (connection.trim().isNotEmpty) {
      parts.add('【連結】\n${connection.trim()}');
    }
    if (action.trim().isNotEmpty) {
      parts.add('【行動】\n${action.trim()}');
    }
    return parts.join('\n\n');
  }

  int get characterCount =>
      insight.trim().length +
      feeling.trim().length +
      connection.trim().length +
      action.trim().length;

  Map<String, dynamic> toJson() => {
        'insight': insight,
        'feeling': feeling,
        'connection': connection,
        'action': action,
      };

  factory ReflectionData.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ReflectionData();
    return ReflectionData(
      insight: (json['insight'] as String?) ?? '',
      feeling: (json['feeling'] as String?) ?? '',
      connection: (json['connection'] as String?) ?? '',
      action: (json['action'] as String?) ?? '',
    );
  }
}

class NoteRevision {
  const NoteRevision({
    required this.id,
    required this.createdAt,
    required this.label,
    required this.snapshotText,
    required this.reflection,
    required this.freeText,
    required this.mode,
  });

  final String id;
  final DateTime createdAt;
  final String label;
  final String snapshotText;
  final ReflectionData reflection;
  final String freeText;
  final NoteMode mode;

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'label': label,
        'snapshotText': snapshotText,
        'reflection': reflection.toJson(),
        'freeText': freeText,
        'mode': mode.value,
      };

  factory NoteRevision.fromJson(Map<String, dynamic> json) {
    return NoteRevision(
      id: (json['id'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      label: (json['label'] as String?) ?? '版本紀錄',
      snapshotText: (json['snapshotText'] as String?) ?? '',
      reflection: ReflectionData.fromJson(
        json['reflection'] as Map<String, dynamic>?,
      ),
      freeText: (json['freeText'] as String?) ?? '',
      mode: NoteMode.fromValue(json['mode'] as String?),
    );
  }
}

class LanguageSuggestion {
  const LanguageSuggestion({
    required this.original,
    required this.issue,
    required this.reason,
    required this.suggested,
  });

  final String original;
  final String issue;
  final String reason;
  final String suggested;

  Map<String, dynamic> toJson() => {
        'original': original,
        'issue': issue,
        'reason': reason,
        'suggested': suggested,
      };

  factory LanguageSuggestion.fromJson(Map<String, dynamic> json) {
    return LanguageSuggestion(
      original: (json['original'] as String?) ?? '',
      issue: (json['issue'] as String?) ?? '',
      reason: (json['reason'] as String?) ?? '',
      suggested: (json['suggested'] as String?) ?? '',
    );
  }
}

enum StoryStyle {
  fable('寓言故事'),
  personal('第一人稱故事');

  const StoryStyle(this.label);
  final String label;
}

enum StoryTone {
  warm('溫暖啟發型', '用貼近日常的語言，讓一個體貼的舉動帶出主角的領悟。'),
  reflective('人生哲理型', '從一個兩難的選擇，帶讀者重新思考習以為常的看法。'),
  growth('勵志成長型', '寫出受挫後如何調整做法，讓人看見一點一滴的進步。'),
  healing('療癒陪伴型', '放慢節奏，讓主角感到被理解，容許難題暫時沒有答案。'),
  literary('文學寓言型', '以一個清楚的意象串起伏筆與結尾，為讀者保留想像空間。');

  const StoryTone(this.label, this.description);
  final String label;
  final String description;

  String labelFor(StoryStyle? style) =>
      this == StoryTone.warm && style == StoryStyle.fable ? '溫暖人生寓言' : label;
}

class CoachSession {
  const CoachSession({
    required this.id,
    required this.createdAt,
    required this.sourceText,
    required this.coreIdea,
    required this.questions,
    this.languageSuggestions = const [],
    required this.nextStep,
    this.includedLanguageFeedback = false,
    this.provider = 'local',
    this.article,
    this.articleLevel,
    this.storyStyle,
    this.storyTone,
    this.userDecision,
  });

  final String id;
  final DateTime createdAt;
  final String sourceText;
  final String coreIdea;
  final List<String> questions;
  final List<LanguageSuggestion> languageSuggestions;
  final String nextStep;
  final bool includedLanguageFeedback;
  final String provider;
  final String? article;
  final String? articleLevel;
  final StoryStyle? storyStyle;
  final StoryTone? storyTone;
  String get draftTitle => '${articleLevel ?? ""}程度${storyStyle?.label ?? "閱讀心得"}草稿'
      '${storyTone == null ? "" : " · ${storyTone!.labelFor(storyStyle)}"}';
  final String? userDecision;

  static int articleLength(String text) =>
      text.replaceAll(RegExp(r'\s'), '').runes.length;

  CoachSession copyWith({String? userDecision}) {
    return CoachSession(
      id: id,
      createdAt: createdAt,
      sourceText: sourceText,
      article: article,
      storyStyle: storyStyle,
      storyTone: storyTone,
      articleLevel: articleLevel,
      coreIdea: coreIdea,
      questions: questions,
      languageSuggestions: languageSuggestions,
      nextStep: nextStep,
      includedLanguageFeedback: includedLanguageFeedback,
      provider: provider,
      userDecision: userDecision ?? this.userDecision,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    'sourceText': sourceText,
    if (article != null) 'article': article,
    if (storyTone != null) 'storyTone': storyTone!.name,
    if (storyStyle != null) 'storyStyle': storyStyle!.name,
    if (articleLevel != null) 'articleLevel': articleLevel,
    'core_idea': coreIdea,
    'questions': questions,
    'language_suggestions': languageSuggestions.map((e) => e.toJson()).toList(),
    'next_step': nextStep,
    'includedLanguageFeedback': includedLanguageFeedback,
    'provider': provider,
    'userDecision': userDecision,
  };

  factory CoachSession.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'];
    final rawSuggestions = json['language_suggestions'];
    return CoachSession(
      id: (json['id'] as String?) ?? '',
      createdAt:
          DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      sourceText: (json['sourceText'] as String?) ?? '',
      article: json['article'] as String?,
      storyTone: StoryTone.values.where((tone) => tone.name == json['storyTone']).firstOrNull,
      storyStyle: switch (json['storyStyle']) {
        'fable' => StoryStyle.fable,
        'personal' => StoryStyle.personal,
        _ => json['isStory'] == true ? StoryStyle.personal : null,
      },
      articleLevel: json['articleLevel'] as String?,
      coreIdea:
          (json['core_idea'] as String?) ?? (json['coreIdea'] as String?) ?? '',
      questions: rawQuestions is List
          ? rawQuestions.map((e) => e.toString()).toList()
          : const [],
      languageSuggestions: rawSuggestions is List
          ? rawSuggestions
                .whereType<Map<String, dynamic>>()
                .map(LanguageSuggestion.fromJson)
                .toList()
          : const [],
      nextStep:
          (json['next_step'] as String?) ?? (json['nextStep'] as String?) ?? '',
      includedLanguageFeedback:
          (json['includedLanguageFeedback'] as bool?) ?? false,
      provider: (json['provider'] as String?) ?? 'local',
      userDecision: json['userDecision'] as String?,
    );
  }
}

class ActionItem {
  const ActionItem({
    required this.id,
    required this.content,
    this.status = ActionStatus.pending,
    this.reviewDate,
    this.reflectionNote = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String content;
  final ActionStatus status;
  final DateTime? reviewDate;
  final String reflectionNote;
  final DateTime createdAt;
  final DateTime updatedAt;

  ActionItem copyWith({
    String? content,
    ActionStatus? status,
    DateTime? reviewDate,
    bool clearReviewDate = false,
    String? reflectionNote,
    DateTime? updatedAt,
  }) {
    return ActionItem(
      id: id,
      content: content ?? this.content,
      status: status ?? this.status,
      reviewDate: clearReviewDate ? null : (reviewDate ?? this.reviewDate),
      reflectionNote: reflectionNote ?? this.reflectionNote,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'content': content,
        'status': status.value,
        'reviewDate': reviewDate?.toIso8601String(),
        'reflectionNote': reflectionNote,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ActionItem.fromJson(Map<String, dynamic> json) {
    return ActionItem(
      id: (json['id'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      status: ActionStatus.fromValue(json['status'] as String?),
      reviewDate: json['reviewDate'] != null
          ? DateTime.tryParse(json['reviewDate'] as String)
          : null,
      reflectionNote: (json['reflectionNote'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}

class ReadingNote {
  const ReadingNote({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    this.sourceType = SourceType.book,
    this.bookTitle = '',
    this.page,
    this.quote,
    this.mode = NoteMode.guided,
    this.reflection = const ReflectionData(),
    this.freeText = '',
    this.originalTranscript,
    this.tags = const [],
    this.status = NoteStatus.draft,
    this.revisions = const [],
    this.coachSessions = const [],
    this.actions = const [],
    this.formedOwnView,
    this.linkedLifeExperience,
  });

  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final SourceType sourceType;
  final String bookTitle;
  final String? page;
  final String? quote;
  final NoteMode mode;
  final ReflectionData reflection;
  final String freeText;
  final String? originalTranscript;
  final List<String> tags;
  final NoteStatus status;
  final List<NoteRevision> revisions;
  final List<CoachSession> coachSessions;
  final List<ActionItem> actions;
  final bool? formedOwnView;
  final bool? linkedLifeExperience;

  String get displayTitle {
    if (bookTitle.trim().isNotEmpty) return bookTitle.trim();
    if (sourceType == SourceType.life) return '生活觀察';
    return '未命名閱讀筆記';
  }

  String get primaryText {
    if (mode == NoteMode.free && freeText.trim().isNotEmpty) {
      return freeText.trim();
    }
    final formatted = reflection.toFormattedText();
    if (formatted.isNotEmpty) return formatted;
    return freeText.trim();
  }

  String get previewText {
    final candidate = reflection.insight.trim().isNotEmpty
        ? reflection.insight.trim()
        : (freeText.trim().isNotEmpty
            ? freeText.trim()
            : (quote?.trim() ?? ''));
    if (candidate.isEmpty) return '尚未填寫內容，隨時都可以回來補充。';
    return candidate.replaceAll('\n', ' ');
  }

  int get wordCount {
    final text = '$primaryText ${quote ?? ''}'.trim();
    if (text.isEmpty) return 0;
    return text.replaceAll(RegExp(r'\s+'), '').length;
  }

  String get searchableText {
    return [
      bookTitle,
      page ?? '',
      quote ?? '',
      reflection.insight,
      reflection.feeling,
      reflection.connection,
      reflection.action,
      freeText,
      originalTranscript ?? '',
      tags.join(' '),
      actions.map((e) => '${e.content} ${e.reflectionNote}').join(' '),
    ].join('\n').toLowerCase();
  }

  bool get hasMeaningfulContent =>
      bookTitle.trim().isNotEmpty ||
      (quote?.trim().isNotEmpty ?? false) ||
      !reflection.isEmpty ||
      freeText.trim().isNotEmpty ||
      (originalTranscript?.trim().isNotEmpty ?? false);

  ReadingNote copyWith({
    DateTime? createdAt,
    DateTime? updatedAt,
    SourceType? sourceType,
    String? bookTitle,
    String? page,
    bool clearPage = false,
    String? quote,
    bool clearQuote = false,
    NoteMode? mode,
    ReflectionData? reflection,
    String? freeText,
    String? originalTranscript,
    bool clearOriginalTranscript = false,
    List<String>? tags,
    NoteStatus? status,
    List<NoteRevision>? revisions,
    List<CoachSession>? coachSessions,
    List<ActionItem>? actions,
    bool? formedOwnView,
    bool? linkedLifeExperience,
  }) {
    return ReadingNote(
      id: id,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      sourceType: sourceType ?? this.sourceType,
      bookTitle: bookTitle ?? this.bookTitle,
      page: clearPage ? null : (page ?? this.page),
      quote: clearQuote ? null : (quote ?? this.quote),
      mode: mode ?? this.mode,
      reflection: reflection ?? this.reflection,
      freeText: freeText ?? this.freeText,
      originalTranscript: clearOriginalTranscript
          ? null
          : (originalTranscript ?? this.originalTranscript),
      tags: tags ?? this.tags,
      status: status ?? this.status,
      revisions: revisions ?? this.revisions,
      coachSessions: coachSessions ?? this.coachSessions,
      actions: actions ?? this.actions,
      formedOwnView: formedOwnView ?? this.formedOwnView,
      linkedLifeExperience: linkedLifeExperience ?? this.linkedLifeExperience,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'sourceType': sourceType.value,
        'bookTitle': bookTitle,
        'page': page,
        'quote': quote,
        'mode': mode.value,
        'reflection': reflection.toJson(),
        'freeText': freeText,
        'originalTranscript': originalTranscript,
        'tags': tags,
        'status': status.value,
        'revisions': revisions.map((e) => e.toJson()).toList(),
        'coachSessions': coachSessions.map((e) => e.toJson()).toList(),
        'actions': actions.map((e) => e.toJson()).toList(),
        'formedOwnView': formedOwnView,
        'linkedLifeExperience': linkedLifeExperience,
      };

  String toJsonString() => jsonEncode(toJson());

  factory ReadingNote.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final rawRevisions = json['revisions'];
    final rawCoachSessions = json['coachSessions'];
    final rawActions = json['actions'];

    return ReadingNote(
      id: (json['id'] as String?) ?? '',
      createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse((json['updatedAt'] as String?) ?? '') ??
          DateTime.now(),
      sourceType: SourceType.fromValue(json['sourceType'] as String?),
      bookTitle: (json['bookTitle'] as String?) ?? '',
      page: json['page'] as String?,
      quote: json['quote'] as String?,
      mode: NoteMode.fromValue(json['mode'] as String?),
      reflection: ReflectionData.fromJson(
        json['reflection'] as Map<String, dynamic>?,
      ),
      freeText: (json['freeText'] as String?) ?? '',
      originalTranscript: json['originalTranscript'] as String?,
      tags: rawTags is List
          ? rawTags.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const [],
      status: NoteStatus.fromValue(json['status'] as String?),
      revisions: rawRevisions is List
          ? rawRevisions
              .whereType<Map<String, dynamic>>()
              .map(NoteRevision.fromJson)
              .toList()
          : const [],
      coachSessions: rawCoachSessions is List
          ? rawCoachSessions
              .whereType<Map<String, dynamic>>()
              .map(CoachSession.fromJson)
              .toList()
          : const [],
      actions: rawActions is List
          ? rawActions
              .whereType<Map<String, dynamic>>()
              .map(ActionItem.fromJson)
              .toList()
          : const [],
      formedOwnView: json['formedOwnView'] as bool?,
      linkedLifeExperience: json['linkedLifeExperience'] as bool?,
    );
  }
}

class PracticeWeek {
  const PracticeWeek({
    required this.week,
    required this.goal,
    required this.suggestedRange,
    required this.focus,
  });

  final int week;
  final String goal;
  final String suggestedRange;
  final String focus;

  static const List<PracticeWeek> plan = [
    PracticeWeek(
      week: 1,
      goal: '敢於寫',
      suggestedRange: '50–100 字（參考）',
      focus: '一個觀點與感受',
    ),
    PracticeWeek(
      week: 2,
      goal: '連結經驗',
      suggestedRange: '100–150 字（參考）',
      focus: '加入自己的生活經驗',
    ),
    PracticeWeek(
      week: 3,
      goal: '深入思考',
      suggestedRange: '150–250 字（參考）',
      focus: '探討原因與不同觀點',
    ),
    PracticeWeek(
      week: 4,
      goal: '形成觀點',
      suggestedRange: '200–300 字（參考）',
      focus: '整理成短文',
    ),
  ];
}
