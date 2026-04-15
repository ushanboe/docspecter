// Step 1: Inventory
// This file DEFINES: HomeScreen (StatefulWidget), _HomeScreenState, _AtmosphericBackground, _RadarPulseWidget, _SessionThumbnail
// This file USES:
//   - SessionArchiveService.instance.getRecentSessions(5) from session_archive_service.dart
//   - InvestigationSession from models.dart
//   - OnboardingScreen from onboarding_screen.dart
//   - ArchiveScreen from archive_screen.dart
//   - SettingsScreen from settings_screen.dart
//   - ReportScreen from report_screen.dart
//   - Timer from dart:async
//   - dart:math for sin/cos in animations

// Step 2: Connections
// HomeScreen → OnboardingScreen: BEGIN INVESTIGATION button
// HomeScreen → ArchiveScreen: history icon
// HomeScreen → SettingsScreen: settings icon
// HomeScreen → ReportScreen: session thumbnail tap (with skipGeneration: true)
// HomeScreen ← SessionArchiveService.getRecentSessions(5): loads on initState and after returning from routes

// Step 3: User Journey Trace
// User opens app → HomeScreen shows atmospheric background + SPECTER title + radar pulse + BEGIN INVESTIGATION button
// User taps BEGIN INVESTIGATION → navigates to OnboardingScreen
// User taps history icon → navigates to ArchiveScreen
// User taps settings icon → navigates to SettingsScreen
// User taps a session thumbnail → navigates to ReportScreen with skipGeneration: true
// After returning from any route → _loadRecentSessions() called to refresh

