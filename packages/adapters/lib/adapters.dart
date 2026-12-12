/// Lightweight infrastructure adapters for Edge Assistant.
library;

import 'package:domain/domain.dart';

/// Identifier of the adapters package.
const String adaptersPackageName = 'adapters';

/// Returns the dependency summary for smoke verification in I0.
String describeAdaptersPackage() =>
    '$adaptersPackageName -> $domainPackageName';
