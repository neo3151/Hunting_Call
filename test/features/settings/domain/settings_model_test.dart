import 'package:flutter_test/flutter_test.dart';
import 'package:outcall/features/settings/domain/settings_model.dart';

void main() {
  group('AppSettings - liveActivitiesEnabled', () {
    test('defaults to true', () {
      const settings = AppSettings();
      expect(settings.liveActivitiesEnabled, isTrue);
    });

    test('copyWith updates liveActivitiesEnabled', () {
      const settings = AppSettings();
      final updated = settings.copyWith(liveActivitiesEnabled: false);
      expect(updated.liveActivitiesEnabled, isFalse);
    });

    test('serialization roundtrip preserves flag', () {
      const settings = AppSettings(liveActivitiesEnabled: false);
      final map = settings.toMap();
      final reconstructed = AppSettings.fromMap(map);
      expect(reconstructed.liveActivitiesEnabled, isFalse);
    });

    test('fromMap falls back to true if missing', () {
      final map = const AppSettings().toMap();
      map.remove('liveActivitiesEnabled');
      final reconstructed = AppSettings.fromMap(map);
      expect(reconstructed.liveActivitiesEnabled, isTrue);
    });
  });
}
