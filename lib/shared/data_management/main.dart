import 'dart:async';

import 'package:flutter/material.dart';

import '../../reporter/database/reporter_local_store.dart';
import '../../reporter/database/reporter_session_store.dart';
import '../../reporter/repositories/offline_reporter_repository.dart';
import '../../reporter/services/reporter_repository.dart';
import '../../reporter/views/reporter_app.dart';
import '../../reporter/widgets/reporter_design.dart';
import 'offline_first.dart';

export '../../reporter/views/reporter_app.dart' show ReporterApp;

// This publishable key is intended for the client. Supabase Auth and RLS
// authorize user requests.
const _teamProjectUrl = 'https://gxuddxxqlkqkujnatpqi.supabase.co';
const _teamPublishableKey = 'sb_publishable_4Y0ysiNXHCqLlHxnEfWZiA_zwm7pWgs';

/// Keep the deployed team's schema and cache namespace stable even offline.
bool useDirectSharedSchema(
  Uri project, {
  required bool legacy,
  bool? override,
}) =>
    override ??
    (!legacy &&
        project.scheme == 'https' &&
        project.host.isNotEmpty &&
        project.origin == _teamProjectUrl);

void main() => runApp(const MyApp());

Future<OfflineReporterRepository> initializeReporter() async {
  const project = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: _teamProjectUrl,
  );
  const key = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: project == _teamProjectUrl ? _teamPublishableKey : '',
  );
  if (project.isEmpty || key.isEmpty) {
    throw const ReporterException(
      'Configure SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY to start CampusCare.',
    );
  }
  const legacy = bool.fromEnvironment('CAMPUSCARE_LEGACY_REPORTER_SCHEMA');
  const hasDirectOverride = bool.hasEnvironment(
    'CAMPUSCARE_DIRECT_SHARED_SCHEMA',
  );
  const directOverride = bool.fromEnvironment(
    'CAMPUSCARE_DIRECT_SHARED_SCHEMA',
  );
  if (legacy && directOverride) {
    throw const ReporterException('Choose one database mode.');
  }
  final SharedReporterRepository cloud;
  final bool direct;
  try {
    direct = useDirectSharedSchema(
      Uri.parse(project),
      legacy: legacy,
      override: hasDirectOverride ? directOverride : null,
    );
    cloud = SharedReporterRepository(
      project,
      key,
      normalized: !legacy,
      directTables: direct,
    );
  } on ArgumentError {
    throw const ReporterException(
      'Set a valid HTTPS Supabase URL and publishable key.',
    );
  } on FormatException {
    throw const ReporterException(
      'Set a valid HTTPS Supabase URL and publishable key.',
    );
  }
  final namespace = ReporterLocalStore.namespace(
    cloud.project,
    legacy: legacy,
    directTables: direct,
  );
  final offline = await OfflineFirst.initialize(
    namespace: namespace,
    remote: cloud.remote,
  );
  final repository = OfflineReporterRepository(
    cloud,
    ReporterLocalStore.shared(offline.local),
    SecureReporterSessionStore(namespace, OfflineFirst.secureStorage),
    null,
    offline: offline,
  );
  try {
    await repository.ready;
  } catch (_) {
    await repository.close();
    rethrow;
  }
  return repository;
}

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
  late Future<OfflineReporterRepository> _startup = _load();

  Future<OfflineReporterRepository> _load() async {
    final repository = await initializeReporter();
    if (mounted) {
      _offline = repository;
    } else {
      await repository.close();
    }
    return repository;
  }

  OfflineReporterRepository? _offline;

  @override
  void dispose() {
    if (_offline case final repository?) unawaited(repository.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _startup,
    builder: (context, snapshot) {
      if (snapshot.data case final repository?) {
        return ReporterApp(repository: repository);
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
