import 'package:flutter_test/flutter_test.dart';
import 'package:invobharat/utils/tds_utils.dart';

void main() {
  group('TdsUtils.calculate', () {
    test('calculates 10% 194J TDS on taxable base and adjusts net cash', () {
      final result = TdsUtils.calculate(
        balanceDue: 11800.0,
        ratePercent: 10.0,
        taxableBase: 10000.0,
      );

      expect(result.tdsAmount, 1000.0);
      expect(result.netCashAmount, 10800.0);
    });

    test('falls back to balanceDue when taxableBase is null or zero', () {
      final result = TdsUtils.calculate(balanceDue: 5000.0, ratePercent: 2.0);

      expect(result.tdsAmount, 100.0);
      expect(result.netCashAmount, 4900.0);
    });

    test('clamps TDS to balanceDue when calculated TDS exceeds balanceDue', () {
      final result = TdsUtils.calculate(
        balanceDue: 500.0,
        ratePercent: 10.0,
        taxableBase: 10000.0,
      );

      expect(result.tdsAmount, 500.0);
      expect(result.netCashAmount, 0.0);
    });

    test('returns zero TDS when balanceDue or ratePercent is <= 0', () {
      final result = TdsUtils.calculate(balanceDue: 1000.0, ratePercent: 0.0);

      expect(result.tdsAmount, 0.0);
      expect(result.netCashAmount, 1000.0);
    });
  });
}
