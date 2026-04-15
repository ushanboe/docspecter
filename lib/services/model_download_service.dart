// Step 1: Inventory
// This file DEFINES:
//   - ModelDownloadService (singleton class)
//   - isModelReady() → Future<bool>: checks file existence + size (>2400MB)
//   - downloadModel({required void Function(double, double, double) onProgress}) → Future<void>
//     chunked HTTP download with Range header resume support
//   - deleteModel() → Future<void>
//   - getModelPath() → Future<String>
//   - _cancelDownload() → void (cancel token)
//   - static const MODEL_URL, MODEL_FILENAME, MIN_MODEL_SIZE_BYTES
//
// This file USES:
//   - path_provider: getApplicationDocumentsDirectory()
//   - http: http.Client, http.Request, http.StreamedResponse
//   - dart:io: File, Directory
//   - dart:async: StreamSubscription
//   - No project imports needed (this is a leaf service)
//
// Step 2: Connections
// SplashScreen calls isModelReady() in initState
// ModelDownloadScreen calls downloadModel(onProgress: ...) on button tap
// SettingsScreen calls deleteModel() on confirm
// Both SplashScreen and ModelDownloadScreen call getModelPath() indirectly via isModelReady()
//
// Step 3: User Journey Trace
// First launch: isModelReady() → false → ModelDownloadScreen shown
// User taps BEGIN DOWNLOAD → downloadModel() called with progress callback
//   → HTTP GET with Range header if partial file exists
//   → chunks written to file, onProgress called with (progress 0-1, downloadedMB, totalMB)
//   → on complete → isModelReady() returns true → navigate to HomeScreen
// Settings: deleteModel() → file deleted → navigate to ModelDownloadScreen
//
// Step 4: Layout Sanity
// This is a pure service class, no widgets. No layout concerns.
// onProgress callback signature: (double progress, double downloadedMB, double totalMB)
// Resume logic: check existing file size → send Range: bytes=N- header
// Min size check: 2400MB (2,400,000,000 bytes) to validate complete download
// Cancellation: use a bool flag + close the http client

import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class ModelDownloadService {
  static final ModelDownloadService instance = ModelDownloadService._();
  ModelDownloadService._();

  static const String modelUrl =
      'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm';
  static const String modelFilename = 'gemma-4-E2B-it.litertlm';
  static const int minModelSizeBytes = 2400000000; // 2.4 GB minimum

  bool _isCancelled = false;
  http.Client? _activeClient;

  Future<String> getModelPath() async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/$modelFilename';
  }

  Future<bool> isModelReady() async {
    try {
      final path = await getModelPath();
      final file = File(path);
      if (!await file.exists()) return false;
      final size = await file.length();
      return size >= minModelSizeBytes;
    } catch (_) {
      return false;
    }
  }

  /// Downloads the Gemma model with resume support.
  /// [onProgress] receives (progress 0.0-1.0, downloadedMB, totalMB).
  Future<void> downloadModel({
    required void Function(double progress, double downloadedMB, double totalMB)
        onProgress,
  }) async {
    _isCancelled = false;
    final path = await getModelPath();
    final file = File(path);

    // Determine how many bytes we already have (for resume)
    int existingBytes = 0;
    if (await file.exists()) {
      existingBytes = await file.length();
    }

    _activeClient = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(modelUrl));
      if (existingBytes > 0) {
        request.headers['Range'] = 'bytes=$existingBytes-';
        print('DOCSPECTER_DOWNLOAD_RESUME from=$existingBytes');
      }

      final response = await _activeClient!.send(request);

      if (response.statusCode != 200 && response.statusCode != 206) {
        throw Exception(
            'Server returned ${response.statusCode} for model download');
      }

      // Total size: Content-Range gives total for 206, Content-Length for 200
      int totalBytes;
      if (response.statusCode == 206) {
        // Content-Range: bytes 1234-5678/9999999
        final contentRange = response.headers['content-range'] ?? '';
        final parts = contentRange.split('/');
        totalBytes = parts.length == 2
            ? (int.tryParse(parts[1]) ?? 0)
            : existingBytes + (response.contentLength ?? 0);
      } else {
        // Full download (server ignored Range or existingBytes was 0)
        totalBytes = response.contentLength ?? 0;
        // If server returned 200 but we had partial data, restart the file
        if (existingBytes > 0) {
          await file.writeAsBytes([], mode: FileMode.write);
          existingBytes = 0;
        }
      }

      final sink = file.openWrite(
        mode: existingBytes > 0 ? FileMode.append : FileMode.write,
      );

      int downloadedBytes = existingBytes;

      try {
        await for (final chunk in response.stream) {
          if (_isCancelled) {
            await sink.flush();
            await sink.close();
            throw Exception('Download cancelled by user');
          }
          sink.add(chunk);
          downloadedBytes += chunk.length;

          final double progress =
              totalBytes > 0 ? downloadedBytes / totalBytes : 0.0;
          final double downloadedMB = downloadedBytes / (1024 * 1024);
          final double totalMB =
              totalBytes > 0 ? totalBytes / (1024 * 1024) : 0.0;
          onProgress(progress.clamp(0.0, 1.0), downloadedMB, totalMB);
        }
        await sink.flush();
        await sink.close();
      } catch (e) {
        await sink.flush();
        await sink.close();
        rethrow;
      }

      // Verify final file size
      final finalSize = await file.length();
      if (finalSize < minModelSizeBytes) {
        throw Exception(
            'Downloaded file too small: ${finalSize} bytes. Expected >= $minModelSizeBytes bytes. Download may be incomplete.');
      }

      print(
          'DOCSPECTER_DOWNLOAD_COMPLETE size=${finalSize}');
    } finally {
      _activeClient?.close();
      _activeClient = null;
    }
  }

  void cancelDownload() {
    _isCancelled = true;
    _activeClient?.close();
    _activeClient = null;
    print('DOCSPECTER_DOWNLOAD_CANCELLED');
  }

  Future<void> deleteModel() async {
    try {
      final path = await getModelPath();
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
        print('DOCSPECTER_MODEL_DELETED path=$path');
      }
    } catch (e) {
      print('DOCSPECTER_MODEL_DELETE_ERROR $e');
      rethrow;
    }
  }
}