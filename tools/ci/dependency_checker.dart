/// Architectural dependency, cycle, and repository hygiene checker.
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// A single architectural or hygiene violation detected in the monorepo.
class Violation {
  /// Creates a [Violation].
  const new({
    required this.rule,
    required this.location,
    required this.message,
  });

  /// Machine-readable identifier of the violated rule.
  final String rule;

  /// Package name, file path, or repository scope where it occurred.
  final String location;

  /// Human-readable description of the violation.
  final String message;

  @override
  String toString() => '[$rule] $location: $message';
}

/// Result returned by [DependencyChecker.check].
class CheckResult {
  /// Creates a [CheckResult].
  const new({
    required this.checkedPackages,
    required this.violations,
  });

  /// Names of the workspace packages that were checked.
  final List<String> checkedPackages;

  /// Violations found during the check.
  final List<Violation> violations;

  /// Whether all checks passed with zero violations.
  bool get isSuccess => violations.isEmpty;
}

/// Verifies hexagonal architecture rules, acyclic graphs, and repo hygiene.
class DependencyChecker {
  /// Creates a [DependencyChecker] targeting [rootDir].
  new({
    required this.rootDir,
    this.runLakos = true,
    this.checkGitHygiene = true,
    this.lakosWorkingDirectory,
  });

  /// Root directory of the monorepo.
  final String rootDir;

  /// Whether to invoke `dart run lakos --no-cycles-allowed` per package.
  final bool runLakos;

  /// Whether to verify via `git ls-files` that no secret or model is tracked.
  final bool checkGitHygiene;

  /// Optional working directory containing `.dart_tool/package_config.json`
  /// for running `dart run lakos`. Defaults to [rootDir].
  final String? lakosWorkingDirectory;

  static const Set<String> _allWorkspacePackageNames = {
    'domain',
    'application',
    'engine_llamacpp',
    'engine_vosk',
    'engine_tflite',
    'adapters',
    'ui',
    'edge_assistant',
  };

  static const Set<String> _pureDartForbidden = {
    'flutter',
    'flutter_test',
    'flutter_localizations',
    'material_ui',
    'cupertino_ui',
    'riverpod',
    'flutter_riverpod',
    'hooks_riverpod',
    'drift',
    'fllama_cpp',
    'tflite_flutter',
    'supabase_flutter',
    'workmanager',
    'google_fonts',
    'android_intent_plus',
    'flutter_tts',
  };

  static const Set<String> _uiForbidden = {
    'fllama_cpp',
    'drift',
    'tflite_flutter',
    'supabase_flutter',
    'workmanager',
    'google_fonts',
    'android_intent_plus',
    'flutter_tts',
  };

  static const Map<String, Set<String>> _allowedInternalDeps = {
    'domain': {},
    'application': {'domain'},
    'engine_llamacpp': {'domain'},
    'engine_vosk': {'domain'},
    'engine_tflite': {'domain'},
    'adapters': {'domain'},
    'ui': {'domain', 'application'},
    'edge_assistant': {
      'domain',
      'application',
      'adapters',
      'engine_llamacpp',
      'engine_vosk',
      'engine_tflite',
      'ui',
    },
  };

  static const Map<String, Set<String>> _forbiddenExternalDeps = {
    'domain': _pureDartForbidden,
    'application': _pureDartForbidden,
    'engine_llamacpp': {'google_fonts'},
    'engine_vosk': {'google_fonts'},
    'engine_tflite': {'google_fonts'},
    'adapters': {'google_fonts'},
    'ui': _uiForbidden,
    'edge_assistant': {'google_fonts'},
  };

  static final RegExp _directivePattern = RegExp(
    r'''(?:^|\s)(?:import|export)\s+['"]([^'"]+)['"]''',
    multiLine: true,
  );

  static final RegExp _lineCommentPattern = RegExp(r'//.*$', multiLine: true);
  static final RegExp _blockCommentPattern = RegExp(
    r'/\*[\s\S]*?\*/',
    multiLine: true,
  );
  static final RegExp _backdropFilterPattern = RegExp(r'\bBackdropFilter\b');

  /// Runs all dependency, cycle, and hygiene checks synchronously.
  Future<CheckResult> check() async {
    final violations = <Violation>[];
    final packages = _discoverPackages(violations);
    final graph = <String, Set<String>>{};

    for (final pkg in packages) {
      final pkgViolations = _checkPackage(pkg, graph);
      violations.addAll(pkgViolations);
    }

    _detectPackageCycles(graph, violations);

    if (runLakos) {
      await _runLakosPerPackage(packages, violations);
    }

    if (checkGitHygiene) {
      await _checkGitTrackedFiles(violations);
    }

    return CheckResult(
      checkedPackages: packages.map((pkg) => pkg.name).toList(),
      violations: violations,
    );
  }

