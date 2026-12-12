/// Full CI pipeline runner for the Edge Assistant monorepo.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

const double _minimumCoreCoveragePercent = 90;
const double _minimumAdapterCoveragePercent = 70;

/// Executes static analysis, tests, core & adapter coverage gates, and dep
/// checks.
Future<void> main() async {
  final rootDir = Directory.current.path;

  for (final pkg in const [
    'domain',
    'application',
    'engine_llamacpp',
    'engine_vosk',
    'adapters',
  ]) {
    final covDir = Directory(p.join(rootDir, 'packages', pkg, 'coverage'));
    if (covDir.existsSync()) {
      covDir.deleteSync(recursive: true);
    }
  }

  final steps = <_CiStep>[
    const _CiStep(
      label: 'dart analyze (domain, application, tools/ci)',
      executable: 'dart',
      arguments: [
        'analyze',
        '--fatal-infos',
        '--fatal-warnings',
        'packages/domain',
        'packages/application',
        'tools/ci',
      ],
    ),
    const _CiStep(
      label: 'flutter analyze (engines, adapters, ui, app)',
      executable: 'flutter',
      arguments: [
        'analyze',
        '--fatal-infos',
        '--fatal-warnings',
        'packages/engine_llamacpp',
        'packages/engine_vosk',
        'packages/engine_tflite',
        'packages/adapters',
        'packages/ui',
        'app',
      ],
    ),
    const _CiStep(
      label: 'dart test (domain, with coverage)',
      executable: 'dart',
      arguments: ['test', '--coverage=coverage'],
      workingDirectoryOffset: 'packages/domain',
    ),
    const _CiStep(
      label: 'dart test (application, with coverage)',
      executable: 'dart',
      arguments: ['test', '--coverage=coverage'],
      workingDirectoryOffset: 'packages/application',
    ),
    const _CiStep(
      label: 'format LCOV coverage (domain)',
      executable: 'dart',
      arguments: [
        'run',
        'coverage:format_coverage',
        '--lcov',
        '--in=packages/domain/coverage',
        '--out=packages/domain/coverage/lcov.info',
        '--packages=.dart_tool/package_config.json',
        '--report-on=packages/domain/lib',
        '--check-ignore',
      ],
    ),
    const _CiStep(
      label: 'format LCOV coverage (application)',
      executable: 'dart',
      arguments: [
        'run',
        'coverage:format_coverage',
        '--lcov',
        '--in=packages/application/coverage',
        '--out=packages/application/coverage/lcov.info',
        '--packages=.dart_tool/package_config.json',
        '--report-on=packages/application/lib',
        '--check-ignore',
      ],
    ),
    const _CiStep(
      label: 'dart test (tools/ci/dependency_checker_test.dart)',
      executable: 'dart',
      arguments: ['test', 'tools/ci/dependency_checker_test.dart'],
    ),
    const _CiStep(
      label: 'flutter test (engine_llamacpp, with coverage)',
      executable: 'flutter',
      arguments: ['test', '--coverage'],
      workingDirectoryOffset: 'packages/engine_llamacpp',
    ),
    const _CiStep(
      label: 'flutter test (engine_vosk, with coverage)',
      executable: 'flutter',
      arguments: ['test', '--coverage'],
      workingDirectoryOffset: 'packages/engine_vosk',
    ),
    const _CiStep(
      label: 'flutter test (engine_tflite)',
      executable: 'flutter',
      arguments: ['test'],
      workingDirectoryOffset: 'packages/engine_tflite',
    ),
    const _CiStep(
      label: 'flutter test (adapters, with coverage)',
      executable: 'flutter',
      arguments: ['test', '--coverage'],
      workingDirectoryOffset: 'packages/adapters',
    ),
    const _CiStep(
      label: 'flutter test (ui)',
      executable: 'flutter',
      arguments: ['test'],
      workingDirectoryOffset: 'packages/ui',
    ),
    const _CiStep(
      label: 'flutter test (app)',
      executable: 'flutter',
      arguments: ['test'],
      workingDirectoryOffset: 'app',
    ),
    const _CiStep(
      label: 'dependency, cycle (lakos) and git hygiene check',
      executable: 'dart',
      arguments: ['run', 'tools/ci/check_dependencies.dart'],
    ),
  ];

  for (final step in steps) {
    stdout.writeln('==> ${step.label}');
    final workDir = step.workingDirectoryOffset == null
        ? rootDir
        : p.join(rootDir, step.workingDirectoryOffset);
    final result = await Process.run(
      step.executable,
      step.arguments,
      workingDirectory: workDir,
      runInShell: Platform.isWindows,
    );

    final out = result.stdout.toString().trim();
    final err = result.stderr.toString().trim();
    if (out.isNotEmpty) stdout.writeln(out);
    if (err.isNotEmpty) stderr.writeln(err);

    if (result.exitCode != 0) {
      stderr.writeln('FAILED: ${step.label} (exit ${result.exitCode})');
      exitCode = result.exitCode;
      return;
    }
  }

  if (!_verifyCoreCoverage(rootDir)) {
    exitCode = 1;
    return;
  }

  if (!_verifyAdapterCoverage(rootDir)) {
    exitCode = 1;
    return;
  }

  stdout.writeln('ALL CI CHECKS PASSED.');
}

