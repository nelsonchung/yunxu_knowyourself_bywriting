import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../data/settings_service.dart';
import '../models/note_models.dart';

class CoachRequest {
  const CoachRequest({
    required this.noteText,
    this.bookTitle = '',
    this.quote,
    this.includeLanguageFeedback = false,
  });

  final String noteText;
  final String bookTitle;
  final String? quote;
  final bool includeLanguageFeedback;
}

class CoachException implements Exception {
  const CoachException(this.message);
  final String message;

  @override
  String toString() => message;
}

class CoachService {
  CoachService({http.Client? client}) : _client = client ?? http.Client();

  static const String systemPrompt = '''
你是一位閱讀反思與寫作教練，使用台灣正體中文。
你的目標是幫助使用者形成自己的觀點，而不是替他完成文章。

根據使用者的筆記：
1. 簡短指出已表達清楚的核心觀點。
2. 找出一個值得深入思考的地方，提出一至兩個開放式問題。
3. 如使用者要求文字回饋，指出具體語句的問題，解釋原因並示範局部修改。
4. 保留使用者的個人語氣，不擅自加入人生經驗、情緒或事實。
5. 除非使用者明確要求，不產生完整改寫文章。
6. 不以作文分數評價使用者，不強迫每篇筆記都得出結論或行動。
7. 區分書中觀點、使用者的理解與你的推論，不捏造書中內容。
8. 每次回饋保持簡短，鼓勵使用者自行完成下一步。
''';

  final http.Client _client;
  final _uuid = const Uuid();

  Future<CoachSession> requestFeedback({
    required CoachRequest request,
    required AppSettings settings,
    String? apiKey,
  }) async {
    final trimmed = request.noteText.trim();
    if (trimmed.isEmpty) {
      throw const CoachException('目前沒有可分析的文字，請先寫下至少一個想法。');
    }

    switch (settings.aiMode) {
      case AiProviderMode.local:
        return _buildLocalSession(request);
      case AiProviderMode.proxy:
        return _requestViaProxy(request, settings);
      case AiProviderMode.byok:
        return _requestViaByok(request, settings, apiKey);
    }
  }

