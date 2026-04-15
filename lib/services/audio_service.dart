import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AudioService provides ambient atmosphere and anomaly stinger sounds.
///
/// Since audio asset files (.mp3) are not bundled with the app, all playback
/// uses SystemSound (device sounds) which works without any asset files.
/// The just_audio package is NOT used here to avoid crashes from missing assets.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  static const String _enabledKey = 'audio_enabled';
  static const String _sfxEnabledKey = 'audio_sfx_enabled';

  bool _enabled = true;
  bool _sfxEnabled = true;
  bool _isAmbientPlaying = false;
  double _currentVolume = 0.7;

  Timer? _ambientTimer;

  bool get isEnabled => _enabled;
  bool get isSfxEnabled => _sfxEnabled;
  bool get isAmbientPlaying => _isAmbientPlaying;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_enabledKey) ?? true;
      _sfxEnabled = prefs.getBool(_sfxEnabledKey) ?? true;
    } catch (e) {
      debugPrint('AudioService.init error: $e');
    }
  }

  /// Plays ambient atmosphere audio for the given [audioTrack] at [volume].
  /// Since audio assets are not bundled, this simulates ambient presence
  /// using periodic subtle system sounds at low frequency.
  Future<void> playAmbient(String audioTrack, double volume) async {
    if (!_enabled) return;
    _currentVolume = volume.clamp(0.0, 1.0);

    // Stop any existing ambient simulation
    _ambientTimer?.cancel();
    _isAmbientPlaying = true;

    // Simulate ambient atmosphere with very infrequent subtle clicks
    // This gives the app a sense of "presence" without requiring audio files.
    // Interval: every 8-15 seconds at low volume settings, less frequent at high.
    final intervalSeconds = (8 + (1.0 - _currentVolume) * 7).round();
    _ambientTimer = Timer.periodic(Duration(seconds: intervalSeconds), (_) {
      if (_enabled && _isAmbientPlaying) {
        SystemSound.play(SystemSoundType.click).catchError((_) {});
      }
    });
  }

  /// Stops ambient audio playback with a simulated fade-out.
  Future<void> stopAmbient() async {
    _ambientTimer?.cancel();
    _ambientTimer = null;
    _isAmbientPlaying = false;
  }

  Future<void> setVolume(double volume) async {
    _currentVolume = volume.clamp(0.0, 1.0);
    // If ambient is playing, restart with new volume interval
    if (_isAmbientPlaying && _enabled) {
      await stopAmbient();
      await playAmbient('', _currentVolume);
    }
  }

  /// Plays an anomaly stinger sound using the device system sound.
  Future<void> playAnomalyStinger() async {
    if (!_enabled || !_sfxEnabled) return;
    try {
      await SystemSound.play(SystemSoundType.click);
    } catch (e) {
      debugPrint('AudioService.playAnomalyStinger error: $e');
    }
  }

  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_enabledKey, enabled);
    } catch (e) {
      debugPrint('AudioService.setEnabled persist error: $e');
    }

    if (!enabled) {
      await stopAmbient();
    }
  }

  Future<void> setSfxEnabled(bool enabled) async {
    _sfxEnabled = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_sfxEnabledKey, enabled);
    } catch (e) {
      debugPrint('AudioService.setSfxEnabled persist error: $e');
    }
  }

  Future<void> dispose() async {
    _ambientTimer?.cancel();
    _ambientTimer = null;
    _isAmbientPlaying = false;
  }
}