  List<_PackageInfo> _discoverPackages(List<Violation> violations) {
    final rootPubspecFile = File(p.join(rootDir, 'pubspec.yaml'));
    if (!rootPubspecFile.existsSync()) {
      violations.add(
        Violation(
          rule: 'missing-workspace-pubspec',
          location: rootDir,
          message: 'Root pubspec.yaml not found.',
        ),
      );
      return const [];
    }

    final yamlNode = loadYaml(rootPubspecFile.readAsStringSync());
    if (yamlNode is! YamlMap) {
      violations.add(
        Violation(
          rule: 'invalid-workspace-pubspec',
          location: rootPubspecFile.path,
          message: 'Root pubspec.yaml must be a YAML map.',
        ),
      );
      return const [];
    }

    final workspaceList = yamlNode['workspace'];
    final memberDirs = <String>[];
    if (workspaceList is YamlList) {
      for (final entry in workspaceList) {
        memberDirs.add(p.normalize(p.join(rootDir, entry.toString())));
      }
    } else {
      final packagesDir = Directory(p.join(rootDir, 'packages'));
      if (packagesDir.existsSync()) {
        for (final entity in packagesDir.listSync()) {
          if (entity is Directory) {
            memberDirs.add(p.normalize(entity.path));
          }
        }
      }
      final appDir = Directory(p.join(rootDir, 'app'));
      if (appDir.existsSync()) {
        memberDirs.add(p.normalize(appDir.path));
      }
    }

    final packages = <_PackageInfo>[];
    for (final dir in memberDirs) {
      final pubspecFile = File(p.join(dir, 'pubspec.yaml'));
      if (!pubspecFile.existsSync()) {
        violations.add(
          Violation(
            rule: 'missing-package-pubspec',
            location: dir,
            message: 'Workspace member pubspec.yaml not found.',
          ),
        );
        continue;
      }
      final doc = loadYaml(pubspecFile.readAsStringSync());
      if (doc is! YamlMap || doc['name'] == null) {
        violations.add(
          Violation(
            rule: 'invalid-package-pubspec',
            location: pubspecFile.path,
            message: 'Package pubspec.yaml must declare a name.',
          ),
        );
        continue;
      }
      packages.add(
        _PackageInfo(
          name: doc['name'].toString(),
          dir: dir,
          pubspec: doc,
        ),
      );
    }

    return packages;
  }

  List<Violation> _checkPackage(
    _PackageInfo pkg,
    Map<String, Set<String>> graph,
  ) {
    final violations = <Violation>[];
    final declaredDeps = <String>{
      ..._extractDepNames(pkg.pubspec['dependencies']),
      ..._extractDepNames(pkg.pubspec['dev_dependencies']),
    };

    final internalDeps = <String>{};
    final allowedInternal = _allowedInternalDeps[pkg.name];
    final forbiddenExternal = _forbiddenExternalDeps[pkg.name] ?? const {};

    for (final dep in declaredDeps) {
      if (_allWorkspacePackageNames.contains(dep)) {
        if (dep == pkg.name) {
          violations.add(
            Violation(
              rule: 'self-dependency',
              location: pkg.name,
              message: 'Package depends on itself in pubspec.yaml.',
            ),
          );
          continue;
        }
        internalDeps.add(dep);
        if (allowedInternal != null && !allowedInternal.contains(dep)) {
          violations.add(
            Violation(
              rule: 'forbidden-internal-dependency',
              location: pkg.name,
              message:
                  'pubspec.yaml must not depend on internal package "$dep".',
            ),
          );
        }
      } else if (forbiddenExternal.contains(dep)) {
        violations.add(
          Violation(
            rule: 'forbidden-external-dependency',
            location: pkg.name,
            message: 'pubspec.yaml must not depend on "$dep".',
          ),
        );
      }
    }

    graph[pkg.name] = internalDeps;

    for (final subDirName in const ['lib', 'test']) {
      final subDir = Directory(p.join(pkg.dir, subDirName));
      if (!subDir.existsSync()) continue;
      for (final entity in subDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        _checkDartFile(
          pkg: pkg,
          file: entity,
          isLib: subDirName == 'lib',
          allowedInternal: allowedInternal,
          forbiddenExternal: forbiddenExternal,
          violations: violations,
        );
      }
    }

    return violations;
  }

  Set<String> _extractDepNames(Object? section) {
    if (section is! YamlMap) return const {};
    return section.keys.map((key) => key.toString()).toSet();
  }

