import 'package:edge_assistant/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders Edge Assistant root app', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: EdgeAssistantApp(),
      ),
    );

    expect(find.text('Edge Assistant'), findsOneWidget);
  });
}
