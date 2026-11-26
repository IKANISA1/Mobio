import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobi_app/utility/app.dart';
import 'package:mobi_app/utility/models.dart';

const dialer = MethodChannel('mobio.utility/dialer');
const shortcut = '*334#';

void main() {
  Future<void> openUtility(WidgetTester tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(dialer, null)
        ..setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await tester.pumpWidget(
      MobioUtility(
        connectBoard: () async => throw StateError('Tools do not use Rides'),
        loadLocal: () async => const UtilitySettings(ussd: shortcut).encode(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Android passes the literal code only after an explicit tap',
    (tester) async {
      await openUtility(tester);
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(dialer, (
        call,
      ) async {
        calls.add(call);
        return true;
      });
      expect(calls, isEmpty);
      await tester.tap(find.text('Open in dialer'));
      await tester.pumpAndSettle();
      expect(calls.single.method, 'open');
      expect(calls.single.arguments, {'code': shortcut});
      expect(find.textContaining('then paste'), findsNothing);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'Android displays Copy fallback if the dialer declines',
    (tester) async {
      await openUtility(tester);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        dialer,
        (_) async => false,
      );
      await tester.tap(find.text('Open in dialer'));
      await tester.pumpAndSettle();
      expect(find.textContaining('then paste'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({TargetPlatform.android}),
  );

  testWidgets(
    'iOS copies the literal code and never offers the dialer bridge',
    (tester) async {
      await openUtility(tester);
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') calls.add(call);
          return null;
        },
      );
      expect(find.text('Open in dialer'), findsNothing);
      await tester.tap(find.byTooltip('Copy USSD code'));
      await tester.pumpAndSettle();
      expect(calls.single.arguments, {'text': shortcut});
      expect(find.text('Copied.'), findsOneWidget);
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );

  testWidgets(
    'a denied clipboard reports failure without claiming success',
    (tester) async {
      await openUtility(tester);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            throw PlatformException(code: 'clipboard-denied');
          }
          return null;
        },
      );
      await tester.tap(find.byTooltip('Copy USSD code'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Could not copy on this device.'), findsOneWidget);
      expect(find.text('Copied.'), findsNothing);
    },
    variant: const TargetPlatformVariant({TargetPlatform.iOS}),
  );
}
