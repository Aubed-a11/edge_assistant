/// Design system and presentation layer for Edge Assistant.
library;

import 'package:application/application.dart';
import 'package:domain/domain.dart';

/// Identifier of the UI package.
const String uiPackageName = 'ui';

/// Returns the UI layer dependency summary for smoke verification in I0.
String describeUiLayer() =>
    '$uiPackageName -> $applicationPackageName ($domainPackageName)';
