// Step 1: Inventory
// This file DEFINES:
//   - SessionArchiveService class (singleton) with:
//     - static instance getter
//     - init(): registers Hive TypeAdapters and opens the sessions box
//     - saveSession(InvestigationSession session, [InvestigationReport? report]): saves/updates session with optional report
//     - getAllSessions(): returns all sessions sorted by startedAt descending
//     - getRecentSessions(int count): returns top N sessions sorted by startedAt descending
//     - getSession(String id): returns a single session by id
//     - clearAll(): deletes all sessions from the box
//
// This file USES from lib/models/models.dart:
//   - InvestigationSession (HiveType typeId: 4)
//   - InvestigationReport (HiveType typeId: 5)
//   - SessionConfig (HiveType typeId: 2)
//   - PersonalizationContext (HiveType typeId: 0)
//   - AtmospherePreset (HiveType typeId: 1)
//   - SessionMessage (HiveType typeId: 3)
//   - SignificantMoment (HiveType typeId: 6)
//   - MessageType enum (typeId: 8)
//   - EnergyReading enum (typeId: 9)
//   - All hand-written TypeAdapters defined in models.dart
//
// Step 2: Connections
// - main.dart awaits SessionArchiveService.instance.init() before runApp
// - ReportScreen calls saveSession(session, report) after report generation
// - HomeScreen calls getRecentSessions(5) in initState
// - ArchiveScreen calls getAllSessions() in initState
// - SettingsScreen calls clearAll() on confirm clear archive
//
// Step 3: User Journey Trace
// App starts → main() calls SessionArchiveService.instance.init()
//   → registers all TypeAdapters (checking if already registered to avoid duplicate registration)
//   → opens 'investigation_sessions' Hive box
// Session ends → ReportScreen calls saveSession(session, report)
//   → merges report into session → stores in box with session.id as key
// HomeScreen loads → getRecentSessions(5) → returns sorted list → displayed as thumbnails
// ArchiveScreen loads → getAllSessions() → returns all sorted → displayed as list items
//
// Step 4: Layout Sanity
// No UI in this file — pure service. No layout concerns.
// TypeAdapter registration must check isAdapterRegistered to avoid "already registered" errors
// on hot restart or multiple init() calls.

import 'package:hive_flutter/hive_flutter.dart';
import 'package:docspecter/models/models.dart';

class SessionArchiveService {
  static final SessionArchiveService instance = SessionArchiveService._();
  SessionArchiveService._();

  static const String _boxName = 'investigation_sessions';
  Box<InvestigationSession>? _box;

  Future<void> init() async {
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(PersonalizationContextAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(AtmospherePresetAdapter());
    }
    if (!Hive.isAdapterRegistered(2)) {
      Hive.registerAdapter(SessionConfigAdapter());
    }
    if (!Hive.isAdapterRegistered(8)) {
      Hive.registerAdapter(MessageTypeAdapter());
    }
    if (!Hive.isAdapterRegistered(3)) {
      Hive.registerAdapter(SessionMessageAdapter());
    }
    if (!Hive.isAdapterRegistered(6)) {
      Hive.registerAdapter(SignificantMomentAdapter());
    }
    if (!Hive.isAdapterRegistered(9)) {
      Hive.registerAdapter(EnergyReadingAdapter());
    }
    if (!Hive.isAdapterRegistered(5)) {
      Hive.registerAdapter(InvestigationReportAdapter());
    }
    if (!Hive.isAdapterRegistered(4)) {
      Hive.registerAdapter(InvestigationSessionAdapter());
    }

    _box = await Hive.openBox<InvestigationSession>(_boxName);
  }

  Box<InvestigationSession> get _openBox {
    final box = _box;
    if (box == null || !box.isOpen) {
      throw StateError(
          'SessionArchiveService not initialized. Call init() first.');
    }
    return box;
  }

  Future<void> saveSession(
      InvestigationSession session, [InvestigationReport? report]) async {
    final box = _openBox;
    final toSave = report != null ? session.copyWith(report: report) : session;
    await box.put(toSave.id, toSave);
  }

  List<InvestigationSession> getAllSessions() {
    final box = _openBox;
    final sessions = box.values.toList();
    sessions.sort(
        (a, b) => b.config.startedAt.compareTo(a.config.startedAt));
    return sessions;
  }

  List<InvestigationSession> getRecentSessions(int count) {
    final all = getAllSessions();
    if (all.length <= count) return all;
    return all.sublist(0, count);
  }

  InvestigationSession? getSession(String id) {
    final box = _openBox;
    return box.get(id);
  }

  Future<void> clearAll() async {
    final box = _openBox;
    await box.clear();
  }
}