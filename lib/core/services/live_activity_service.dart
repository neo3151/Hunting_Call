import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:live_activities/live_activities.dart';
import 'package:live_activities/models/alert_config.dart';
import 'package:live_activities/models/url_scheme_data.dart';
import 'package:outcall/core/utils/app_logger.dart';
import 'package:uuid/uuid.dart';

/// Generic bridge to iOS Live Activities / the Dynamic Island.
///
/// Data passed to [startActivity]/[updateActivity] is written to the shared
/// App Group container and read by the OutcallLiveActivity widget extension
/// (ios/OutcallLiveActivity). Recognized keys:
///
///   - `kind`      (String)  activity type, e.g. 'recording' — reserved for
///                           future layout variants
///   - `title`     (String)  headline, e.g. 'Mallard — Greeting'
///   - `subtitle`  (String)  secondary line on the expanded island/lock screen
///   - `status`    (String)  'session' | 'countdown' | 'recording' | 'score' —
///                           drives the icon and tint color
///   - `startedAt` (double)  epoch seconds; renders as a live-counting timer
///   - `metric`    (int)     large figure, e.g. a 0-100 call score
///   - `progress`  (double)  0.0-1.0, renders a progress bar
///
/// Sending a key with a null value on [updateActivity] removes it natively.
///
/// No-ops on every platform except iOS, and when the user/device has Live
/// Activities disabled.
class LiveActivityService {
  LiveActivityService._();
  static final LiveActivityService instance = LiveActivityService._();

  static const String _appGroupId = 'group.com.neo3151.huntingcalls';

  final LiveActivities _plugin = LiveActivities();
  final Uuid _uuid = const Uuid();

  bool _supported = false;
  bool _initAttempted = false;

  /// Lazily initializes the plugin. Returns true when Live Activities can be
  /// displayed on this device.
  Future<bool> ensureInitialized() async {
    if (kIsWeb || !Platform.isIOS) return false;
    if (_initAttempted) return _supported;
    _initAttempted = true;
    try {
      await _plugin.init(
        appGroupId: _appGroupId,
        urlScheme: 'outcall',
      );
      _supported = await _plugin.areActivitiesEnabled();
      AppLogger.d('LiveActivityService: initialized, enabled=$_supported');
    } catch (e, st) {
      AppLogger.e('LiveActivityService: init failed', e, st);
    }
    return _supported;
  }

  /// Starts a new Live Activity. [activityId] is an optional deterministic id
  /// (it seeds the App Group key prefix); the returned id is the platform
  /// ActivityKit id required by [updateActivity]/[endActivity]. Returns null
  /// when unsupported.
  Future<String?> startActivity(
    Map<String, dynamic> data, {
    String? activityId,
  }) async {
    if (!await ensureInitialized()) return null;
    try {
      return await _plugin.createActivity(
        activityId ?? _uuid.v4(),
        data,
        removeWhenAppIsKilled: true,
        iOSEnableRemoteUpdates: false,
      );
    } catch (e, st) {
      AppLogger.e('LiveActivityService: createActivity failed', e, st);
      return null;
    }
  }

  /// Updates an activity. Pass [alert] to briefly expand the Dynamic Island /
  /// surface the update prominently on the lock screen.
  Future<void> updateActivity(
    String? activityId,
    Map<String, dynamic> data, {
    AlertConfig? alert,
  }) async {
    if (activityId == null || !_supported) return;
    try {
      await _plugin.updateActivity(activityId, data, alertConfig: alert);
    } catch (e, st) {
      AppLogger.e('LiveActivityService: updateActivity failed', e, st);
    }
  }

  Future<void> endActivity(String? activityId) async {
    if (activityId == null || !_supported) return;
    try {
      await _plugin.endActivity(activityId);
    } catch (e, st) {
      AppLogger.e('LiveActivityService: endActivity failed', e, st);
    }
  }

  Future<List<String>> getAllActivitiesIds() async {
    if (!_supported) return const [];
    try {
      return await _plugin.getAllActivitiesIds();
    } catch (e, st) {
      AppLogger.e('LiveActivityService: getAllActivitiesIds failed', e, st);
      return const [];
    }
  }

  /// Ends every Live Activity owned by the app — call on sign-out or if
  /// activities ever get orphaned.
  Future<void> endAllActivities() async {
    if (!_supported) return;
    try {
      await _plugin.endAllActivities();
    } catch (e, st) {
      AppLogger.e('LiveActivityService: endAllActivities failed', e, st);
    }
  }

  /// Subscription to URLs opened from a Live Activity or Dynamic Island tap.
  Stream<UrlSchemeData> urlSchemeStream() => _plugin.urlSchemeStream();
}