  void _checkDartFile({
    required _PackageInfo pkg,
    required File file,
    required bool isLib,
    required Set<String>? allowedInternal,
    required Set<String> forbiddenExternal,
    required List<Violation> violations,
  }) {
    final raw = file.readAsStringSync();
    final stripped = _stripComments(raw);
    final relPath = p.relative(file.path, from: rootDir);

    if (isLib &&
        (pkg.name == 'ui' || pkg.name == 'edge_assistant') &&
        _backdropFilterPattern.hasMatch(stripped)) {
      violations.add(
        Violation(
          rule: 'forbidden-backdrop-filter',
          location: relPath,
          message: 'BackdropFilter is forbidden (GPU budget rule).',
        ),
      );
    }

    for (final match in _directivePattern.allMatches(stripped)) {
      final uri = match.group(1);
      if (uri == null) continue;

      if (uri == 'package:flutter/material.dart') {
        violations.add(
          Violation(
            rule: 'deprecated-flutter-material',
            location: relPath,
            message:
                'Use package:material_ui/material_ui.dart instead of '
                'package:flutter/material.dart.',
          ),
        );
      }

      if ((pkg.name == 'domain' || pkg.name == 'application') &&
          uri == 'dart:ui') {
        violations.add(
          Violation(
            rule: 'forbidden-dart-ui',
            location: relPath,
            message: 'dart:ui is forbidden in ${pkg.name}.',
          ),
        );
      }

      if (uri.startsWith('package:')) {
        final targetPkg = uri.substring('package:'.length).split('/').first;
        if (_allWorkspacePackageNames.contains(targetPkg) &&
            targetPkg != pkg.name) {
          if (allowedInternal != null && !allowedInternal.contains(targetPkg)) {
            violations.add(
              Violation(
                rule: 'forbidden-internal-import',
                location: relPath,
                message: '${pkg.name} must not import "$uri".',
              ),
            );
          }
        } else if (forbiddenExternal.contains(targetPkg) ||
            targetPkg == 'google_fonts') {
          violations.add(
            Violation(
              rule: 'forbidden-external-import',
              location: relPath,
              message: '${pkg.name} must not import "$uri".',
            ),
          );
        }
      }

      if (pkg.name == 'adapters' && isLib) {
        _checkAdaptersIsolation(
          pkg: pkg,
          file: file,
          relPath: relPath,
          uri: uri,
          violations: violations,
        );
      }
    }
  }

  void _checkAdaptersIsolation({
    required _PackageInfo pkg,
    required File file,
    required String relPath,
    required String uri,
    required List<Violation> violations,
  }) {
    final libSrcDir = p.normalize(p.join(pkg.dir, 'lib', 'src'));
    final normalizedFile = p.normalize(file.path);
    if (!p.isWithin(libSrcDir, normalizedFile)) return;

    final relativeToSrc = p.relative(normalizedFile, from: libSrcDir);
    final segments = p.split(relativeToSrc);
    if (segments.length < 2) return;
    final currentAdapter = segments.first;

    if (uri == 'package:adapters/adapters.dart') {
      violations.add(
        Violation(
          rule: 'adapter-cross-import',
          location: relPath,
          message:
              'Sub-adapter "$currentAdapter" must not import barrel '
              'package:adapters/adapters.dart.',
        ),
      );
      return;
    }

    if (uri.startsWith('package:adapters/src/')) {
      final targetSub = uri
          .substring('package:adapters/src/'.length)
          .split('/')
          .first;
      if (targetSub != currentAdapter) {
        violations.add(
          Violation(
            rule: 'adapter-cross-import',
            location: relPath,
            message:
                'Sub-adapter "$currentAdapter" must not import sub-adapter '
                '"$targetSub" ($uri).',
          ),
        );
      }
      return;
    }

    if (!uri.contains(':')) {
      final resolved = p.normalize(p.join(p.dirname(normalizedFile), uri));
      final libBarrel = p.normalize(p.join(pkg.dir, 'lib', 'adapters.dart'));
      if (resolved == libBarrel) {
        violations.add(
          Violation(
            rule: 'adapter-cross-import',
            location: relPath,
            message:
                'Sub-adapter "$currentAdapter" must not import lib/adapters.dart.',
          ),
        );
        return;
      }
      if (p.isWithin(libSrcDir, resolved)) {
        final targetSegments = p.split(p.relative(resolved, from: libSrcDir));
        if (targetSegments.isNotEmpty &&
            targetSegments.first != currentAdapter) {
          violations.add(
            Violation(
              rule: 'adapter-cross-import',
              location: relPath,
              message:
                  'Sub-adapter "$currentAdapter" must not import sub-adapter '
                  '"${targetSegments.first}" via "$uri".',
            ),
          );
        }
      }
    }
  }

