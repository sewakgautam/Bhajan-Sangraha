import 'package:bhajan_sangraha/l10n/app_localizations.dart';
import 'package:bhajan_sangraha/models/mandali.dart';
import 'package:bhajan_sangraha/services/join_requests.dart';
import 'package:bhajan_sangraha/widgets/mandali_requests.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Read and tapped by elderly people on small phones with the text turned up.
void main() {
  for (final locale in AppLocalizations.supportedLocales) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('fits a small phone, $locale at $scale', (tester) async {
        tester.view.physicalSize = const Size(320, 1600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 1600),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    JoinRequestsCard(
                      mandali: const Mandali(
                        id: 'AAAA',
                        name: 'M',
                        createdBy: 'a',
                        admins: ['a'],
                        mode: MandaliMode.line,
                      ),
                      requests: [
                        const MandaliRequest(uid: 'b', name: 'माया'),
                        MandaliRequest(uid: 'c', name: 'लामो नाम ' * 7),
                      ],
                    ),
                    PendingJoinCard(
                      pending: PendingJoin(
                        id: 'AAAA',
                        name: 'शिव मण्डली ' * 5,
                        declined: true,
                      ),
                      onAnswered: () {},
                      onDismiss: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final button in [
          ...find.byType(FilledButton).evaluate(),
          ...find.byType(OutlinedButton).evaluate(),
          ...find.byType(IconButton).evaluate(),
        ]) {
          expect(button.size!.height, greaterThanOrEqualTo(40));
        }
      });
    }
  }
}
