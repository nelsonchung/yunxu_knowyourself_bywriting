import 'package:material_ui/material_ui.dart';

import '../state/app_controller.dart';
import 'home_page.dart';
import 'library_page.dart';
import 'onboarding_page.dart';
import 'review_page.dart';
import 'settings_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        if (!widget.controller.initialized) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!widget.controller.settings.onboardingCompleted) {
          return OnboardingPage(controller: widget.controller);
        }

        final pages = [
          HomePage(
            controller: widget.controller,
            onNavigateToReview: () => setState(() => _currentIndex = 2),
          ),
          LibraryPage(controller: widget.controller),
          ReviewPage(controller: widget.controller),
          SettingsPage(controller: widget.controller),
        ];

        return Scaffold(
          body: IndexedStack(
            index: _currentIndex,
            children: pages,
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (i) => setState(() => _currentIndex = i),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.today_outlined),
                selectedIcon: Icon(Icons.today_rounded),
                label: '今日',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_books_outlined),
                selectedIcon: Icon(Icons.library_books_rounded),
                label: '筆記庫',
              ),
              NavigationDestination(
                icon: Icon(Icons.insights_outlined),
                selectedIcon: Icon(Icons.insights_rounded),
                label: '回顧',
              ),
              NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: '設定',
              ),
            ],
          ),
        );
      },
    );
  }
}
