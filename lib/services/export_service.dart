import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/note_models.dart';

class ExportService {
  static const int schemaVersion = 1;
  static final DateFormat _dateFmt = DateFormat('yyyy-MM-dd HH:mm');

  String toJsonExport(List<ReadingNote> notes) {
    final payload = {
      'schemaVersion': schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'app': '認知覺醒｜閱讀與思考寫作 App',
      'noteCount': notes.length,
      'notes': notes.map((n) => n.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  String toMarkdownExport(List<ReadingNote> notes) {
    final buffer = StringBuffer()
      ..writeln('# 認知覺醒｜閱讀與思考筆記匯出')
      ..writeln()
      ..writeln('- 匯出時間：${_dateFmt.format(DateTime.now())}')
      ..writeln('- 筆記數量：${notes.length}')
      ..writeln('- 格式版本：v$schemaVersion')
      ..writeln();

    for (final note in notes) {
      buffer.writeln('---');
      buffer.writeln();
      buffer.writeln(noteToMarkdown(note));
    }
    return buffer.toString();
  }

  String noteToMarkdown(ReadingNote note) {
    final buffer = StringBuffer()
      ..writeln('## ${note.displayTitle}')
      ..writeln()
      ..writeln('- 類型：${note.sourceType.label}')
      ..writeln('- 狀態：${note.status.label}')
      ..writeln('- 模式：${note.mode.label}')
      ..writeln('- 建立時間：${_dateFmt.format(note.createdAt)}')
      ..writeln('- 更新時間：${_dateFmt.format(note.updatedAt)}');

    if (note.page != null && note.page!.trim().isNotEmpty) {
      buffer.writeln('- 頁碼：${note.page!.trim()}');
    }
    if (note.tags.isNotEmpty) {
      buffer.writeln('- 標籤：${note.tags.map((t) => '#$t').join(' ')}');
    }
    buffer.writeln();

    buffer.writeln('### 我的輸入');
    if (note.quote != null && note.quote!.trim().isNotEmpty) {
      buffer.writeln('#### 原文摘錄');
      buffer.writeln('> ${note.quote!.trim().replaceAll('\n', '\n> ')}');
      buffer.writeln();
    }

    if (note.mode == NoteMode.guided || !note.reflection.isEmpty) {
      if (note.reflection.insight.trim().isNotEmpty) {
        buffer.writeln('#### 觸動：我看到了什麼');
        buffer.writeln(note.reflection.insight.trim());
        buffer.writeln();
      }
      if (note.reflection.feeling.trim().isNotEmpty) {
        buffer.writeln('#### 感謝／感受');
        buffer.writeln(note.reflection.feeling.trim());
        buffer.writeln();
      }
      if (note.reflection.connection.trim().isNotEmpty) {
        buffer.writeln('#### 連結：想到哪些經驗');
        buffer.writeln(note.reflection.connection.trim());
        buffer.writeln();
      }
      if (note.reflection.action.trim().isNotEmpty) {
        buffer.writeln('#### 行動：可以改變什麼');
        buffer.writeln(note.reflection.action.trim());
        buffer.writeln();
      }
    }

    if (note.freeText.trim().isNotEmpty) {
      buffer.writeln('#### 自由寫作');
      buffer.writeln(note.freeText.trim());
      buffer.writeln();
    }

    if (note.originalTranscript != null &&
        note.originalTranscript!.trim().isNotEmpty) {
      buffer.writeln('#### 原始語音轉錄');
      buffer.writeln(note.originalTranscript!.trim());
      buffer.writeln();
    }

    if (note.actions.isNotEmpty) {
      buffer.writeln('#### 行動追蹤');
      for (final action in note.actions) {
        buffer.writeln('- [${action.status.label}] ${action.content}');
        if (action.reflectionNote.trim().isNotEmpty) {
          buffer.writeln('  - 實踐心得：${action.reflectionNote.trim()}');
        }
      }
      buffer.writeln();
    }

    if (note.revisions.isNotEmpty) {
      buffer.writeln('### 修訂版本紀錄（共 ${note.revisions.length} 版）');
      for (final rev in note.revisions) {
        buffer.writeln(
          '#### ${rev.label}（${_dateFmt.format(rev.createdAt)}）',
        );
        buffer.writeln(rev.snapshotText);
      }
      buffer.writeln();
    }

    if (note.coachSessions.isNotEmpty) {
      buffer.writeln('### AI 教練輸出（共 ${note.coachSessions.length} 次）');
      for (final session in note.coachSessions) {
        buffer.writeln('- 時間：${_dateFmt.format(session.createdAt)}');
        if (session.article != null) {
          buffer.writeln('#### ${session.draftTitle}');
          buffer.writeln(session.article);
          continue;
        }
        buffer.writeln('  - 核心觀點：${session.coreIdea}');
        for (final q in session.questions) {
          buffer.writeln('  - 提問：$q');
        }
      }
      buffer.writeln();
    }

    return buffer.toString();
  }

  Future<void> shareExport({
    required String content,
    required String filename,
    required String subject,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, filename));
    await file.writeAsString(content, encoding: utf8);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: subject,
      ),
    );
  }
}
