import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/note_models.dart';

abstract class NoteRepository {
  Future<List<ReadingNote>> getAllNotes();
  Future<ReadingNote?> getNoteById(String id);
  Future<void> saveNote(ReadingNote note);
  Future<void> deleteNote(String id);
  Future<void> deleteAllNotes();
  Future<List<ReadingNote>> searchNotes({
    String query = '',
    String? bookTitle,
    String? tag,
    NoteStatus? status,
  });
}

class SqliteNoteRepository implements NoteRepository {
  SqliteNoteRepository({Database? database}) : _db = database;

  static const _dbName = 'reading_writing_notes.db';
  static const _table = 'notes';

  Database? _db;

  Future<Database> _getDb() async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dir.path, _dbName);
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $_table (
            id TEXT PRIMARY KEY,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            book_title TEXT NOT NULL,
            status TEXT NOT NULL,
            search_text TEXT NOT NULL,
            payload TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_notes_updated_at ON $_table(updated_at DESC)',
        );
        await db.execute(
          'CREATE INDEX idx_notes_book_title ON $_table(book_title)',
        );
      },
    );
    return _db!;
  }

  @override
  Future<List<ReadingNote>> getAllNotes() async {
    final db = await _getDb();
    final rows = await db.query(
      _table,
      orderBy: 'updated_at DESC',
    );
    return rows.map(_rowToNote).toList();
  }

  @override
  Future<ReadingNote?> getNoteById(String id) async {
    final db = await _getDb();
    final rows = await db.query(
      _table,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _rowToNote(rows.first);
  }

  @override
  Future<void> saveNote(ReadingNote note) async {
    final db = await _getDb();
    await db.insert(
      _table,
      {
        'id': note.id,
        'created_at': note.createdAt.toIso8601String(),
        'updated_at': note.updatedAt.toIso8601String(),
        'book_title': note.bookTitle.trim(),
        'status': note.status.value,
        'search_text': note.searchableText,
        'payload': note.toJsonString(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> deleteNote(String id) async {
    final db = await _getDb();
    await db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> deleteAllNotes() async {
    final db = await _getDb();
    await db.delete(_table);
  }

  @override
  Future<List<ReadingNote>> searchNotes({
    String query = '',
    String? bookTitle,
    String? tag,
    NoteStatus? status,
  }) async {
    final db = await _getDb();
    final whereClauses = <String>[];
    final args = <Object>[];

    final trimmedQuery = query.trim().toLowerCase();
    if (trimmedQuery.isNotEmpty) {
      whereClauses.add('search_text LIKE ?');
      args.add('%$trimmedQuery%');
    }
    if (bookTitle != null && bookTitle.trim().isNotEmpty) {
      whereClauses.add('book_title = ?');
      args.add(bookTitle.trim());
    }
    if (status != null) {
      whereClauses.add('status = ?');
      args.add(status.value);
    }

    final rows = await db.query(
      _table,
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'updated_at DESC',
    );
    var notes = rows.map(_rowToNote).toList();
    if (tag != null && tag.trim().isNotEmpty) {
      notes = notes.where((n) => n.tags.contains(tag.trim())).toList();
    }
    return notes;
  }

  ReadingNote _rowToNote(Map<String, Object?> row) {
    final payload = row['payload'] as String;
    final map = jsonDecode(payload) as Map<String, dynamic>;
    return ReadingNote.fromJson(map);
  }
}

class InMemoryNoteRepository implements NoteRepository {
  InMemoryNoteRepository([List<ReadingNote>? initialNotes]) {
    if (initialNotes != null) {
      for (final note in initialNotes) {
        _notes[note.id] = note;
      }
    }
  }

  final Map<String, ReadingNote> _notes = {};

  @override
  Future<List<ReadingNote>> getAllNotes() async {
    final list = _notes.values.toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  @override
  Future<ReadingNote?> getNoteById(String id) async => _notes[id];

  @override
  Future<void> saveNote(ReadingNote note) async {
    _notes[note.id] = note;
  }

  @override
  Future<void> deleteNote(String id) async {
    _notes.remove(id);
  }

  @override
  Future<void> deleteAllNotes() async {
    _notes.clear();
  }

  @override
  Future<List<ReadingNote>> searchNotes({
    String query = '',
    String? bookTitle,
    String? tag,
    NoteStatus? status,
  }) async {
    final all = await getAllNotes();
    final q = query.trim().toLowerCase();
    return all.where((note) {
      if (q.isNotEmpty && !note.searchableText.contains(q)) return false;
      if (bookTitle != null &&
          bookTitle.trim().isNotEmpty &&
          note.bookTitle.trim() != bookTitle.trim()) {
        return false;
      }
      if (tag != null && tag.trim().isNotEmpty && !note.tags.contains(tag)) {
        return false;
      }
      if (status != null && note.status != status) return false;
      return true;
    }).toList();
  }
}
