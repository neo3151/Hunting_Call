import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          'PRIVACY POLICY',
          style: GoogleFonts.oswald(letterSpacing: 1.5, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSection(
              title: '1. Information Collection',
              content: 'We collect basic profile information (display name and optional profile details) to personalize your experience. '
                  'When you sign in with Apple, Google, or email, we authenticate via Firebase Authentication and never store your third-party account password. '
                  'Optional location access (while using the app) is used solely to log your hunting spots and local weather conditions.',
            ),
            const SizedBox(height: 24),
            _buildSection(
              title: '2. Data Usage',
              content: 'Your data is used to:\n'
                  '• Track your practice progress, streaks, and achievements\n'
                  '• Score your hunting calls and deliver AI coaching via Coach Buck\n'
                  '• Calculate leaderboards (when participating)\n'
                  '• Verify Pro subscriptions with Apple App Store or Google Play\n'
                  'We do not sell your personal data or track you across third-party apps.',
            ),
            const SizedBox(height: 24),
            _buildSection(
              title: '3. Audio & AI Coaching Privacy',
              content: 'Your hunting call recordings belong to you. Acoustic pitch and cadence analysis runs on-device, and when online, encrypted audio/metrics may be sent over HTTPS to Benchmark Apps LLC servers (benchmarkappsllc.com) solely to generate real-time call scoring and Coach Buck feedback. '
                  'Recordings are never sold or used for third-party advertising.',
            ),
            const SizedBox(height: 24),
            _buildSection(
              title: '4. Account Deletion',
              content: 'You can permanently delete your account at any time from Settings → Account → Delete Account. '
                  'This revokes linked Sign in with Apple credentials (if applicable) and permanently removes your profile, call history, leaderboard entries, and stored recordings.',
            ),
            const SizedBox(height: 48),
            Center(
              child: Text(
                'Last Updated: November 2026 • Benchmark Apps LLC',
                style: GoogleFonts.lato(color: Colors.white38, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({required String title, required String content}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.oswald(
            color: const Color(0xFFFF8C00),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          content,
          style: GoogleFonts.lato(
            color: Colors.white70,
            fontSize: 15,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}
