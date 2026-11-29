import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobi_app/utility/app.dart';
import 'package:mobi_app/utility/board.dart';
import 'package:mobi_app/utility/models.dart';

class TestBoard implements RideBoard {
  final countries = <String>[];
  final ownCountries = <String>[];
  bool failFirstBrowse = false;
  List<RidePost> ownRows = [];
  Future<void> Function(String)? withdrawRequest;
  final withdrawals = <String>[];
  final publications = <String>[];
  Future<void> Function()? publishRequest;
  @override
  Future<List<RidePost>> browse(String country) async {
    countries.add(country);
    if (failFirstBrowse && countries.length == 1) throw StateError('Offline');
    return [];
  }

  @override
  Future<List<RidePost>> mine(String country) async {
    ownCountries.add(country);
    return ownRows;
  }

  @override
  Future<void> publish({
    required RidePublishAttempt attempt,
    required UtilitySettings settings,
    required bool offering,
    required String from,
    required String to,
    required DateTime when,
  }) async {
    publications.add(attempt.id);
    await publishRequest?.call();
  }

  @override
  Future<void> withdraw(String id) async {
    withdrawals.add(id);
    await withdrawRequest?.call(id);
  }
}

void main() {
  testWidgets('an uncertain publication retries the same locked ride post', (
    tester,
  ) async {
    final first = Completer<void>();
    final board = TestBoard()..publishRequest = () => first.future;
    await tester.pumpWidget(
      MobioUtility(
        rideBoardEnabled: true,
        connectBoard: () async => board,
        loadLocal: () async => const UtilitySettings(
          country: 'KE',
          driver: true,
          whatsapp: '+254712345678',
        ).encode(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rides'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New ride post'));
    await tester.pumpAndSettle();
    final from = find.widgetWithText(TextField, 'From (area or town)');
    final to = find.widgetWithText(TextField, 'To (area or town)');
    await tester.enterText(from, 'Town C');
    await tester.enterText(to, 'Town D');
    await tester.tap(find.text('Choose departure'));
    await tester.pumpAndSettle();
    final today = DateTime.now();
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    if (tomorrow.month != today.month) {
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(tomorrow.day.toString()).last);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final consent = find.byType(CheckboxListTile);
    await tester.ensureVisible(consent);
    await tester.tap(consent);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Publish'));
    await tester.pump();
    expect(board.publications, hasLength(1));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Posting…'), findsOneWidget);
    first.completeError(Exception('Response lost'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Publication not confirmed'), findsOneWidget);
    expect(tester.widget<TextField>(from).readOnly, isTrue);
    board.publishRequest = () async {};
    await tester.tap(find.text('Retry post'));
    await tester.pumpAndSettle();
    expect(board.publications, [
      board.publications.first,
      board.publications.first,
    ]);
    expect(find.text('New ride post'), findsOneWidget);
    expect(find.text('Retry post'), findsNothing);
  });

  testWidgets('a failed connection is retried only on demand and then reused', (
    tester,
  ) async {
    final next = Completer<RideBoard?>();
    final live = TestBoard();
    int connects = 0;
    await tester.pumpWidget(
      MobioUtility(
        rideBoardEnabled: true,
        loadLocal: () async => const UtilitySettings(country: 'KE').encode(),
        connectBoard: () {
          if (++connects == 1) {
            return Future<RideBoard?>.error(StateError('Temporary failure'));
          }
          return next.future;
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(connects, 0);
    await tester.tap(find.text('Rides'));
    await tester.pumpAndSettle();
    expect(connects, 1);
    expect(find.text('Retry connection'), findsOneWidget);
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    expect(find.text('Kenya'), findsOneWidget);
    await tester.tap(find.text('Rides'));
    await tester.pumpAndSettle();
    expect(connects, 1);
    await tester.tap(find.text('Retry connection'));
    await tester.pump();
    expect(connects, 2);
    expect(find.text('Retry connection'), findsNothing);
    next.complete(live);
    await tester.pumpAndSettle();
    expect(find.text('No ride posts yet.'), findsOneWidget);
    expect(live.countries, ['KE']);
    await tester.tap(find.text('Tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rides'));
    await tester.pumpAndSettle();
    expect(connects, 2);
    expect(live.countries, ['KE', 'KE']);
  });

  testWidgets(
    'null configuration and synchronous connection errors stay local',
    (tester) async {
      int connects = 0;
      await tester.pumpWidget(
        MobioUtility(
          rideBoardEnabled: true,
          loadLocal: () async => const UtilitySettings(country: 'ZA').encode(),
          connectBoard: () {
            if (++connects == 1) throw StateError('No connection');
            return Future.value(null);
          },
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rides'));
      await tester.pumpAndSettle();
      expect(find.text('Retry connection'), findsOneWidget);
      await tester.tap(find.text('Retry connection'));
      await tester.pumpAndSettle();
      expect(connects, 2);
      expect(find.text('Retry connection'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('list retry and My posts work without rebuilding the session', (
    tester,
  ) async {
    final board = TestBoard()..failFirstBrowse = true;
    int connects = 0;
    await tester.pumpWidget(
      MobioUtility(
        rideBoardEnabled: true,
        loadLocal: () async => const UtilitySettings(country: 'NG').encode(),
        connectBoard: () async {
          connects++;
          return board;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rides'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ride board unavailable. Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No ride posts yet.'), findsOneWidget);
    expect(board.countries, ['NG', 'NG']);
    await tester.tap(find.text('My posts'));
    await tester.pumpAndSettle();
    expect(board.ownCountries, ['NG']);
    expect(connects, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'withdrawal is single-flight and an uncertain result can be checked again',
    (tester) async {
      final pending = Completer<void>();
      final board = TestBoard()
        ..ownRows = [
          RidePost({
            'id': 'ride-1',
            'kind': 'offer',
            'driver_mode': 'oneOff',
            'origin': 'North',
            'destination': 'South',
            'departure_at': '2030-01-01T12:30:00Z',
            'whatsapp': '+250700000001',
          }),
        ]
        ..withdrawRequest = (_) => pending.future;
      await tester.pumpWidget(
        MobioUtility(
          rideBoardEnabled: true,
          loadLocal: () async => const UtilitySettings(country: 'RW').encode(),
          connectBoard: () async => board,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rides'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My posts'));
      await tester.pumpAndSettle();
      final button = find.widgetWithText(TextButton, 'Withdraw');
      await tester.tap(button);
      await tester.tap(button);
      await tester.pump();
      expect(board.withdrawals, ['ride-1']);
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Withdrawing…'))
            .onPressed,
        isNull,
      );
      pending.completeError(Exception('Local connection lost'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not confirm withdrawal. Try again.'),
        findsOneWidget,
      );
      board.withdrawRequest = (_) async {
        board.ownRows = [];
      };
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(board.withdrawals, ['ride-1', 'ride-1']);
      expect(find.text('No ride posts yet.'), findsOneWidget);
    },
  );
}
