import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:docspecter/models/models.dart';

// ─── Color Constants ──────────────────────────────────────────────────────────

const _kSurface = Color(0xFF0F0F1A);
const _kBackground = Color(0xFF0A0A0F);
const _kOnSurface = Color(0xFFE2E8F0);
const _kOnSurfaceMuted = Color(0xFF9CA3AF);
const _kOnSurfaceDim = Color(0xFF4B5563);
const _kBorder = Color(0xFF1F2937);
const _kPrimary = Color(0xFF6B21A8);

// ─── Duration Formatter ───────────────────────────────────────────────────────

String _formatDuration(Duration d) {
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  final hours = d.inHours;
  if (hours > 0) {
    return '${hours}h ${minutes}m';
  }
  return '${minutes}:${seconds}';
}

String _formatTimestamp(DateTime dt) {
  final now = DateTime.now();
  final diff = now.difference(dt);
  if (diff.inDays == 0) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return 'Today $h:$m';
  } else if (diff.inDays == 1) {
    return 'Yesterday';
  } else if (diff.inDays < 7) {
    return '${diff.inDays}d ago';
  } else {
    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

// ─── RadarPulseWidget ─────────────────────────────────────────────────────────

class RadarPulseWidget extends StatefulWidget {
  final double sensorLevel;
  final bool isActive;
  final Color? accentColor;
  final double size;

  const RadarPulseWidget({
    super.key,
    required this.sensorLevel,
    required this.isActive,
    this.accentColor,
    this.size = 280,
  });

  @override
  State<RadarPulseWidget> createState() => _RadarPulseWidgetState();
}

class _RadarPulseWidgetState extends State<RadarPulseWidget>
    with TickerProviderStateMixin {
  late AnimationController _rotationController;
  late AnimationController _pulseController;
  late AnimationController _rippleController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _rippleAnimation;

  @override
  void initState() {
    super.initState();

    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _rippleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _rippleController, curve: Curves.easeOut),
    );

    if (widget.isActive) {
      _rotationController.repeat();
      _pulseController.repeat(reverse: true);
      _rippleController.repeat();
    }
  }

  @override
  void didUpdateWidget(RadarPulseWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _rotationController.repeat();
      _pulseController.repeat(reverse: true);
      _rippleController.repeat();
    } else if (!widget.isActive && oldWidget.isActive) {
      _rotationController.stop();
      _pulseController.stop();
      _rippleController.stop();
    }
    if (widget.isActive) {
      final speedFactor = 1.0 + widget.sensorLevel * 2.0;
      _pulseController.duration =
          Duration(milliseconds: (1200 / speedFactor).round());
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    }
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _pulseController.dispose();
    _rippleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accentColor ?? _kPrimary;
    return AnimatedBuilder(
      animation: Listenable.merge(
          [_rotationController, _pulseAnimation, _rippleAnimation]),
      builder: (context, child) {
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: CustomPaint(
            painter: _RadarPainter(
              sensorLevel: widget.sensorLevel,
              isActive: widget.isActive,
              rotationAngle: _rotationController.value * 2 * math.pi,
              pulseScale: _pulseAnimation.value,
              rippleProgress: _rippleAnimation.value,
              accentColor: accent,
            ),
          ),
        );
      },
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double sensorLevel;
  final bool isActive;
  final double rotationAngle;
  final double pulseScale;
  final double rippleProgress;
  final Color accentColor;

  _RadarPainter({
    required this.sensorLevel,
    required this.isActive,
    required this.rotationAngle,
    required this.pulseScale,
    required this.rippleProgress,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.width / 2;

    // Draw concentric rings
    for (int i = 1; i <= 4; i++) {
      final ringRadius = maxRadius * (i / 4);
      final ringOpacity = isActive ? 0.15 + sensorLevel * 0.25 : 0.08;
      final ringPaint = Paint()
        ..color = accentColor.withValues(alpha: ringOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(center, ringRadius * pulseScale, ringPaint);
    }

    // Draw crosshair lines
    final linePaint = Paint()
      ..color = accentColor.withValues(alpha: isActive ? 0.2 : 0.1)
      ..strokeWidth = 0.8;
    canvas.drawLine(Offset(center.dx - maxRadius, center.dy),
        Offset(center.dx + maxRadius, center.dy), linePaint);
    canvas.drawLine(Offset(center.dx, center.dy - maxRadius),
        Offset(center.dx, center.dy + maxRadius), linePaint);

    if (isActive) {
      // Draw rotating sweep arc
      final sweepPaint = Paint()
        ..shader = SweepGradient(
          colors: [
            accentColor.withValues(alpha: 0.0),
            accentColor.withValues(alpha: 0.4 + sensorLevel * 0.4),
          ],
          startAngle: 0,
          endAngle: math.pi / 2,
          transform: GradientRotation(rotationAngle),
        ).createShader(Rect.fromCircle(center: center, radius: maxRadius))
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(rotationAngle);
      canvas.translate(-center.dx, -center.dy);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: maxRadius * pulseScale),
        0,
        math.pi / 2,
        true,
        sweepPaint,
      );
      canvas.restore();

      // Draw sweep line
      final sweepLinePaint = Paint()
        ..color = accentColor.withValues(alpha: 0.7 + sensorLevel * 0.3)
        ..strokeWidth = 1.5;
      final sweepEnd = Offset(
        center.dx + math.cos(rotationAngle) * maxRadius * pulseScale,
        center.dy + math.sin(rotationAngle) * maxRadius * pulseScale,
      );
      canvas.drawLine(center, sweepEnd, sweepLinePaint);

      // Draw ripple ring when sensor level is high
      if (sensorLevel > 0.3) {
        final rippleRadius = maxRadius * rippleProgress;
        final rippleOpacity = (1.0 - rippleProgress) * sensorLevel * 0.6;
        final ripplePaint = Paint()
          ..color = accentColor.withValues(alpha: rippleOpacity)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
        canvas.drawCircle(center, rippleRadius, ripplePaint);
      }

      // Draw blip dots at sensor-level-dependent positions
      if (sensorLevel > 0.5) {
        final blipPaint = Paint()
          ..color = accentColor.withValues(alpha: 0.9)
          ..style = PaintingStyle.fill;
        final rng = math.Random(42);
        for (int i = 0; i < 3; i++) {
          final angle = rng.nextDouble() * 2 * math.pi;
          final dist = maxRadius * (0.3 + rng.nextDouble() * 0.6);
          final blipCenter = Offset(
            center.dx + math.cos(angle) * dist,
            center.dy + math.sin(angle) * dist,
          );
          canvas.drawCircle(blipCenter, 3.0 * sensorLevel, blipPaint);
        }
      }
    }

    // Draw center dot
    final centerPaint = Paint()
      ..color = accentColor.withValues(alpha: isActive ? 0.9 : 0.4)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, isActive ? 4.0 * pulseScale : 3.0, centerPaint);

    // Draw center ring
    final centerRingPaint = Paint()
      ..color = accentColor.withValues(alpha: isActive ? 0.5 : 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(
        center, isActive ? 8.0 * pulseScale : 7.0, centerRingPaint);
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) =>
      oldDelegate.sensorLevel != sensorLevel ||
      oldDelegate.isActive != isActive ||
      oldDelegate.rotationAngle != rotationAngle ||
      oldDelegate.pulseScale != pulseScale ||
      oldDelegate.rippleProgress != rippleProgress;
}

