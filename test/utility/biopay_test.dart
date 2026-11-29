import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobi_app/utility/app.dart';
import 'package:mobi_app/utility/biopay.dart';
import 'package:mobi_app/utility/models.dart';
import 'package:mobi_app/utility/operator_catalog.dart';

const dialer = MethodChannel('mobio.utility/dialer');
const wallet = '+254700000001';
const payer = '+233240000002';
const kenya = (label: 'Kenya', currency: 'KES', decimals: 2);

void main() {
  test(
    'keeps domestic numbers and validates country-specific decimal precision',
    () {
      expect(paymentPhone('0700 000 001'), '0700000001');
      expect(paymentPhone('+254 700 000 001'), wallet);
      for (final bad in ['*182#', '+254700000001;2', '+254700000001\n0']) {
        expect(paymentPhone(bad), isNull);
      }
      for (final bad in ['0', '-1', '1.2', '010', '1e3', '1234567890']) {
        expect(paymentAmount(bad, 0), isNull);
      }
      expect(paymentAmount(' 1500 ', 0), '1500');
      expect(paymentAmount('0.25', 2), '0.25');
      expect(paymentAmount('1.234', 2), isNull);
    },
  );

  test(
    'directory contains all 54 markets independently of catalog coverage',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final directory = await PaymentDirectory.load(
        Future.error(const FormatException('fixture: catalog unavailable')),
      );
      expect(directory.countries.keys.toSet(), africa.keys.toSet());
      expect(directory.countries['TG']?.currency, 'XOF');
      expect(directory.countries['TN']?.decimals, 3);
      expect(directory.operators('ER'), isEmpty);
    },
  );

  test(
    'link contains only the receiving number and amount in its fragment',
    () {
      final origin = paymentRequestOrigin('https://payments.example')!;
      final link = paymentRequestLink(origin, 'KE', wallet, '1500', kenya)!;
      expect(link.path, '/momo-request/');
      expect(link.hasQuery, isFalse);
      expect(Uri.splitQueryString(link.fragment), {
        'v': '2',
        'cc': 'KE',
        'cur': 'KES',
        'to': wallet,
        'amount': '1500',
      });
      final draft = payerWhatsAppLink(
        payer,
        paymentRequestMessage(wallet, '1500', kenya, link),
      )!;
      expect(draft.host, 'wa.me');
      expect(draft.path, '/233240000002');
      expect(draft.queryParameters['text'], contains(link.toString()));
      expect(draft.queryParameters['text'], isNot(contains(payer)));
      expect(paymentRequestLink(null, 'KE', wallet, '1500', kenya), isNull);
      for (final unsafe in [
        'http://payments.example',
        'https://payments.example/elsewhere',
        'https://user@payments.example',
        'https://payments.example/#anything',
      ]) {
        expect(paymentRequestOrigin(unsafe), isNull);
      }
    },
  );

  Future<void> open(
    WidgetTester tester, {
    String origin = 'https://payments.example',
    String initialCountry = 'KE',
  }) async {
    final data = PaymentDirectory.parse(
      File('assets/utility/payment_countries.json').readAsStringSync(),
      OperatorCatalog.parse(
        File('assets/utility/operator_menus.json').readAsStringSync(),
      ),
    );
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MobioUtility(
        connectBoard: () async => throw StateError('Tools do not use backend'),
        rideBoardEnabled: false,
        loadLocal: () async =>
            UtilitySettings(country: initialCountry, money: wallet).encode(),
        bioPayRequestOrigin: origin,
        loadPaymentDirectory: () async => data,
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() {
      tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(bioPayChannel, null)
        ..setMockMethodCallHandler(dialer, null);
    });
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    await Scrollable.ensureVisible(tester.element(target), alignment: 0.4);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Android picks an individual number; only Pay opens literal carrier menu',
    (tester) async {
      final calls = <MethodCall>[];
      await open(tester);
      tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(bioPayChannel, (call) async {
          calls.add(call);
          return {'name': 'Synthetic Payee', 'number': '0700 000 002'};
        })
        ..setMockMethodCallHandler(dialer, (call) async {
          calls.add(call);
          return true;
        });
      await tap(tester, 'Pay a contact');
      await tester.tap(find.byType(DropdownButtonFormField<OperatorMenu>));
      await tester.pumpAndSettle();
      await tap(tester, 'M-Pesa · Safaricom');
      await tap(tester, 'Choose from contacts');
      expect(find.text('Synthetic Payee'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).last, '1500');
      await tap(tester, 'Review payment');
      expect(find.text('1500 KES'), findsOneWidget);
      expect(calls.map((call) => call.method), ['pickPhone']);
      await tap(tester, 'Pay · open wallet dialer');
      expect(calls.last.arguments, {'code': '*334#'});
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'iOS contact request shares a link without exporting the payer',
    (tester) async {
      final calls = <MethodCall>[];
      await open(tester);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bioPayChannel,
        (call) async {
          calls.add(call);
          return call.method == 'pickPhone'
              ? {'name': 'Synthetic Payer', 'number': payer}
              : true;
        },
      );
      await tap(tester, 'Request payment');
      await tap(tester, 'Choose from contacts');
      await tester.enterText(find.byType(TextFormField).last, '1500');
      await tap(tester, 'Review request');
      expect(calls.length, 1);
      await tap(tester, 'Share payment link');
      final text = (calls.last.arguments as Map)['text'] as String;
      expect(calls.last.method, 'shareText');
      expect(text, contains('https://payments.example/momo-request/#v=2'));
      expect(text, isNot(contains(payer)));
      expect(text, isNot(contains('Synthetic Payer')));
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'cancelled picker leaves manual entry and amount validation available',
    (tester) async {
      await open(tester, origin: '');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        bioPayChannel,
        (_) async => null,
      );
      await tap(tester, 'Request payment');
      await tap(tester, 'Choose from contacts');
      await tap(tester, 'Review request');
      expect(
        find.text('Enter a positive amount in the selected currency.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextFormField).first, payer);
      await tester.enterText(find.byType(TextFormField).last, '1500');
      await tap(tester, 'Review request');
      expect(find.text('Share payment link'), findsNothing);
      expect(find.text('Share instructions'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'unavailable contact picker preserves a manually entered payer',
      (tester) async {
        final calls = <String>[];
        await open(tester, origin: '');
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          bioPayChannel,
          (call) async {
            calls.add(call.method);
            throw PlatformException(code: 'CONTACT_UNAVAILABLE');
          },
        );
        await tap(tester, 'Request payment');
        await tester.enterText(find.byType(TextFormField).first, payer);
        await tap(tester, 'Choose from contacts');
        expect(
          find.text(
            'Contacts could not open. You can type the number instead.',
          ),
          findsOneWidget,
        );
        final fields = tester.widgetList<EditableText>(
          find.byType(EditableText),
        );
        expect(fields.first.controller.text, payer);
        await tester.enterText(find.byType(TextFormField).last, '1500');
        await tap(tester, 'Review request');
        expect(find.text('Share instructions'), findsOneWidget);
        expect(calls, ['pickPhone']);
      },
      variant: TargetPlatformVariant({platform}),
    );
  }

  const fallbackMarkets = {
    'CV': 'CVE',
    'DZ': 'DZD',
    'ER': 'ERN',
    'GN': 'GNF',
    'MU': 'MUR',
    'SC': 'SCR',
    'ST': 'STN',
  };
  test('release fixture covers every market without a documented menu', () {
    final catalog = OperatorCatalog.parse(
      File('assets/utility/operator_menus.json').readAsStringSync(),
    );
    expect(
      africa.keys.where((code) => catalog.forCountry(code).isEmpty).toSet(),
      fallbackMarkets.keys.toSet(),
    );
  });

  for (final market in fallbackMarkets.entries) {
    testWidgets(
      '${market.key} prepares payment details without guessing a dial code',
      (tester) async {
        final dialerCalls = <MethodCall>[];
        await open(tester, initialCountry: market.key);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(dialer, (
          call,
        ) async {
          dialerCalls.add(call);
          return true;
        });
        await tap(tester, 'Pay a contact');
        expect(
          find.textContaining('No operator menu is verified'),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextFormField).first, '071234567');
        await tester.enterText(find.byType(TextFormField).last, '100');
        await tap(tester, 'Review payment');
        expect(find.text('100 ${market.value}'), findsOneWidget);
        expect(find.text('Pay · open wallet dialer'), findsNothing);
        expect(find.text('Copy number'), findsOneWidget);
        expect(dialerCalls, isEmpty);
      },
      variant: const TargetPlatformVariant({TargetPlatform.android}),
    );
  }
}
