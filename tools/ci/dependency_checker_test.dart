import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import 'dependency_checker.dart';

void main() {
  final repoRoot = Directory.current.path;

  group('DependencyChecker', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('ea_dep_checker_');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('passes on a valid hexagonal workspace', () async {
      _createValidWorkspace(tempDir);

      final checker = DependencyChecker(
        rootDir: tempDir.path,
        runLakos: false,
        checkGitHygiene: false,
      );
      final result = await checker.check();

      expect(result.isSuccess, isTrue, reason: result.violations.join('\n'));
    });

    test('rejects flutter in domain pubspec and dart:ui import', () async {
      _createValidWorkspace(tempDir);
      _writeFile(
        tempDir,
        'packages/domain/pubspec.yaml',
        '''
name: domain
environment:
  sdk: ^3.14.0
dependencies:
  flutter:
    sdk: flutter
''',
      );
      _writeFile(
        tempDir,
        'packages/domain/lib/domain.dart',
        '''
import 'dart:ui';
import 'package:flutter/widgets.dart';
''',
      );

      final checker = DependencyChecker(
        rootDir: tempDir.path,
        runLakos: false,
        checkGitHygiene: false,
      );
      final result = await checker.check();

      expect(result.isSuccess, isFalse);
      final rules = result.violations.map((v) => v.rule).toSet();
      expect(rules, contains('forbidden-external-dependency'));
      expect(rules, contains('forbidden-dart-ui'));
      expect(rules, contains('forbidden-external-import'));
    });

    test('rejects flutter_riverpod or adapters in application', () async {
      _createValidWorkspace(tempDir);
      _writeFile(
        tempDir,
        'packages/application/pubspec.yaml',
        '''
name: application
environment:
  sdk: ^3.14.0
dependencies:
  adapters: ^0.1.0
  domain: ^0.1.0
  flutter_riverpod: ^3.5.0
''',
      );

      final checker = DependencyChecker(
        rootDir: tempDir.path,
        runLakos: false,
        checkGitHygiene: false,
      );
      final result = await checker.check();

      expect(result.isSuccess, isFalse);
      final rules = result.violations.map((v) => v.rule).toSet();
      expect(rules, contains('forbidden-internal-dependency'));
      expect(rules, contains('forbidden-external-dependency'));
    });

    test('rejects adapter depending on or importing another adapter', () async {
      _createValidWorkspace(tempDir);
      _writeFile(
        tempDir,
        'packages/engine_llamacpp/pubspec.yaml',
        '''
name: engine_llamacpp
environment:
  sdk: ^3.14.0
dependencies:
  adapters: ^0.1.0
  domain: ^0.1.0
''',
      );
      _writeFile(
        tempDir,
        'packages/engine_llamacpp/lib/engine_llamacpp.dart',
        "import 'package:engine_vosk/engine_vosk.dart';\n",
      );

      final checker = DependencyChecker(
        rootDir: tempDir.path,
        runLakos: false,
        checkGitHygiene: false,
      );
      final result = await checker.check();

      expect(result.isSuccess, isFalse);
      final rules = result.violations.map((v) => v.rule).toSet();
      expect(rules, contains('forbidden-internal-dependency'));
      expect(rules, contains('forbidden-internal-import'));
    });

    test('rejects cross-imports between sub-adapters in adapters', () async {
      _createValidWorkspace(tempDir);
      _writeFile(
        tempDir,
        'packages/adapters/lib/src/cloud/cloud_client.dart',
        "import 'package:adapters/src/storage/local_db.dart';\n",
      );
      _writeFile(
        tempDir,
        'packages/adapters/lib/src/storage/local_db.dart',
        "import '../cloud/cloud_client.dart';\n",
      );

      final checker = DependencyChecker(
        rootDir: tempDir.path,
        runLakos: false,
        checkGitHygiene: false,
      );
      final result = await checker.check();

      expect(result.isSuccess, isFalse);
      expect(
        result.violations.where((v) => v.rule == 'adapter-cross-import'),
        hasLength(2),
      );
    });

    test('rejects forbidden engines, material.dart, and BackdropFilter in ui',
        () async {
      _createValidWorkspace(tempDir);
      _writeFile(
        tempDir,
        'packages/ui/lib/ui.dart',
        '''
import 'package:drift/drift.dart';
import 'package:fllama_cpp/fllama_cpp.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

Widget buildGlass() => BackdropFilter();
''',
      );

      final checker = DependencyChecker(
        rootDir: tempDir.path,
        runLakos: false,
        checkGitHygiene: false,
      );
      final result = await checker.check();

      expect(result.isSuccess, isFalse);
      final rules = result.violations.map((v) => v.rule).toSet();
      expect(rules, contains('forbidden-external-import'));
      expect(rules, contains('deprecated-flutter-material'));
      expect(rules, contains('forbidden-backdrop-filter'));
    });

    test('detects inter-package dependency cycles', () async {
      _createValidWorkspace(tempDir);
      _writeFile(
        tempDir,
        'packages/domain/pubspec.yaml',
        '''
name: domain
environment:
  sdk: ^3.14.0
dependencies:
  application: ^0.1.0
''',
      );

      final checker = DependencyChecker(
        rootDir: tempDir.path,
        runLakos: false,
        checkGitHygiene: false,
      );
      final result = await checker.check();

      expect(result.isSuccess, isFalse);
      expect(
        result.violations.any((v) => v.rule == 'package-cycle'),
        isTrue,
      );
    });

    test('detects intra-package cycles using lakos', () async {
      _createValidWorkspace(tempDir);
      _writeFile(
        tempDir,
        'packages/domain/lib/a.dart',
        "import 'b.dart';\n",
      );
      _writeFile(
        tempDir,
        'packages/domain/lib/b.dart',
        "import 'a.dart';\n",
      );

      final checker = DependencyChecker(
        rootDir: tempDir.path,
        checkGitHygiene: false,
        lakosWorkingDirectory: repoRoot,
      );
      final result = await checker.check();

      expect(result.isSuccess, isFalse);
      expect(
        result.violations.any(
          (v) =>
              v.rule == 'lakos-cycle-or-error' && v.location == 'domain',
        ),
        isTrue,
      );
    });

    test('ignores cyclic generated files under **/generated/** in lakos',
        () async {
      _createValidWorkspace(tempDir);
      _writeFile(
        tempDir,
        'packages/ui/lib/src/l10n/generated/a.dart',
        "import 'b.dart';\n",
      );
      _writeFile(
        tempDir,
        'packages/ui/lib/src/l10n/generated/b.dart',
        "import 'a.dart';\n",
      );

      final checker = DependencyChecker(
        rootDir: tempDir.path,
        checkGitHygiene: false,
        lakosWorkingDirectory: repoRoot,
      );
      final result = await checker.check();

      expect(result.isSuccess, isTrue, reason: result.violations.join('\n'));
    });
  });
}

