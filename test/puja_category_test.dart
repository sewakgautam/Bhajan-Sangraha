import 'package:bhajan_sangraha/models/puja.dart';
import 'package:flutter_test/flutter_test.dart';

Puja puja(Map<String, dynamic> data) => Puja.fromFirestore('x', data);

void main() {
  test('a known category is kept', () {
    for (final c in pujaCategories) {
      expect(puja({'category': c}).categoryKey, c);
    }
  });

  test('a missing or unknown category still lands on the list', () {
    expect(puja({}).categoryKey, 'other');
    expect(puja({'category': ''}).categoryKey, 'other');
    expect(puja({'category': 'from-a-newer-build'}).categoryKey, 'other');
  });
}
