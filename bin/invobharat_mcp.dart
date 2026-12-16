import 'dart:convert';
import 'dart:io';

import 'package:invobharat/mcp/invobharat_mcp_server.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

String? _resolveDbPath(final List<String> args) {
  for (int i = 0; i < args.length; i++) {
    if (args[i] == '--db' && i + 1 < args.length) {
      return args[i + 1];
    }
    if (args[i].startsWith('--db=')) {
      return args[i].substring(5);
    }
  }

  final envPath = Platform.environment['INVOBHARAT_DB_PATH'];
  if (envPath != null && envPath.isNotEmpty) {
    return envPath;
  }

  final candidates = <String>[];
  if (Platform.isWindows) {
    final appData = Platform.environment['APPDATA'];
    final userProfile = Platform.environment['USERPROFILE'];
    if (appData != null) {
      candidates.addAll([
        p.join(appData, 'com.example', 'invobharat', 'db.sqlite'),
        p.join(appData, 'InvoBharat', 'db.sqlite'),
      ]);
    }
    if (userProfile != null) {
      candidates.add(p.join(userProfile, 'Documents', 'db.sqlite'));
    }
  } else {
    final home = Platform.environment['HOME'];
    if (home != null) {
      candidates.addAll([
        p.join(home, '.local', 'share', 'invobharat', 'db.sqlite'),
        p.join(home, '.local', 'share', 'com.example.invobharat', 'db.sqlite'),
        p.join(home, 'Documents', 'db.sqlite'),
      ]);
    }
  }

  for (final candidate in candidates) {
    if (File(candidate).existsSync()) {
      return candidate;
    }
  }
  return candidates.isNotEmpty ? candidates.first : null;
}

Future<void> main(final List<String> args) async {
  final dbPath = _resolveDbPath(args);
  if (dbPath == null || !File(dbPath).existsSync()) {
    stderr.writeln(
      'InvoBharat MCP: Database not found (${dbPath ?? 'no path resolved'}). '
      'Pass --db <path-to-db.sqlite> or set INVOBHARAT_DB_PATH.',
    );
    exitCode = 1;
    return;
  }

  final db = sqlite3.open(dbPath);
  db.execute('PRAGMA busy_timeout = 5000;');
  db.execute('PRAGMA foreign_keys = ON;');

  final server = InvoBharatMcpServer(db);

  try {
    await for (final line
        in stdin.transform(utf8.decoder).transform(const LineSplitter())) {
      final response = server.handleJsonLine(line);
      if (response != null) {
        stdout.writeln(response);
      }
    }
  } finally {
    db.close();
  }
}
