import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_ocr/core/utils/nim_parser.dart';

void main() {
  test('accepts NIM with 8 to 15 digits', () {
    expect(NimParser.isValid('12345678'), isTrue);
    expect(NimParser.isValid('123456789012345'), isTrue);
  });

  test('rejects invalid length and non-digit barcode content', () {
    expect(NimParser.isValid('1234567'), isFalse);
    expect(NimParser.isValid('1234567890123456'), isFalse);
    expect(NimParser.isValid('1234 5678'), isFalse);
    expect(NimParser.isValid('1234A678'), isFalse);
  });
}
