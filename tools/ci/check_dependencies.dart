/// CLI entry point for checking workspace dependencies, cycles, and hygiene.
library;

import 'dart:io';

import 'dependency_checker.dart';

/// Runs [DependencyChecker] on the current working directory.
Future<void> main() async {
  final checker = DependencyChecker(rootDir: Directory.current.path);
  final result = await checker.check();

  if (result.isSuccess) {
    stdout.writeln(
      'Dependency check passed (${result.checkedPackages.length} packages: '
      '${result.checkedPackages.join(', ')}).',
    );
    return;
  }

  stderr.writeln(
    'Dependency check failed with ${result.violations.length} violation(s):',
  );
  for (final violation in result.violations) {
    stderr.writeln('  - $violation');
  }
  exitCode = 1;
}
