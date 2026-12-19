import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AiProviderMode {
  local('local', '本機引導模式（離線）'),
  byok('byok', '自備 API Key'),
  proxy('proxy', '後端代理伺服器');

  const AiProviderMode(this.value, this.label);
  final String value;
  final String label;

  static AiProviderMode fromValue(String? value) {
    return AiProviderMode.values.firstWhere(
      (e) => e.value == value,
      orElse: () => AiProviderMode.local,
    );
  }
}

class AppSettings {
  const AppSettings({
    this.aiMode = AiProviderMode.local,
    this.apiBaseUrl = 'https://api.openai.com/v1',
    this.modelName = 'gpt-4o-mini',
    this.proxyUrl = '',
    this.hasApiKey = false,
    this.reminderEnabled = false,
    this.reminderHour = 21,
    this.reminderMinute = 0,
    this.practiceStartDate,
    this.onboardingCompleted = false,
  });

  final AiProviderMode aiMode;
  final String apiBaseUrl;
  final String modelName;
  final String proxyUrl;
  final bool hasApiKey;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;
  final DateTime? practiceStartDate;
  final bool onboardingCompleted;

  int get currentPracticeWeek {
    if (practiceStartDate == null) return 1;
    final days = DateTime.now().difference(practiceStartDate!).inDays;
    if (days < 0) return 1;
    final week = (days ~/ 7) + 1;
    return week.clamp(1, 4);
  }

  String get formattedReminderTime =>
      '${reminderHour.toString().padLeft(2, '0')}:${reminderMinute.toString().padLeft(2, '0')}';

  AppSettings copyWith({
    AiProviderMode? aiMode,
    String? apiBaseUrl,
    String? modelName,
    String? proxyUrl,
    bool? hasApiKey,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    DateTime? practiceStartDate,
    bool? onboardingCompleted,
  }) {
    return AppSettings(
      aiMode: aiMode ?? this.aiMode,
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      modelName: modelName ?? this.modelName,
      proxyUrl: proxyUrl ?? this.proxyUrl,
      hasApiKey: hasApiKey ?? this.hasApiKey,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      practiceStartDate: practiceStartDate ?? this.practiceStartDate,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }
}

class SettingsService {
  SettingsService({
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _kAiMode = 'ai_mode';
  static const _kApiBaseUrl = 'api_base_url';
  static const _kModelName = 'model_name';
  static const _kProxyUrl = 'proxy_url';
  static const _kReminderEnabled = 'reminder_enabled';
  static const _kReminderHour = 'reminder_hour';
  static const _kReminderMinute = 'reminder_minute';
  static const _kPracticeStartDate = 'practice_start_date';
  static const _kOnboardingCompleted = 'onboarding_completed';
  static const _kApiKey = 'ai_coach_api_key';

  final FlutterSecureStorage _secureStorage;

  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final apiKey = await _readApiKeySafe();
    final startStr = prefs.getString(_kPracticeStartDate);
    DateTime? startDate = startStr != null ? DateTime.tryParse(startStr) : null;
    if (startDate == null) {
      startDate = DateTime.now();
      await prefs.setString(_kPracticeStartDate, startDate.toIso8601String());
    }

    return AppSettings(
      aiMode: AiProviderMode.fromValue(prefs.getString(_kAiMode)),
      apiBaseUrl: prefs.getString(_kApiBaseUrl) ?? 'https://api.openai.com/v1',
      modelName: prefs.getString(_kModelName) ?? 'gpt-4o-mini',
      proxyUrl: prefs.getString(_kProxyUrl) ?? '',
      hasApiKey: apiKey != null && apiKey.trim().isNotEmpty,
      reminderEnabled: prefs.getBool(_kReminderEnabled) ?? false,
      reminderHour: prefs.getInt(_kReminderHour) ?? 21,
      reminderMinute: prefs.getInt(_kReminderMinute) ?? 0,
      practiceStartDate: startDate,
      onboardingCompleted: prefs.getBool(_kOnboardingCompleted) ?? false,
    );
  }

  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAiMode, settings.aiMode.value);
    await prefs.setString(_kApiBaseUrl, settings.apiBaseUrl.trim());
    await prefs.setString(_kModelName, settings.modelName.trim());
    await prefs.setString(_kProxyUrl, settings.proxyUrl.trim());
    await prefs.setBool(_kReminderEnabled, settings.reminderEnabled);
    await prefs.setInt(_kReminderHour, settings.reminderHour);
    await prefs.setInt(_kReminderMinute, settings.reminderMinute);
    await prefs.setBool(_kOnboardingCompleted, settings.onboardingCompleted);
    if (settings.practiceStartDate != null) {
      await prefs.setString(
        _kPracticeStartDate,
        settings.practiceStartDate!.toIso8601String(),
      );
    }
  }

  Future<String?> readApiKey() => _readApiKeySafe();

  Future<void> saveApiKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) {
      await _secureStorage.delete(key: _kApiKey);
    } else {
      await _secureStorage.write(key: _kApiKey, value: trimmed);
    }
  }

  Future<void> clearApiKey() async {
    await _secureStorage.delete(key: _kApiKey);
  }

  Future<String?> _readApiKeySafe() async {
    try {
      return await _secureStorage.read(key: _kApiKey);
    } catch (_) {
      return null;
    }
  }
}
