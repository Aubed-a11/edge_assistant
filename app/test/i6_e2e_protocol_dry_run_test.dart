import 'dart:io';

import 'package:adapters/adapters.dart';
import 'package:application/application.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:edge_assistant/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';

class _TrackingLlmPort implements LlmPort {
  new({
    required this.tokens,
    this.serverDurationMs,
  });

  final List<String> tokens;
  final int? serverDurationMs;
  int callCount = 0;

  @override
  bool get isLoaded => true;

  @override
  Future<Result<void>> preload() async => const Success(null);

  @override
  Stream<Result<Token>> generate(
    Prompt prompt,
    GenerationParams params,
    CancelToken cancelToken,
  ) async* {
    callCount++;
    for (var i = 0; i < tokens.length; i++) {
      if (cancelToken.isCancelled) {
        yield const Err(CancelledFailure());
        return;
      }
      final isLast = i == tokens.length - 1;
      yield Success(
        Token(
          text: tokens[i],
          index: i,
          isFinal: isLast,
          serverDurationMs: isLast ? serverDurationMs : null,
        ),
      );
    }
  }
}

void main() {
  testWidgets(
    'E2E Assistant journey US-A1..US-A6 with injected STT & TTS ports',
    (tester) async {
      final db = EdgeAssistantDatabase.forTesting();
      final metrics = DriftMetricsAdapter(db);
      final outbox = DriftOutboxAdapter(db);
      final localLlm = _TrackingLlmPort(
        tokens: const ['TCP est fiable. ', 'UDP est rapide.'],
      );
      final cloudLlm = _TrackingLlmPort(
        tokens: const ['Réponse ', 'cloud ', 'F16.'],
        serverDurationMs: 39,
      );
      final stt = FakeSpeechToTextPort(
        scriptedTranscripts: const [
          Transcript(text: 'Explique ', isFinal: false),
          Transcript(text: 'Explique TCP vs UDP.', isFinal: true),
        ],
      );
      final tts = FakeTextToSpeechPort();
      final phoneAction = FakePhoneActionPort();
      final deviceState = FakeDeviceStatePort();

      addTearDown(() async {
        await deviceState.dispose();
        await db.close();
      });

      final scope = await buildLocalEnginesEdgeAssistantScope(
        localLlmOverride: localLlm,
        cloudLlmOverride: cloudLlm,
        speechToTextOverride: stt,
        ttsOverride: tts,
        phoneActionOverride: phoneAction,
        deviceStateOverride: deviceState,
        databaseOverride: db,
        metricsOverride: metrics,
        outboxOverride: outbox,
        remoteStoreOverride: FakeRemoteMeasurementStorePort(),
      );

      await tester.pumpWidget(scope);
      await tester.pump(const Duration(milliseconds: 30));

      // US-A1: Voice push-to-talk streams local answer & speaks sentences.
      await tester.tap(find.byType(EaVoiceOrb));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      await tester.pump();

      expect(find.text('Explique TCP vs UDP.'), findsOneWidget);
      expect(find.text('TCP est fiable. UDP est rapide.'), findsOneWidget);
      expect(tts.spokenSentences.length, greaterThanOrEqualTo(2));
      expect(localLlm.callCount, equals(1));
      expect(cloudLlm.callCount, equals(0));

      // US-A2: Voice command runs directly (< 200 ms) without invoking LLM.
      stt.scriptedTranscripts = const [
        Transcript(text: 'Ouvre WhatsApp', isFinal: true),
      ];
      await tester.tap(find.byType(EaVoiceOrb));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(EdgeAssistantApp)),
      );
      final cmdEntry = container
          .read(assistantControllerProvider)
          .entries
          .lastWhere((e) => e.kind == AssistantEntryKind.commandResult);
      expect(cmdEntry.actionResult?.durationMs, lessThan(200));
      expect(localLlm.callCount, equals(1));
      expect(phoneAction.executedCommands, hasLength(1));
      expect(
        phoneAction.executedCommands.single.type,
        equals(CommandType.openApp),
      );

      // US-A3: Sensitive prompt while device warm stays 0 bytes off cloud.
      deviceState.emit(
        const DeviceState(
          network: NetworkType.wifi,
          thermal: ThermalState.warm,
          freeRamMb: 4096,
        ),
      );
      await tester.pump();

      await tester.enterText(
        find.byType(TextField),
        'Appelle jean@mail.com au 0612345678',
      );
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));

      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump();
      expect(cloudLlm.callCount, equals(0));
      expect(find.text('Gardé en local'), findsOneWidget);

      // US-A4: Airplane mode keeps responses local with offline banner.
      deviceState.emit(
        const DeviceState(
          network: NetworkType.offline,
          thermal: ThermalState.normal,
          freeRamMb: 4096,
        ),
      );
      await tester.pump();
      expect(
        find.text('Mode hors ligne actif : les requêtes restent en local.'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'Bonjour hors ligne');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pump();

      // US-A5: "Pourquoi local ?" opens WhyLocalSheet with router decision.
      await tester.ensureVisible(find.text('Pourquoi local ?').last);
      await tester.pump();
      await tester.tap(find.text('Pourquoi local ?').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Trace du routeur'), findsOneWidget);
      expect(find.text('Règle 3 · Disponibilité'), findsNWidgets(2));
      expect(find.text(EaFormatters.formatBytes(0)), findsOneWidget);

      Navigator.of(tester.element(find.byType(WhyLocalSheet))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // US-A6: Slow streaming STT+LLM cancels under 500 ms cleanly.
      stt.scriptedTranscripts = const [
        Transcript(text: 'Explique architecture longue', isFinal: true),
      ];
      final slowLocal = FakeLlmPort(
        tokens: const ['Premier ', 'deuxième ', 'troisième ', 'quatrième.'],
        tokenDelay: const Duration(milliseconds: 180),
      );
      final cancelScope = await buildLocalEnginesEdgeAssistantScope(
        localLlmOverride: slowLocal,
        speechToTextOverride: stt,
        ttsOverride: tts,
        phoneActionOverride: phoneAction,
        deviceStateOverride: deviceState,
        databaseOverride: db,
        metricsOverride: metrics,
        outboxOverride: outbox,
        remoteStoreOverride: FakeRemoteMeasurementStorePort(),
      );
      await tester.pumpWidget(cancelScope);
      await tester.pump(const Duration(milliseconds: 20));

      await tester.tap(find.byType(EaVoiceOrb));
      await tester.pump(const Duration(milliseconds: 200));

      final cancelSw = Stopwatch()..start();
      await tester.tap(find.text('Annuler'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      cancelSw.stop();
      expect(cancelSw.elapsedMilliseconds, lessThan(500));
      expect(tts.stopCount, greaterThanOrEqualTo(1));
      expect(find.text('Annuler'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
    },
  );

  testWidgets('E2E Vision journey US-V1 & US-V2 online and offline',
      (tester) async {
    final db = EdgeAssistantDatabase.forTesting();
    final fakeVision = FakeVisionPort();
    final deviceState = FakeDeviceStatePort();
    addTearDown(() async {
      await deviceState.dispose();
      await db.close();
    });

    final scope = await buildLocalEnginesEdgeAssistantScope(
      localLlmOverride: FakeLlmPort(tokens: const ['OK']),
      visionPortOverride: fakeVision,
      speechToTextOverride: FakeSpeechToTextPort(),
      ttsOverride: FakeTextToSpeechPort(),
      phoneActionOverride: FakePhoneActionPort(),
      deviceStateOverride: deviceState,
      databaseOverride: db,
    );

    await tester.pumpWidget(scope);
    await tester.pump(const Duration(milliseconds: 20));

    await tester.tap(find.text('Vision'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // US-V1: Classify image online locally.
    await tester.tap(find.text('Classifier une photo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(fakeVision.callCount, equals(1));
    expect(find.text('ordinateur portable'), findsOneWidget);
    expect(find.text('Local'), findsOneWidget);

    // US-V2: Switch offline -> notice appears and local vision keeps working.
    deviceState.emit(
      const DeviceState(
        network: NetworkType.offline,
        thermal: ThermalState.normal,
        freeRamMb: 4096,
      ),
    );
    await tester.pump();
    expect(
      find.text('Hors ligne : classification exécutée sur le téléphone.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Classifier une photo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(fakeVision.callCount, equals(2));
  });

  test('Measurement protocol dry-run on file-backed WAL DB & Sync outbox',
      () async {
    final tempDir = Directory.systemTemp.createTempSync('ea_dryrun_');
    final dbFile = File('${tempDir.path}/dryrun.sqlite');
    final db = EdgeAssistantDatabase.openFile(dbFile);
    final metrics = DriftMetricsAdapter(db);
    final outbox = DriftOutboxAdapter(db);
    final runStore = DriftBenchmarkRunStore(db);
    final remote = FakeRemoteMeasurementStorePort();
    final deviceState = FakeDeviceStatePort();

    addTearDown(() async {
      await deviceState.dispose();
      await db.close();
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    final journalRow =
        await db.customSelect('PRAGMA journal_mode;').getSingle();
    expect(
      journalRow.read<String>('journal_mode').toLowerCase(),
      equals('wal'),
    );

    final benchmark = RunBenchmark(
      localLlm: FakeLlmPort(tokens: const ['Local ', 'mesuré.']),
      cloudLlm: FakeLlmPort(
        tokens: const ['Cloud ', 'mesuré.'],
        serverDurationMs: 41,
      ),
      privacyPolicy: const PrivacyPolicy(),
      configPort: FakeConfigPort(),
      deviceStatePort: deviceState,
      metricsPort: metrics,
    );

    await runStore.setBenchmarkRunning(running: true);
    expect(await runStore.isBenchmarkRunning(), isTrue);

    final report = (await benchmark.execute()).valueOrNull!;
    expect(report.run.status, equals(BenchmarkRunStatus.completed));
    expect(report.measurements, hasLength(6));
    await runStore.saveRun(report.run);
    await runStore.setBenchmarkRunning(running: false);

    final batch = (await outbox.pendingBatch(limit: 20)).valueOrNull!;
    expect(batch, hasLength(6));
    for (var i = 1; i < batch.length; i++) {
      expect(
        batch[i - 1].id.value.compareTo(batch[i].id.value),
        lessThan(0),
      );
    }

    final csvLines = (await metrics.exportCsv())
        .valueOrNull!
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .toList();
    expect(csvLines, hasLength(7));

    // Simulate failed remote flush then recovery + duplicate replay.
    final sync = SyncMeasurements(
      outboxPort: outbox,
      remoteStore: remote,
      deviceStatePort: deviceState,
      configPort: FakeConfigPort(),
    );
    remote.forcedFailure = const NetworkFailure(message: 'Coupure simulée');
    final failedSync = (await sync.execute()).valueOrNull!;
    expect(failedSync.failedCount, equals(6));
    expect((await outbox.pendingCount()).valueOrNull, equals(6));

    remote.forcedFailure = null;
    final recoveredSync =
        (await sync.execute(ignoreBackoff: true)).valueOrNull!;
    expect(recoveredSync.syncedCount, equals(6));
    expect((await outbox.pendingCount()).valueOrNull, equals(0));
    expect(remote.storedById, hasLength(6));

    // Replay same batch directly -> idempotent on UUIDv7 primary key.
    await remote.upsertBatch(batch.map((e) => e.measurement).toList());
    expect(remote.storedById, hasLength(6));
    expect((await runStore.unsyncedTerminalRuns()).valueOrNull, hasLength(1));
  });
}
