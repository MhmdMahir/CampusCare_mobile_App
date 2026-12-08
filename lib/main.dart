import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import 'reporter/database/reporter_local_store.dart';
import 'reporter/repositories/offline_reporter_repository.dart';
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
  late Future<({TarumtCampus? campus, ReporterRepository repository})>
  _startup = _load();

  Future<({TarumtCampus? campus, ReporterRepository repository})>
  _load() async {
    const demo = bool.fromEnvironment('CAMPUSCARE_DEMO');
    if (demo) {
      final campus = await TarumtCampus.load();
      return (campus: campus, repository: DemoReporterRepository(campus));
    }
    const project = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    if (project.isEmpty || key.isEmpty) {
      throw const ReporterException(
        'Configure SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY to start CampusCare.',
      );
    }
    const legacy = bool.fromEnvironment('CAMPUSCARE_LEGACY_REPORTER_SCHEMA');
    const direct = bool.fromEnvironment('CAMPUSCARE_DIRECT_SHARED_SCHEMA');
    if (legacy && direct) {
      throw const ReporterException('Choose one database mode.');
    }
    final cloud = SharedReporterRepository(
      project,
      key,
      normalized: !legacy,
      directTables: direct,
    );
    final local = await ReporterLocalStore.open(
      cloud.project,
      legacy: legacy,
      directTables: direct,
    );
    final connectivity = Connectivity();
    Stream<bool> networkChanges() async* {
      try {
        yield _connected(await connectivity.checkConnectivity());
      } catch (_) {
        // HTTP requests also detect unavailability when no network monitor is installed.
        yield true;
      }
      yield* connectivity.onConnectivityChanged.map(_connected);
    }

    final repository = OfflineReporterRepository(
      cloud,
      local.database,
      local.sessions,
      networkChanges(),
    );
    _offline = repository;
    if (!mounted) unawaited(repository.close());
    return (campus: null, repository: repository);
  }

  OfflineReporterRepository? _offline;

  bool _connected(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);

  @override
  void dispose() {
    if (_offline case final repository?) unawaited(repository.close());
    super.dispose();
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
                        _ =>
                          'Could not open CampusCare’s local storage. Try again.',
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
