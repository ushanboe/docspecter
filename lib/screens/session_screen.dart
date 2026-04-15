import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:docspecter/models/models.dart';
import 'package:docspecter/services/ai_chat_service.dart';
import 'package:docspecter/services/sensor_service.dart';
import 'package:docspecter/services/audio_service.dart';
import 'package:docspecter/services/speech_service.dart';
import 'package:docspecter/screens/report_screen.dart';

class SessionScreen extends StatefulWidget {
  final SessionConfig config;

  const SessionScreen({super.key, required this.config});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen>
    with TickerProviderStateMixin {
  late SessionConfig _config;

  final List<SessionMessage> _messages = [];
  String _latestResponse = '';
  bool _isGenerating = false;
  bool _isListening = false;
  bool _spontaneousMode = true;
  double _sensorLevel = 0.0;
  MagnetometerEvent? _magnetometerReading;
  AccelerometerEvent? _accelerometerReading;
  double _micLevel = 0.0;
  Duration _elapsed = Duration.zero;
  Timer? _sessionTimer;
  Timer? _spontaneousTimer;
  Timer? _anomalyResetTimer;
  final List<StreamSubscription> _sensorSubscriptions = [];
  late final String _sessionId;
  bool _anomalyDetected = false;
  String _transcribedText = '';
  int _retryCount = 0;

  late AnimationController _radarController;

  @override
  void initState() {
    super.initState();
    _config = widget.config;
    _sessionId = DateTime.now().millisecondsSinceEpoch.toString();

    _radarController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    _startSessionTimer();
    _startSensors();
    _startAudio();
    _initAiService();

    if (_spontaneousMode) {
      _startSpontaneousTimer();
    }
  }

  void _initAiService() {
    // Initialize AI service — fire and forget
    AiChatService.instance.initialize();
  }

  void _startSessionTimer() {
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _elapsed += const Duration(seconds: 1);
        });
      }
    });
  }

  void _startSensors() {
    SensorService.instance.startSensors(
      onReading: (level) {
        if (!mounted) return;
        setState(() {
          _sensorLevel = level;
        });
      },
      onMagnetometer: (event) {
        if (!mounted) return;
        setState(() {
          _magnetometerReading = event;
        });
      },
      onAccelerometer: (event) {
        if (!mounted) return;
        setState(() {
          _accelerometerReading = event;
        });
      },
      onAnomaly: _onAnomalyDetected,
    );

    // Start mic monitoring separately
    SensorService.instance.startMicMonitoring(
      onMicLevel: (level) {
        if (!mounted) return;
        setState(() {
          _micLevel = level;
        });
      },
    );
  }

  void _onAnomalyDetected(double spikeLevel) {
    if (!mounted) return;
    setState(() {
      _anomalyDetected = true;
      _sensorLevel = spikeLevel.clamp(0.6, 1.0);
    });

    AudioService.instance.playAnomalyStinger();

    _anomalyResetTimer?.cancel();
    _anomalyResetTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _anomalyDetected = false;
        });
      }
    });

    // Trigger AI response with anomaly context if not already generating
    if (!_isGenerating && _spontaneousMode) {
      _generateAiResponse(
          userText: null, anomalyContext: 'A sensor anomaly was detected.');
    }
  }

  void _startAudio() {
    AudioService.instance.playAmbient(
      _config.preset.audioTrack,
      _config.audioVolume,
    );
  }

  void _startSpontaneousTimer() {
    _spontaneousTimer?.cancel();
    final intervalSeconds =
        (120 - (_config.responseFrequency * 100)).clamp(20, 120).toInt();
    _spontaneousTimer =
        Timer.periodic(Duration(seconds: intervalSeconds), (_) {
      if (mounted && _spontaneousMode && !_isGenerating) {
        _generateAiResponse(userText: null);
      }
    });
  }

  Future<void> _generateAiResponse(
      {required String? userText, String? anomalyContext}) async {
    if (_isGenerating) return;

    if (mounted) {
      setState(() {
        _isGenerating = true;
      });
    }

    try {
      final response = await AiChatService.instance.generateSpiritResponse(
        _config.personalization,
        _messages,
        userText,
        _config.preset,
        anomalyContext: anomalyContext,
      );

      if (!mounted) return;

      final spiritMessage = SessionMessage(
        id: '${DateTime.now().millisecondsSinceEpoch}_spirit',
        type: MessageType.spirit,
        content: response,
        timestamp: DateTime.now(),
        sensorLevel: _sensorLevel,
        isSignificant: _sensorLevel > 0.6 || _anomalyDetected,
      );

      setState(() {
        _messages.add(spiritMessage);
        _latestResponse = response;
        _isGenerating = false;
        _retryCount = 0;
      });
    } catch (e) {
      if (!mounted) return;

      if (_retryCount < 1) {
        _retryCount++;
        setState(() {
          _isGenerating = false;
        });
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) {
          await _generateAiResponse(
              userText: userText, anomalyContext: anomalyContext);
        }
      } else {
        _retryCount = 0;
        setState(() {
          _isGenerating = false;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'The signal was lost...',
                style: TextStyle(color: Colors.white),
              ),
              backgroundColor: Color(0xFF1F2937),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }

  void _toggleVoiceInput() {
    if (_isListening) {
      SpeechService.instance.stopListening();
      setState(() {
        _isListening = false;
        _transcribedText = '';
      });
    } else {
      SpeechService.instance.startListening(
        onResult: _onSpeechResult,
        onPartial: (partial) {
          if (mounted) {
            setState(() {
              _transcribedText = partial;
            });
          }
        },
      );
      setState(() {
        _isListening = true;
      });
    }
  }

  void _onSpeechResult(String result) {
    if (!mounted) return;
    setState(() {
      _isListening = false;
      _transcribedText = '';
    });

    if (result.trim().isEmpty) return;

    final userMessage = SessionMessage(
      id: '${DateTime.now().millisecondsSinceEpoch}_user',
      type: MessageType.user,
      content: result.trim(),
      timestamp: DateTime.now(),
      sensorLevel: _sensorLevel,
      isSignificant: false,
    );

    setState(() {
      _messages.add(userMessage);
    });

    _generateAiResponse(userText: result.trim());
  }

  void _submitTextQuestion(String text) {
    if (text.trim().isEmpty) return;

    final userMessage = SessionMessage(
      id: '${DateTime.now().millisecondsSinceEpoch}_user',
      type: MessageType.user,
      content: text.trim(),
      timestamp: DateTime.now(),
      sensorLevel: _sensorLevel,
      isSignificant: false,
    );

    setState(() {
      _messages.add(userMessage);
    });

    _generateAiResponse(userText: text.trim());
  }

  void _toggleSpontaneousMode() {
    setState(() {
      _spontaneousMode = !_spontaneousMode;
    });

    if (_spontaneousMode) {
      _startSpontaneousTimer();
    } else {
      _spontaneousTimer?.cancel();
      _spontaneousTimer = null;
    }
  }

  void _confirmEndSession() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'END SESSION',
          style: GoogleFonts.cinzel(
            color: const Color(0xFFE2E8F0),
            fontSize: 16,
            letterSpacing: 2.0,
          ),
        ),
        content: const Text(
          'Close this investigation and generate your report?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'CONTINUE',
              style: TextStyle(color: Color(0xFF9CA3AF)),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _endSession();
            },
            child: const Text(
              'END',
              style: TextStyle(color: Color(0xFFEF4444)),
            ),
          ),
        ],
      ),
    );
  }

  void _endSession() {
    _sessionTimer?.cancel();
    _spontaneousTimer?.cancel();
    _anomalyResetTimer?.cancel();

    for (final sub in _sensorSubscriptions) {
      sub.cancel();
    }
    SensorService.instance.stopSensors();
    SensorService.instance.stopMicMonitoring();
    SpeechService.instance.stopListening();
    AudioService.instance.stopAmbient();

    final session = InvestigationSession(
      id: _sessionId,
      config: _config,
      messages: List.from(_messages),
      endedAt: DateTime.now(),
    );

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ReportScreen(
          session: session,
          skipGeneration: false,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _spontaneousTimer?.cancel();
    _anomalyResetTimer?.cancel();
    _radarController.dispose();

    for (final sub in _sensorSubscriptions) {
      sub.cancel();
    }
    SensorService.instance.stopSensors();
    SensorService.instance.stopMicMonitoring();
    super.dispose();
  }

  // Suppress unused field warnings — these are read by sensor callbacks
  // and stored for potential future use in sensor display widgets.
  void _touchSensorFields() {
    // ignore: unused_local_variable
    final _ = _magnetometerReading;
    // ignore: unused_local_variable
    final __ = _accelerometerReading;
  }

  Color get _currentAtmosphereColor => _config.preset.backgroundColor;

  @override
  Widget build(BuildContext context) {
    _touchSensorFields();
    return Scaffold(
      backgroundColor: _currentAtmosphereColor,
      body: SafeArea(
        child: Stack(
          children: [
            _AtmosphericBackground(preset: _config.preset),
            Column(
              children: [
                _SessionHeader(
                  elapsed: _elapsed,
                  onEnd: _confirmEndSession,
                  presetName: _config.preset.name,
                  spontaneousMode: _spontaneousMode,
                  onToggleSpontaneous: _toggleSpontaneousMode,
                ),
                Expanded(
                  child: Stack(
                    children: [
                      // Radar centered
                      Center(
                        child: _RadarPulseWidget(
                          isActive: true,
                          sensorLevel: _sensorLevel,
                          size: 220,
                          color: _config.preset.accentColor,
                          radarController: _radarController,
                          isGenerating: _isGenerating,
                          anomalyDetected: _anomalyDetected,
                        ),
                      ),
                      // Response overlay
                      _ResponseOverlay(
                        messages: _messages,
                        latestResponse: _latestResponse,
                        isGenerating: _isGenerating,
                        accentColor: _config.preset.accentColor,
                        transcribedText: _transcribedText,
                      ),
                      // Sensor display in corners
                      Positioned(
                        top: 12,
                        left: 12,
                        child: _SensorDisplay(
                          sensorLevel: _sensorLevel,
                          micLevel: _micLevel,
                          anomalyDetected: _anomalyDetected,
                          accentColor: _config.preset.accentColor,
                        ),
                      ),
                    ],
                  ),
                ),
                _SessionInputBar(
                  isListening: _isListening,
                  isGenerating: _isGenerating,
                  transcribedText: _transcribedText,
                  accentColor: _config.preset.accentColor,
                  onToggleVoice: _toggleVoiceInput,
                  onSubmitText: _submitTextQuestion,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── _AtmosphericBackground ───────────────────────────────────────────────────

class _AtmosphericBackground extends StatelessWidget {
  final AtmospherePreset preset;

  const _AtmosphericBackground({required this.preset});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0.0, -0.3),
          radius: 1.2,
          colors: [
            preset.accentColor.withValues(alpha: 0.08),
            preset.backgroundColor,
          ],
        ),
      ),
    );
  }
}

// ─── _SessionHeader ───────────────────────────────────────────────────────────

class _SessionHeader extends StatelessWidget {
  final Duration elapsed;
  final VoidCallback onEnd;
  final String presetName;
  final bool spontaneousMode;
  final VoidCallback onToggleSpontaneous;

  const _SessionHeader({
    required this.elapsed,
    required this.onEnd,
    required this.presetName,
    required this.spontaneousMode,
    required this.onToggleSpontaneous,
  });

  String _formatElapsed(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (d.inHours > 0) return '$h:$m:$s';
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          // Timer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF1F2937),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              _formatElapsed(elapsed),
              style: const TextStyle(
                fontFamily: 'Cinzel',
                fontSize: 13,
                color: Color(0xFF9CA3AF),
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Preset name
          Expanded(
            child: Text(
              presetName.toUpperCase(),
              style: const TextStyle(
                fontSize: 10,
                color: Color(0xFF4B5563),
                letterSpacing: 2,
              ),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
          // Spontaneous toggle
          IconButton(
            icon: Icon(
              spontaneousMode
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 18,
              color: spontaneousMode
                  ? const Color(0xFF6B21A8)
                  : const Color(0xFF4B5563),
            ),
            onPressed: onToggleSpontaneous,
            tooltip:
                spontaneousMode ? 'Spontaneous ON' : 'Spontaneous OFF',
            padding: EdgeInsets.zero,
            constraints:
                const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          // End button
          TextButton(
            onPressed: onEnd,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFEF4444),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            ),
            child: const Text(
              'END',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── _RadarPulseWidget ────────────────────────────────────────────────────────

class _RadarPulseWidget extends StatelessWidget {
  final bool isActive;
  final double sensorLevel;
  final double size;
  final Color color;
  final AnimationController radarController;
  final bool isGenerating;
  final bool anomalyDetected;

  const _RadarPulseWidget({
    required this.isActive,
    required this.sensorLevel,
    required this.size,
    required this.color,
    required this.radarController,
    required this.isGenerating,
    required this.anomalyDetected,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: radarController,
      builder: (context, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RadarPainter(
              sensorLevel: sensorLevel,
              isActive: isActive,
              rotationAngle: radarController.value * 2 * math.pi,
              accentColor: color,
              isGenerating: isGenerating,
              anomalyDetected: anomalyDetected,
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
  final Color accentColor;
  final bool isGenerating;
  final bool anomalyDetected;

  _RadarPainter({
    required this.sensorLevel,
    required this.isActive,
    required this.rotationAngle,
    required this.accentColor,
    required this.isGenerating,
    required this.anomalyDetected,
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
      canvas.drawCircle(center, ringRadius, ringPaint);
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
      // Draw rotating sweep line
      final sweepLinePaint = Paint()
        ..color = accentColor.withValues(
            alpha: anomalyDetected ? 0.9 : 0.6 + sensorLevel * 0.3)
        ..strokeWidth = 1.5;
      final sweepEnd = Offset(
        center.dx + math.cos(rotationAngle) * maxRadius,
        center.dy + math.sin(rotationAngle) * maxRadius,
      );
      canvas.drawLine(center, sweepEnd, sweepLinePaint);

      // Generating pulse ring
      if (isGenerating) {
        final pulsePaint = Paint()
          ..color = accentColor.withValues(alpha: 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
        canvas.drawCircle(center, maxRadius * 0.7, pulsePaint);
      }

      // Anomaly blip dots
      if (sensorLevel > 0.5 || anomalyDetected) {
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
          canvas.drawCircle(
              blipCenter, 3.0 * sensorLevel.clamp(0.3, 1.0), blipPaint);
        }
      }
    }

    // Center dot
    final centerPaint = Paint()
      ..color = accentColor.withValues(alpha: isActive ? 0.9 : 0.4)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, isActive ? 4.0 : 3.0, centerPaint);
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) =>
      oldDelegate.sensorLevel != sensorLevel ||
      oldDelegate.rotationAngle != rotationAngle ||
      oldDelegate.isGenerating != isGenerating ||
      oldDelegate.anomalyDetected != anomalyDetected;
}

// ─── _ResponseOverlay ─────────────────────────────────────────────────────────

class _ResponseOverlay extends StatefulWidget {
  final List<SessionMessage> messages;
  final String latestResponse;
  final bool isGenerating;
  final Color accentColor;
  final String transcribedText;

  const _ResponseOverlay({
    required this.messages,
    required this.latestResponse,
    required this.isGenerating,
    required this.accentColor,
    required this.transcribedText,
  });

  @override
  State<_ResponseOverlay> createState() => _ResponseOverlayState();
}

class _ResponseOverlayState extends State<_ResponseOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeIn,
    );
  }

  @override
  void didUpdateWidget(_ResponseOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.latestResponse != oldWidget.latestResponse &&
        widget.latestResponse.isNotEmpty) {
      _fadeController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  String _extractDisplayText(String raw) {
    try {
      final json = raw.trim();
      if (json.startsWith('{')) {
        final decoded = json.contains('"response"')
            ? _parseJsonResponse(json)
            : raw;
        return decoded;
      }
    } catch (_) {}
    return raw;
  }

  String _parseJsonResponse(String json) {
    try {
      final responseMatch =
          RegExp(r'"response"\s*:\s*"((?:[^"\\]|\\.)*)"').firstMatch(json);
      if (responseMatch != null) {
        return responseMatch.group(1)?.replaceAll(r'\"', '"') ?? json;
      }
    } catch (_) {}
    return json;
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: Container(
        constraints: const BoxConstraints(maxHeight: 200),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              Colors.black.withValues(alpha: 0.7),
              Colors.transparent,
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (widget.transcribedText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  widget.transcribedText,
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.accentColor.withValues(alpha: 0.7),
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (widget.isGenerating)
              _GeneratingEllipsis(accentColor: widget.accentColor)
            else if (widget.latestResponse.isNotEmpty)
              FadeTransition(
                opacity: _fadeAnimation,
                child: Text(
                  _extractDisplayText(widget.latestResponse),
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFFE2E8F0),
                    height: 1.6,
                    fontStyle: FontStyle.italic,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── _GeneratingEllipsis ──────────────────────────────────────────────────────

class _GeneratingEllipsis extends StatefulWidget {
  final Color accentColor;

  const _GeneratingEllipsis({required this.accentColor});

  @override
  State<_GeneratingEllipsis> createState() => _GeneratingEllipsisState();
}

class _GeneratingEllipsisState extends State<_GeneratingEllipsis>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  int _dotCount = 1;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          if (mounted) {
            setState(() {
              _dotCount = (_dotCount % 3) + 1;
            });
          }
          _controller.forward(from: 0.0);
        }
      });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      '.' * _dotCount,
      style: TextStyle(
        fontSize: 24,
        color: widget.accentColor,
        letterSpacing: 4,
      ),
    );
  }
}

// ─── _SensorDisplay ───────────────────────────────────────────────────────────

class _SensorDisplay extends StatelessWidget {
  final double sensorLevel;
  final double micLevel;
  final bool anomalyDetected;
  final Color accentColor;

  const _SensorDisplay({
    required this.sensorLevel,
    required this.micLevel,
    required this.anomalyDetected,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: anomalyDetected
              ? accentColor.withValues(alpha: 0.8)
              : const Color(0xFF1F2937),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _SensorRow(
            label: 'EMF',
            value: sensorLevel,
            color: accentColor,
          ),
          const SizedBox(height: 4),
          _SensorRow(
            label: 'MIC',
            value: micLevel,
            color: const Color(0xFF065F46),
          ),
          if (anomalyDetected)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'ANOMALY',
                style: TextStyle(
                  fontSize: 8,
                  color: accentColor,
                  letterSpacing: 2,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SensorRow extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _SensorRow({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 8,
            color: Color(0xFF4B5563),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 48,
          height: 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              backgroundColor: const Color(0xFF1F2937),
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 3,
            ),
          ),
        ),
      ],
    );
  }
}

// ─── _SessionInputBar ─────────────────────────────────────────────────────────

class _SessionInputBar extends StatefulWidget {
  final bool isListening;
  final bool isGenerating;
  final String transcribedText;
  final Color accentColor;
  final VoidCallback onToggleVoice;
  final void Function(String) onSubmitText;

  const _SessionInputBar({
    required this.isListening,
    required this.isGenerating,
    required this.transcribedText,
    required this.accentColor,
    required this.onToggleVoice,
    required this.onSubmitText,
  });

  @override
  State<_SessionInputBar> createState() => _SessionInputBarState();
}

class _SessionInputBarState extends State<_SessionInputBar> {
  final TextEditingController _textController = TextEditingController();
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _textController.addListener(() {
      final hasText = _textController.text.trim().isNotEmpty;
      if (hasText != _hasText) {
        setState(() {
          _hasText = hasText;
        });
      }
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    widget.onSubmitText(text);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        border: const Border(
          top: BorderSide(
            color: Color(0xFF1F2937),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          // Mic button
          GestureDetector(
            onTap: widget.isGenerating ? null : widget.onToggleVoice,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.isListening
                    ? widget.accentColor.withValues(alpha: 0.2)
                    : const Color(0xFF1F2937),
                border: Border.all(
                  color: widget.isListening
                      ? widget.accentColor
                      : const Color(0xFF374151),
                ),
              ),
              child: Icon(
                widget.isListening ? Icons.mic : Icons.mic_none,
                color: widget.isListening
                    ? widget.accentColor
                    : const Color(0xFF6B7280),
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Text input
          Expanded(
            child: TextField(
              controller: _textController,
              enabled: !widget.isGenerating && !widget.isListening,
              style: const TextStyle(
                color: Color(0xFFE2E8F0),
                fontSize: 14,
              ),
              decoration: InputDecoration(
                hintText: widget.isListening
                    ? 'Listening...'
                    : widget.isGenerating
                        ? 'Receiving signal...'
                        : 'Ask a question...',
                hintStyle: const TextStyle(
                  color: Color(0xFF4B5563),
                  fontSize: 14,
                ),
                filled: true,
                fillColor: const Color(0xFF111827),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              onSubmitted: (_) => _submit(),
              textInputAction: TextInputAction.send,
            ),
          ),
          const SizedBox(width: 8),
          // Send button
          GestureDetector(
            onTap: (_hasText && !widget.isGenerating) ? _submit : null,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (_hasText && !widget.isGenerating)
                    ? widget.accentColor
                    : const Color(0xFF1F2937),
              ),
              child: Icon(
                Icons.send,
                color: (_hasText && !widget.isGenerating)
                    ? Colors.white
                    : const Color(0xFF4B5563),
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
