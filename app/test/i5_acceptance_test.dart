import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:adapters/adapters.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:edge_assistant/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class _ScriptedCloudTransport implements CloudHttpTransport {
  final List<Future<CloudHttpStreamResponse> Function()> responses = [];
  int callCount = 0;

  @override
  Future<CloudHttpStreamResponse> postStream({
    required Uri uri,
    required Map<String, String> headers,
    required List<int> bodyBytes,
    required Duration timeout,
  }) {
    final idx = callCount++;
    final fn = responses[idx < responses.length ? idx : responses.length - 1];
    return fn();
  }

  @override
  Future<void> close() async {}
}

CloudHttpStreamResponse _sseResponse(List<String> lines) {
  final controller = StreamController<List<int>>();
  unawaited(() async {
    for (final line in lines) {
      await Future<void>.delayed(Duration.zero);
      if (controller.isClosed) break;
      controller.add(utf8.encode('$line\n'));
    }
    if (!controller.isClosed) {
      await controller.close();
    }
  }());
  return CloudHttpStreamResponse(
    statusCode: 200,
    headers: const {'content-type': 'text/event-stream'},
    bodyStream: controller.stream,
    abort: () {
      if (!controller.isClosed) {
        unawaited(controller.close());
      }
    },
  );
}

CloudHttpStreamResponse _midCutSseResponse() {
  final controller = StreamController<List<int>>();
  unawaited(() async {
    await Future<void>.delayed(Duration.zero);
    if (!controller.isClosed) {
      controller.add(
        utf8.encode('data: {"delta":"Partiel nuage ","done":false}\n'),
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      controller.addError(const SocketException('Coupure Wi-Fi mi-réponse'));
      await controller.close();
    }
  }());
  return CloudHttpStreamResponse(
    statusCode: 200,
    headers: const {'content-type': 'text/event-stream'},
    bodyStream: controller.stream,
    abort: () {
      if (!controller.isClosed) {
        unawaited(controller.close());
      }
    },
  );
}

void main() {
  final cloudConfig = CloudLlmConfig.fromSupabase(
    supabaseUrl: 'https://demo-project.supabase.co',
    anonKey: 'sb_anon_demo_public_key',
  );

  testWidgets(
    'US-A5 & Cloud HTTP SSE: WhyLocalSheet shows serverDurationMs & privacy',
    (tester) async {
    final db = EdgeAssistantDatabase.forTesting();
    final metrics = DriftMetricsAdapter(db);
    final deviceState = FakeDeviceStatePort(
      initialState: const DeviceState(
        network: NetworkType.wifi,
        thermal: ThermalState.warm,
        freeRamMb: 4096,
      ),
    );
    final transport = _ScriptedCloudTransport()
      ..responses.add(
        () async => _sseResponse([
          'data: {"delta":"Réponse cloud ","done":false}',
          'data: {"delta":"F16.","done":false}',
          'data: {"delta":"","done":true,"server_duration_ms":47}',
        ]),
      );

    addTearDown(() async {
      await deviceState.dispose();
      await db.close();
    });

    final scope = await buildLocalEnginesEdgeAssistantScope(
      localLlmOverride: FakeLlmPort(tokens: const ['Local prêt.']),
      cloudConfigOverride: cloudConfig,
      cloudTransportOverride: transport,
      speechToTextOverride: FakeSpeechToTextPort(),
      ttsOverride: FakeTextToSpeechPort(),
      phoneActionOverride: FakePhoneActionPort(),
      deviceStateOverride: deviceState,
      databaseOverride: db,
      metricsOverride: metrics,
    );

    await tester.pumpWidget(scope);
    await tester.pump(const Duration(milliseconds: 30));

    await tester.enterText(
      find.byType(TextField),
      'Explique différence TCP UDP',
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    expect(transport.callCount, equals(1));
    expect(find.text('Réponse cloud F16.'), findsOneWidget);
    expect(find.text('Cloud'), findsOneWidget);

    await tester.tap(find.text('Pourquoi local ?').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Trace du routeur'), findsOneWidget);
    expect(find.text('Règle 4 · État thermique'), findsNWidgets(2));
    expect(find.text('Serveur'), findsOneWidget);
    expect(find.text(EaFormatters.formatDuration(47)), findsOneWidget);

    Navigator.of(tester.element(find.byType(WhyLocalSheet))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(WhyLocalSheet), findsNothing);

    // Privacy prompt while warm stays strictly on-device with 0 bytes to cloud.
    await tester.enterText(
      find.byType(TextField),
      'Mon email est alice@example.com',
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump();

    expect(transport.callCount, equals(1));
    expect(find.text('Gardé en local'), findsOneWidget);

    await tester.ensureVisible(find.text('Pourquoi local ?').last);
    await tester.pump();
    await tester.tap(find.text('Pourquoi local ?').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Règle 1 · Confidentialité'), findsNWidgets(2));
    expect(find.text(EaFormatters.formatBytes(0)), findsOneWidget);
  });

  testWidgets(
    'I5 Exit Gate: mid-request network cut falls back seamlessly, and 3 '
    'failures trip CircuitBreaker into Rule 3 Availability',
    (tester) async {
    final db = EdgeAssistantDatabase.forTesting();
    final metrics = DriftMetricsAdapter(db);
    final deviceState = FakeDeviceStatePort(
      initialState: const DeviceState(
        network: NetworkType.wifi,
        thermal: ThermalState.warm,
        freeRamMb: 4096,
      ),
    );
    final transport = _ScriptedCloudTransport()
      ..responses.addAll([
        () async => _midCutSseResponse(),
        () async => throw const SocketException('Cloud unreachable 2'),
        () async => throw const SocketException('Cloud unreachable 3'),
      ]);

    addTearDown(() async {
      await deviceState.dispose();
      await db.close();
    });

    final scope = await buildLocalEnginesEdgeAssistantScope(
      localLlmOverride: FakeLlmPort(
        tokens: const ['Réponse de ', 'repli local.'],
      ),
      cloudConfigOverride: cloudConfig,
      cloudTransportOverride: transport,
      speechToTextOverride: FakeSpeechToTextPort(),
      ttsOverride: FakeTextToSpeechPort(),
      phoneActionOverride: FakePhoneActionPort(),
      deviceStateOverride: deviceState,
      databaseOverride: db,
      metricsOverride: metrics,
    );

    await tester.pumpWidget(scope);
    await tester.pump(const Duration(milliseconds: 30));

    // Request 1: cloud starts streaming then drops -> seamless fallback.
    await tester.enterText(find.byType(TextField), 'Question une');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    expect(find.text('Partiel nuage '), findsNothing);
    expect(find.text('Réponse de repli local.'), findsOneWidget);
    expect(find.text('Repli local'), findsOneWidget);

    final csv1 = (await metrics.exportCsv()).valueOrNull!;
    expect(csv1, contains(',askQuestion,fallback,'));

    // Requests 2 & 3 fail cloud -> fallback & trip CircuitBreaker (3/3).
    for (final q in const ['Question deux', 'Question trois']) {
      await tester.enterText(find.byType(TextField), q);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();
    }
    expect(transport.callCount, equals(3));

    // Request 4: open circuit triggers RequestRouter Rule 3 (Disponibilité)
    // directly in local mode without touching cloud transport at all.
    await tester.enterText(find.byType(TextField), 'Question quatre');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump();

    expect(transport.callCount, equals(3));
    await tester.ensureVisible(find.text('Pourquoi local ?').last);
    await tester.pump();
    await tester.tap(find.text('Pourquoi local ?').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Règle 3 · Disponibilité'), findsNWidgets(2));
    expect(find.text(EaFormatters.formatBytes(0)), findsOneWidget);
  });

  test('I5 Exit Gate: mobile Dart source contains zero provider/service keys',
      () {
    var root = Directory.current;
    while (!File('${root.path}/pubspec.yaml').existsSync() ||
        !Directory('${root.path}/packages').existsSync()) {
      final parent = root.parent;
      if (parent.path == root.path) {
        fail('Unable to locate monorepo root from ${Directory.current.path}');
      }
      root = parent;
    }

    final forbiddenPatterns = [
      ['CLOUD', 'LLM_API_KEY'].join('_'),
      ['OPENAI', 'API_KEY'].join('_'),
      ['GROQ', 'API_KEY'].join('_'),
      ['ANTHROPIC', 'API_KEY'].join('_'),
      ['service', 'role_key'].join('_'),
      ['SUPABASE', 'SERVICE_ROLE_KEY'].join('_'),
      ['sk', 'proj', ''].join('-'),
      ['gsk', ''].join('_'),
    ];

    final scanDirs = [
      Directory('${root.path}/packages'),
      Directory('${root.path}/app/lib'),
    ];
    for (final dir in scanDirs) {
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final content = entity.readAsStringSync();
        for (final pattern in forbiddenPatterns) {
          expect(
            content.contains(pattern),
            isFalse,
            reason:
                'Forbidden secret pattern "$pattern" found in ${entity.path}',
          );
        }
      }
    }
  });
}