bool _verifyAdapterCoverage(String rootDir) {
  stdout.writeln('==> engine & adapter line coverage gate (>= 70.0%)');
  const packages = ['engine_llamacpp', 'engine_vosk', 'adapters'];
  var allPassed = true;

  for (final pkg in packages) {
    final totals = _readLcovTotals(
      p.join(rootDir, 'packages', pkg, 'coverage', 'lcov.info'),
    );
    final padded = pkg.padRight(16);
    stdout.writeln('  $padded: ${totals.summary}');
    if (totals.found == 0 || totals.percent < _minimumAdapterCoveragePercent) {
      allPassed = false;
    }
  }

  if (!allPassed) {
    stderr.writeln(
      'FAILED: engine & adapter coverage must be >= '
      '${_minimumAdapterCoveragePercent.toStringAsFixed(1)}% '
      'for engine_llamacpp, engine_vosk, and adapters.',
    );
  }
  return allPassed;
}

bool _verifyCoreCoverage(String rootDir) {
  stdout.writeln('==> core line coverage gate (>= 90.0%)');
  final domain = _readLcovTotals(
    p.join(rootDir, 'packages', 'domain', 'coverage', 'lcov.info'),
  );
  final application = _readLcovTotals(
    p.join(rootDir, 'packages', 'application', 'coverage', 'lcov.info'),
  );
  final combined = _CoverageTotals(
    found: domain.found + application.found,
    hit: domain.hit + application.hit,
  );

  stdout
    ..writeln('  domain      : ${domain.summary}')
    ..writeln('  application : ${application.summary}')
    ..writeln('  combined    : ${combined.summary}');

  final passed =
      domain.found > 0 &&
      application.found > 0 &&
      domain.percent >= _minimumCoreCoveragePercent &&
      application.percent >= _minimumCoreCoveragePercent &&
      combined.percent >= _minimumCoreCoveragePercent;

  if (!passed) {
    stderr.writeln(
      'FAILED: core coverage must be >= '
      '${_minimumCoreCoveragePercent.toStringAsFixed(1)}% '
      'for domain, application, and combined.',
    );
  }
  return passed;
}

_CoverageTotals _readLcovTotals(String lcovPath) {
  final file = File(lcovPath);
  if (!file.existsSync()) {
    return const _CoverageTotals(found: 0, hit: 0);
  }
  var found = 0;
  var hit = 0;
  for (final line in file.readAsLinesSync()) {
    if (line.startsWith('LF:')) {
      found += int.parse(line.substring(3).trim());
    } else if (line.startsWith('LH:')) {
      hit += int.parse(line.substring(3).trim());
    }
  }
  return _CoverageTotals(found: found, hit: hit);
}

class _CoverageTotals {
  const new({
    required this.found,
    required this.hit,
  });

  final int found;
  final int hit;

  double get percent => found == 0 ? 0 : (100 * hit / found);

  String get summary =>
      '${percent.toStringAsFixed(2)}% ($hit/$found lines)';
}

class _CiStep {
  const new({
    required this.label,
    required this.executable,
    required this.arguments,
    this.workingDirectoryOffset,
  });

  final String label;
  final String executable;
  final List<String> arguments;
  final String? workingDirectoryOffset;
}