// Step 4: Layout Sanity
// Stack contains _AtmosphericBackground (fills) + Column (fills)
// Column has: header row, datetime text, Expanded(Column[radar, button]), conditional sessions container
// Sessions container has fixed height 160px with horizontal ListView — no unbounded scroll issues
// All callbacks do real work (navigate or update state)

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:docspecter/models/models.dart';
import 'package:docspecter/services/session_archive_service.dart';
import 'package:docspecter/screens/onboarding_screen.dart';
import 'package:docspecter/screens/archive_screen.dart';
import 'package:docspecter/screens/settings_screen.dart';
import 'package:docspecter/screens/report_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  List<InvestigationSession> _recentSessions = [];
  String _currentDateTime = '';
  Timer? _timer;
  late AnimationController _atmosphereController;

  @override
  void initState() {
    super.initState();
    _atmosphereController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    _updateDateTime();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (mounted) _updateDateTime();
    });
    _loadRecentSessions();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _atmosphereController.dispose();
    super.dispose();
  }

  void _updateDateTime() {
    final now = DateTime.now();
    final months = [
      'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
      'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
    ];
    final days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final dayOfWeek = days[now.weekday - 1];
    final month = months[now.month - 1];
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    setState(() {
      _currentDateTime =
          '$dayOfWeek  ${now.day} $month ${now.year}  $hour:$minute';
    });
  }

  Future<void> _loadRecentSessions() async {
    try {
      final sessions =
          await SessionArchiveService.instance.getRecentSessions(5);
      if (mounted) {
        setState(() {
          _recentSessions = sessions;
        });
      }
    } catch (_) {
      // If Hive read fails, keep _recentSessions empty
    }
  }

  Future<void> _startNewSession() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OnboardingScreen()),
    );
    _loadRecentSessions();
  }

  Future<void> _goToArchive() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ArchiveScreen()),
    );
    _loadRecentSessions();
  }

  Future<void> _goToSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
    _loadRecentSessions();
  }

  void _openReport(InvestigationSession session) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportScreen(session: session, skipGeneration: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: Stack(
          children: [
            _AtmosphericBackground(controller: _atmosphereController),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'SPECTER',
                        style: TextStyle(
                          fontFamily: 'Cinzel',
                          fontSize: 28,
                          letterSpacing: 10,
                          color: Color(0xFFE2E8F0),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.history,
                              color: Color(0xFF9CA3AF),
                            ),
                            onPressed: _goToArchive,
                            tooltip: 'Archive',
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.settings,
                              color: Color(0xFF9CA3AF),
                            ),
                            onPressed: _goToSettings,
                            tooltip: 'Settings',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    _currentDateTime,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF4B5563),
                      letterSpacing: 2,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _RadarPulseWidget(
                        isActive: false,
                        size: 180,
                        controller: _atmosphereController,
                      ),
                      const SizedBox(height: 40),
                      GestureDetector(
                        onTap: _startNewSession,
                        child: Container(
                          width: 200,
                          height: 64,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: const Color(0xFF6B21A8),
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Center(
                            child: Text(
                              'BEGIN INVESTIGATION',
                              style: TextStyle(
                                fontFamily: 'Cinzel',
                                fontSize: 13,
                                letterSpacing: 3,
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_recentSessions.isNotEmpty)
                  SizedBox(
                    height: 160,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
                          child: Text(
                            'RECENT INVESTIGATIONS',
                            style: TextStyle(
                              fontSize: 10,
                              letterSpacing: 3,
                              color: Color(0xFF4B5563),
                            ),
                          ),
                        ),
                        Expanded(
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 24),
                            itemCount: _recentSessions.length,
                            itemBuilder: (ctx, i) => _SessionThumbnail(
                              session: _recentSessions[i],
                              onTap: () => _openReport(_recentSessions[i]),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Atmospheric Background ───────────────────────────────────────────────────

class _AtmosphericBackground extends StatelessWidget {
  final AnimationController controller;

  const _AtmosphericBackground({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return CustomPaint(
          painter: _AtmosphericPainter(progress: controller.value),
          size: Size.infinite,
        );
      },
    );
  }
}

class _AtmosphericPainter extends CustomPainter {
  final double progress;

  _AtmosphericPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    // Draw drifting fog-like circles
    final fogPositions = [
      Offset(size.width * 0.2, size.height * 0.3),
      Offset(size.width * 0.7, size.height * 0.6),
      Offset(size.width * 0.5, size.height * 0.8),
    ];

    for (var i = 0; i < fogPositions.length; i++) {
      final phase = (progress + i * 0.33) % 1.0;
      final dx = math.sin(phase * 2 * math.pi) * 30;
      final dy = math.cos(phase * 2 * math.pi) * 20;
      final center = fogPositions[i].translate(dx, dy);
      final radius = 120.0 + math.sin(phase * math.pi) * 30;

      paint.shader = RadialGradient(
        colors: [
          const Color(0xFF6B21A8).withValues(alpha: 0.04),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

      canvas.drawCircle(center, radius, paint);
    }

    // Subtle scan line effect
    final linePaint = Paint()
      ..color = const Color(0xFF6B21A8).withValues(alpha: 0.02)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final scanY = (progress * size.height * 1.5) % (size.height + 100) - 50;
    canvas.drawLine(
      Offset(0, scanY),
      Offset(size.width, scanY),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(_AtmosphericPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

// ─── Radar Pulse Widget ───────────────────────────────────────────────────────

class _RadarPulseWidget extends StatelessWidget {
  final bool isActive;
  final double size;
  final AnimationController controller;

  const _RadarPulseWidget({
    required this.isActive,
    required this.size,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RadarPainter(
              progress: controller.value,
              isActive: isActive,
            ),
          ),
        );
      },
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double progress;
  final bool isActive;

  _RadarPainter({required this.progress, required this.isActive});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;
    final baseColor =
        isActive ? const Color(0xFF9333EA) : const Color(0xFF3B1E6B);

    // Draw concentric rings
    final ringPaint = Paint()
      ..color = baseColor.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(center, maxRadius * (i / 4), ringPaint);
    }

    // Draw crosshair lines
    final linePaint = Paint()
      ..color = baseColor.withValues(alpha: 0.25)
      ..strokeWidth = 1.0;

    canvas.drawLine(
      Offset(center.dx, center.dy - maxRadius),
      Offset(center.dx, center.dy + maxRadius),
      linePaint,
    );
    canvas.drawLine(
      Offset(center.dx - maxRadius, center.dy),
      Offset(center.dx + maxRadius, center.dy),
      linePaint,
    );

    // Draw rotating sweep line
    final sweepAngle = progress * 2 * math.pi;
    final sweepEnd = Offset(
      center.dx + maxRadius * math.cos(sweepAngle - math.pi / 2),
      center.dy + maxRadius * math.sin(sweepAngle - math.pi / 2),
    );

    final sweepPaint = Paint()
      ..color = baseColor.withValues(alpha: isActive ? 0.8 : 0.4)
      ..strokeWidth = 1.5;

    canvas.drawLine(center, sweepEnd, sweepPaint);

    // Draw sweep trail (gradient arc)
    final trailPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = SweepGradient(
        startAngle: sweepAngle - math.pi / 2 - 1.0,
        endAngle: sweepAngle - math.pi / 2,
        colors: [
          Colors.transparent,
          baseColor.withValues(alpha: isActive ? 0.15 : 0.07),
        ],
        transform: GradientRotation(sweepAngle - math.pi / 2 - 1.0),
      ).createShader(Rect.fromCircle(center: center, radius: maxRadius));

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: maxRadius),
      sweepAngle - math.pi / 2 - 1.0,
      1.0,
      true,
      trailPaint,
    );

    // Center dot
    final dotPaint = Paint()
      ..color = baseColor.withValues(alpha: 0.8)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 3, dotPaint);

    // Pulse rings when active
    if (!isActive) {
      final pulseRadius = maxRadius * 0.15 * (1 + math.sin(progress * 2 * math.pi) * 0.3);
      final pulsePaint = Paint()
        ..color = baseColor.withValues(alpha: 0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(center, pulseRadius, pulsePaint);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isActive != isActive;
}

// ─── Session Thumbnail ────────────────────────────────────────────────────────

class _SessionThumbnail extends StatelessWidget {
  final InvestigationSession session;
  final VoidCallback onTap;

  const _SessionThumbnail({
    required this.session,
    required this.onTap,
  });

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    return '${minutes}m ${seconds}s';
  }

  String _formatDate(DateTime dt) {
    final months = [
      'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
      'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final accentColor = session.config.preset.accentColor;
    final entityName = session.config.personalization.entityName;
    final presetName = session.config.preset.name;
    final messageCount = session.messages.length;
    final duration = session.duration;
    final hasReport = session.report != null;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 130,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F0F1A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.4),
            width: 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    session.config.preset.icon,
                    size: 16,
                    color: accentColor,
                  ),
                  if (hasReport)
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                entityName.isNotEmpty ? entityName : 'Unknown',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFE2E8F0),
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                presetName,
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFF6B7280),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const Spacer(),
              Text(
                _formatDate(session.config.startedAt),
                style: const TextStyle(
                  fontSize: 9,
                  color: Color(0xFF4B5563),
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${_formatDuration(duration)}  ·  $messageCount msg',
                style: const TextStyle(
                  fontSize: 9,
                  color: Color(0xFF4B5563),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}