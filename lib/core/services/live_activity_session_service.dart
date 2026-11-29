import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:live_activities/models/alert_config.dart';
import 'package:live_activities/models/url_scheme_data.dart';
import 'package:outcall/core/services/live_activity_service.dart';

/// One "frame" of content shown in the OUTCALL Live Activity.
///
/// Maps 1:1 to the keys read by the OutcallLiveActivity widget extension.
class LiveActivityContent {
  const LiveActivityContent({
    required this.title,
    this.subtitle = '',
    this.status = 'session',
    this.startedAt,
    this.metric,
    this.streak,
    this.progress,
    this.link,
  });

  /// Headline — call name, 'OUTCALL', 'Score', etc.
  final String title;

  /// Secondary line on the expanded island and lock screen.
  final String subtitle;

  /// 'session' | 'countdown' | 'recording' | 'score' — drives icon & tint.
  final String status;

  /// When set, the island/lock screen show a live-counting timer from here.
  final DateTime? startedAt;

  /// Large figure shown on the right (e.g. a 0–100 score).
  final int? metric;

  /// Daily challenge streak (days) — shown with a flame icon when metric is null.
  final int? streak;

  /// 0.0–1.0; renders a progress bar when set.
  final double? progress;

  /// Custom URL scheme deep link (e.g., 'outcall://record?animalId=...').
  final String? link;

  /// On updates, optional keys are always emitted — null clears the stale
  /// value natively. On create, null keys are omitted entirely (UserDefaults
  /// can't store NSNull during activity request).
  Map<String, dynamic> toMap({bool forUpdate = false}) {
    final map = <String, dynamic>{
      'kind': 'outcall',
      'title': title,
      'subtitle': subtitle,
      'status': status,
    };
    final optional = <String, dynamic>{
      'startedAt': startedAt == null
          ? null
          : startedAt!.millisecondsSinceEpoch / 1000.0,
      'metric': metric,
      'streak': streak,
      'progress': progress,
      'link': link,
    };
    optional.forEach((key, value) {
      if (value != null || forUpdate) map[key] = value;
    });
    return map;
  }
}

/// Owns the app's single, persistent companion Live Activity — the one that
/// follows the user through the app on the Dynamic Island and lock screen.
///
/// Two layers are rendered:
///   - a **session** layer (elapsed practice session + context subtitle + streak)
///   - an **overlay** layer pushed on top for transient events (countdown,
///     recording, score reveal). Popping the overlay restores the session.
class LiveActivitySessionService {
  LiveActivitySessionService._();
  static final LiveActivitySessionService instance =
      LiveActivitySessionService._();

  final LiveActivityService _la = LiveActivityService.instance;

  final StreamController<LiveActivityContent> _contentController =
      StreamController<LiveActivityContent>.broadcast();

  /// Stream of active Live Activity content frames (for in-app Dynamic Island pill).
  Stream<LiveActivityContent> get contentStream => _contentController.stream;

  /// Current active content frame.
  LiveActivityContent get currentContent => _overlay ?? _sessionContent();

  String? _activityId;
  bool _starting = false;
  bool _userEnabled = true;
  DateTime _sessionStart = DateTime.now();
  String _sessionSubtitle = 'Ready to practice';
  String? _sessionLink;
  int? _sessionStreak;
  LiveActivityContent? _overlay;
  Timer? _flashTimer;

  /// Whether a companion activity is currently live.
  bool get isActive => _activityId != null;

  /// Updates user preference (controlled via Settings).
  Future<void> setEnabled(bool enabled) async {
    _userEnabled = enabled;
    if (!enabled) {
      await endSession();
    } else if (_activityId == null) {
      await beginSession();
    }
  }

  /// Starts the companion activity (iOS only). Safe to call repeatedly —
  /// subsequent calls just update the session layer.
  Future<void> beginSession({String? subtitle, String? link, int? streak}) async {
    if (subtitle != null) _sessionSubtitle = subtitle;
    if (link != null) _sessionLink = link;
    if (streak != null) _sessionStreak = streak;
    if (kIsWeb || !Platform.isIOS || !_userEnabled || _starting) return;
    if (_activityId != null) {
      await _render();
      return;
    }
    _starting = true;
    _sessionStart = DateTime.now();
    try {
      if (!await _la.ensureInitialized()) return;
      // Clean up anything orphaned by a previous run of the app.
      await _la.endAllActivities();
      _activityId = await _la.startActivity(
        _sessionContent().toMap(),
        activityId: 'outcall_session',
      );
      if (_activityId != null && _overlay != null) {
        await _render();
      }
    } finally {
      _starting = false;
    }
  }

