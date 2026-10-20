import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../engine/conversation_engine.dart';
import 'store/app_database.dart';

/// One saved conversation.
class SavedConversation {
  const SavedConversation({
    required this.stationId,
    required this.entries,
    required this.accuracy,
    required this.completedAt,
  });

  final String stationId;
  final List<TranscriptEntry> entries;
  final double accuracy;
  final DateTime completedAt;
}

/// Keeps what was actually said, so a learner can read a conversation back
/// later instead of only being told they scored 80%.
///
/// Stored as JSON in a single column: a transcript is only ever written whole
/// and read whole, and normalising it into rows would buy nothing but
/// migrations.
class ConversationHistoryRepository {
  const ConversationHistoryRepository(this._database);

  final AppDatabase _database;

  Future<void> save({
    required String userId,
    required String stationId,
    required List<TranscriptEntry> entries,
    required double accuracy,
  }) async {
    await _database.db.insert(
      'conversation_logs',
      {
        'user_id': userId,
        'station_id': stationId,
        'transcript_json': jsonEncode([
          for (final entry in entries)
            {
              'speaker': entry.speakerName,
              'text': entry.text,
              'isUser': entry.isUser,
              'english': entry.english,
              'highlight': entry.highlightWord,
              'isCorrection': entry.isCorrection,
            },
        ]),
        'accuracy': accuracy,
        'completed_at': DateTime.now().toIso8601String(),
      },
      // Keep the most recent attempt per station rather than every one — the
      // learner wants "what did we say", not an archive.
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<SavedConversation?> load({
    required String userId,
    required String stationId,
  }) async {
    final rows = await _database.db.query(
      'conversation_logs',
      where: 'user_id = ? AND station_id = ?',
      whereArgs: [userId, stationId],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final raw = jsonDecode(row['transcript_json'] as String) as List;

    return SavedConversation(
      stationId: stationId,
      accuracy: (row['accuracy'] as num?)?.toDouble() ?? 0,
      completedAt:
          DateTime.tryParse(row['completed_at'] as String? ?? '') ?? DateTime.now(),
      entries: [
        for (final entry in raw)
          TranscriptEntry(
            speakerName: (entry as Map)['speaker'] as String? ?? '',
            text: entry['text'] as String? ?? '',
            isUser: entry['isUser'] as bool? ?? false,
            english: entry['english'] as String?,
            highlightWord: entry['highlight'] as String?,
            isCorrection: entry['isCorrection'] as bool? ?? false,
          ),
      ],
    );
  }

  Future<bool> has({required String userId, required String stationId}) async {
    final rows = await _database.db.query(
      'conversation_logs',
      columns: ['station_id'],
      where: 'user_id = ? AND station_id = ?',
      whereArgs: [userId, stationId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }
}
