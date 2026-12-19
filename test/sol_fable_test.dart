import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:yunxu_knowyourself_bywriting/data/settings_service.dart';
import 'package:yunxu_knowyourself_bywriting/models/note_models.dart';
import 'package:yunxu_knowyourself_bywriting/services/coach_service.dart';

void main() {
  const settings = AppSettings(
    aiMode: AiProviderMode.byok,
    modelName: 'gpt-6.2-sol',
  );
  final sent = <Map<String, dynamic>>[];
  final stages = <FableStage>[];
  const source = '我以為是天分，後來看見努力。';
  setUp(() {
    sent.clear();
    stages.clear();
  });
  Future<CoachSession> create({
    int failAt = 0,
    StoryStyle style = StoryStyle.fable,
  }) {
    final client = MockClient((req) async {
      sent.add(jsonDecode(utf8.decode(req.bodyBytes)));
      final index = sent.length;
      final result = style != StoryStyle.fable
          ? {'article': '親身故事'}
          : [
              {'insight': '看見努力'},
              {'outline': '以練習帶出轉折'},
              {'article': '初稿內容'},
              {'article': '最後的故事'},
            ][index - 1];
      return http.Response.bytes(
        utf8.encode(
          jsonEncode({
            'choices': [
              {
                'finish_reason': failAt == index ? 'length' : 'stop',
                'message': {'content': jsonEncode(result)},
              },
            ],
          }),
        ),
        200,
      );
    });
    return CoachService(client: client).requestFeedback(
      settings: settings,
      apiKey: 'test',
      request: CoachRequest(
        noteText: source,
        articleLevel: WritingLevel.senior,
        storyStyle: style,
        onStage: stages.add,
      ),
    );
  }

  test('四次請求固定 Sol，依序傳遞感觸、大綱與初稿，只回傳定稿', () async {
    final session = await create();
    expect(stages, FableStage.values);
    expect(sent, hasLength(4));
    for (final call in sent) {
      expect(call['model'], 'gpt-6.2-sol');
      expect(call.containsKey('temperature'), isFalse);
    }
    final inputs = sent
        .map((call) => jsonDecode(call['messages'][1]['content']))
        .toList();
    expect(inputs[0]['筆記'], source);
    expect(inputs[1]['核心感觸'], '看見努力');
    expect(inputs[2]['故事大綱'], '以練習帶出轉折');
    expect(inputs[2].containsKey('筆記'), isFalse);
    expect(inputs[3]['初稿'], '初稿內容');
    expect(inputs[3]['筆記'], source);
    expect(sent[1]['messages'][0]['content'], contains('禁止學校、教室'));
    expect(sent[2]['messages'][0]['content'], contains('《蜘蛛的第一百張網》'));
    expect(sent[2]['messages'][0]['content'], contains('懂得說故事的作家'));
    expect(sent[3]['messages'][0]['content'], contains('容易理解？'));
    expect(sent[3]['messages'][0]['content'], contains('忠於原始感觸？'));
    expect(sent[3]['messages'][0]['content'], contains('有令人感動的瞬間？'));
    expect(sent[3]['messages'][0]['content'], contains('有一句值得記住的話？'));
    expect(sent[3]['messages'][0]['content'], contains('讀完後能讓人聯想到自己的人生？'));
    expect(session.article, '最後的故事');
    expect(session.sourceText, source);
    expect(session.provider, 'byok:gpt-6.2-sol');
  });
  for (final stage in FableStage.values) {
    test('${stage.label}截斷即停止，不回傳初稿', () async {
      await expectLater(
        create(failAt: stage.index + 1),
        throwsA(
          isA<CoachException>().having(
            (e) => e.message,
            'stage',
            contains(stage.progress),
          ),
        ),
      );
      expect(sent.length, stage.index + 1);
    });
  }
  test('Sol 第一人稱故事維持單次生成', () async {
    expect((await create(style: StoryStyle.personal)).article, '親身故事');
    expect(sent, hasLength(1));
    expect(stages, isEmpty);
  });
}
