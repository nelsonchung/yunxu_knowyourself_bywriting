import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yunxu_knowyourself_bywriting/data/note_repository.dart';
import 'package:yunxu_knowyourself_bywriting/data/settings_service.dart';
import 'package:yunxu_knowyourself_bywriting/main.dart';
import 'package:yunxu_knowyourself_bywriting/models/note_models.dart';
import 'package:yunxu_knowyourself_bywriting/services/coach_service.dart';
import 'package:yunxu_knowyourself_bywriting/services/export_service.dart';
import 'package:yunxu_knowyourself_bywriting/state/app_controller.dart';

class _TestSettingsService extends SettingsService {
  _TestSettingsService({AppSettings? initial})
      : _settings = initial ?? const AppSettings(onboardingCompleted: true);

  AppSettings _settings;

  @override
  Future<AppSettings> load() async => _settings;

  @override
  Future<void> save(AppSettings settings) async {
    _settings = settings;
  }

  @override
  Future<String?> readApiKey() async => null;

  @override
  Future<void> saveApiKey(String key) async {}

  @override
  Future<void> clearApiKey() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ReadingNote model & serialization', () {
    test('round-trips full JSON schema matching spec', () {
      final now = DateTime(2026, 12, 19, 10, 0);
      final note = ReadingNote(
        id: 'note-1',
        createdAt: now,
        updatedAt: now,
        sourceType: SourceType.book,
        bookTitle: '認知覺醒',
        page: '42',
        quote: '閱讀不是為了記住整本書。',
        mode: NoteMode.guided,
        reflection: const ReflectionData(
          insight: '閱讀不需要記住所有內容。',
          feeling: '鬆了一口氣',
          connection: '以前讀完書總覺得沒記住就是浪費。',
          action: '每次讀書只留下一個有感觸的觀點。',
        ),
        originalTranscript: '閱讀不需要記住所有內容',
        tags: const ['閱讀', '自我成長'],
        status: NoteStatus.completed,
        actions: [
          ActionItem(
            id: 'act-1',
            content: '每次讀書只留下一個觀點',
            status: ActionStatus.inProgress,
            createdAt: now,
            updatedAt: now,
          ),
        ],
        formedOwnView: true,
        linkedLifeExperience: true,
      );

      final decoded = ReadingNote.fromJson(jsonDecode(note.toJsonString()));
      expect(decoded.id, 'note-1');
      expect(decoded.bookTitle, '認知覺醒');
      expect(decoded.page, '42');
      expect(decoded.reflection.insight, '閱讀不需要記住所有內容。');
      expect(decoded.originalTranscript, '閱讀不需要記住所有內容');
      expect(decoded.tags, ['閱讀', '自我成長']);
      expect(decoded.actions.single.status, ActionStatus.inProgress);
      expect(decoded.formedOwnView, isTrue);
    });
  });

  group('CoachService local guided mode', () {
    test('returns structured feedback without language suggestions by default',
        () async {
      final service = CoachService();
      final session = await service.requestFeedback(
        request: const CoachRequest(
          bookTitle: '認知覺醒',
          noteText: '閱讀不需要記住所有內容，只要抓住一個能改變自己的觀點。',
          includeLanguageFeedback: false,
        ),
        settings: const AppSettings(aiMode: AiProviderMode.local),
      );

      expect(session.coreIdea, contains('認知覺醒'));
      expect(session.questions, isNotEmpty);
      expect(session.questions.length, lessThanOrEqualTo(2));
      expect(session.languageSuggestions, isEmpty);
      expect(session.nextStep, isNotEmpty);
    });

    test('includes language suggestions only when user opts in', () async {
      final service = CoachService();
      final session = await service.requestFeedback(
        request: const CoachRequest(
          noteText: '我覺得我應該每天讀很多書而且必須記住所有重點，不然就是浪費時間。',
          includeLanguageFeedback: true,
        ),
        settings: const AppSettings(aiMode: AiProviderMode.local),
      );

      expect(session.includedLanguageFeedback, isTrue);
      expect(session.languageSuggestions, isNotEmpty);
    });
  });

  group('ExportService', () {
    test('exports UTF-8 Markdown and schemaVersion JSON preserving Chinese', () {
      final now = DateTime(2026, 12, 19, 10, 0);
      final note = ReadingNote(
        id: 'n1',
        createdAt: now,
        updatedAt: now,
        bookTitle: '認知覺醒',
        reflection: const ReflectionData(insight: '寫作是認識自己。'),
        tags: const ['閱讀'],
        status: NoteStatus.completed,
      );
      final exporter = ExportService();

      final md = exporter.toMarkdownExport([note]);
      expect(md, contains('## 認知覺醒'));
      expect(md, contains('寫作是認識自己。'));
      expect(md, contains('#閱讀'));

      final jsonStr = exporter.toJsonExport([note]);
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      expect(map['schemaVersion'], ExportService.schemaVersion);
      expect(map['noteCount'], 1);
      final notes = map['notes'] as List<dynamic>;
      expect((notes.first as Map<String, dynamic>)['bookTitle'], '認知覺醒');
    });
  });

  group('AppController & Home UI smoke test', () {
    testWidgets('shows onboarding on first launch and loads sample note',
        (WidgetTester tester) async {
      final repo = InMemoryNoteRepository();
      final controller = AppController(
        repository: repo,
        settingsService: _TestSettingsService(
          initial: const AppSettings(onboardingCompleted: false),
        ),
      );
      await controller.initialize();

      await tester.pumpWidget(ReadingWritingApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('為什麼要記這些？'), findsOneWidget);
      await tester.tap(find.text('下一步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('下一步'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('載入一篇範例筆記並開始'));
      await tester.pumpAndSettle();

      expect(controller.settings.onboardingCompleted, isTrue);
      expect(controller.notes.length, 1);
      expect(find.text('重溫過去的自己'), findsOneWidget);
    });

    testWidgets('shows home screen, creates note with starter & completion card',
        (WidgetTester tester) async {
      final repo = InMemoryNoteRepository([
        ReadingNote(
          id: 'seed-1',
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
          bookTitle: '認知覺醒',
          reflection: const ReflectionData(insight: '先寫下去，再慢慢整理。'),
          tags: const ['閱讀'],
          status: NoteStatus.draft,
        ),
      ]);
      final controller = AppController(
        repository: repo,
        settingsService: _TestSettingsService(),
      );
      await controller.initialize();

      await tester.pumpWidget(ReadingWritingApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.text('認知覺醒'), findsWidgets);
      expect(find.text('重溫過去的自己'), findsOneWidget);
      expect(find.text('開始文字寫作'), findsOneWidget);
      expect(find.text('1 篇'), findsOneWidget);

      await tester.tap(find.text('開始文字寫作'));
      await tester.pumpAndSettle();

      expect(find.text('四步驟引導'), findsOneWidget);
      expect(find.text('我看到了什麼？'), findsOneWidget);
      expect(
        find.text('補充來源資訊（選填）', skipOffstage: false),
        findsOneWidget,
      );

      // Tap a one-tap starter prompt chip.
      await tester.tap(find.text('讓我停下來的一句話是：'));
      await tester.pumpAndSettle();

      // Complete note and verify completion summary card appears.
      await tester.tap(find.text('完成筆記'));
      await tester.pumpAndSettle();

      expect(find.text('完成！今天的思考已收進筆記庫'), findsOneWidget);
      await tester.tap(find.text('回到首頁'));
      await tester.pumpAndSettle();

      expect(controller.notes.length, 2);
      expect(controller.notes.first.status, NoteStatus.completed);
    });
  });
}
