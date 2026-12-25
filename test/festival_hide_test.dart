import 'dart:io';

import 'package:bhajan_sangraha/l10n/app_localizations.dart';
import 'package:bhajan_sangraha/models/festival.dart';
import 'package:bhajan_sangraha/services/festival_service.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/widgets/festival_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Festival festival(String id, DateTime date) => Festival(
  id: id,
  nameDevanagari: id,
  nameEnglish: id,
  categoryId: 'devi',
  date: date,
);

void main() {
  final now = festival('dashain', DateTime(2027, 10, 9));
  final nextYear = festival('dashain', DateTime(2028, 9, 27));
  final other = festival('tihar', DateTime(2027, 10, 29));

  test('closing the card hides that festival, that year, only', () async {
    final dir = Directory.systemTemp.createTempSync();
    await HiveService.instance.init(testPath: dir.path);
    final service = FestivalService.instance;
    expect(service.notHidden([now]), [now]);

    await service.hide([now]);

    expect(service.notHidden([now]), isEmpty);
    expect(service.notHidden([other, nextYear]), [other, nextYear]);
  });

  testWidgets('the close button does not also open the bhajans', (t) async {
    var opened = 0, closed = 0;
    await t.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: FestivalBanner(
            festival: now,
            festivalName: 'Dashain',
            categoryLabel: '',
            onTap: () => opened++,
            onDismiss: () => closed++,
          ),
        ),
      ),
    );
    await t.tap(find.byTooltip('Hide this'));
    expect((opened, closed), (0, 1));
  });
}
