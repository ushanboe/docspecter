// Step 1: Inventory
// This file DEFINES: SpeechService class (singleton) with:
//   - initialize() → requests mic permission, inits speech_to_text
//   - startListening(onResult, onPartial) → starts STT with 10s silence timeout
//   - stopListening() → stops STT
//   - isAvailable getter → bool
//   - _speechToText instance
//   - _isAvailable bool
//   - _listenTimer Timer? for 10s silence timeout
//
// This file USES:
//   - speech_to_text package (v7+, per MISTAKES.md rule #72)
//   - permission_handler package for mic permission
//   - dart:async for Timer
//
// Step 2: Connections
// SpeechService is used by SessionScreen:
//   - SpeechService.startListening(onResult: _onSpeechResult, onPartial: _onPartialSpeech)
//   - _onSpeechResult calls _generateAiResponse with transcribed text
//   - Mic button tap triggers startListening
//
// Step 3: User Journey Trace
// User taps mic button → startListening called with callbacks
// STT detects speech → onPartial fires with partial text → UI shows partial
// STT detects end of speech → onResult fires with final text → _generateAiResponse called
// If 10s of silence → timer fires → stopListening called automatically
// User taps mic again or session ends → stopListening called
//
// Step 4: Layout Sanity
// No layout — this is a service class, no widgets

import 'dart:async';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:permission_handler/permission_handler.dart';

class SpeechService {
  static final SpeechService instance = SpeechService._();
  SpeechService._();

  final SpeechToText _speechToText = SpeechToText();
  bool _isAvailable = false;
  bool _isListening = false;
  Timer? _silenceTimer;

  bool get isAvailable => _isAvailable;
  bool get isListening => _isListening;

  Future<bool> initialize() async {
    // Request microphone permission first
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      _isAvailable = false;
      return false;
    }

    try {
      _isAvailable = await _speechToText.initialize(
        onError: (error) {
          print('DOCSPECTER_SPEECH_ERROR ${error.errorMsg}');
          _isListening = false;
          _silenceTimer?.cancel();
        },
        onStatus: (status) {
          print('DOCSPECTER_SPEECH_STATUS $status');
          if (status == 'done' || status == 'notListening') {
            _isListening = false;
            _silenceTimer?.cancel();
          }
        },
        debugLogging: false,
      );
    } catch (e) {
      print('DOCSPECTER_SPEECH_INIT_FAIL $e');
      _isAvailable = false;
      return false;
    }

    return _isAvailable;
  }

  Future<void> startListening({
    required void Function(String text) onResult,
    void Function(String partial)? onPartial,
  }) async {
    if (!_isAvailable) {
      final initialized = await initialize();
      if (!initialized) return;
    }

    if (_isListening) {
      await stopListening();
    }

    _silenceTimer?.cancel();

    // Start 10s silence timeout — resets on each partial result
    _silenceTimer = Timer(const Duration(seconds: 10), () {
      if (_isListening) {
        stopListening();
      }
    });

    try {
      _isListening = true;
      await _speechToText.listen(
        onResult: (SpeechRecognitionResult result) {
          // Reset the silence timer on each result
          _silenceTimer?.cancel();
          _silenceTimer = Timer(const Duration(seconds: 10), () {
            if (_isListening) {
              stopListening();
            }
          });

          if (result.finalResult) {
            final text = result.recognizedWords.trim();
            _isListening = false;
            _silenceTimer?.cancel();
            if (text.isNotEmpty) {
              onResult(text);
            }
          } else {
            final partial = result.recognizedWords.trim();
            if (partial.isNotEmpty) {
              onPartial?.call(partial);
            }
          }
        },
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        localeId: 'en_US',
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      );
    } catch (e) {
      print('DOCSPECTER_SPEECH_LISTEN_FAIL $e');
      _isListening = false;
      _silenceTimer?.cancel();
    }
  }

  Future<void> stopListening() async {
    _silenceTimer?.cancel();
    _isListening = false;
    if (_speechToText.isListening) {
      await _speechToText.stop();
    }
  }

  Future<void> dispose() async {
    _silenceTimer?.cancel();
    _isListening = false;
    await _speechToText.cancel();
  }
}