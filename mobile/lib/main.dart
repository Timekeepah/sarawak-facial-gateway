import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  final dependencies = AppDependencies.fake(config);
  runApp(SfgApp(dependencies: dependencies));
}
