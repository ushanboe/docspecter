// Step 1: Inventory
// This file DEFINES: ModelDownloadScreen (StatefulWidget + State)
// State variables: _isDownloading (bool), _downloadProgress (double), _downloadedMB (double), _downloadError (String?)
// Methods: _startDownload(), build()
// This file USES:
//   - ModelDownloadService from lib/services/model_download_service.dart
//     → needs downloadModel(onProgress: ...) method
//   - HomeScreen from lib/screens/home_screen.dart
//     → for Navigator.pushReplacement after download completes

// Step 2: Connections
// This screen is navigated TO from SplashScreen (when model not ready)
// This screen navigates TO HomeScreen on completion
// ModelDownloadService.downloadModel() is called with an onProgress callback
// On error, _downloadError is set and RETRY button appears
// RETRY button clears error and calls _startDownload() again

// Step 3: User Journey Trace
// User sees: purple download icon, "PREPARING SPECTER" title, description text, BEGIN DOWNLOAD button
// User taps BEGIN DOWNLOAD → _startDownload() called → _isDownloading = true → UI shows LinearProgressIndicator
// Progress updates via onProgress callback → setState updates _downloadProgress and _downloadedMB
// On completion → Navigator.pushReplacement(HomeScreen)
// On error → _downloadError set → UI shows red error text + RETRY button
// User taps RETRY → _downloadError cleared → _startDownload() called again

// Step 4: Layout Sanity
// Column with mainAxisAlignment.center inside SafeArea/Padding — no scrollable conflicts
// Conditional rendering: if (_isDownloading) progress column else if (_downloadError != null) error column else button
// No Scaffold AppBar needed (this is a full-screen onboarding-style screen)
// All content centered vertically and horizontally

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:docspecter/services/model_download_service.dart';
import 'package:docspecter/screens/home_screen.dart';

class ModelDownloadScreen extends StatefulWidget {
  const ModelDownloadScreen({super.key});

  @override
  State<ModelDownloadScreen> createState() => _ModelDownloadScreenState();
}

class _ModelDownloadScreenState extends State<ModelDownloadScreen> {
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  double _downloadedMB = 0.0;
  String? _downloadError;

  Future<void> _startDownload() async {
    setState(() {
      _isDownloading = true;
      _downloadError = null;
      _downloadProgress = 0.0;
      _downloadedMB = 0.0;
    });

    try {
      await ModelDownloadService.instance.downloadModel(
        onProgress: (double progress, double downloadedMB, double totalMB) {
          if (mounted) {
            setState(() {
              _downloadProgress = progress;
              _downloadedMB = downloadedMB;
            });
          }
        },
      );

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDownloading = false;
          _downloadError = 'Download failed: ${e.toString()}. Please check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(
                Icons.download_rounded,
                size: 64,
                color: Color(0xFF6B21A8),
              ),
              const SizedBox(height: 32),
              const Text(
                'PREPARING SPECTER',
                style: TextStyle(
                  fontFamily: 'Cinzel',
                  fontSize: 22,
                  letterSpacing: 6,
                  color: Color(0xFFE2E8F0),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              const Text(
                'Downloading the on-device AI model. This happens once and requires ~2.6GB of storage. No internet connection will be needed after this.',
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF9CA3AF),
                  height: 1.6,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),
              if (_isDownloading)
                Column(
                  children: [
                    LinearProgressIndicator(
                      value: _downloadProgress,
                      backgroundColor: const Color(0xFF1F2937),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF6B21A8),
                      ),
                      minHeight: 6,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${(_downloadProgress * 100).toStringAsFixed(1)}% — ${_downloadedMB.toStringAsFixed(0)} MB / 2600 MB',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Keep the app open during download',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF4B5563),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                )
              else if (_downloadError != null)
                Column(
                  children: [
                    Text(
                      _downloadError!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13,
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _startDownload,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6B21A8),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 40,
                          vertical: 16,
                        ),
                      ),
                      child: const Text(
                        'RETRY',
                        style: TextStyle(
                          letterSpacing: 3,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                )
              else
                ElevatedButton(
                  onPressed: _startDownload,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF6B21A8),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 16,
                    ),
                  ),
                  child: const Text(
                    'BEGIN DOWNLOAD',
                    style: TextStyle(
                      letterSpacing: 3,
                      fontSize: 13,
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
