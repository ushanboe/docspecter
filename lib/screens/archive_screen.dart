// Step 1: Inventory
// This file DEFINES:
//   - ArchiveScreen (StatefulWidget)
//   - _ArchiveScreenState with: _sessions (List<InvestigationSession>), _isLoading (bool), _hasError (bool)
//   - _ArchiveListItem (private StatelessWidget)
//   - Methods: initState, _loadSessions, _openReport, build
//
// This file USES:
//   - InvestigationSession, EnergyReading from models.dart
//   - SessionArchiveService.instance.getAllSessions() from session_archive_service.dart
//   - ReportScreen(session: session, skipGeneration: true) from report_screen.dart
//
// Step 2: Connections
// - HomeScreen navigates TO ArchiveScreen via history icon
// - ArchiveScreen navigates TO ReportScreen with skipGeneration: true on item tap
// - initState → SessionArchiveService.getAllSessions() → set _sessions
// - Back arrow → Navigator.pop()
//
// Step 3: User Journey Trace
// User taps history icon on HomeScreen → ArchiveScreen opens
// initState fires → getAllSessions() called → _sessions populated → _isLoading = false
// If empty: shows folder icon + instructional text
// If has sessions: ListView.separated with _ArchiveListItem per session
// User taps session item → _openReport() → Navigator.push(ReportScreen(skipGeneration: true))
// User taps back arrow → Navigator.pop()
// If error: shows error message with retry button
//
// Step 4: Layout Sanity
// ListView.separated is inside SafeArea directly — no nesting issues
// _ArchiveListItem uses Row with Expanded for text, no overflow
// Loading state: CircularProgressIndicator centered
// Empty state: Center(Column) with icon and text
// Error state: Center(Column) with error text and retry button

import 'package:flutter/material.dart';
import 'package:docspecter/models/models.dart';
import 'package:docspecter/services/session_archive_service.dart';
import 'package:docspecter/screens/report_screen.dart';

class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({super.key});

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  List<InvestigationSession> _sessions = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    try {
      final sessions = await SessionArchiveService.instance.getAllSessions();
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  void _openReport(InvestigationSession session) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportScreen(
          session: session,
          skipGeneration: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF6B7280)),
          onPressed: () => Navigator.pop(context),
          tooltip: 'Back',
        ),
        title: const Text(
          'ARCHIVE',
          style: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 14,
            letterSpacing: 4,
            color: Color(0xFF9CA3AF),
          ),
        ),
      ),
      body: SafeArea(
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFF6B21A8),
          strokeWidth: 2,
        ),
      );
    }

    if (_hasError) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 48,
              color: Color(0xFF7F1D1D),
            ),
            const SizedBox(height: 16),
            const Text(
              'Could not load archive.',
              style: TextStyle(
                color: Color(0xFF9CA3AF),
                fontSize: 14,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'The Hive storage could not be read.',
              style: TextStyle(
                color: Color(0xFF4B5563),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: _loadSessions,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF6B21A8)),
                foregroundColor: const Color(0xFF6B21A8),
              ),
              child: const Text(
                'RETRY',
                style: TextStyle(
                  letterSpacing: 2,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_sessions.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.folder_open_outlined,
              size: 48,
              color: Color(0xFF1F2937),
            ),
            const SizedBox(height: 16),
            const Text(
              'No investigations recorded yet.',
              style: TextStyle(
                color: Color(0xFF4B5563),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Begin your first session to start the archive.',
              style: TextStyle(
                color: Color(0xFF374151),
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(24),
      itemCount: _sessions.length,
      separatorBuilder: (_, __) => const Divider(
        color: Color(0xFF1F2937),
        height: 1,
      ),
      itemBuilder: (ctx, i) => _ArchiveListItem(
        session: _sessions[i],
        onTap: () => _openReport(_sessions[i]),
      ),
    );
  }
}

// ─── Archive List Item ────────────────────────────────────────────────────────

class _ArchiveListItem extends StatelessWidget {
  final InvestigationSession session;
  final VoidCallback onTap;

  const _ArchiveListItem({
    required this.session,
    required this.onTap,
  });

  String _formatDate(DateTime dt) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}  $h:$m';
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    if (minutes == 0) return '${seconds}s';
    return '${minutes}m ${seconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final report = session.report;
    final energyReading = report?.energyReading ?? EnergyReading.dormant;
    final energyColor = energyReading.color;
    final entityName = session.config.personalization.entityName;
    final presetName = session.config.preset.name;
    final location = entityName.isNotEmpty
        ? '$entityName · $presetName'
        : presetName;
    final duration = _formatDuration(session.duration);
    final dateStr = _formatDate(session.config.startedAt);

    return InkWell(
      onTap: onTap,
      splashColor: const Color(0xFF6B21A8).withValues(alpha: 0.1),
      highlightColor: const Color(0xFF6B21A8).withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Date + duration column
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dateStr,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF9CA3AF),
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    duration,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF4B5563),
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            // Location center
            Expanded(
              flex: 3,
              child: Text(
                location,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF6B7280),
                  letterSpacing: 0.3,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
            // Energy badge right
            Expanded(
              flex: 2,
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: energyColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: energyColor.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: energyColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        energyReading.label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 8,
                          color: energyColor,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}