// ─── AtmosphericBackground ────────────────────────────────────────────────────

class AtmosphericBackground extends StatefulWidget {
  final AtmospherePreset? preset;
  final Widget child;

  const AtmosphericBackground({
    super.key,
    this.preset,
    required this.child,
  });

  @override
  State<AtmosphericBackground> createState() => _AtmosphericBackgroundState();
}

class _AtmosphericBackgroundState extends State<AtmosphericBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _particleController;
  late List<_Particle> _particles;
  final math.Random _rng = math.Random();

  @override
  void initState() {
    super.initState();
    _particleController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    _particles = List.generate(30, (_) => _Particle.random(_rng));
  }

  @override
  void dispose() {
    _particleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.preset?.accentColor ?? _kPrimary;
    final bg = widget.preset?.backgroundColor ?? _kBackground;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Base gradient background
        Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.0, -0.3),
              radius: 1.2,
              colors: [
                accent.withValues(alpha: 0.12),
                bg,
              ],
            ),
          ),
        ),
        // Animated particle layer
        AnimatedBuilder(
          animation: _particleController,
          builder: (context, _) {
            return CustomPaint(
              painter: _ParticlePainter(
                particles: _particles,
                progress: _particleController.value,
                accentColor: accent,
              ),
            );
          },
        ),
        // Vignette overlay
        Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.center,
              radius: 1.0,
              colors: [
                Colors.transparent,
                bg.withValues(alpha: 0.6),
              ],
            ),
          ),
        ),
        // Content
        widget.child,
      ],
    );
  }
}

