import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

enum SpeechAvailability {
  idle,
  ready,
  permissionDenied,
  unavailable,
  error,
}

class SpeechService {
  SpeechService({SpeechToText? speech}) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;
  SpeechAvailability availability = SpeechAvailability.idle;
  String? lastError;

  bool get isListening => _speech.isListening;

  Future<SpeechAvailability> initialize({
    void Function(String message)? onError,
    void Function(String status)? onStatus,
  }) async {
    try {
      final ok = await _speech.initialize(
        onError: (SpeechRecognitionError error) {
          lastError = _friendlyErrorMessage(error.errorMsg);
          if (error.errorMsg.contains('permission')) {
            availability = SpeechAvailability.permissionDenied;
          } else {
            availability = SpeechAvailability.error;
          }
          onError?.call(lastError!);
        },
        onStatus: onStatus,
      );
      _initialized = ok;
      if (ok) {
        availability = SpeechAvailability.ready;
        lastError = null;
      } else {
        availability = SpeechAvailability.permissionDenied;
        lastError = '無法啟用語音辨識，可能是尚未授權麥克風／語音權限，或此裝置不支援。你仍可直接以文字輸入。';
      }
      return availability;
    } catch (_) {
      availability = SpeechAvailability.unavailable;
      lastError = '語音服務目前無法使用，可能缺少權限或網路連線。你仍可直接以文字輸入。';
      onError?.call(lastError!);
      return availability;
    }
  }

  Future<bool> startListening({
    required void Function(String text, bool isFinal) onResult,
    String localeId = 'zh_TW',
  }) async {
    if (!_initialized) {
      final status = await initialize();
      if (status != SpeechAvailability.ready) return false;
    }
    try {
      await _speech.listen(
        onResult: (SpeechRecognitionResult result) {
          onResult(result.recognizedWords, result.finalResult);
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
          localeId: localeId,
        ),
      );
      return true;
    } catch (_) {
      lastError = '開始語音辨識失敗，請稍後重試或改用文字輸入。';
      return false;
    }
  }

  Future<void> stopListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
  }

  String _friendlyErrorMessage(String raw) {
    if (raw.contains('permission')) {
      return '麥克風或語音辨識權限被拒絕，請至系統設定開啟，或直接以文字輸入。';
    }
    if (raw.contains('network')) {
      return '語音辨識需要網路連線，請檢查網路狀態或改用純文字輸入。';
    }
    if (raw.contains('no_match')) {
      return '未偵測到清楚的語音內容，請靠近麥克風再試一次。';
    }
    return '語音辨識發生錯誤（$raw），已保留目前文字，可重試或手動編輯。';
  }
}
