import 'package:d_day_display/seasonal_app_identity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every event day has its matching icon and countdown caption', () {
    for (var day = 1; day <= 25; day++) {
      final identity =
          SeasonalAppIdentity.fromLocalDate(DateTime(2026, 12, day, 23, 59));
      expect(identity.day, day);
      expect(
          identity.iconName, 'ChristmasDay${day.toString().padLeft(2, '0')}');
      expect(identity.label, day == 25 ? 'merry christmas!' : 'D-${25 - day}');
    }
    expect(
        SeasonalAppIdentity.fromLocalDate(DateTime(2026, 12, 5)).label, 'D-20');
    expect(
        SeasonalAppIdentity.fromLocalDate(DateTime(2026, 12, 6)).label, 'D-19');
  });

  test('before the event the primary bare tree has the first-day caption', () {
    for (final date in [
      DateTime(2025, 12, 25),
      for (var month = 1; month < 12; month++) DateTime(2026, month, 1),
      DateTime(2026, 11, 30, 23, 59, 59),
    ]) {
      final identity = SeasonalAppIdentity.fromLocalDate(date);
      expect(identity.day, 0, reason: '$date');
      expect(identity.iconName, isNull, reason: '$date');
      expect(identity.label, 'D-24', reason: '$date');
    }
  });

  test('Christmas artwork and greeting never reset in later years', () {
    final christmas = SeasonalAppIdentity.fromLocalDate(DateTime(2026, 12, 25));
    for (final date in [
      DateTime(2026, 12, 25, 23, 59, 59),
      DateTime(2026, 12, 26),
      DateTime(2026, 12, 31, 23, 59, 59),
      DateTime(2027, 1, 1),
      DateTime(2027, 11, 30),
      DateTime(2027, 12, 1),
      DateTime(2027, 12, 5),
      DateTime(2027, 12, 6),
      DateTime(2028, 2, 29),
      DateTime(2030, 12, 25),
    ]) {
      final identity = SeasonalAppIdentity.fromLocalDate(date);
      expect(identity, christmas, reason: '$date');
      expect(identity.hashCode, christmas.hashCode);
      expect(identity.iconName, 'ChristmasDay25');
      expect(identity.label, 'merry christmas!');
    }
  });

  test('UTC instants use local calendar boundaries at start and Christmas', () {
    for (final local in [
      DateTime(2026, 11, 30, 23, 59, 59),
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 24, 23, 59, 59),
      DateTime(2026, 12, 25),
    ]) {
      expect(SeasonalAppIdentity.fromLocalDate(local.toUtc()),
          SeasonalAppIdentity.fromLocalDate(local));
    }
  });
}
