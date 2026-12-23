import 'package:bhajan_sangraha/services/mandali_links.dart';
import 'package:bhajan_sangraha/services/mandali_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Codes got shorter so they can be read aloud and typed by hand. The whole
/// risk of that change is the groups that already exist: their ids are eight
/// characters, their QR codes are printed, and nothing may stop accepting
/// them.
void main() {
  test('a new code is 4 characters from the unambiguous alphabet', () {
    for (var i = 0; i < 300; i++) {
      final code = MandaliService.newCode();
      expect(code, hasLength(MandaliService.codeLength));
      expect(code, matches(RegExp(r'^[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{4}$')));
      // The characters people mishear or mistype must never appear.
      for (final banned in ['O', 'I', 'L', '0', '1']) {
        expect(code.contains(banned), isFalse, reason: 'contains $banned');
      }
    }
  });

  test('new codes are not all the same', () {
    final seen = {for (var i = 0; i < 200; i++) MandaliService.newCode()};
    expect(seen.length, greaterThan(100));
  });

  group('parseMandaliCode', () {
    test('accepts a bare 4-character code', () {
      expect(parseMandaliCode('AB23'), 'AB23');
      expect(parseMandaliCode('ab23'), 'AB23');
      expect(parseMandaliCode('  ab23 '), 'AB23');
    });

    test('still accepts a legacy 8-character code', () {
      // The whole point of the {4,8} range. A group created before the
      // change must keep working forever.
      expect(parseMandaliCode('ABCD2345'), 'ABCD2345');
    });

    test('accepts the link form at both lengths', () {
      expect(
        parseMandaliCode('https://bhajansangraha.org/m/AB23'),
        'AB23',
      );
      expect(
        parseMandaliCode('https://bhajansangraha.org/m/ABCD2345'),
        'ABCD2345',
      );
    });

    test('still reads QRs printed with the old host', () {
      expect(
        parseMandaliCode('https://bhajansangraha.pahadilabs.dev/m/AB23'),
        'AB23',
      );
    });

    test('tolerates query parameters a scanner appended', () {
      expect(
        parseMandaliCode(
          'https://bhajansangraha.org/m/AB23?utm_source=qr',
        ),
        'AB23',
      );
    });

    test('rejects what is too short, too long, or not a code', () {
      for (final bad in ['', 'AB2', 'ABCD23456', 'AB-2', 'hello world']) {
        expect(parseMandaliCode(bad), isNull, reason: bad);
      }
    });

    test('a link round-trips through mandaliLink', () {
      final code = MandaliService.newCode();
      expect(parseMandaliCode(mandaliLink(code)), code);
    });
  });
}