  /// Updates the base layer shown when no overlay is active — e.g.
  /// 'Practicing: Mallard' or 'Daily Challenge'.
  Future<void> updateSessionContext({
    String? subtitle,
    String? link,
    int? streak,
  }) async {
    if (subtitle != null) _sessionSubtitle = subtitle;
    if (link != null) _sessionLink = link;
    if (streak != null) _sessionStreak = streak;
    await _render();
  }

  /// Pushes [content] on top of the session layer (recording, countdown…).
  Future<void> pushOverlay(LiveActivityContent content) async {
    _flashTimer?.cancel();
    _overlay = content;
    await _render();
  }

  /// Removes the overlay, restoring the session layer.
  Future<void> popOverlay() async {
    _flashTimer?.cancel();
    _overlay = null;
    await _render();
  }

  /// Shows a completed-call score with an island alert, then automatically
  /// reverts to the session layer after [hold].
  Future<void> showScore({
    required int score,
    String callTitle = '',
    String? label,
    String? link,
    Duration hold = const Duration(seconds: 60),
  }) async {
    final subtitleParts = <String>[
      if (label != null && label.isNotEmpty) label,
      'Score: $score',
    ];
    await _renderOverlay(
      LiveActivityContent(
        title: callTitle.isEmpty ? 'Call score' : callTitle,
        subtitle: subtitleParts.join(' • '),
        status: 'score',
        metric: score,
        link: link ?? 'outcall://record',
      ),
      alert: AlertConfig(
        title: 'Score: $score',
        body: callTitle.isEmpty ? 'Nice call!' : '$callTitle — nice call!',
      ),
    );
    _flashTimer = Timer(hold, () => unawaited(popOverlay()));
  }

  /// Ends the companion activity — call on sign-out or when disabled.
  Future<void> endSession() async {
    _flashTimer?.cancel();
    _overlay = null;
    await _la.endActivity(_activityId);
    _activityId = null;
  }

  /// Writes Home Screen / Lock Screen widget properties to the shared App Group.
  Future<void> syncHomeWidgetData({
    String? challengeTitle,
    int? streak,
    String? solunarPeriod,
    int? solunarRating,
  }) async {
    if (kIsWeb || !Platform.isIOS) return;
    try {
      final data = <String, dynamic>{};
      if (challengeTitle != null) data['widget_challenge_title'] = challengeTitle;
      if (streak != null) data['widget_streak'] = streak;
      if (solunarPeriod != null) data['widget_solunar_period'] = solunarPeriod;
      if (solunarRating != null) data['widget_solunar_rating'] = solunarRating;
      if (data.isNotEmpty) {
        await _la.updateActivity(_activityId, data);
      }
    } catch (_) {}
  }

  /// Stream of URLs opened from the Dynamic Island / lock screen.
  Stream<UrlSchemeData> urlSchemeStream() => _la.urlSchemeStream();

  Future<void> _renderOverlay(LiveActivityContent content,
      {AlertConfig? alert}) async {
    if (!_userEnabled) return;
    _flashTimer?.cancel();
    _overlay = content;
    _contentController.add(content);
    if (_activityId == null) {
      await beginSession();
      if (_activityId == null) return;
    }
    await _la.updateActivity(
        _activityId, content.toMap(forUpdate: true), alert: alert);
  }

  LiveActivityContent _sessionContent() => LiveActivityContent(
        title: 'OUTCALL',
        subtitle: _sessionSubtitle,
        status: 'session',
        startedAt: _sessionStart,
        streak: _sessionStreak,
        link: _sessionLink ?? 'outcall://record',
      );

  Future<void> _render() async {
    if (!_userEnabled) return;
    if (_activityId == null) {
      await beginSession();
      if (_activityId == null) return;
    }
    final content = _overlay ?? _sessionContent();
    _contentController.add(content);
    await _la.updateActivity(_activityId, content.toMap(forUpdate: true));
  }
}
