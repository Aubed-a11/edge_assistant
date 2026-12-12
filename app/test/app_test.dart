import 'package:edge_assistant/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('EdgeAssistantApp boots with fake adapters and switches tabs',
      (tester) async {
    await tester.pumpWidget(buildFakeEdgeAssistantScope());
    await tester.pump();

    expect(find.text('Bonjour'), findsOneWidget);
    expect(find.text('Assistant'), findsOneWidget);
    expect(find.text('Vision'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);

    await tester.tap(find.text('Vision'));
    await tester.pump();
    expect(find.text("Classification d'images"), findsOneWidget);

    await tester.tap(find.text('Classifier une photo'));
    await tester.pump();
    await tester.pump();
    expect(find.text('ordinateur portable'), findsOneWidget);

    await tester.tap(find.byTooltip('Ouvrir les réglages').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Réglages'), findsOneWidget);
  });
}
