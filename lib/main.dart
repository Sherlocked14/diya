import 'package:diya/app/app.dart';
import 'package:diya/app/injection.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();
  runApp(const DiyaApp());
}
