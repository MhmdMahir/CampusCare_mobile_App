import 'package:flutter/material.dart';

import 'admin/services/sqlite_service.dart';
import 'reporter/services/reporter_bootstrap.dart';
import 'reporter/services/reporter_repository.dart';
import 'reporter/widgets/reporter_design.dart';
import 'shared/screens/login_screen.dart';
import 'shared/services/supabase_auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SqliteService.init();
  await SupabaseAuthService.init();
  final repository = await openReporterRepository(
    SupabaseAuthService.url,
    SupabaseAuthService.publishableKey,
  );
  runApp(MyApp(repository: repository));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.repository});

  final ReporterRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Campus Care',
      debugShowCheckedModeBanner: false,
      theme: reporterTheme(),
      home: LoginScreen(repository: repository),
    );
  }
}
