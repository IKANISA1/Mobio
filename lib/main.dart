import 'package:flutter/material.dart';
import 'package:mobi_app/utility/app.dart';
import 'package:mobi_app/utility/board.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _boardUrl = String.fromEnvironment('MOBIO_UTILITY_SUPABASE_URL');
const _boardKey = String.fromEnvironment(
  'MOBIO_UTILITY_SUPABASE_PUBLISHABLE_KEY',
);
final _boardEnabled =
    RegExp(r'^https://[a-z0-9]{20}\.supabase\.co$').hasMatch(_boardUrl) &&
    RegExp(r'^sb_publishable_[A-Za-z0-9_-]{16,180}$').hasMatch(_boardKey);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MobioUtility(connectBoard: _board, rideBoardEnabled: _boardEnabled));
}

Future<RideBoard?> _board() async {
  // Deliberately independent of the pre-refactor, phone-authenticated backend.
  if (!_boardEnabled) return null;
  await Supabase.initialize(
    url: _boardUrl,
    publishableKey: _boardKey,
    authOptions: FlutterAuthClientOptions(
      detectSessionInUri: false,
      localStorage: SharedPreferencesLocalStorage(
        persistSessionKey: 'mobio.utility.anonymous.v1',
      ),
    ),
  );
  return SupabaseRideBoard(Supabase.instance.client);
}
