import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/app_state.dart';
import 'core/config/env.dart';
import 'core/config/remote_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );
  final client = Supabase.instance.client;

  final config = await RemoteConfigService(client).load();
  final state = AppState(client: client, config: config);
  await state.start();

  runApp(OvejitaApp(state: state));
}
