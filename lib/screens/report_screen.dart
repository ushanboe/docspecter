import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;
import 'package:share_plus/share_plus.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import 'package:docspecter/models/models.dart';
import 'package:docspecter/services/ai_chat_service.dart';
import 'package:docspecter/services/session_archive_service.dart';
import 'package:docspecter/screens/home_screen.dart';

class ReportScreen extends StatefulWidget {
  final InvestigationSession session;
  final bool skipGeneration;

  const ReportScreen({
    super.key,
    required this.session,
    this.skipGeneration = false,
  });

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late InvestigationSession _session;
  InvestigationReport? _report;
  bool _isGeneratingReport = true;
  final GlobalKey _shareCardKey = GlobalKey();
  String? _reportError;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    if (widget.skipGeneration) {
      _report = _session.report;
      _isGeneratingReport = false;
      if (_report == null) {
        _report = _buildFallbackReport();
      }
    } else {
      _generateReport();
    }
  }

  Future<void> _generateReport() async {
    try {
      final report =
          await AiChatService.instance.generateInvestigationReport(_session);
      if (!mounted) return;
      setState(() {
        _report = report;
        _isGeneratingReport = false;
      });
      try {
        final sessionWithReport = _session.copyWith(report: report);
        await SessionArchiveService.instance.saveSession(sessionWithReport);
        if (mounted) {
          setState(() {
            _session = sessionWithReport;
          });
        }
      } catch (_) {}
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _reportError = e.toString();
        _report = _buildFallbackReport();
        _isGeneratingReport = false;
      });
      try {
        await SessionArchiveService.instance.saveSession(_session);
      } catch (_) {}
    }
  }

  InvestigationReport _buildFallbackReport() {
    final spiritMessages = _session.messages
        .where((m) => m.type == MessageType.spirit)
        .toList();

    final List<SignificantMoment> moments = spiritMessages
        .take(3)
        .map((m) => SignificantMoment(
              messageId: m.id,
              quote: m.content.length > 120
                  ? '${m.content.substring(0, 120)}…'
                  : m.content,
              timestamp: m.timestamp,
              annotation: 'Recorded during investigation',
            ))
        .toList();

    final entityName = _session.config.personalization.entityName;
    final presetName = _session.config.preset.name;
    final msgCount = _session.messages.length;

    return InvestigationReport(
      sessionId: _session.id,
      narrativeSummary: _reportError != null
          ? 'Narrative summary unavailable — AI generation failed. The raw transcript has been preserved below.\n\nThis investigation of ${entityName.isNotEmpty ? entityName : "the unknown"} at $presetName recorded $msgCount exchanges.'
          : 'Investigation of ${entityName.isNotEmpty ? entityName : "the unknown"} at $presetName. $msgCount messages recorded.',
      significantMoments: moments,
      energyReading: _deriveEnergyReading(),
      generatedAt: DateTime.now(),
    );
  }

  EnergyReading _deriveEnergyReading() {
    if (_session.messages.isEmpty) return EnergyReading.dormant;
    final avgSensor = _session.messages
            .map((m) => m.sensorLevel)
            .fold(0.0, (a, b) => a + b) /
        _session.messages.length;
    if (avgSensor > 0.75) return EnergyReading.overwhelming;
    if (avgSensor > 0.5) return EnergyReading.intense;
    if (avgSensor > 0.2) return EnergyReading.active;
    return EnergyReading.dormant;
  }

  void _goHome() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  Future<void> _shareCard() async {
    try {
      final bytes = await _captureShareCard();
      if (bytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Failed to capture image',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: Color(0xFF1F2937),
            ),
          );
        }
        return;
      }
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/docspecter_report.png');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Investigation Report — DocSpecter',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Share failed: $e',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: const Color(0xFF1F2937),
          ),
        );
      }
    }
  }

  Future<void> _saveShareCard() async {
    try {
      final bytes = await _captureShareCard();
      if (bytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Failed to capture image',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: Color(0xFF1F2937),
            ),
          );
        }
        return;
      }
      await Gal.putImageBytes(
        bytes,
        name: 'docspecter_report_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Saved to gallery',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: Color(0xFF1F2937),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Save failed: $e',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: const Color(0xFF1F2937),
          ),
        );
      }
    }
  }

  Future<Uint8List?> _captureShareCard() async {
    try {
      final boundary = _shareCardKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return null;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Color(0xFF6B7280)),
          onPressed: _goHome,
          tooltip: 'Close',
        ),
        title: const Text(
          'INVESTIGATION REPORT',
          style: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 13,
            letterSpacing: 3,
            color: Color(0xFF9CA3AF),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined, color: Color(0xFF6B21A8)),
            onPressed: _shareCard,
            tooltip: 'Share',
          ),
        ],
      ),
      body: SafeArea(
        child: _isGeneratingReport
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF6B21A8)),
                    SizedBox(height: 24),
                    Text(
                      'COMPILING REPORT...',
                      style: TextStyle(
                        fontFamily: 'Cinzel',
                        fontSize: 12,
                        letterSpacing: 4,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              )
            : _buildReportContent(),
      ),
    );
  }

  Widget _buildReportContent() {
    final report = _report;
    if (report == null) {
      return const Center(
        child: Text(
          'No report data available.',
          style: TextStyle(color: Color(0xFF6B7280)),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_reportError != null)
            Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1F0A0A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(0xFF7F1D1D).withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Color(0xFFEF4444), size: 16),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Narrative summary unavailable — showing raw transcript',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFFEF4444),
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          _EnergyReadingBadge(reading: report.energyReading),
          const SizedBox(height: 24),
          const Text(
            'NARRATIVE SUMMARY',
            style: TextStyle(
              fontSize: 10,
              color: Color(0xFF4B5563),
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            report.narrativeSummary.isNotEmpty
                ? report.narrativeSummary
                : 'No narrative summary available for this session.',
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFFD1D5DB),
              height: 1.8,
            ),
          ),
          if (report.significantMoments.isNotEmpty) ...[
            const SizedBox(height: 32),
            const Text(
              'SIGNIFICANT MOMENTS',
              style: TextStyle(
                fontSize: 10,
                color: Color(0xFF4B5563),
                letterSpacing: 3,
              ),
            ),
            const SizedBox(height: 12),
            ...report.significantMoments
                .map((m) => _SignificantMomentCard(moment: m)),
          ],
          const SizedBox(height: 32),
          const Text(
            'FULL TRANSCRIPT',
            style: TextStyle(
              fontSize: 10,
              color: Color(0xFF4B5563),
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 12),
          if (_session.messages.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No responses recorded in this session.',
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF6B7280),
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else
            ..._session.messages.map((msg) => _TranscriptEntry(message: msg)),
          const SizedBox(height: 32),
          RepaintBoundary(
            key: _shareCardKey,
            child: _ShareCard(report: report, session: _session),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _saveShareCard,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF6B21A8)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                foregroundColor: const Color(0xFF6B21A8),
              ),
              child: const Text(
                'SAVE IMAGE TO GALLERY',
                style: TextStyle(
                  color: Color(0xFF6B21A8),
                  letterSpacing: 2,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ─── _EnergyReadingBadge ──────────────────────────────────────────────────────

class _EnergyReadingBadge extends StatelessWidget {
  final EnergyReading reading;

  const _EnergyReadingBadge({required this.reading});

  @override
  Widget build(BuildContext context) {
    final color = reading.color;
    final label = reading.label.toUpperCase();

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.6),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: color,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── _SignificantMomentCard ───────────────────────────────────────────────────

class _SignificantMomentCard extends StatelessWidget {
  final SignificantMoment moment;

  const _SignificantMomentCard({required this.moment});

  String _formatTimestamp(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F1A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFF6B21A8).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.star_outline,
                size: 14,
                color: Color(0xFF6B21A8),
              ),
              const SizedBox(width: 6),
              Text(
                _formatTimestamp(moment.timestamp),
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFF4B5563),
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '"${moment.quote}"',
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFFE2E8F0),
              fontStyle: FontStyle.italic,
              height: 1.5,
            ),
          ),
          if (moment.annotation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              moment.annotation,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF9CA3AF),
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── _TranscriptEntry ─────────────────────────────────────────────────────────

class _TranscriptEntry extends StatelessWidget {
  final SessionMessage message;

  const _TranscriptEntry({required this.message});

  String _formatTimestamp(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isUser = message.type == MessageType.user;
    final isSystem = message.type == MessageType.system;

    if (isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Text(
            message.content,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF4B5563),
              fontStyle: FontStyle.italic,
              letterSpacing: 1,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              isUser ? 'YOU' : 'ENTITY',
              style: TextStyle(
                fontSize: 9,
                color: isUser
                    ? const Color(0xFF4B5563)
                    : const Color(0xFF6B21A8),
                letterSpacing: 2,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.content,
                  style: TextStyle(
                    fontSize: 13,
                    color: isUser
                        ? const Color(0xFF9CA3AF)
                        : const Color(0xFFE2E8F0),
                    height: 1.5,
                    fontStyle:
                        isUser ? FontStyle.normal : FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      _formatTimestamp(message.timestamp),
                      style: const TextStyle(
                        fontSize: 9,
                        color: Color(0xFF4B5563),
                      ),
                    ),
                    if (message.isSignificant) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.star,
                        size: 9,
                        color: Color(0xFF6B21A8),
                      ),
                    ],
                    if (message.sensorLevel > 0.3) ...[
                      const SizedBox(width: 6),
                      Text(
                        'EMF ${(message.sensorLevel * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          fontSize: 9,
                          color: Color(0xFF4B5563),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── _ShareCard ───────────────────────────────────────────────────────────────

class _ShareCard extends StatelessWidget {
  final InvestigationReport report;
  final InvestigationSession session;

  const _ShareCard({required this.report, required this.session});

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = d.inHours;
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}:${seconds}';
  }

  @override
  Widget build(BuildContext context) {
    final preset = session.config.preset;
    final accent = preset.accentColor;
    final entityName = session.config.personalization.entityName;
    final displayName = entityName.isNotEmpty ? entityName : preset.name;
    final energyColor = report.energyReading.color;
    final energyLabel = report.energyReading.label.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0A0F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.08),
            const Color(0xFF0A0A0F),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header row
          Row(
            children: [
              Icon(preset.icon, color: accent, size: 18),
              const SizedBox(width: 8),
              Text(
                'SPECTER',
                style: TextStyle(
                  fontFamily: 'Cinzel',
                  fontSize: 13,
                  color: accent,
                  letterSpacing: 4,
                ),
              ),
              const Spacer(),
              // Energy badge
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: energyColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: energyColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  energyLabel,
                  style: TextStyle(
                    fontSize: 9,
                    color: energyColor,
                    letterSpacing: 1,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Entity name
          Text(
            displayName,
            style: const TextStyle(
              fontFamily: 'Cinzel',
              fontSize: 18,
              color: Color(0xFFE2E8F0),
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            preset.name,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF9CA3AF),
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 16),
          // Narrative summary
          if (report.narrativeSummary.isNotEmpty)
            Text(
              report.narrativeSummary,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFFE2E8F0),
                height: 1.6,
                fontStyle: FontStyle.italic,
              ),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          const SizedBox(height: 16),
          // Stats
          Row(
            children: [
              _StatChip(
                icon: Icons.chat_bubble_outline,
                label: '${session.messages.length} messages',
              ),
              const SizedBox(width: 8),
              _StatChip(
                icon: Icons.timer_outlined,
                label: _formatDuration(session.duration),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'docspecter.app',
            style: TextStyle(
              fontSize: 9,
              color: Color(0xFF4B5563),
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _StatChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F1A),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: const Color(0xFF4B5563)),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF4B5563),
            ),
          ),
        ],
      ),
    );
  }
}
