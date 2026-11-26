import 'package:flutter/material.dart';
import 'package:mobi_app/utility/app.dart';
import 'package:mobi_app/utility/board.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MobioUtility(connectBoard: _board));
}

Future<RideBoard?> _board() async {
  // Deliberately independent of the pre-refactor, phone-authenticated backend.
  const url = String.fromEnvironment('MOBIO_UTILITY_SUPABASE_URL');
  const key = String.fromEnvironment('MOBIO_UTILITY_SUPABASE_PUBLISHABLE_KEY');
  if (url.isEmpty || key.isEmpty) return null;
  await Supabase.initialize(
    url: url,
    anonKey: key,
    authOptions: FlutterAuthClientOptions(
      detectSessionInUri: false,
      localStorage: SharedPreferencesLocalStorage(
        persistSessionKey: 'mobio.utility.anonymous.v1',
      ),
    ),
  );
  return SupabaseRideBoard(Supabase.instance.client);
}
