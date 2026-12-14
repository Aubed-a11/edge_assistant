/// Writes exported measurement CSV files to local app storage.
library;

import 'dart:io';

import 'package:domain/domain.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persists CSV measurement exports to `<appSupportDir>/exports/`.
class LocalCsvFileExporter {
  /// Creates a [LocalCsvFileExporter].
  const new({
    this.directoryResolver,
    this.now,
  });

  /// Optional directory override used in unit tests.
  final Future<Directory> Function()? directoryResolver;

  /// Optional clock override used in unit tests.
  final DateTime Function()? now;

  /// Saves [csvContent] into a timestamped CSV file and returns its filename.
  Future<Result<String>> save(String csvContent) async {
    try {
      final baseDir =
          await (directoryResolver?.call() ?? getApplicationSupportDirectory());
      final exportsDir = Directory(p.join(baseDir.path, 'exports'));
      if (!exportsDir.existsSync()) {
        await exportsDir.create(recursive: true);
      }
      final utc = (now?.call() ?? DateTime.now()).toUtc();
      final stamp =
          '${utc.year}'
          '${utc.month.toString().padLeft(2, '0')}'
          '${utc.day.toString().padLeft(2, '0')}_'
          '${utc.hour.toString().padLeft(2, '0')}'
          '${utc.minute.toString().padLeft(2, '0')}'
          '${utc.second.toString().padLeft(2, '0')}';
      final fileName = 'edge_assistant_measurements_$stamp.csv';
      final file = File(p.join(exportsDir.path, fileName));
      await file.writeAsString(csvContent, flush: true);
      return Success(fileName);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: "Impossible d'enregistrer le fichier CSV.",
          cause: error,
        ),
      );
    }
  }
}
