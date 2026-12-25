import 'dart:convert';
import 'dart:io';

import 'package:bhajan_sangraha/models/puja.dart';
import 'package:bhajan_sangraha/services/greeting_service.dart';
import 'package:bhajan_sangraha/utils/puja_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final raw =
      jsonDecode(File('test/fixtures/pujas.json').readAsStringSync()) as List;
  List<Puja> load({bool keywords = true}) => [
    for (final p in raw.cast<Map<String, dynamic>>())
      Puja.fromFirestore(p['id'] as String, {
        ...p,
        if (!keywords) 'keywords': null,
      }),
  ];
  final pujas = load();
  List<String> ids(String q, [List<Puja>? from]) => [
    for (final p in searchPujas(from ?? pujas, q)) p.id,
  ];

  test('one puja, three ways of writing it', () {
    for (final q in ['तुलसी', 'tulsi', 'Tulasi puja', 'basil']) {
      expect(ids(q).first, 'Tulashi', reason: q);
    }
    for (final q in ['लक्ष्मी', 'laxmi', 'lakshmi pooja', 'लक्ष्मि पुजा']) {
      expect(ids(q).first, 'lakshmi', reason: q);
    }
    for (final q in ['सूर्य', 'surya', 'sun', 'सुर्य']) {
      expect(ids(q).first, 'Surya', reason: q);
    }
    for (final q in ['साँझ', 'evening', 'saanjh', 'diyo']) {
      expect(ids(q).first, 'Sajha-puja', reason: q);
    }
  });

  test('puja and vidhi do not hide what was asked for', () {
    // पञ्चायतन worships Shiva too, so it belongs here, after his own.
    for (final q in ['shiv puja vidhi', 'शिव पूजा']) {
      expect(ids(q).take(2).toSet(), {'shiva', 'shiva-nitya'}, reason: q);
      expect(ids(q).skip(2), ['panchayatan'], reason: q);
    }
    expect(ids('puja'), hasLength(greaterThan(10)));
  });

  test('every word has to match', () {
    expect(ids('shiva morning'), ['shiva-nitya']);
    expect(ids('shiva tihar'), isEmpty);
  });

  test('a slip of the finger is forgiven only when nothing else matches', () {
    expect(ids('ganehs').first, 'ganesh');
    expect(ids('krishan').first, 'Krishna-puja');
    expect(ids('zzzzzz'), isEmpty);
    expect(ids('  '), isEmpty);
  });

  test('a puja without keywords is still found in Roman', () {
    final bare = load(keywords: false);
    for (final (q, id) in [
      ('surya', 'Surya'),
      ('tulsi', 'Tulashi'),
      ('ganesh', 'ganesh'),
      ('laxmi', 'lakshmi'),
      ('kirtan', 'Bhajan-start'),
    ]) {
      expect(ids(q, bare), contains(id), reason: q);
    }
  });

  test('the greeting follows the weekday', () {
    String on(int day) => GreetingService.instance
        .greetingFor(DateTime(2026, 12, day))
        .categoryId;
    expect(on(25), 'devi'); // Friday
    expect(on(28), 'shiv'); // Monday
    expect(
      [for (var d = 21; d < 28; d++) on(d)],
      ['shiv', 'ganesh', 'krishna', 'bishnu', 'devi', 'hanuman', 'surya'],
    );
  });
}
