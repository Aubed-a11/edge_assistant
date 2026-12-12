import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

void main() {
  testWidgets('links ui layer to application and renders MaterialApp', (
    tester,
  ) async {
    expect(uiPackageName, equals('ui'));
    expect(describeUiLayer(), equals('ui -> application (domain)'));

    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Text('ui'),
          ),
        ),
      ),
    );

    expect(find.text('ui'), findsOneWidget);
  });
}
