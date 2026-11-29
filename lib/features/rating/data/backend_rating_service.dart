import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:outcall/core/services/analytics_service.dart';
import 'package:outcall/features/rating/domain/rating_model.dart';
import 'package:outcall/features/rating/domain/rating_service.dart';
import 'package:outcall/features/rating/data/sqlite_outbox_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:outcall/core/utils/app_logger.dart';

class BackendRatingService implements RatingService {
  final String baseUrl;
  final RatingService? localFallbackService;
  final SqliteOutboxRepository _outboxRepo = SqliteOutboxRepository();
  
  BackendRatingService({required this.baseUrl, this.localFallbackService});

  /// Normalizes and cleans the API base URL.
  /// Automatically migrates legacy outcallbackend.xyz URLs to https://benchmarkappsllc.com.
  static String sanitizeUrl(String rawUrl) {
    var url = rawUrl.trim();
    if (url.isEmpty || url.contains('outcallbackend.xyz')) {
      return 'https://benchmarkappsllc.com';
    }
    // Remove trailing slashes
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    if (url.contains('benchmarkappsllc.com:8000')) {
      url = url.replaceAll('benchmarkappsllc.com:8000', 'benchmarkappsllc.com');
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    return url;
  }

  @override
  Future<RatingResult> rateCall(String userId, String audioPath, String animalType, {
    double scoreOffset = 0.0,
    double micSensitivity = 1.0,
    bool skipFingerprint = false,
    bool isBackgroundSync = false,
  }) async {
    final startTime = DateTime.now();
    try {
      final sanitizedBase = sanitizeUrl(baseUrl);
      final uri = Uri.parse('$sanitizedBase/v1/score_audio');
      var request = http.MultipartRequest('POST', uri);
      
      // Attach audio file
      request.files.add(await http.MultipartFile.fromPath('audio', audioPath));
      request.fields['animal_id'] = animalType;
      request.fields['mode'] = skipFingerprint ? 'quick' : 'expert';
      
      // Get Firebase Auth token
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final token = await user.getIdToken();
        if (token != null) {
          request.headers['authorization'] = 'Bearer $token';
        }
      }

      final response = await request.send().timeout(const Duration(seconds: 15));
      final responseBody = await response.stream.bytesToString();

      final latency = DateTime.now().difference(startTime).inMilliseconds;
      AnalyticsService.logScoringLatency(animalType, latency);

      if (response.statusCode == 200) {
        final jsonMap = jsonDecode(responseBody);
        final result = RatingResult.fromJson(jsonMap);

        // Track if this was a noise gate rejection
        if (result.metrics['noise_rejected'] == 1.0) {
          AnalyticsService.logRecordingRejected(animalType, 'noise_gate');
        } else {
          AnalyticsService.logRecordingCompleted(animalType, result.score);
        }

        return result;
      } else if (response.statusCode >= 500) {
        AppLogger.w('BackendRatingService: Server error ${response.statusCode}. Queuing audio and checking fallback.');
        if (!isBackgroundSync) {
          await _outboxRepo.queueCall(userId, audioPath, animalType);
        }
        if (localFallbackService != null && !isBackgroundSync) {
          try {
            AppLogger.d('BackendRatingService: Executing local fallback for $animalType after server 5xx');
            return await localFallbackService!.rateCall(
              userId,
              audioPath,
              animalType,
              scoreOffset: scoreOffset,
              micSensitivity: micSensitivity,
              skipFingerprint: skipFingerprint,
              isBackgroundSync: isBackgroundSync,
            );
          } catch (e) {
            AppLogger.w('BackendRatingService: Local fallback also failed on 5xx: $e');
          }
        }
        return RatingResult(
          score: -1.0,
          feedback: "Server busy. Audio safely queued and will retry automatically when connection stabilizes.",
          pitchHz: 0.0,
          metrics: {'offline_pending': 1.0},
          archetypeLabel: "Offline Pending"
        );
      } else {
        AnalyticsService.logRecordingRejected(animalType, 'server_error_${response.statusCode}');
        throw Exception('Backend returned status ${response.statusCode}: $responseBody');
      }
    } on Exception catch (e, stackTrace) {
      // Check for network, TLS handshake, socket, timeout, or client errors
      final isNetworkOrTlsError = e is IOException ||
                                  e is TimeoutException ||
                                  e is http.ClientException ||
                                  e.toString().contains('Handshake') ||
                                  e.toString().contains('WRONG_VERSION_NUMBER') ||
                                  e.toString().contains('SocketException');

      if (isNetworkOrTlsError) {
        AppLogger.w('BackendRatingService: Network/TLS error ($e). Falling back to local DSP & outbox queue.');
        if (!isBackgroundSync) {
          await _outboxRepo.queueCall(userId, audioPath, animalType);
        }

        if (localFallbackService != null && !isBackgroundSync) {
          try {
            AppLogger.d('BackendRatingService: Executing local DSP fallback for $animalType');
            return await localFallbackService!.rateCall(
              userId,
              audioPath,
              animalType,
              scoreOffset: scoreOffset,
              micSensitivity: micSensitivity,
              skipFingerprint: skipFingerprint,
              isBackgroundSync: isBackgroundSync,
            );
          } catch (localErr, localSt) {
            AppLogger.e('BackendRatingService: Local fallback failed: $localErr', localErr, localSt);
          }
        }

        return RatingResult(
          score: -1.0,
          feedback: "Audio safely queued. We will automatically score your call when connection stabilizes.",
          pitchHz: 0.0,
          metrics: {'offline_pending': 1.0},
          archetypeLabel: "Offline Pending"
        );
      }

      AnalyticsService.logRecordingRejected(animalType, 'exception');
      AppLogger.e('BackendRatingService: scoring failed for $animalType', e, stackTrace);
      throw Exception('Failed to score audio via backend: $e');
    }
  }
}
