import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/utils/validators.dart';

void main() {
  group('password', () {
    test('rejects a password without a digit', () {
      expect(Validators.password('abcdef!'), contains('digit'));
    });

    test('rejects a password without a special character', () {
      expect(Validators.password('abc123'), contains('one of'));
    });

    test('rejects a password shorter than 6 characters', () {
      expect(Validators.password('a1!'), contains('6 characters'));
    });

    test('accepts a valid password', () {
      expect(Validators.password('abc123!'), isNull);
    });

    test('rejects an empty password', () {
      expect(Validators.password(''), contains('required'));
    });
  });

  group('email', () {
    test('accepts a normal email', () {
      expect(Validators.email('student@example.com'), isNull);
    });

    test('rejects a malformed email', () {
      expect(Validators.email('not-an-email'), isNotNull);
    });
  });

  group('phone', () {
    test('accepts exactly 11 digits, ignoring spaces and dashes', () {
      expect(Validators.phone('03001234567'), isNull);
      expect(Validators.phone('0300-123 4567'), isNull);
    });

    test('rejects shorter, longer or non-03 numbers', () {
      expect(Validators.phone('0300123456'), contains('11 digits'));
      expect(Validators.phone('030012345678'), contains('11 digits'));
      expect(Validators.phone('+923001234567'), contains('11 digits'));
      expect(Validators.phone('04001234567'), contains('starting with 03'));
    });

    test('rejects an empty number', () {
      expect(Validators.phone(''), contains('required'));
      expect(Validators.phone(null), contains('required'));
    });
  });

  group('card details', () {
    test('accepts a 16-digit card number', () {
      expect(Validators.cardNumber('1234567812345678'), isNull);
    });

    test('rejects a card number that is not 16 digits', () {
      expect(Validators.cardNumber('12345678'), isNotNull);
      expect(Validators.cardNumber('12345678123456789'), isNotNull);
    });

    test('rejects letters in the card number', () {
      expect(Validators.cardNumber('123456781234567a'), isNotNull);
    });

    test('accepts a 4-digit PIN and rejects other lengths', () {
      expect(Validators.cardPin('1234'), isNull);
      expect(Validators.cardPin('123'), isNotNull);
      expect(Validators.cardPin('12a4'), isNotNull);
    });

    test('accepts a 3-digit CVV and rejects other lengths', () {
      expect(Validators.cvv('123'), isNull);
      expect(Validators.cvv('12'), isNotNull);
      expect(Validators.cvv('1234'), isNotNull);
    });
  });

  group('quantity', () {
    test('accepts whole and decimal quantities', () {
      expect(Validators.quantity('1'), isNull);
      expect(Validators.quantity('0.5'), isNull);
      expect(Validators.quantity('100'), isNull);
    });

    test('rejects zero, negative and too-large quantities', () {
      expect(Validators.quantity('0'), isNotNull);
      expect(Validators.quantity('-1'), isNotNull);
      expect(Validators.quantity('100.01'), isNotNull);
    });

    test('rejects more than 2 decimal places', () {
      expect(Validators.quantity('1.234'), isNotNull);
    });

    test('rejects text and empty input', () {
      expect(Validators.quantity('abc'), isNotNull);
      expect(Validators.quantity(''), isNotNull);
    });

    test('parseQuantity returns the parsed value for valid input', () {
      expect(Validators.parseQuantity('0.5'), 0.5);
      expect(Validators.parseQuantity('invalid'), isNull);
    });
  });

  group('address and distance', () {
    test('accepts an address with at least 5 characters', () {
      expect(Validators.address('House 12'), isNull);
    });

    test('rejects a short or empty address', () {
      expect(Validators.address('abcd'), isNotNull);
      expect(Validators.address('    '), isNotNull);
    });

    test('distance must be a finite number greater than zero', () {
      expect(Validators.distance('0.1'), isNull);
      expect(Validators.distance('0'), isNotNull);
      expect(Validators.distance('-2'), isNotNull);
      expect(Validators.distance('abc'), isNotNull);
      expect(Validators.distance('Infinity'), isNotNull);
      expect(Validators.distance('NaN'), isNotNull);
    });
  });

  group('complaint', () {
    test('accepts 1 to 500 characters and rejects longer text', () {
      expect(Validators.complaint(''), isNotNull);
      expect(Validators.complaint('Where is my order?'), isNull);
      expect(Validators.complaint('a' * 500), isNull);
      expect(Validators.complaint('a' * 501), contains('500'));
    });
  });

  group('profile fields and limits', () {
    test('name requires 2 to 100 characters', () {
      expect(Validators.name(''), contains('required'));
      expect(Validators.name('A'), contains('2'));
      expect(Validators.name('Al'), isNull);
      expect(Validators.name('a' * 100), isNull);
      expect(Validators.name('a' * 101), contains('100'));
    });

    test('username is required and capped at 50 characters', () {
      expect(Validators.username(''), contains('required'));
      expect(Validators.username('a' * 50), isNull);
      expect(Validators.username('a' * 51), contains('50'));
    });

    test('email is capped at 254 characters', () {
      final prefix = 'a' * (254 - '@example.com'.length);
      expect(Validators.email('$prefix@example.com'), isNull);
      expect(Validators.email('a$prefix@example.com'), contains('254'));
    });

    test('address, reason, license and vehicle limits are enforced', () {
      expect(Validators.address('a' * 300), isNull);
      expect(Validators.address('a' * 301), contains('300'));
      expect(Validators.returnReason('a' * 300), isNull);
      expect(Validators.returnReason('a' * 301), contains('300'));
      expect(Validators.licenseNumber('L' * 50), isNull);
      expect(Validators.licenseNumber('L' * 51), contains('50'));
      expect(Validators.vehicleNumber('V' * 50), isNull);
      expect(Validators.vehicleNumber('V' * 51), contains('50'));
      expect(Validators.cnic('12345-1234567-1'), isNull);
      expect(Validators.cnic('12345'), contains('13 digits'));
    });
  });
}
