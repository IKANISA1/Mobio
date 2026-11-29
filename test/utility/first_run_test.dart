import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobi_app/utility/app.dart';
import 'package:mobi_app/utility/models.dart';

void main() {
  testWidgets(
    'opens as a utility and saves both roles without requesting auth',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1050));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      int boardConnects = 0;
      String? saved;
      await tester.pumpWidget(
        MobioUtility(
          connectBoard: () async {
            boardConnects++;
            return null;
          },
          loadLocal: () async => null,
          saveLocal: (value) async {
            saved = value;
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your mobility toolkit'), findsOneWidget);
      expect(find.textContaining('sign in', findRichText: true), findsNothing);
      expect(find.text('Rwanda'), findsNothing);
      expect(find.text('Rides'), findsNothing);
      expect(find.text('Pay a contact'), findsOneWidget);
      await tester.tap(find.text('Set up country and shortcuts'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'WhatsApp number'),
        '+254 712 345 678',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Mobile money number or merchant ID',
        ),
        '00101',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'USSD shortcut'),
        '*334#',
      );
      await tester.tap(find.widgetWithText(SwitchListTile, 'Driver'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SwitchListTile, 'Passenger'));
      await tester.tap(find.text('Regular'));
      await tester.tap(find.text('Save on this device'));
      await tester.pumpAndSettle();
      final s = UtilitySettings.parse(saved);
      expect(s.whatsapp, '+254712345678');
      expect(s.money, '00101');
      expect(s.ussd, '*334#');
      expect(s.driver && s.passenger, isTrue);
      expect(s.driverMode, DriverMode.regular);
      expect(boardConnects, 0);
    },
  );
}
