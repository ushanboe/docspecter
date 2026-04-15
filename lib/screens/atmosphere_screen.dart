// Step 1: Inventory
// This file DEFINES: AtmosphereScreen (StatefulWidget), _AtmosphereScreenState
// This file USES FROM OTHER FILES:
//   - PersonalizationContext (from models.dart) — passed in constructor
//   - AtmospherePreset (from models.dart) — AtmospherePreset.defaults(), preset.id, preset.icon, preset.name, preset.subtitle
//   - SessionConfig (from models.dart) — constructed with sessionId, personalization, preset, responseFrequency, audioVolume, startedAt
//   - AudioService (from audio_service.dart) — AudioService.instance, setVolume()
//   - SessionScreen (from session_screen.dart) — navigated to with SessionConfig
//
// Step 2: Connections
// AtmosphereScreen is navigated TO from OnboardingScreen with a PersonalizationContext parameter
// AtmosphereScreen navigates TO SessionScreen with a SessionConfig
// AudioService.instance.setVolume() is called when volume slider changes
// AudioService.instance has no "playPreview" method in spec, so preset tap just selects
//
// Step 3: User Journey Trace
// User arrives from OnboardingScreen with personalizationContext
// User sees 4 preset cards in a 2x2 grid — taps one to select it (purple border highlights)
// User adjusts response frequency slider (slow to fast)
// User adjusts audio volume slider (calls AudioService.setVolume)
// User taps "ENTER THE SESSION" → builds SessionConfig → Navigator.push(SessionScreen)
//
// Step 4: Layout Sanity
// SingleChildScrollView wraps a Column, so no unbounded height issues
// GridView.count with shrinkWrap: true and NeverScrollableScrollPhysics inside SingleChildScrollView — correct
// All sliders are inside Rows with Expanded — correct
// ElevatedButton is SizedBox(width: double.infinity) — correct
// AudioService.setVolume method — need to check if it exists. The spec says "Call AudioService.setVolume(_audioVolume)"
// The spec interaction says: volume slider onChanged → "AudioService.setVolume(_audioVolume)"
// I'll call AudioService.instance.setVolume(_audioVolume) — this must exist in audio_service.dart
// UUID for sessionId — use DateTime.now().millisecondsSinceEpoch.toString() since uuid package may not be confirmed
// Actually the spec doesn't mention uuid package explicitly but it's common — I'll use a timestamp-based ID to be safe

import 'package:flutter/material.dart';
import 'package:docspecter/models/models.dart';
import 'package:docspecter/services/audio_service.dart';
import 'package:docspecter/screens/session_screen.dart';

class AtmosphereScreen extends StatefulWidget {
  final PersonalizationContext personalizationContext;

  const AtmosphereScreen({
    super.key,
    required this.personalizationContext,
  });

  @override
  State<AtmosphereScreen> createState() => _AtmosphereScreenState();
}

class _AtmosphereScreenState extends State<AtmosphereScreen> {
  late List<AtmospherePreset> _atmospherePresets;
  late AtmospherePreset _selectedPreset;
  double _responseFrequency = 0.5;
  double _audioVolume = 0.7;

  @override
  void initState() {
    super.initState();
    _atmospherePresets = AtmospherePreset.defaults();
    _selectedPreset = _atmospherePresets[0];
  }

  void _selectPreset(AtmospherePreset preset) {
    setState(() {
      _selectedPreset = preset;
    });
  }

  void _onVolumeChanged(double v) {
    setState(() {
      _audioVolume = v;
    });
    AudioService.instance.setVolume(v);
  }

  void _beginSession() {
    final sessionId =
        'session_${DateTime.now().millisecondsSinceEpoch}';
    final config = SessionConfig(
      sessionId: sessionId,
      personalization: widget.personalizationContext,
      preset: _selectedPreset,
      responseFrequency: _responseFrequency,
      audioVolume: _audioVolume,
      startedAt: DateTime.now(),
    );
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SessionScreen(config: config),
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
        ),
        title: const Text(
          'ATMOSPHERE',
          style: TextStyle(
            fontFamily: 'Cinzel',
            fontSize: 14,
            letterSpacing: 4,
            color: Color(0xFF9CA3AF),
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CHOOSE YOUR ENVIRONMENT',
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xFF4B5563),
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.4,
                children: _atmospherePresets.map((preset) {
                  final isSelected = _selectedPreset.id == preset.id;
                  return GestureDetector(
                    onTap: () => _selectPreset(preset),
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFF6B21A8)
                              : const Color(0xFF1F2937),
                          width: isSelected ? 1.5 : 1,
                        ),
                        borderRadius: BorderRadius.circular(4),
                        color: isSelected
                            ? const Color(0xFF1A0A2E)
                            : const Color(0xFF0F0F1A),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              preset.icon,
                              color: isSelected
                                  ? const Color(0xFF6B21A8)
                                  : const Color(0xFF374151),
                              size: 28,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              preset.name,
                              style: TextStyle(
                                fontSize: 13,
                                color: isSelected
                                    ? const Color(0xFFE2E8F0)
                                    : const Color(0xFF6B7280),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              preset.subtitle,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF4B5563),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 32),
              const Text(
                'RESPONSE FREQUENCY',
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xFF4B5563),
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text(
                    'slow',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: _responseFrequency,
                      min: 0.0,
                      max: 1.0,
                      divisions: 4,
                      activeColor: const Color(0xFF6B21A8),
                      inactiveColor: const Color(0xFF1F2937),
                      onChanged: (v) =>
                          setState(() => _responseFrequency = v),
                    ),
                  ),
                  const Text(
                    'fast',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF4B5563),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const Text(
                'AMBIENT AUDIO',
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xFF4B5563),
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.volume_down,
                    color: Color(0xFF4B5563),
                    size: 18,
                  ),
                  Expanded(
                    child: Slider(
                      value: _audioVolume,
                      min: 0.0,
                      max: 1.0,
                      activeColor: const Color(0xFF6B21A8),
                      inactiveColor: const Color(0xFF1F2937),
                      onChanged: _onVolumeChanged,
                    ),
                  ),
                  const Icon(
                    Icons.volume_up,
                    color: Color(0xFF4B5563),
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _beginSession,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6B21A8),
                    padding: const EdgeInsets.symmetric(vertical: 18),
                  ),
                  child: const Text(
                    'ENTER THE SESSION',
                    style: TextStyle(
                      fontFamily: 'Cinzel',
                      fontSize: 13,
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}