  String _stripComments(String source) => source
      .replaceAll(_blockCommentPattern, '')
      .replaceAll(_lineCommentPattern, '');

  void _detectPackageCycles(
    Map<String, Set<String>> graph,
    List<Violation> violations,
  ) {
    final state = <String, int>{}; // 0=unvisited, 1=visiting, 2=visited
    final stack = <String>[];
    final reported = <String>{};

    void dfs(String node) {
      state[node] = 1;
      stack.add(node);

      final neighbors = graph[node] ?? const <String>{};
      for (final next in neighbors) {
        final nextState = state[next] ?? 0;
        if (nextState == 1) {
          final cycleStart = stack.indexOf(next);
          final cyclePath = [...stack.sublist(cycleStart), next].join(' -> ');
          if (reported.add(cyclePath)) {
            violations.add(
              Violation(
                rule: 'package-cycle',
                location: node,
                message: 'Dependency cycle detected: $cyclePath',
              ),
            );
          }
        } else if (nextState == 0 && graph.containsKey(next)) {
          dfs(next);
        }
      }

      stack.removeLast();
      state[node] = 2;
    }

    for (final node in graph.keys) {
      if ((state[node] ?? 0) == 0) {
        dfs(node);
      }
    }
  }

  Future<void> _runLakosPerPackage(
    List<_PackageInfo> packages,
    List<Violation> violations,
  ) async {
    final workDir = lakosWorkingDirectory ?? rootDir;
    for (final pkg in packages) {
      final result = await Process.run(
        'dart',
        [
          'run',
          'lakos',
          '--no-cycles-allowed',
          '-i',
          '**/generated/**',
          pkg.dir,
        ],
        workingDirectory: workDir,
        runInShell: Platform.isWindows,
      );
      if (result.exitCode != 0) {
        final details = [
          result.stdout.toString().trim(),
          result.stderr.toString().trim(),
        ].where((s) => s.isNotEmpty).join(' | ');
        violations.add(
          Violation(
            rule: 'lakos-cycle-or-error',
            location: pkg.name,
            message:
                'lakos failed (exit ${result.exitCode}): '
                '${details.isEmpty ? 'cycle detected' : details}',
          ),
        );
      }
    }
  }

  Future<void> _checkGitTrackedFiles(List<Violation> violations) async {
    final gitDir = Directory(p.join(rootDir, '.git'));
    if (!gitDir.existsSync()) return;

    final result = await Process.run(
      'git',
      ['ls-files'],
      workingDirectory: rootDir,
      runInShell: Platform.isWindows,
    );
    if (result.exitCode != 0) return;

    final trackedFiles = result.stdout
        .toString()
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty);

    for (final rawPath in trackedFiles) {
      final path = rawPath.replaceAll(r'\', '/');
      if (_isForbiddenSecretFile(path)) {
        violations.add(
          Violation(
            rule: 'tracked-secret-file',
            location: path,
            message: 'Secret or local config file must not be tracked by Git.',
          ),
        );
      }
      if (_isForbiddenModelFile(path)) {
        violations.add(
          Violation(
            rule: 'tracked-model-file',
            location: path,
            message: 'AI model binary must not be tracked by Git.',
          ),
        );
      }
    }
  }

  bool _isForbiddenSecretFile(String path) {
    final lower = path.toLowerCase();
    final base = p.posix.basename(lower);
    if (base == '.env' ||
        (base.startsWith('.env.') && base != '.env.example')) {
      return true;
    }
    if (lower.startsWith('config/') &&
        lower.endsWith('.json') &&
        !lower.endsWith('.example.json')) {
      return true;
    }
    if (base == 'secrets.toml' ||
        base == 'google-services.json' ||
        base == 'key.properties' ||
        base == 'local.properties' ||
        base.endsWith('.jks') ||
        base.endsWith('.keystore')) {
      return true;
    }
    return false;
  }

  bool _isForbiddenModelFile(String path) {
    final lower = path.toLowerCase();
    const extensions = [
      '.gguf',
      '.ggml',
      '.tflite',
      '.onnx',
      '.safetensors',
      '.pt',
      '.pth',
      '.ckpt',
      '.weights',
    ];
    for (final ext in extensions) {
      if (lower.endsWith(ext)) return true;
    }
    if (lower.contains('vosk-model')) return true;
    return false;
  }
}

class _PackageInfo {
  const new({
    required this.name,
    required this.dir,
    required this.pubspec,
  });

  final String name;
  final String dir;
  final YamlMap pubspec;
}
