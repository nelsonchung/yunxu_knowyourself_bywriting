import 'package:material_ui/material_ui.dart';

import '../../services/speech_service.dart';
import '../../theme/app_theme.dart';

class VoiceInputResult {
  const VoiceInputResult({
    required this.rawTranscript,
    required this.editedText,
  });

  final String rawTranscript;
  final String editedText;
}

class VoiceInputSheet extends StatefulWidget {
  const VoiceInputSheet({super.key, this.speechService});

  final SpeechService? speechService;

  @override
  State<VoiceInputSheet> createState() => _VoiceInputSheetState();
}

class _VoiceInputSheetState extends State<VoiceInputSheet> {
  late final SpeechService _speech;
  final TextEditingController _editController = TextEditingController();

  String _rawTranscript = '';
  bool _initializing = false;
  bool _listening = false;
  String? _statusMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _speech = widget.speechService ?? SpeechService();
  }

  @override
  void dispose() {
    _speech.stopListening();
    _editController.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_listening) {
      await _speech.stopListening();
      if (mounted) {
        setState(() {
          _listening = false;
          _statusMessage = '已停止錄音。你可以手動修正下方文字再插入筆記。';
        });
      }
      return;
    }

    setState(() {
      _initializing = true;
      _errorMessage = null;
      _statusMessage = '正在準備語音辨識（zh_TW）…';
    });

    final availability = await _speech.initialize(
      onError: (msg) {
        if (mounted) {
          setState(() {
            _listening = false;
            _errorMessage = msg;
            _statusMessage = null;
          });
        }
      },
      onStatus: (status) {
        if (mounted && (status == 'done' || status == 'notListening')) {
          setState(() {
            _listening = false;
          });
        }
      },
    );

    if (!mounted) return;
    setState(() => _initializing = false);

    if (availability != SpeechAvailability.ready) {
      setState(() {
        _errorMessage = _speech.lastError ??
            '無法啟用語音辨識，你仍可直接以純文字輸入想法。';
        _statusMessage = null;
      });
      return;
    }

    final basePrefix = _editController.text.trim();
    final started = await _speech.startListening(
      onResult: (words, isFinal) {
        if (!mounted) return;
        setState(() {
          _rawTranscript = basePrefix.isEmpty ? words : '$basePrefix $words';
          _editController.text = _rawTranscript;
          _editController.selection = TextSelection.fromPosition(
            TextPosition(offset: _editController.text.length),
          );
          if (isFinal) {
            _listening = false;
            _statusMessage = '轉錄完成，歡迎檢查並手動修改文字。';
          }
        });
      },
    );

    if (!mounted) return;
    if (started) {
      setState(() {
        _listening = true;
        _statusMessage = '正在聆聽中… 請自然地說出你的想法。';
      });
    } else {
      setState(() {
        _errorMessage = _speech.lastError ?? '無法開始語音辨識，請改用文字輸入。';
      });
    }
  }

  void _confirm() {
    final edited = _editController.text.trim();
    if (edited.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    final raw = _rawTranscript.trim().isNotEmpty ? _rawTranscript.trim() : edited;
    Navigator.of(context).pop(
      VoiceInputResult(rawTranscript: raw, editedText: edited),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.mic_none_rounded, color: AppTheme.primary),
              const SizedBox(width: 8),
              const Text(
                '語音輸入',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '預設不保存錄音檔',
                  style: TextStyle(fontSize: 11, color: AppTheme.primary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '先說出來再整理。原始轉錄會被保留，插入前也可直接手動修正文字。',
            style: TextStyle(fontSize: 13, color: AppTheme.mutedInk),
          ),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: _initializing ? null : _toggleListening,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _listening ? AppTheme.accent : AppTheme.primary,
                  boxShadow: _listening
                      ? [
                          BoxShadow(
                            color: AppTheme.accent.withValues(alpha: 0.35),
                            blurRadius: 18,
                            spreadRadius: 4,
                          ),
                        ]
                      : null,
                ),
                child: _initializing
                    ? const Padding(
                        padding: EdgeInsets.all(22),
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Icon(
                        _listening ? Icons.stop_rounded : Icons.mic_rounded,
                        color: Colors.white,
                        size: 32,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _listening ? '點擊停止' : '點擊開始口說（或直接下方打字）',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppTheme.mutedInk),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _statusMessage!,
                style: const TextStyle(fontSize: 12, color: AppTheme.primary),
              ),
            ),
          ],
          if (_errorMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.accentSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(fontSize: 12, color: AppTheme.accent),
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _editController,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: '轉錄文字（可手動修正或直接輸入）',
              hintText: '口說轉錄文字會出現在這裡…',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _confirm,
                  child: const Text('插入筆記'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
