import 'package:assignment/parsers/card_parser.dart';
import 'package:assignment/parsers/passbook_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Luhn validation', () {
    test('accepts a valid card number and rejects an invalid number', () {
      expect(isValidCard('4111 1111 1111 1111'), isTrue);
      expect(isValidCard('4111 1111 1111 1112'), isFalse);
    });
  });

  group('Card parser', () {
    test('extracts card number, expiry, and holder from noisy OCR text', () {
      final details = parseCard('''
        VISA PLATINUM
        4I11 1111 1111 1111
        VALID THRU I2-2S
        RAHUL KUMAR
      ''');

      expect(details.cardNumber, '4111111111111111');
      expect(details.expiryDate, '12/25');
      expect(details.cardHolderName, 'RAHUL KUMAR');
      expect(details.maskedNumber, 'XXXX XXXX XXXX 1111');
    });
  });

  group('Passbook parser', () {
    test(
      'extracts account holder, account number, and IFSC from noisy text',
      () {
        final details = parsePassbook('''
        EXAMPLE BANK
        Branch: MG Road
        Name: Mr. Rahul Kumar
        CIF: 9876543210
        Savings Account No: 12O345678901
        IFSC: SBIN0001234
      ''');

        expect(details.accountHolderName, 'RAHUL KUMAR');
        expect(details.accountNumber, '120345678901');
        expect(details.ifscCode, 'SBIN0001234');
      },
    );
  });
}
