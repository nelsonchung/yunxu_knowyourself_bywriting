import 'package:material_ui/material_ui.dart';

import '../data/settings_service.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'widgets/export_dialog.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _proxyUrlCtrl;
  late final TextEditingController _apiBaseUrlCtrl;
  late final TextEditingController _modelNameCtrl;
  final TextEditingController _apiKeyCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final s = widget.controller.settings;
    _proxyUrlCtrl = TextEditingController(text: s.proxyUrl);
    _apiBaseUrlCtrl = TextEditingController(text: s.apiBaseUrl);
    _modelNameCtrl = TextEditingController(text: s.modelName);
  }

  @override
  void dispose() {
    _proxyUrlCtrl.dispose();
    _apiBaseUrlCtrl.dispose();
    _modelNameCtrl.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAiSettings() async {
    final s = widget.controller.settings;
    await widget.controller.updateSettings(
      s.copyWith(
        proxyUrl: _proxyUrlCtrl.text.trim(),
        apiBaseUrl: _apiBaseUrlCtrl.text.trim(),
        modelName: _modelNameCtrl.text.trim(),
      ),
    );
    if (_apiKeyCtrl.text.trim().isNotEmpty) {
      await widget.controller.saveApiKey(_apiKeyCtrl.text.trim());
      _apiKeyCtrl.clear();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已儲存 AI 教練設定')),
    );
  }

  Future<void> _pickReminderTime() async {
    final s = widget.controller.settings;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute),
    );
    if (picked != null) {
      await widget.controller.updateSettings(
        s.copyWith(reminderHour: picked.hour, reminderMinute: picked.minute),
      );
    }
  }

  Future<void> _confirmDeleteAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清除所有筆記？'),
        content: const Text('這將永久刪除本機資料庫中的所有閱讀筆記與回顧紀錄，建議先匯出備份。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('全部刪除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.controller.deleteAllNotes();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已清除所有本機筆記')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.controller.settings;

    return Scaffold(
      appBar: AppBar(title: const Text('設定與匯出')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'AI 寫作教練連線方式',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '預設為本機引導模式，完全離線運作。若要啟用外部 AI 模型，僅會在你確認取得引導或產生文章時傳送選定文字。',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.mutedInk),
                  ),
                  const SizedBox(height: 12),
                  RadioGroup<AiProviderMode>(
                    groupValue: s.aiMode,
                    onChanged: (v) {
                      if (v != null) {
                        widget.controller.updateSettings(s.copyWith(aiMode: v));
                      }
                    },
                    child: Column(
                      children: [
                        for (final mode in AiProviderMode.values)
                          RadioListTile<AiProviderMode>(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            title: Text(mode.label),
                            value: mode,
                          ),
                      ],
                    ),
                  ),
                  if (s.aiMode == AiProviderMode.proxy) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: _proxyUrlCtrl,
                      decoration: const InputDecoration(
                        labelText: '後端代理網址',
                        hintText: 'https://your-proxy.example.com/coach',
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: _saveAiSettings,
                      child: const Text('儲存代理設定'),
                    ),
                  ],
                  if (s.aiMode == AiProviderMode.byok) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.accentSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        '安全告知：自備 API Key 會加密保存在系統安全儲存空間（Keychain / Keystore），不會寫入程式碼或日誌。請留意個人費用控管與第三方 API 隱私政策。',
                        style: TextStyle(fontSize: 12, color: AppTheme.accent),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _apiBaseUrlCtrl,
                      decoration: const InputDecoration(
                        labelText: 'API Base URL',
                        hintText: 'https://api.openai.com/v1',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _modelNameCtrl,
                      decoration: InputDecoration(
                        labelText: '模型名稱',
                        hintText: 'gpt-4o-mini',
                        helperText: '可從右側選擇 OpenAI 模型，或直接輸入名稱',
                        helperMaxLines: 2,
                        suffixIcon: PopupMenuButton<String>(
                          tooltip: '選擇模型',
                          icon: const Icon(Icons.arrow_drop_down),
                          onSelected: (model) => _modelNameCtrl.text = model,
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'gpt-6.3-astra',
                              child: Text('GPT-6.3 Astra'),
                            ),
                            PopupMenuItem(
                              value: 'gpt-6.2-sol',
                              child: Text('GPT-6.2 Sol'),
                            ),
                            PopupMenuItem(
                              value: 'gpt-6.1-terra',
                              child: Text('GPT-6.1 Terra'),
                            ),
                            PopupMenuItem(
                              value: 'gpt-6-luna',
                              child: Text('GPT-6 Luna'),
                            ),
                            PopupMenuItem(
                              value: 'gpt-4o-mini',
                              child: Text('GPT-4o mini（預設）'),
                            ),
                            PopupMenuItem(
                              value: 'gpt-5.4-mini',
                              child: Text('GPT-5.4 mini'),
                            ),
                            PopupMenuItem(
                              value: 'gpt-5.4',
                              child: Text('GPT-5.4'),
                            ),
                            PopupMenuItem(
                              value: 'gpt-5.5',
                              child: Text('GPT-5.5'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _apiKeyCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: s.hasApiKey
                            ? '更新 API Key（目前已安全儲存）'
                            : 'API Key',
                        hintText: 'sk-…',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (s.hasApiKey)
                          TextButton(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await widget.controller.clearApiKey();
                              if (!mounted) return;
                              messenger.showSnackBar(
                                const SnackBar(content: Text('已移除 API Key')),
                              );
                            },
                            child: const Text('清除金鑰'),
                          ),
                        const Spacer(),
                        FilledButton(
                          onPressed: _saveAiSettings,
                          child: const Text('儲存設定'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text(
                    '每日寫作提醒（P1）',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    s.reminderEnabled
                        ? '已設定每日 ${s.formattedReminderTime} 寫五分鐘'
                        : '溫柔提醒，不以連續天數施壓',
                    style: const TextStyle(fontSize: 12),
                  ),
                  value: s.reminderEnabled,
                  onChanged: (v) => widget.controller
                      .updateSettings(s.copyWith(reminderEnabled: v)),
                ),
                if (s.reminderEnabled)
                  ListTile(
                    leading: const Icon(Icons.schedule_rounded),
                    title: const Text('提醒時間'),
                    trailing: Text(
                      s.formattedReminderTime,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                    onTap: _pickReminderTime,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.explore_outlined),
                  title: const Text('重新觀看使用引導'),
                  subtitle: const Text('了解寫作的好處與使用方式'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => widget.controller.reopenOnboarding(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('匯出所有筆記（Markdown / JSON）'),
                  subtitle: Text('目前共 ${widget.controller.notes.length} 篇本機筆記'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.controller.notes.isEmpty
                      ? null
                      : () => showDialog(
                            context: context,
                            builder: (_) => ExportDialog(
                              notes: widget.controller.notes,
                              exportService: widget.controller.exportService,
                              title: '匯出全部筆記',
                            ),
                          ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_outlined,
                    color: AppTheme.danger,
                  ),
                  title: const Text(
                    '清除所有本機筆記',
                    style: TextStyle(color: AppTheme.danger),
                  ),
                  onTap:
                      widget.controller.notes.isEmpty ? null : _confirmDeleteAll,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '隱私與資料原則',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '• 本機優先：所有閱讀筆記、修訂版本與行動追蹤都儲存在你的裝置（SQLite）。\n'
                    '• 預設不保存原始語音錄音檔，僅保留可編輯的轉錄文字。\n'
                    '• 只有你主動要求遠端 AI 回饋時，才會傳送選定文字。\n'
                    '• 你可以隨時匯出完整 Markdown / JSON 或刪除所有資料。',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: AppTheme.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
