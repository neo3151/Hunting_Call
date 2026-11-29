import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:outcall/core/utils/app_logger.dart';
import 'package:outcall/core/utils/profanity_filter.dart';
import 'package:outcall/features/rating/data/ai_coach_service.dart';

/// Provider for the RemoteConfigService
final remoteConfigServiceProvider = Provider<RemoteConfigService>((ref) {
  if (kIsWeb || Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
    return RemoteConfigService(null);
  }
  return RemoteConfigService(FirebaseRemoteConfig.instance);
});

/// A service that wraps Firebase Remote Config to fetch and provide feature flags
class RemoteConfigService {
  final FirebaseRemoteConfig? _remoteConfig;

  RemoteConfigService(this._remoteConfig);

  /// Initializes the remote config service with default values and settings
  Future<void> initialize() async {
    if (_remoteConfig == null) return;
    try {
      // Set default values before fetching
      await _remoteConfig!.setDefaults(const {
        'is_leaderboard_enabled': true,
        'profanity_blocklist': '', // Comma-separated extra blocked terms
        'ai_coach_url': 'https://benchmarkappsllc.com',
      });

      // Configure fetch interval (e.g., fetch every 1 hour, or 0 during dev)
      await _remoteConfig!.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(minutes: 1),
        minimumFetchInterval: const Duration(hours: 1),
      ));

      // Fetch and activate the latest values from Firebase
      await _remoteConfig!.fetchAndActivate();

      // Load remote profanity terms into the filter
      _loadProfanityTerms();
    } catch (e) {
      // If fetching fails (e.g., no internet), it will safely use the defaults
      AppLogger.d('Remote Config fetch failed: $e');
    }
  }

  /// The Kill Switch: checks if the leaderboard feature is currently enabled
  bool get isLeaderboardEnabled => _remoteConfig?.getBool('is_leaderboard_enabled') ?? true;

  /// Dynamic AI Coach URL — set via Firebase Console (Remote Config key: ai_coach_url)
  String get aiCoachUrl {
    final raw = (_remoteConfig?.getString('ai_coach_url') ?? '').trim();
    if (raw.isEmpty || raw.contains('outcallbackend.xyz')) {
      return 'https://benchmarkappsllc.com';
    }

    var url = raw;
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

  /// Parses the remote profanity blocklist and loads it into ProfanityFilter.
  void _loadProfanityTerms() {
    final raw = _remoteConfig?.getString('profanity_blocklist') ?? '';
    if (raw.isEmpty) return;

    final terms =
        raw.split(',').map((t) => t.trim().toLowerCase()).where((t) => t.isNotEmpty).toList();

    if (terms.isNotEmpty) {
      ProfanityFilter.loadRemoteTerms(terms);
    }
  }
}
