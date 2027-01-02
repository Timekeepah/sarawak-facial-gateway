import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';
import 'package:sfg_mobile/features/auth/data/secure_supabase_local_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();

  final AppDependencies dependencies;
  if (config.hasSupabaseConfig) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabasePublishableKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: SecureSupabaseLocalStorage(
          supabaseUrl: config.supabaseUrl,
        ),
      ),
    );
    dependencies = AppDependencies.live(config);
  } else {
    dependencies = AppDependencies.fake(config);
  }

  runApp(SfgApp(dependencies: dependencies, enableNotificationPoller: true));
}
