import 'package:finwise/services/category_suggester_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = CategorySuggesterService.instance;

  group('CategorySuggesterService', () {
    test('uses receipt merchant signals for food', () {
      expect(service.suggestCategory('zinger burger fries', 'KFC'), 'Food');
    });

    test('classifies pharmacy and clinic receipts as medicine', () {
      expect(
        service.suggestCategory('receipt items prescription panadol', 'Clinix'),
        'Medicine',
      );
    });

    test('classifies utility providers as utilities', () {
      expect(
        service.suggestCategory('monthly electricity bill', 'LESCO'),
        'Utilities',
      );
      expect(
        service.suggestCategory('internet package recharge', 'PTCL'),
        'Utilities',
      );
    });

    test('classifies clothing merchants as shopping', () {
      expect(
        service.suggestCategory('shirt dress bag', 'Outfitters'),
        'Shopping',
      );
    });

    test('classifies petrol receipts as transport', () {
      expect(
        service.suggestCategory('fuel petrol', 'Attock Petroleum'),
        'Transport',
      );
    });

    test('classifies bakery receipts as food', () {
      expect(
        service.suggestCategory(
          'decent special biscuit net payable amount',
          'Decent Bakery & Sweets',
        ),
        'Food',
      );
    });

    test('classifies LAMA retail receipts as shopping', () {
      expect(
        service.suggestCategory(
          'lama retail pvt ltd net total item code gross retail value',
          'LAMA',
        ),
        'Shopping',
      );
    });

    test('classifies mart and cash n carry receipts as groceries', () {
      expect(
        service.suggestCategory(
          'daal sugar rice cooking oil tea sauce net total shopping bag',
          'MART',
        ),
        'Groceries',
      );
      expect(
        service.suggestCategory(
          'chips milk drink toothpaste small shopping bag amount payable',
          'Peers Cash n Carry',
        ),
        'Groceries',
      );
    });

    test('does not use market alone as a confident grocery signal', () {
      expect(
        service.suggestCategory('market adjustment line', 'Online Receipt'),
        isNull,
      );
    });

    test('classifies representative merchants from the full alias list', () {
      expect(service.suggestCategory('', 'Monal Restaurant'), 'Food');
      expect(service.suggestCategory('', 'Naheed Cash & Carry'), 'Groceries');
      expect(service.suggestCategory('', 'Sapphire'), 'Shopping');
      expect(service.suggestCategory('', 'StormFiber'), 'Utilities');
      expect(service.suggestCategory('', 'Daewoo Express'), 'Transport');
      expect(service.suggestCategory('', 'D-Watson Pharmacy'), 'Medicine');
      expect(service.suggestCategory('', 'LUMS'), 'Education');
      expect(service.suggestCategory('', 'Meezan Bank Savings'), 'Savings');
      expect(service.suggestCategory('', 'Nabila Salon'), 'Self Care');
      expect(service.suggestCategory('', 'Archies Gallery'), 'Gifts');
      expect(service.suggestCategory('', 'Edhi Foundation'), 'Donations');
      expect(service.suggestCategory('', 'Zameen.com'), 'Rent');
      expect(service.suggestCategory('', 'Universal Cinemas'), 'Entertainment');
      expect(service.suggestCategory('', 'TCS Express'), 'Other');
    });
  });
}