  Future<CoachSession> _requestViaProxy(
    CoachRequest request,
    AppSettings settings,
  ) async {
    final proxyUrl = settings.proxyUrl.trim();
    if (proxyUrl.isEmpty) {
      throw const CoachException('尚未設定後端代理網址，請先到「設定」頁填寫或切換為本機引導模式。');
    }

    try {
      final response = await _client
          .post(
            Uri.parse(proxyUrl),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'systemPrompt': systemPrompt,
              'bookTitle': request.bookTitle,
              'quote': request.quote,
              'noteText': request.noteText,
              'includeLanguageFeedback': request.includeLanguageFeedback,
              'responseFormat': {
                'core_idea': 'string',
                'questions': ['string'],
                'language_suggestions': [
                  {
                    'original': 'string',
                    'issue': 'string',
                    'reason': 'string',
                    'suggested': 'string',
                  }
                ],
                'next_step': 'string',
              },
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CoachException('AI 代理服務回應異常（HTTP ${response.statusCode}），原始筆記已安全保留。');
      }

      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) {
        return _parseStructuredResponse(
          decoded,
          sourceText: request.noteText,
          includeLanguageFeedback: request.includeLanguageFeedback,
          provider: 'proxy',
        );
      }
      throw const CoachException('無法解析代理服務的回應格式，請重試。');
    } on CoachException {
      rethrow;
    } catch (_) {
      throw const CoachException('無法連線至 AI 代理服務，請檢查網路或網址設定；你的筆記不受影響。');
    }
  }

  Future<CoachSession> _requestViaByok(
    CoachRequest request,
    AppSettings settings,
    String? apiKey,
  ) async {
    if (apiKey == null || apiKey.trim().isEmpty) {
      throw const CoachException('尚未設定 API Key，請先到「設定」頁填入或切換為本機引導模式。');
    }

    final base = settings.apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/chat/completions');

    final userPrompt = StringBuffer()
      ..writeln('請根據以下閱讀筆記提供反思引導，並嚴格輸出 JSON 物件，不要包含多餘文字：')
      ..writeln('{')
      ..writeln('  "core_idea": "簡短指出使用者已表達清楚的核心觀點",')
      ..writeln('  "questions": ["1至2個開放式深入思考問題"],')
      ..writeln(
        request.includeLanguageFeedback
            ? '  "language_suggestions": [{"original":"原句","issue":"問題","reason":"原因","suggested":"局部修改示範"}],'
            : '  "language_suggestions": [],',
      )
      ..writeln('  "next_step": "簡短鼓勵使用者自行完成的下一步"')
      ..writeln('}')
      ..writeln();

    if (request.bookTitle.trim().isNotEmpty) {
      userPrompt.writeln('書名／來源：${request.bookTitle.trim()}');
    }
    if (request.quote != null && request.quote!.trim().isNotEmpty) {
      userPrompt.writeln('原文摘錄：${request.quote!.trim()}');
    }
    userPrompt.writeln('使用者筆記：\n${request.noteText.trim()}');
    userPrompt.writeln(
      request.includeLanguageFeedback
          ? '使用者已選擇查看文字修正、結構建議與局部改寫示範。'
          : '使用者尚未要求文字修正，請讓 language_suggestions 保持空陣列 []。',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${apiKey.trim()}',
            },
            body: jsonEncode({
              'model': settings.modelName.trim().isEmpty
                  ? 'gpt-4o-mini'
                  : settings.modelName.trim(),
              'temperature': 0.5,
              'messages': [
                {'role': 'system', 'content': systemPrompt},
                {'role': 'user', 'content': userPrompt.toString()},
              ],
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 401) {
        throw const CoachException('API Key 無效或已過期，請到「設定」頁確認；原始筆記已安全保留。');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CoachException('AI 服務回應異常（HTTP ${response.statusCode}），請稍後重試。');
      }

      final body =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final choices = body['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) {
        throw const CoachException('AI 未回傳任何內容，請重試。');
      }
      final content =
          ((choices.first as Map<String, dynamic>)['message']
                  as Map<String, dynamic>)['content']
              ?.toString() ??
          '';

      final jsonMap = _extractJsonObject(content);
      return _parseStructuredResponse(
        jsonMap,
        sourceText: request.noteText,
        includeLanguageFeedback: request.includeLanguageFeedback,
        provider: 'byok:${settings.modelName}',
      );
    } on CoachException {
      rethrow;
    } catch (_) {
      throw const CoachException('連線 AI 服務失敗，請確認網路連線或設定；原始筆記未遺失。');
    }
  }

  Map<String, dynamic> _extractJsonObject(String raw) {
    final trimmed = raw.trim();
    final start = trimmed.indexOf('{');
    final end = trimmed.lastIndexOf('}');
    if (start != -1 && end > start) {
      final candidate = trimmed.substring(start, end + 1);
      final parsed = jsonDecode(candidate);
      if (parsed is Map<String, dynamic>) return parsed;
    }
    return {
      'core_idea': trimmed,
      'questions': <String>[],
      'language_suggestions': <Map<String, dynamic>>[],
      'next_step': '可以先挑選一個最讓你在意的句子，用自己的話再多寫兩句。',
    };
  }

  CoachSession _parseStructuredResponse(
    Map<String, dynamic> json, {
    required String sourceText,
    required bool includeLanguageFeedback,
    required String provider,
  }) {
    final rawQuestions = json['questions'];
    final questions = rawQuestions is List
        ? rawQuestions
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .take(2)
            .toList()
        : <String>[];

    final rawSuggestions = json['language_suggestions'];
    final suggestions = includeLanguageFeedback && rawSuggestions is List
        ? rawSuggestions
            .whereType<Map<String, dynamic>>()
            .map(LanguageSuggestion.fromJson)
            .toList()
        : <LanguageSuggestion>[];

    return CoachSession(
      id: _uuid.v4(),
      createdAt: DateTime.now(),
      sourceText: sourceText,
      coreIdea: (json['core_idea'] as String?)?.trim() ?? '已收到你的筆記內容。',
      questions: questions.isNotEmpty
          ? questions
          : const ['如果只保留這段筆記中的一個核心想法，你會怎麼用一句自己的話表達？'],
      languageSuggestions: suggestions,
      nextStep: (json['next_step'] as String?)?.trim() ??
          '試著挑一個問題，用自己的話補充兩三句即可，不必一次寫完整。',
      includedLanguageFeedback: includeLanguageFeedback,
      provider: provider,
    );
  }

  CoachSession _buildLocalSession(CoachRequest request) {
    final text = request.noteText.trim();
    final sentences = text
        .split(RegExp(r'[。！？\n]+'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    final firstSentence = sentences.isNotEmpty ? sentences.first : text;
    final cleanFirst = firstSentence.replaceAll(RegExp(r'^【[^】]+】'), '').trim();
    final hasBookTitle = request.bookTitle.trim().isNotEmpty;
    final hasQuote = request.quote != null && request.quote!.trim().isNotEmpty;
    final hasFeeling = text.contains('覺得') ||
        text.contains('感覺') ||
        text.contains('焦慮') ||
        text.contains('驚訝') ||
        text.contains('共鳴') ||
        text.contains('【感受】');
    final hasConnection = text.contains('經驗') ||
        text.contains('以前') ||
        text.contains('上次') ||
        text.contains('工作') ||
        text.contains('生活') ||
        text.contains('【連結】');

    final coreIdea = hasBookTitle
        ? '你從《${request.bookTitle.trim()}》抓住了這個重點：「$cleanFirst」。這是目前筆記裡最清楚的核心線索。'
        : '你已經寫下一個清楚的起點：「$cleanFirst」。';

    final questions = <String>[];
    if (hasQuote) {
      questions.add('如果暫時放下這句原文摘錄，完全用你平常說話的方式重講一次，你的理解與作者原本的意思哪裡相同、哪裡不同？');
    } else if (!hasFeeling) {
      questions.add('這個觀點裡，最讓你停下來或有情緒起伏的是哪一個細節？為什麼會在意它？');
    } else {
      questions.add('這個感受背後，是否對應到你過去某個習慣、信念或曾經遇過的情境？');
    }

    if (!hasConnection) {
      questions.add('最近一週的生活或工作裡，有沒有一個具體的小場景能驗證或反駁這個想法？');
    } else {
      questions.add('如果有人對你目前的看法提出不同意見，他最可能會說什麼？你的回應會是什麼？');
    }

    final suggestions = <LanguageSuggestion>[];
    if (request.includeLanguageFeedback) {
      for (final s in sentences) {
        final normalized = s.replaceAll(RegExp(r'^【[^】]+】'), '').trim();
        if (normalized.length > 45) {
          suggestions.add(
            LanguageSuggestion(
              original: normalized,
              issue: '單句資訊較多，核心觀點容易被埋住。',
              reason: '拆成「發生了什麼」與「我的想法」兩句，閱讀與日後回顧會更清楚。',
              suggested: '可試著在句中找一個轉折點拆成兩句，並把最重要的結論放到第二句開頭。',
            ),
          );
          break;
        }
      }
      if (text.contains('應該') || text.contains('必須')) {
        suggestions.add(
          const LanguageSuggestion(
            original: '文中出現「應該／必須」等字眼',
            issue: '語氣偏向外部規範，可能掩蓋你真正的感受或選擇。',
            reason: '改寫成「我想試著…」或「對我來說更重要的是…」，更能表達個人觀點。',
            suggested: '保留原本語意，試著將一個「應該」換成「我選擇」或「我想觀察」。',
          ),
        );
      }
      if (suggestions.isEmpty) {
        suggestions.add(
          LanguageSuggestion(
            original: cleanFirst,
            issue: '句子本身已算簡潔，沒有必須急著修改的地方。',
            reason: '現階段最重要的是把想法說清楚，不需要追求華麗文筆。',
            suggested: '如果想要更有力量，可以在這句後面補上一個你自己的「因為……」或具體例子。',
          ),
        );
      }
    }

    return CoachSession(
      id: _uuid.v4(),
      createdAt: DateTime.now(),
      sourceText: text,
      coreIdea: coreIdea,
      questions: questions.take(2).toList(),
      languageSuggestions: suggestions,
      nextStep: '不需要回答全部問題，挑一個最想釐清的，用兩三句自己的話補充即可。（目前為本機引導模式，資料未離開裝置）',
      includedLanguageFeedback: request.includeLanguageFeedback,
      provider: 'local',
    );
  }
}
