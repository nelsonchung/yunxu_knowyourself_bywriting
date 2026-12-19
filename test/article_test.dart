import 'package:material_ui/material_ui.dart';
import 'package:yunxu_knowyourself_bywriting/state/app_controller.dart';
import 'package:yunxu_knowyourself_bywriting/ui/coach_page.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yunxu_knowyourself_bywriting/data/settings_service.dart';
import 'package:yunxu_knowyourself_bywriting/models/note_models.dart';
import 'package:yunxu_knowyourself_bywriting/services/coach_service.dart';

class _Controller extends Fake implements AppController {
  @override
  AppSettings get settings => const AppSettings(aiMode: AiProviderMode.byok);
}

void main() {
  testWidgets('高中預設、切換程度與傳送確認', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final now = DateTime.now();
    await tester.pumpWidget(
      MaterialApp(
        home: CoachPage(
          controller: _Controller(),
          note: ReadingNote(
            id: 'a',
            createdAt: now,
            updatedAt: now,
            reflection: const ReflectionData(insight: '勇氣'),
          ),
        ),
      ),
    );
    expect(find.text('故事風格'), findsNothing);
    expect(find.text('同意並產生寓言故事'), findsOneWidget);
    await tester.tap(find.text('調整文章設定'));
    await tester.pumpAndSettle();
    expect(find.text('溫暖人生寓言'), findsOneWidget);
    await tester.tap(find.text('溫暖人生寓言'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('療癒陪伴型').last);
    await tester.pumpAndSettle();
    expect(find.text(StoryTone.healing.description), findsOneWidget);
    expect(find.text('自然篇幅（不限字數）'), findsOneWidget);
    await tester.tap(find.text('自然篇幅（不限字數）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('600～800 字').last);
    await tester.pumpAndSettle();
    expect(find.text('600～800 字，含標點、不含空白'), findsOneWidget);
    expect(find.text('同意並產生寓言故事'), findsOneWidget);
    await tester.tap(find.text('高中').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('國中').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('國中 / 600～800 字'), findsOneWidget);
    await tester.tap(find.text('寓言故事').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('第一人稱故事').last);
    await tester.pumpAndSettle();
    expect(find.text('同意並產生第一人稱故事'), findsOneWidget);
    await tester.tap(find.text('第一人稱故事').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('閱讀心得').last);
    await tester.pumpAndSettle();
    expect(find.text('故事風格'), findsNothing);
    expect(find.text('同意並產生閱讀心得'), findsOneWidget);
  });

  test('第一人稱故事保留真實經歷，舊稿仍能辨識', () {
    const request = CoachRequest(
      noteText: '學弟說他很理解這句話',
      articleLevel: WritingLevel.senior,
      storyStyle: StoryStyle.personal,
    );
    expect(request.prompt, isNot(contains('600～800')));
    expect(
      const CoachRequest(
        noteText: '心得',
        articleLevel: WritingLevel.senior,
      ).prompt,
      contains('600～800'),
    );
    expect(request.prompt, contains('不可編造對話'));
    expect(request.prompt, contains('尚未做的行動只能寫成打算'));
    expect(request.prompt, isNot(contains('另創角色')));
    expect(
      CoachSession.fromJson({'isStory': true}).storyStyle,
      StoryStyle.personal,
    );
    expect(CoachSession.fromJson({'article': '舊心得'}).storyStyle, isNull);
  });

  test('五種風格分別套用，只有溫暖人生寓言使用兩篇完整示範', () {
    for (final tone in StoryTone.values) {
      for (final style in StoryStyle.values) {
        final prompt = CoachRequest(
          noteText: '努力',
          articleLevel: WritingLevel.senior,
          storyStyle: style,
          storyTone: tone,
        ).prompt;
        expect(prompt, contains(tone.description));
        expect(
          prompt.contains('《蜘蛛的第一百張網》'),
          style == StoryStyle.fable && tone == StoryTone.warm,
        );
        expect(prompt, contains(tone.labelFor(style)));
        expect(
          prompt.contains('《森林裡最會唱歌的鳥》'),
          style == StoryStyle.fable && tone == StoryTone.warm,
        );
      }
    }
    expect(CoachSession.fromJson({'article': '舊稿'}).storyTone, isNull);
  });

  final source = const ReflectionData(
    insight: '勇氣',
    feeling: '謝謝老師',
    connection: '上台',
    action: '練習',
  ).toFormattedText();
  Future<CoachSession> generate(
    AiProviderMode mode,
    int length, {
    bool limited = true,
    bool truncated = false,
  }) {
    final response = {
      if (truncated && mode == AiProviderMode.proxy) 'finish_reason': 'length',
      'article': '文' * (length - 1) + '\n。',
    };
    final client = MockClient((req) async {
      final data = jsonDecode(utf8.decode(req.bodyBytes));
      final direct = mode == AiProviderMode.byok;
      final prompt = direct
          ? data['messages'][0]['content']
          : data['systemPrompt'];
      expect(prompt, contains('高中程度的寓言故事'));
      expect(prompt, contains('另創角色、場景和對話'));
      expect(prompt, contains('溫暖人生寓言'));
      expect(prompt, contains('角色天生的特性'));
      expect(prompt, contains('最後寫出嘗試的結果'));
      expect(prompt, contains('完整地唱完了那首曾經讓牠放棄的歌'));
      expect(prompt, contains('漸漸忘了羨慕別人'));
      expect(prompt, contains('一個核心感觸'));
      expect(prompt, contains('技術細節和操作過程一筆帶過'));
      expect(prompt, contains('百靈鳥'));
      expect(prompt, limited ? contains('600～800') : contains('篇幅由故事自然決定'));
      expect(prompt, isNot(contains('而不是替他完成文章')));
      expect(
        direct
            ? jsonDecode(data['messages'][1]['content'])['筆記']
            : data['noteText'],
        source,
      );
      if (!direct) expect(data['responseFormat'], {'article': 'string'});
      return http.Response.bytes(
        utf8.encode(
          jsonEncode(
            direct
                ? {
                    'choices': [
                      {
                        if (truncated) 'finish_reason': 'length',
                        'message': {'content': jsonEncode(response)},
                      },
                    ],
                  }
                : response,
          ),
        ),
        200,
      );
    });
    return CoachService(client: client).requestFeedback(
      request: CoachRequest(
        noteText: source,
        limitStoryLength: limited,
        storyStyle: StoryStyle.fable,
        articleLevel: WritingLevel.senior,
      ),
      settings: AppSettings(aiMode: mode, proxyUrl: 'https://example.org'),
      apiKey: 'test',
    );
  }

  for (final mode in [AiProviderMode.byok, AiProviderMode.proxy]) {
    test('$mode 不把服務標記為截斷的文章存成完整稿', () async {
      await expectLater(
        generate(mode, 700, limited: false, truncated: true),
        throwsA(
          isA<CoachException>().having(
            (e) => e.message,
            '原因',
            contains('長度上限'),
          ),
        ),
      );
    });
    test('$mode 自然篇幅保留短篇及長篇', () async {
      for (final n in [320, 1400]) {
        final draft = await generate(mode, n, limited: false);
        expect(CoachSession.articleLength(draft.article!), n);
      }
    });
    for (final n in [600, 800]) {
      test('$mode accepts $n and preserves draft', () async {
        final result = await generate(mode, n);
        final saved = CoachSession.fromJson(result.toJson());
        expect(saved.copyWith().draftTitle, '高中程度寓言故事草稿 · 溫暖人生寓言');
        expect(saved.articleLevel, '高中');
        expect(saved.sourceText, source);
        expect(CoachSession.articleLength(saved.article!), n);
      });
    }
    for (final n in [599, 801]) {
      test('$mode rejects $n', () async {
        await expectLater(
          generate(mode, n),
          throwsA(
            isA<CoachException>().having(
              (e) => e.message,
              'length',
              contains('$n 字'),
            ),
          ),
        );
      });
    }
  }
  test('local mode does not simulate an article', () async {
    await expectLater(
      generate(AiProviderMode.local, 700),
      throwsA(isA<CoachException>()),
    );
  });
}
