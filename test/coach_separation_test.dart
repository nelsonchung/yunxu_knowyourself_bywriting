import 'package:yunxu_knowyourself_bywriting/data/settings_service.dart';
import 'package:yunxu_knowyourself_bywriting/services/coach_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yunxu_knowyourself_bywriting/data/note_repository.dart';
import 'package:yunxu_knowyourself_bywriting/models/note_models.dart';
import 'package:yunxu_knowyourself_bywriting/state/app_controller.dart';
import 'package:yunxu_knowyourself_bywriting/ui/coach_page.dart';

import 'package:yunxu_knowyourself_bywriting/ui/editor_page.dart';

class _RemoteController extends AppController {
  _RemoteController() : super(repository: InMemoryNoteRepository());
  int calls = 0;

  @override
  AppSettings get settings => const AppSettings(aiMode: AiProviderMode.proxy);

  @override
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
    calls++;
    return CoachSession(
      id: 'story',
      createdAt: DateTime.now(),
      sourceText: selectedText,
      coreIdea: '',
      questions: const [],
      nextStep: '',
      article: '這是新文章',
      storyStyle: storyStyle,
      storyTone: storyTone,
      articleLevel: articleLevel?.label,
    );
  }
}

void main() {
  testWidgets('確認前不傳送，預設產生後直接閱讀，輸入及歷史獨立保留', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 790));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = _RemoteController();
    final note = controller.createNewDraft().copyWith(
      bookTitle: '一本書',
      quote: '一段摘錄',
      reflection: const ReflectionData(insight: '我的想法'),
      coachSessions: [
        CoachSession(
          id: 'old',
          createdAt: DateTime.now(),
          sourceText: '舊輸入',
          coreIdea: '',
          questions: const [],
          nextStep: '',
          article: '舊文章',
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: EditorPage(controller: controller, initialNote: note),
      ),
    );
    await tester.tap(find.text('下一步：產生文章'));
    await tester.pumpAndSettle();
    expect(controller.calls, 0);
    expect(find.text('舊文章'), findsNothing);
    expect(find.textContaining('摘錄：一段摘錄'), findsOneWidget);
    await tester.tap(find.text('同意並產生寓言故事'));
    await tester.pumpAndSettle();
    expect(controller.calls, 1);
    expect(find.text('這是新文章'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    final saved = controller.notes.single;
    expect(saved.primaryText, note.primaryText);
    expect(saved.coachSessions.map((s) => s.article), ['舊文章', '這是新文章']);
    expect(saved.coachSessions.last.storyTone, StoryTone.warm);
  });

  testWidgets('系統返回後再編輯輸入，自動儲存保留每次 AI 輸出', (tester) async {
    await tester.binding.setSurfaceSize(const Size(700, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repo = InMemoryNoteRepository();
    final controller = AppController(repository: repo);
    final note = controller
        .createNewDraft(mode: NoteMode.free)
        .copyWith(freeText: '自己寫的話');
    await tester.pumpWidget(
      MaterialApp(
        home: EditorPage(controller: controller, initialNote: note),
      ),
    );
    await tester.tap(find.text('AI 寫作教練'));
    await tester.pumpAndSettle();
    for (final label in ['請 AI 教練引導', '重新產生引導']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '自己寫的話'), '我自己改過的話');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final saved = (await repo.getNoteById(note.id))!;
    expect(saved.primaryText, '我自己改過的話');
    expect(saved.coachSessions.map((s) => s.sourceText), ['自己寫的話', '自己寫的話']);
  });

  for (final mode in [NoteMode.guided, NoteMode.free]) {
    testWidgets('$mode 另存 AI 修訂版不改寫輸入或教練原稿', (tester) async {
      await tester.binding.setSurfaceSize(const Size(700, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repo = InMemoryNoteRepository();
      final controller = AppController(repository: repo);
      final now = DateTime.now();
      final note = ReadingNote(
        id: 'a',
        createdAt: now,
        updatedAt: now,
        mode: mode,
        freeText: '我的自由寫作',
        reflection: const ReflectionData(
          insight: '觸動',
          feeling: '感謝',
          connection: '連結',
          action: '行動',
        ),
        coachSessions: [
          CoachSession(
            id: 's',
            createdAt: now,
            sourceText: '原文',
            coreIdea: '',
            questions: const [],
            nextStep: '',
            article: 'AI 原稿',
            articleLevel: '高中',
            storyStyle: StoryStyle.personal,
          ),
        ],
      );
      await controller.saveNote(note);
      await tester.pumpWidget(
        MaterialApp(
          home: CoachPage(controller: controller, note: note),
        ),
      );
      await tester.tap(find.text('帶入下方修訂區'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'AI 原稿',
      );
      await tester.enterText(find.byType(TextField), '我的改寫');
      await tester.tap(find.text('存成修訂版'));
      await tester.pumpAndSettle();
      final saved = (await repo.getNoteById(note.id))!;
      expect(saved.freeText, note.freeText);
      expect(saved.mode, mode);
      expect(saved.reflection.toJson(), note.reflection.toJson());
      expect(saved.primaryText, note.primaryText);
      expect(saved.coachSessions.single.article, 'AI 原稿');
      expect(saved.revisions.first.snapshotText, note.primaryText);
      expect(saved.revisions.last.snapshotText, '我的改寫');
    });
  }
}
