import 'christmas_season_day.dart';

/// Home-screen artwork follows the fixed event, independently of birthday text.
class SeasonalAppIdentity {
  const SeasonalAppIdentity._(this.day);

  factory SeasonalAppIdentity.fromLocalDate(DateTime date) {
    final local = date.toLocal();
    final start = DateTime(christmasSeasonYear, DateTime.december, 1);
    return SeasonalAppIdentity._(
      local.isBefore(start) ? 0 : christmasSeasonDay(local),
    );
  }

  /// Zero is the bare, monochrome tree before the event; 25 holds forever.
  final int day;

  String get label =>
      day == 25 ? 'merry christmas!' : 'D-${25 - (day == 0 ? 1 : day)}';

  /// Null restores the primary bare-tree icon.
  String? get iconName =>
      day == 0 ? null : 'ChristmasDay${day.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is SeasonalAppIdentity && other.day == day;

  @override
  int get hashCode => day.hashCode;
}