void _createValidWorkspace(Directory root) {
  _writeFile(
    root,
    'pubspec.yaml',
    '''
name: test_workspace
publish_to: none
environment:
  sdk: ^3.14.0
workspace:
  - app
  - packages/adapters
  - packages/application
  - packages/domain
  - packages/engine_llamacpp
  - packages/engine_tflite
  - packages/engine_vosk
  - packages/ui
''',
  );

  _writeMinimalPkg(root, 'packages/domain', 'domain');
  _writeMinimalPkg(
    root,
    'packages/application',
    'application',
    deps: ['domain'],
  );
  for (final adapter in [
    'adapters',
    'engine_llamacpp',
    'engine_tflite',
    'engine_vosk',
  ]) {
    _writeMinimalPkg(root, 'packages/$adapter', adapter, deps: ['domain']);
  }
  _writeMinimalPkg(
    root,
    'packages/ui',
    'ui',
    deps: ['application', 'domain'],
  );
  _writeMinimalPkg(
    root,
    'app',
    'edge_assistant',
    deps: [
      'adapters',
      'application',
      'domain',
      'engine_llamacpp',
      'engine_vosk',
      'ui',
    ],
  );
}

void _writeMinimalPkg(
  Directory root,
  String relDir,
  String name, {
  List<String> deps = const [],
}) {
  final depsBlock = deps.isEmpty
      ? ''
      : 'dependencies:\n${deps.map((d) => '  $d: ^0.1.0').join('\n')}\n';
  _writeFile(
    root,
    '$relDir/pubspec.yaml',
    '''
name: $name
environment:
  sdk: ^3.14.0
$depsBlock''',
  );
  _writeFile(root, '$relDir/lib/$name.dart', '/// $name library.\nlibrary;\n');
}

void _writeFile(Directory root, String relPath, String content) {
  final file = File(p.join(root.path, relPath));
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(content);
}
