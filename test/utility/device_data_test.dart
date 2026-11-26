import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobi_app/utility/app.dart';
import 'package:mobi_app/utility/models.dart';

void main() {
  testWidgets('reset is local, explicit and does not connect the ride board', (
    tester,
  ) async {
    var writes = 0;
    var connects = 0;
    String? saved;
    await tester.pumpWidget(
      MobioUtility(
        connectBoard: () async {
          connects++;
          return null;
        },
        loadLocal: () async => const UtilitySettings(
          country: 'RW',
          whatsapp: '+250788000000',
          driver: true,
        ).encode(),
        saveLocal: (value) async {
          writes++;
          saved = value;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('+250788000000'), findsOneWidget);
    await tester.tap(find.byTooltip('Privacy and device data'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('does not clear your clipboard'),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(writes, 0);
    await tester.tap(find.byTooltip('Privacy and device data'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear saved setup'));
    await tester.pumpAndSettle();
    expect(writes, 1);
    expect(connects, 0);
    expect(UtilitySettings.parse(saved).country, isNull);
    expect(UtilitySettings.parse(saved).whatsapp, isEmpty);
    expect(UtilitySettings.parse(saved).driver, isFalse);
    expect(find.text('+250788000000'), findsNothing);
    expect(find.text('Your mobility toolkit'), findsOneWidget);
  });
  testWidgets('local-only mode exposes Tools and Setup, but no board route', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1050));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var connects = 0;
    await tester.pumpWidget(
      MobioUtility(
        rideBoardEnabled: false,
        connectBoard: () async {
          connects++;
          return null;
        },
        loadLocal: () async => const UtilitySettings(country: 'RW').encode(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Rides'), findsNothing);
    await tester.tap(find.text('Set up country and shortcuts'));
    await tester.pumpAndSettle();
    expect(find.text('Save on this device'), findsOneWidget);
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    expect(find.text('Rwanda'), findsOneWidget);
    expect(connects, 0);
  });
}
