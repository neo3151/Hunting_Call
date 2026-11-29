import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:outcall/core/services/live_activity_session_service.dart';
import 'package:outcall/core/theme/app_colors.dart';
import 'package:outcall/features/daily_challenge/presentation/daily_challenge_screen.dart';
import 'package:outcall/features/leaderboard/presentation/global_leaderboard_screen.dart';
import 'package:outcall/features/profile/presentation/controllers/profile_controller.dart';
import 'package:outcall/features/profile/presentation/profile_screen.dart';
import 'package:outcall/features/recording/presentation/controllers/recording_controller.dart';
import 'package:outcall/features/recording/presentation/recorder_page.dart';
import 'package:outcall/main_common.dart';

/// Floating in-app pill widget that mimics the Dynamic Island at the top
/// of the screen with quick action buttons for Leaderboards, Daily Challenge,
/// and Recordings.
class InAppDynamicIslandOverlay extends ConsumerStatefulWidget {
  final Widget child;

  const InAppDynamicIslandOverlay({super.key, required this.child});

  @override
  ConsumerState<InAppDynamicIslandOverlay> createState() =>
      _InAppDynamicIslandOverlayState();
}

class _InAppDynamicIslandOverlayState
    extends ConsumerState<InAppDynamicIslandOverlay>
    with SingleTickerProviderStateMixin {
  late LiveActivityContent _content;
  StreamSubscription<LiveActivityContent>? _sub;
  Timer? _ticker;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _content = LiveActivitySessionService.instance.currentContent;
    _sub = LiveActivitySessionService.instance.contentStream.listen((c) {
      if (mounted) {
        setState(() {
          _content = c;
          // Auto-expand briefly on score
          if (c.status == 'score') {
            _expanded = true;
            Future.delayed(const Duration(seconds: 4), () {
              if (mounted) setState(() => _expanded = false);
            });
          }
        });
      }
    });

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _content.startedAt != null) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  Color _statusColor(String status, int? metric) {
    switch (status) {
      case 'recording':
        return AppColors.error;
      case 'countdown':
        return AppColors.accentGold;
      case 'score':
        if (metric != null) {
          if (metric >= 85) return AppColors.success;
          if (metric >= 50) return AppColors.warning;
          return AppColors.error;
        }
        return AppColors.accentGold;
      default:
        return AppColors.accentGold;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'recording':
        return Icons.mic;
      case 'countdown':
        return Icons.timer_outlined;
      case 'score':
        return Icons.emoji_events_outlined;
      default:
        return Icons.graphic_eq;
    }
  }

  String _formatElapsed(DateTime start) {
    final diff = DateTime.now().difference(start);
    final m = diff.inMinutes;
    final s = diff.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void _navigateTo(Widget Function(String userId) pageBuilder) {
    setState(() => _expanded = false);
    final profile = ref.read(profileNotifierProvider).profile;
    final userId = profile?.id ?? 'guest';
    final nav = appNavigatorKey.currentState;
    if (nav != null) {
      nav.push(
        MaterialPageRoute(builder: (_) => pageBuilder(userId)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final color = _statusColor(_content.status, _content.metric);
    final icon = _statusIcon(_content.status);

    return Stack(
      children: [
        widget.child,
        Positioned(
          top: topPadding > 0 ? (topPadding < 50 ? topPadding + 4 : topPadding) : 12,
          left: 0,
          right: 0,
          child: Align(
            alignment: Alignment.topCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              width: _expanded ? 340 : 210,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.94),
                borderRadius: BorderRadius.circular(_expanded ? 24 : 20),
                border: Border.all(
                  color: color.withOpacity(_content.status == 'recording' ? 0.7 : 0.35),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.55),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: _expanded
                    ? _buildExpandedContent(color, icon)
                    : InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          setState(() => _expanded = true);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: _buildCompactContent(color, icon),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactContent(Color color, IconData icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(
                _content.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 8),
        _buildTrailingBadge(color, compact: true),
      ],
    );
  }

  Widget _buildExpandedContent(Color color, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: () {
                  setState(() => _expanded = false);
                },
                behavior: HitTestBehavior.opaque,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 16, color: color),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 180),
                      child: Text(
                        _content.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.oswald(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () {
                  setState(() => _expanded = false);
                },
                behavior: HitTestBehavior.opaque,
                child: _buildTrailingBadge(color, compact: false),
              ),
            ],
          ),
          if (_content.subtitle.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _content.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: Colors.white70,
                fontSize: 12,
              ),
            ),
          ],
          if (_content.progress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: _content.progress,
                backgroundColor: Colors.white12,
                valueColor: AlwaysStoppedAnimation(color),
                minHeight: 4,
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Divider(color: Colors.white12, height: 1),
          const SizedBox(height: 8),
          // Action buttons row for quick navigation
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _actionButton(
                icon: Icons.calendar_today_outlined,
                label: 'Daily',
                color: AppColors.accentGold,
                onTap: () => _navigateTo((uid) => DailyChallengeScreen(userId: uid)),
              ),
              _actionButton(
                icon: Icons.leaderboard_outlined,
                label: 'Rankings',
                color: AppColors.success,
                onTap: () => _navigateTo((_) => const GlobalLeaderboardScreen()),
              ),
              _actionButton(
                icon: Icons.mic_none_outlined,
                label: 'Practice',
                color: AppColors.accentBlue,
                onTap: () {
                  final callId = ref.read(selectedCallIdProvider);
                  _navigateTo((uid) => RecorderPage(userId: uid, preselectedAnimalId: callId));
                },
              ),
              _actionButton(
                icon: Icons.person_outline,
                label: 'Profile',
                color: Colors.white70,
                onTap: () => _navigateTo((uid) => ProfileScreen(userId: uid)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withOpacity(0.18),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrailingBadge(Color color, {required bool compact}) {
    if (_content.metric != null) {
      return Text(
        '${_content.metric}${compact ? '' : ' PTS'}',
        style: GoogleFonts.oswald(
          color: color,
          fontSize: compact ? 12 : 16,
          fontWeight: FontWeight.bold,
        ),
      );
    } else if (_content.streak != null && _content.streak! > 0) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department, size: compact ? 12 : 14, color: AppColors.accentGold),
          Text(
            '${_content.streak}',
            style: GoogleFonts.inter(
              color: AppColors.accentGold,
              fontSize: compact ? 11 : 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      );
    } else if (_content.startedAt != null) {
      return Text(
        _formatElapsed(_content.startedAt!),
        style: GoogleFonts.robotoMono(
          color: color,
          fontSize: compact ? 11 : 13,
          fontWeight: FontWeight.w600,
        ),
      );
    } else {
      return Text(
        'LIVE',
        style: GoogleFonts.inter(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.bold,
          letterSpacing: 1,
        ),
      );
    }
  }
}
