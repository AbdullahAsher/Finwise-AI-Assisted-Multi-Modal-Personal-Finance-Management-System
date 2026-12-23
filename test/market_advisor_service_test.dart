import 'package:finwise/services/market_advisor_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = MarketAdvisorService.instance;

  group('MarketAdvisorService', () {
    test('caps price history at 50 points', () {
      final seed = List<double>.generate(50, (index) => index.toDouble());

      final updated = service.appendHistoryForTest(seed, 50);

      expect(updated.length, 50);
      expect(updated.first, 1);
      expect(updated.last, 50);
    });

    test('enforces 30 percent max investment cap', () {
      final advice = service.getInvestmentAdvice(25000);

      expect(advice.percentage, 30);
      expect(advice.maxInvestAmount, 7500);
    });

    test('returns BUY when current price is inside buy zone', () {
      final result = service.checkSignal(100500, 98000, 102000, 107000, 111000);

      expect(result.signal, 'BUY');
      expect(result.message, contains('buy zone'));
    });

    test('returns SELL when current price is inside sell zone', () {
      final result = service.checkSignal(108500, 98000, 102000, 107000, 111000);

      expect(result.signal, 'SELL');
      expect(result.message, contains('sell zone'));
    });

    test('returns WATCH when current price is between zones', () {
      final result = service.checkSignal(103400, 98000, 102000, 107000, 111000);

      expect(result.signal, 'WATCH');
      expect(result.message, contains('between zones'));
    });
  });
}