class _Particle {
  double x;
  double y;
  double speed;
  double size;
  double opacity;
  double phase;

  _Particle({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
    required this.opacity,
    required this.phase,
  });

  factory _Particle.random(math.Random rng) {
    return _Particle(
      x: rng.nextDouble(),
      y: rng.nextDouble(),
      speed: 0.02 + rng.nextDouble() * 0.06,
      size: 1.0 + rng.nextDouble() * 2.5,
      opacity: 0.1 + rng.nextDouble() * 0.4,
      phase: rng.nextDouble(),
    );
  }
}

class _ParticlePainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;
  final Color accentColor;

  _ParticlePainter({
    required this.particles,
    required this.progress,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final t = (progress + p.phase) % 1.0;
      final yPos = (p.y + t * p.speed) % 1.0;
      final flicker = 0.5 + 0.5 * math.sin((t + p.phase) * math.pi * 6);
      final alpha = p.opacity * flicker;

      final paint = Paint()
        ..color = accentColor.withValues(alpha: alpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.fill;

      canvas.drawCircle(
        Offset(p.x * size.width, yPos * size.height),
        p.size,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

// ─── SessionThumbnail ─────────────────────────────────────────────────────────

class SessionThumbnail extends StatelessWidget {
  final InvestigationSession session;
  final VoidCallback? onTap;

  const SessionThumbnail({
    super.key,
    required this.session,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final preset = session.config.preset;
    final accent = preset.accentColor;
    final entityName = session.config.personalization.entityName;
    final displayName = entityName.isNotEmpty ? entityName : preset.name;
    final msgCount = session.messages.length;
    final duration = _formatDuration(session.duration);
    final timestamp = _formatTimestamp(session.endedAt);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: _kSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Accent header
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(preset.icon, color: accent, size: 20),
                  const SizedBox(height: 8),
                  Text(
                    displayName,
                    style: const TextStyle(
                      fontSize: 13,
                      color: _kOnSurface,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timestamp,
                    style: const TextStyle(
                      fontSize: 10,
                      color: _kOnSurfaceMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.chat_bubble_outline,
                          size: 10, color: _kOnSurfaceDim),
                      const SizedBox(width: 3),
                      Text(
                        '$msgCount',
                        style: const TextStyle(
                          fontSize: 10,
                          color: _kOnSurfaceDim,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(Icons.timer_outlined,
                          size: 10, color: _kOnSurfaceDim),
                      const SizedBox(width: 3),
                      Text(
                        duration,
                        style: const TextStyle(
                          fontSize: 10,
                          color: _kOnSurfaceDim,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── ArchiveListItem ──────────────────────────────────────────────────────────

class ArchiveListItem extends StatelessWidget {
  final InvestigationSession session;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const ArchiveListItem({
    super.key,
    required this.session,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final preset = session.config.preset;
    final accent = preset.accentColor;
    final entityName = session.config.personalization.entityName;
    final displayName = entityName.isNotEmpty ? entityName : preset.name;
    final msgCount = session.messages.length;
    final duration = _formatDuration(session.duration);
    final timestamp = _formatTimestamp(session.endedAt);
    final report = session.report;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: _kSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _kBorder),
        ),
        child: Row(
          children: [
            // Accent bar
            Container(
              width: 4,
              height: 80,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(10),
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Icon
            Icon(preset.icon, color: accent, size: 24),
            const SizedBox(width: 12),
            // Info
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: const TextStyle(
                        fontSize: 14,
                        color: _kOnSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      timestamp,
                      style: const TextStyle(
                        fontSize: 11,
                        color: _kOnSurfaceMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          '$msgCount messages · $duration',
                          style: const TextStyle(
                            fontSize: 11,
                            color: _kOnSurfaceDim,
                          ),
                        ),
                        if (report != null) ...[
                          const SizedBox(width: 8),
                          EnergyReadingBadge(
                            reading: report.energyReading,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Delete button
            if (onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete_outline,
                    size: 18, color: _kOnSurfaceDim),
                onPressed: onDelete,
                tooltip: 'Delete session',
              ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

// ─── EnergyReadingBadge ───────────────────────────────────────────────────────

class EnergyReadingBadge extends StatelessWidget {
  final EnergyReading reading;
  final bool compact;

  const EnergyReadingBadge({
    super.key,
    required this.reading,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = reading.color;
    final label = reading.label.toUpperCase();

    if (compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withValues(alpha: 0.4)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 8,
            color: color,
            letterSpacing: 1,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return Container(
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
    );
  }
}

// ─── SignificantMomentCard ────────────────────────────────────────────────────

class SignificantMomentCard extends StatelessWidget {
  final SignificantMoment moment;

  const SignificantMomentCard({
    super.key,
    required this.moment,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _kPrimary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.star_outline,
                size: 14,
                color: _kPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                _formatTimestamp(moment.timestamp),
                style: const TextStyle(
                  fontSize: 10,
                  color: _kOnSurfaceDim,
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
              color: _kOnSurface,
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
                color: _kOnSurfaceMuted,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── TranscriptEntry ──────────────────────────────────────────────────────────

class TranscriptEntry extends StatelessWidget {
  final SessionMessage message;

  const TranscriptEntry({
    super.key,
    required this.message,
  });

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
              color: _kOnSurfaceDim,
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
          // Label
          SizedBox(
            width: 80,
            child: Text(
              isUser ? 'YOU' : 'ENTITY',
              style: TextStyle(
                fontSize: 9,
                color: isUser ? _kOnSurfaceDim : _kPrimary,
                letterSpacing: 2,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.content,
                  style: TextStyle(
                    fontSize: 13,
                    color: isUser ? _kOnSurfaceMuted : _kOnSurface,
                    height: 1.5,
                    fontStyle: isUser ? FontStyle.normal : FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      _formatTimestamp(message.timestamp),
                      style: const TextStyle(
                        fontSize: 9,
                        color: _kOnSurfaceDim,
                      ),
                    ),
                    if (message.isSignificant) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.star,
                        size: 9,
                        color: _kPrimary,
                      ),
                    ],
                    if (message.sensorLevel > 0.3) ...[
                      const SizedBox(width: 6),
                      Text(
                        'EMF ${(message.sensorLevel * 100).toStringAsFixed(0)}%',
                        style: const TextStyle(
                          fontSize: 9,
                          color: _kOnSurfaceDim,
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

// ─── ShareCard ────────────────────────────────────────────────────────────────

class ShareCard extends StatelessWidget {
  final InvestigationReport report;
  final InvestigationSession session;

  const ShareCard({
    super.key,
    required this.report,
    required this.session,
  });

  @override
  Widget build(BuildContext context) {
    final preset = session.config.preset;
    final accent = preset.accentColor;
    final entityName = session.config.personalization.entityName;
    final displayName = entityName.isNotEmpty ? entityName : preset.name;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _kBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.08),
            _kBackground,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            children: [
              Icon(preset.icon, color: accent, size: 20),
              const SizedBox(width: 8),
              Text(
                'SPECTER',
                style: GoogleFonts.cinzel(
                  fontSize: 14,
                  color: accent,
                  letterSpacing: 4,
                ),
              ),
              const Spacer(),
              EnergyReadingBadge(reading: report.energyReading, compact: true),
            ],
          ),
          const SizedBox(height: 16),
          // Entity name
          Text(
            displayName,
            style: GoogleFonts.cinzel(
              fontSize: 18,
              color: _kOnSurface,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            preset.name,
            style: const TextStyle(
              fontSize: 11,
              color: _kOnSurfaceMuted,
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
                color: _kOnSurface,
                height: 1.6,
                fontStyle: FontStyle.italic,
              ),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          const SizedBox(height: 16),
          // Stats row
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
          // Footer
          const Text(
            'docspecter.app',
            style: TextStyle(
              fontSize: 9,
              color: _kOnSurfaceDim,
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
        color: _kSurface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _kBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: _kOnSurfaceDim),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: _kOnSurfaceDim,
            ),
          ),
        ],
      ),
    );
  }
}
