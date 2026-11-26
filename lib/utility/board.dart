import 'dart:math';

import 'package:mobi_app/utility/models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class RideBoard {
  Future<List<RidePost>> browse(String country);
  Future<List<RidePost>> mine(String country);
  Future<void> publish({
    required RidePublishAttempt attempt,
    required UtilitySettings settings,
    required bool offering,
    required String from,
    required String to,
    required DateTime when,
  });
  Future<void> withdraw(String id);
}

/// One in-memory submission intent. Never retries silently or changes owner.
class RidePublishAttempt {
  RidePublishAttempt() : id = _uuid();

  final String id;
  String? _owner;

  static String _uuid() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

class RidePost {
  RidePost(Map<String, dynamic> row)
    : id = row['id'] as String,
      offering = row['kind'] == 'offer',
      from = row['origin'] as String,
      to = row['destination'] as String,
      when = DateTime.parse(row['departure_at'] as String).toLocal(),
      whatsapp = row['whatsapp'] as String,
      regular = row['driver_mode'] == 'regular';

  final String id, from, to, whatsapp;
  final DateTime when;
  final bool offering, regular;
}

class SupabaseRideBoard implements RideBoard {
  SupabaseRideBoard(this.client);
  final SupabaseClient client;
  Future<void>? _connecting;

  Future<void> _isolate() async {
    final user = client.auth.currentUser;
    if (user != null && !user.isAnonymous) {
      // Never access utility rows through an old, phone-verified consumer session.
      // The utility initializes with a distinct on-device key.
      throw StateError('Unexpected session type.');
    }
    if (user == null) {
      final connecting = _connecting ??= client.auth.signInAnonymously().then(
        (_) {},
      );
      try {
        await connecting;
      } finally {
        if (identical(_connecting, connecting)) _connecting = null;
      }
    }
    if (client.auth.currentUser?.isAnonymous != true) {
      throw StateError('Anonymous ride board session was not established.');
    }
  }

  static const fields =
      'id,kind,origin,destination,departure_at,whatsapp,driver_mode';
  @override
  Future<List<RidePost>> browse(String country) async {
    await _isolate();
    final rows = await client
        .from('mobio_utility_posts')
        .select(fields)
        .eq('country', country)
        .eq('status', 'open')
        .gt('departure_at', DateTime.now().toUtc().toIso8601String())
        .order('departure_at')
        .limit(100);
    return rows.map(RidePost.new).toList();
  }

  @override
  Future<List<RidePost>> mine(String country) async {
    await _isolate();
    final rows = await client.rpc(
      'mobio_utility_my_posts',
      params: {'selected_country': country},
    );
    return (rows as List)
        .cast<Map<String, dynamic>>()
        .map(RidePost.new)
        .toList();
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
    final number = internationalNumber(settings.whatsapp);
    if (number == null ||
        !africa.containsKey(settings.country) ||
        (offering ? !settings.driver : !settings.passenger) ||
        from.trim().isEmpty ||
        to.trim().isEmpty ||
        from.trim().length > 80 ||
        to.trim().length > 80 ||
        (!when.isAfter(DateTime.now()) && attempt._owner == null)) {
      throw const FormatException('Check the post details.');
    }
    await _isolate();
    final owner = client.auth.currentUser;
    if (owner == null ||
        !owner.isAnonymous ||
        (attempt._owner != null && attempt._owner != owner.id)) {
      throw StateError('Original ride board session is unavailable.');
    }
    attempt._owner = owner.id;
    final published = await client.rpc(
      'mobio_utility_publish',
      params: {
        'post_id': attempt.id,
        'expected_actor': owner.id,
        'selected_country': settings.country,
        'post_kind': offering ? 'offer' : 'request',
        'post_driver_mode': offering ? settings.driverMode.name : null,
        'post_origin': from.trim(),
        'post_destination': to.trim(),
        'post_departure': when.toUtc().toIso8601String(),
        'post_whatsapp': number,
      },
    );
    if (published != true) throw StateError('Post was not confirmed.');
  }

  @override
  Future<void> withdraw(String id) async {
    await _isolate();
    final removed = await client.rpc(
      'mobio_utility_withdraw',
      params: {'post_id': id},
    );
    if (removed != true) throw StateError('Post was not withdrawn.');
  }
}
