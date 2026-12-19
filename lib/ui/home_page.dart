import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/note_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'editor_page.dart';
import 'note_detail_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.controller,
    required this.onNavigateToReview,
  });

  final AppController controller;
  final VoidCallback onNavigateToReview;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static final DateFormat _dateFmt = DateFormat('MM/dd HH:mm');
  int _flashbackIndex = 0;

  void _openEditor(
    BuildContext context, {
    ReadingNote? note,
    NoteMode mode = NoteMode.guided,
    bool openVoice = false,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EditorPage(
          controller: widget.controller,
          initialNote: note,
          initialMode: mode,
          openVoiceOnStart: openVoice,
        ),
      ),
    );
  }

  Future<void> _loadAndOpenSample(BuildContext context) async {
    final sample = await widget.controller.addSampleNote();
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => NoteDetailPage(
          controller: widget.controller,
          noteId: sample.id,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final latest = controller.latestNote;
    final flashbacks = controller.flashbackCandidates;
    final weekCount = controller.thisWeekNoteCount;
    final pendingActions = controller.pendingReviewActions.length;
    final currentWeek = controller.settings.currentPracticeWeek;
    final practice = PracticeWeek.plan[currentWeek - 1];

    final ReadingNote? flashback = flashbacks.isEmpty
        ? null
        : flashbacks[_flashbackIndex % flashbacks.length];

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('認知覺醒'),
            Text(
              '閱讀是認識世界，寫作是認識自己',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: AppTheme.mutedInk,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '使用引導',
            icon: const Icon(Icons.help_outline_rounded),
            onPressed: () => controller.reopenOnboarding(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Card(
            color: AppTheme.primary,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '今日寫作',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '寫下你的感觸，\n讓 AI 教練寫成一篇文章。',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '從一句話開始。你的原文和 AI 文章會分開保存。',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.surface,
                            foregroundColor: AppTheme.primary,
                          ),
                          onPressed: () =>
                              _openEditor(context, mode: NoteMode.guided),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('寫下想法'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white54),
                        ),
                        onPressed: () => _openEditor(
                          context,
                          mode: NoteMode.guided,
                          openVoice: true,
                        ),
                        icon: const Icon(Icons.mic_none_rounded, size: 18),
                        label: const Text('語音'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (flashback != null) ...[
            const SizedBox(height: 16),
            Card(
              color: AppTheme.accentSoft,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: AppTheme.accent.withValues(alpha: 0.25)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => NoteDetailPage(
                      controller: controller,
                      noteId: flashback.id,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.history_edu_rounded,
                            color: AppTheme.accent,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            '重溫過去的自己',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.accent,
                            ),
                          ),
                          const Spacer(),
                          if (flashbacks.length > 1)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              tooltip: '換一則',
                              onPressed: () => setState(() {
                                _flashbackIndex =
                                    (_flashbackIndex + 1) % flashbacks.length;
                              }),
                              icon: const Icon(
                                Icons.refresh_rounded,
                                size: 18,
                                color: AppTheme.accent,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '「${flashback.previewText}」',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '來源：${flashback.displayTitle}・當時的紀錄會在這裡陪你回顧',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  icon: Icons.edit_calendar_outlined,
                  label: '本週寫作次數',
                  value: '$weekCount 篇',
                  hint: '不計算連續天數，照自己步調即可',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: widget.onNavigateToReview,
                  child: _StatCard(
                    icon: Icons.checklist_rounded,
                    label: '待回顧行動',
                    value: '$pendingActions 項',
                    hint: '點擊前往行動追蹤',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            '最近一篇筆記',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (latest == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(
                      Icons.menu_book_rounded,
                      size: 36,
                      color: AppTheme.mutedInk,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '還沒有筆記',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '把今天看到的一句話轉成自己的話，未來會在首頁「重溫過去的自己」再次遇見它。',
                      style: TextStyle(fontSize: 13, color: AppTheme.mutedInk),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _loadAndOpenSample(context),
                          icon: const Icon(Icons.visibility_outlined, size: 17),
                          label: const Text('看看範例筆記'),
                        ),
                        TextButton(
                          onPressed: () =>
                              _openEditor(context, mode: NoteMode.free),
                          child: const Text('自由寫作模式'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openEditor(context, note: latest),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: latest.status == NoteStatus.draft
                                  ? AppTheme.accentSoft
                                  : AppTheme.primarySoft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              latest.status.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: latest.status == NoteStatus.draft
                                    ? AppTheme.accent
                                    : AppTheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              latest.displayTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            _dateFmt.format(latest.updatedAt),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.mutedInk,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        latest.previewText,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '繼續編輯 →',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.route_outlined,
                        color: AppTheme.accent,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '四週練習參考・第 ${practice.week} 週：${practice.goal}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '練習焦點：${practice.focus}\n參考字數：${practice.suggestedRange}（非完成條件，可自由調整）',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.mutedInk,
                      height: 1.5,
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

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.hint,
  });

  final IconData icon;
  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.primary, size: 20),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              hint,
              style: const TextStyle(fontSize: 11, color: AppTheme.mutedInk),
            ),
          ],
        ),
      ),
    );
  }
}
