import 'package:material_ui/material_ui.dart';

import 'data/note_repository.dart';
import 'state/app_controller.dart';
import 'theme/app_theme.dart';
import 'ui/app_shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = AppController(repository: SqliteNoteRepository());
  controller.initialize();
  runApp(ReadingWritingApp(controller: controller));
}

class ReadingWritingApp extends StatelessWidget {
  const ReadingWritingApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '認知覺醒',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: AppShell(controller: controller),
    );
  }
}
