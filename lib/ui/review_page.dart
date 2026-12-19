import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/note_models.dart';
import '../state/app_controller.dart';
import '../theme/app_theme.dart';
import 'note_detail_page.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage>
    with SingleTickerProviderStateMixin {
  static final DateFormat _dateFmt = DateFormat('MM/dd');
  late final TabController _tabController;
  ActionStatus? _actionFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _editActionReflection(ActionWithNote item) async {
    final noteCtrl = TextEditingController(text: item.action.reflectionNote);
    DateTime? selectedDate = item.action.reviewDate;
    ActionStatus selectedStatus = item.action.status;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('更新行動與實踐心得'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.action.content,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<ActionStatus>(
                  initialValue: selectedStatus,
                  decoration: const InputDecoration(labelText: '狀態'),
                  items: [
                    for (final s in ActionStatus.values)
                      DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setDialogState(() => selectedStatus = v);
                    }
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        selectedDate == null
                            ? '回顧日期：未設定'
                            : '回顧日期：${_dateFmt.format(selectedDate!)}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: selectedDate ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setDialogState(() => selectedDate = picked);
                        }
                      },
                      child: const Text('選擇日期'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: '實踐心得',
                    hintText: '嘗試之後發生了什麼？有什麼新發現？',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('儲存'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) {
      await widget.controller.updateAction(
        noteId: item.note.id,
        updatedAction: item.action.copyWith(
          status: selectedStatus,
          reviewDate: selectedDate,
          reflectionNote: noteCtrl.text.trim(),
        ),
      );
    }
    noteCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('回顧與行動'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primary,
          indicatorColor: AppTheme.primary,
          tabs: const [
            Tab(text: '每週回顧'),
            Tab(text: '行動追蹤'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildWeeklyReviewTab(),
          _buildActionTrackerTab(),
        ],
      ),
    );
  }

  Widget _buildWeeklyReviewTab() {
    final summary = widget.controller.computeWeeklyReview();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '近 7 天成長概覽',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _MiniMetric(
                      value: '${summary.weekNotes.length}',
                      label: '寫作篇數',
                    ),
                    _MiniMetric(
                      value: '${summary.ownViewCount}',
                      label: '形成觀點',
                    ),
                    _MiniMetric(
                      value: '${summary.linkedExperienceCount}',
                      label: '連結經驗',
                    ),
                    _MiniMetric(
                      value: '${summary.actions.length}',
                      label: '產生行動',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '反覆出現的主題標籤',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                if (summary.topTags.isEmpty)
                  const Text(
                    '本週還沒有標籤紀錄。加上標籤可以更容易看見自己關注的主題。',
                    style: TextStyle(fontSize: 13, color: AppTheme.mutedInk),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in summary.topTags.take(10))
                        Chip(label: Text('#${entry.key} (${entry.value})')),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          '本週最有感觸的觀點',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (summary.highlights.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '近 7 天尚未有筆記，隨時都可以寫下一句新的觀察。',
                style: TextStyle(fontSize: 13, color: AppTheme.mutedInk),
              ),
            ),
          )
        else
          for (final note in summary.highlights)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  note.displayTitle,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  note.previewText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(
                  _dateFmt.format(note.createdAt),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.mutedInk,
                  ),
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => NoteDetailPage(
                      controller: widget.controller,
                      noteId: note.id,
                    ),
                  ),
                ),
              ),
            ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '四週練習計畫（建議參考）',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                for (final w in PracticeWeek.plan)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: widget.controller.settings
                                        .currentPracticeWeek ==
                                    w.week
                                ? AppTheme.primary
                                : AppTheme.primarySoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'W${w.week}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: widget.controller.settings
                                          .currentPracticeWeek ==
                                      w.week
                                  ? Colors.white
                                  : AppTheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${w.goal}・${w.suggestedRange}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                w.focus,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.mutedInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionTrackerTab() {
    final all = widget.controller.allActions;
    final filtered = _actionFilter == null
        ? all
        : all.where((e) => e.action.status == _actionFilter).toList();

    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  label: const Text('全部'),
                  selected: _actionFilter == null,
                  onSelected: (_) => setState(() => _actionFilter = null),
                ),
              ),
              for (final s in ActionStatus.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(s.label),
                    selected: _actionFilter == s,
                    onSelected: (v) =>
                        setState(() => _actionFilter = v ? s : null),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const Center(
                  child: Text(
                    '目前沒有符合條件的行動項目。',
                    style: TextStyle(color: AppTheme.mutedInk),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = filtered[index];
                    return Card(
                      child: ListTile(
                        title: Text(
                          item.action.content,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              '來源：《${item.note.displayTitle}》'
                              '${item.action.reviewDate != null ? '・回顧 ${_dateFmt.format(item.action.reviewDate!)}' : ''}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (item.action.reflectionNote.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  '心得：${item.action.reflectionNote}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        trailing: Chip(label: Text(item.action.status.label)),
                        onTap: () => _editActionReflection(item),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppTheme.mutedInk),
          ),
        ],
      ),
    );
  }
}
