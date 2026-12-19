import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import '../theme/app_theme.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.controller});

  final AppController controller;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  static const _slides = [
    _OnboardingSlideData(
      icon: Icons.auto_stories_rounded,
      eyebrow: '為什麼要記這些？',
      title: '不是背書摘要，\n是留下「你自己的觀點」',
      description: '大部分人讀完書一週後就忘了九成。只要記下讓你停下來的一句話，再補上兩句自己的感覺，知識才會真正變成你的。',
      accentColor: AppTheme.primary,
      bullets: [
        '不用寫完整讀後感，一句話也算完成',
        '不追求華麗文筆，用平常說話的方式就好',
        '日後打開首頁，會把過去的你重新帶回來',
      ],
    ),
    _OnboardingSlideData(
      icon: Icons.bolt_rounded,
      eyebrow: '怎麼寫最順手？',
      title: '30 秒先寫想法，\n其他全部都是選填',
      description: '不需要先填書名、頁碼、標籤。打開寫作頁，直接說出或寫下一個觸動；如果想補充，再點開下方的「起手式」或來源欄位。',
      accentColor: AppTheme.accent,
      bullets: [
        '四個步驟（觸動／感謝或感受／連結／行動）都可略過',
        '不想用筆打字時，直接按麥克風用說的',
        '會自動暫存，重開 App 也不會不見',
      ],
    ),
    _OnboardingSlideData(
      icon: Icons.psychology_outlined,
      eyebrow: 'AI 與回顧的好處',
      title: '讓想法長出故事，\n陪你看見自己的感受',
      description: '寫完後可請 AI 教練提問引導（內建離線模式），連線後也能將你的感觸寫成寓言故事、第一人稱故事或閱讀心得，並另存結果、保留你的原始筆記。',
      accentColor: AppTheme.primary,
      bullets: [
        '每次 AI 輸出都會保存，原始筆記與修訂版互不覆蓋',
        '每週回顧反覆出現的主題標籤與小行動',
        '資料只存在你的手機，隨時可匯出備份',
      ],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _next() {
    if (_pageIndex < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _pageIndex == _slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: [
              Row(
                children: [
                  const Text(
                    '認知覺醒',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primary,
                    ),
                  ),
                  const Spacer(),
                  if (!isLast)
                    TextButton(
                      onPressed: () =>
                          widget.controller.completeOnboarding(loadSample: false),
                      child: const Text('略過'),
                    ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _pageIndex = i),
                  itemBuilder: (context, index) => _SlideView(data: _slides[index]),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _slides.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: i == _pageIndex ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: i == _pageIndex
                            ? AppTheme.primary
                            : AppTheme.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              if (!isLast)
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _next,
                    child: const Text('下一步'),
                  ),
                )
              else ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () =>
                        widget.controller.completeOnboarding(loadSample: true),
                    icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                    label: const Text('載入一篇範例筆記並開始'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () =>
                        widget.controller.completeOnboarding(loadSample: false),
                    child: const Text('直接開始（不載入範例）'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.accentColor,
    required this.bullets,
  });

  final IconData icon;
  final String eyebrow;
  final String title;
  final String description;
  final Color accentColor;
  final List<String> bullets;
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.data});

  final _OnboardingSlideData data;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: data.accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(data.icon, size: 32, color: data.accentColor),
            ),
            const SizedBox(height: 22),
            Text(
              data.eyebrow,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: data.accentColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              data.title,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                height: 1.28,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              data.description,
              style: const TextStyle(
                fontSize: 15,
                height: 1.65,
                color: AppTheme.mutedInk,
              ),
            ),
            const SizedBox(height: 22),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    for (var i = 0; i < data.bullets.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 19,
                            color: data.accentColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              data.bullets[i],
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.45,
                                color: AppTheme.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
