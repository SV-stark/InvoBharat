class TdsPreset {
  final String label;
  final double ratePercent;

  const TdsPreset({required this.label, required this.ratePercent});
}

class TdsCalculation {
  final double tdsAmount;
  final double netCashAmount;

  const TdsCalculation({required this.tdsAmount, required this.netCashAmount});
}

class TdsUtils {
  static const List<TdsPreset> defaultPresets = [
    TdsPreset(label: '1% (194C Ind)', ratePercent: 1.0),
    TdsPreset(label: '2% (194C Co)', ratePercent: 2.0),
    TdsPreset(label: '10% (194J)', ratePercent: 10.0),
  ];

  /// Calculates TDS on [taxableBase] (or [balanceDue] if [taxableBase] <= 0)
  /// and returns the corresponding [netCashAmount] to settle [balanceDue].
  static TdsCalculation calculate({
    required final double balanceDue,
    required final double ratePercent,
    final double? taxableBase,
  }) {
    if (balanceDue <= 0 || ratePercent <= 0) {
      return TdsCalculation(
        tdsAmount: 0.0,
        netCashAmount: balanceDue < 0 ? 0.0 : balanceDue,
      );
    }
    final base = (taxableBase != null && taxableBase > 0)
        ? taxableBase
        : balanceDue;
    final rawTds = ((base * ratePercent / 100.0) * 100).round() / 100.0;
    final clampedTds = rawTds > balanceDue ? balanceDue : rawTds;
    final netCash = ((balanceDue - clampedTds) * 100).round() / 100.0;
    return TdsCalculation(
      tdsAmount: clampedTds,
      netCashAmount: netCash < 0 ? 0.0 : netCash,
    );
  }
}
