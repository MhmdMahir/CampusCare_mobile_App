import 'package:flutter/material.dart';

import 'reporter/views/reporter_app.dart';
import 'reporter/widgets/reporter_design.dart';
import 'reporter/services/reporter_repository.dart';
import 'reporter/models/tarumt_campus.dart';

export 'reporter/views/reporter_app.dart' show ReporterApp;

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CampusCare',
    debugShowCheckedModeBanner: false,
    theme: reporterTheme(),
    home: const _CampusStartup(),
  );
}

class _CampusStartup extends StatefulWidget {
  const _CampusStartup();

  @override
  State<_CampusStartup> createState() => _CampusStartupState();
}

class _CampusStartupState extends State<_CampusStartup> {
  late Future<({TarumtCampus campus, ReporterRepository repository})> _startup =
      _load();

  Future<({TarumtCampus campus, ReporterRepository repository})> _load() async {
    final campus = await TarumtCampus.load();
    const project = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    final repository = project.isEmpty && key.isEmpty
        ? DemoReporterRepository(campus)
        : SharedReporterRepository(project, key);
    return (campus: campus, repository: repository);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _startup,
    builder: (context, snapshot) {
      if (snapshot.data case final data?) {
        return ReporterApp(campus: data.campus, repository: data.repository);
      }
      return Scaffold(
        body: Center(
          child: snapshot.hasError
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(switch (snapshot.error) {
                        ReporterException(:final message) => message,
                        _ => 'Could not load the TAR UMT campus map.',
                      }),
                      TextButton(
                        onPressed: () => setState(() => _startup = _load()),
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              : const CircularProgressIndicator(),
        ),
      );
    },
  );
}
