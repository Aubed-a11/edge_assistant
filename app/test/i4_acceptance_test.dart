import 'package:adapters/adapters.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:edge_assistant/main.dart';
import 'package:edge_assistant/src/sync/background_sync_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ui/ui.dart';
import 'package:workmanager/workmanager.dart' as wm;

class _FakeWorkmanagerGateway implements WorkmanagerGateway {
  final List<String> events = [];

  @override
  Future<void> cancelByUniqueName(String uniqueName) async {
    events.add('cancel:$uniqueName');
  }

  @override
  Future<void> initialize(Function callbackDispatcher) async {
    events.add('init');
  }

  @override
  Future<void> registerOneOffSync({
    required String uniqueName,
    required String taskName,
    required wm.Constraints constraints,
    required wm.ExistingWorkPolicy existingWorkPolicy,
  }) async {
    events.add('oneOff:${constraints.networkType?.name}');
  }

  @override
  Future<void> registerPeriodicSync({
    required String uniqueName,
    required String taskName,
    required Duration frequency,
    required wm.Constraints constraints,
    required wm.ExistingPeriodicWorkPolicy existingWorkPolicy,
  }) async {
    events.add(
      'periodic:${constraints.networkType?.name}:'
      'idle=${constraints.requiresDeviceIdle}',
    );
  }
}

class _CountingRemoteStore implements RemoteMeasurementStorePort {
  final Map<String, Measurement> rowsById = {};
  bool failNext = false;
  int calls = 0;

  @override
  Future<Result<void>> upsertBatch(List<Measurement> measurements) async {
    calls++;
    if (failNext) {
      failNext = false;
      return const Err(
        NetworkFailure(message: 'Coupure réseau simulée pendant envoi'),
      );
    }
    for (final m in measurements) {
      rowsById[m.id.value] = m;
    }
    return const Success(null);
  }
}

Future<void> _scrollSettingsTo(WidgetTester tester, Finder target) async {
  final sheetScrollable = find.descendant(
    of: find.byType(SettingsSheet),
    matching: find.byType(Scrollable),
  );
  await tester.scrollUntilVisible(
    target,
    120,
    scrollable: sheetScrollable,
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'US-T1 & US-T3: SQLite WAL outbox, mid-sync cutover & idempotence',
    (tester) async {
    final db = EdgeAssistantDatabase.forTesting();
    final runStore = DriftBenchmarkRunStore(db);
    final metrics = DriftMetricsAdapter(db);
    final outbox = DriftOutboxAdapter(db);
    final remote = _CountingRemoteStore();
    final deviceState = FakeDeviceStatePort(
      initialState: const DeviceState(
        network: NetworkType.offline,
        thermal: ThermalState.normal,
        freeRamMb: 4096,
      ),
    );
    addTearDown(() async {
      await deviceState.dispose();
      await db.close();
    });

    final scope = await buildLocalEnginesEdgeAssistantScope(
      localLlmOverride: FakeLlmPort(
        tokens: const ['Réponse ', 'mesurée ', 'localement.'],
        tokenDelay: const Duration(milliseconds: 5),
      ),
      speechToTextOverride: FakeSpeechToTextPort(),
      ttsOverride: FakeTextToSpeechPort(),
      phoneActionOverride: FakePhoneActionPort(),
      deviceStateOverride: deviceState,
      databaseOverride: db,
      metricsOverride: metrics,
      outboxOverride: outbox,
      remoteStoreOverride: remote,
    );

    await tester.pumpWidget(scope);
    await tester.pump(const Duration(milliseconds: 30));

    // Offline interactive question queues measurement in SQLite outbox (US-T1).
    await tester.enterText(
      find.byType(TextField),
      "C'est quoi l'edge AI ?",
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump();

    expect((await outbox.pendingCount()).valueOrNull, equals(1));
    final csv = (await metrics.exportCsv()).valueOrNull!;
    expect(csv, contains('id,use_case,provenance,model,quantization'));
    expect(csv, contains(',askQuestion,local,Qwen3.5-0.8B,Q4_K_M,'));

    // Open SettingsSheet while offline -> 1 pending, never synced.
    await tester.tap(find.byTooltip('Ouvrir les réglages').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await _scrollSettingsTo(tester, find.text('Synchroniser'));
    expect(find.text("En attente d'envoi : 1"), findsOneWidget);
    expect(find.text('Dernier envoi : Jamais'), findsOneWidget);

    // Wi-Fi reconnects, then fails mid-sync -> outbox must NOT lose the row.
    deviceState.emit(
      const DeviceState(
        network: NetworkType.wifi,
        thermal: ThermalState.normal,
        freeRamMb: 4096,
      ),
    );
    await tester.pump();
    remote.failNext = true;

    await tester.tap(find.text('Synchroniser'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect((await outbox.pendingCount()).valueOrNull, equals(1));
    expect(remote.rowsById, isEmpty);

    // Retry succeeds: measurement uploaded once & deleted from SQLite outbox.
    await _scrollSettingsTo(tester, find.text('Synchroniser'));
    await tester.tap(find.text('Synchroniser'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect((await outbox.pendingCount()).valueOrNull, equals(0));
    expect(remote.rowsById, hasLength(1));
    expect(await runStore.readLastSyncAt(), isNotNull);
    expect(find.text("En attente d'envoi : 0"), findsOneWidget);
    expect(find.text('Dernier envoi : Jamais'), findsNothing);

    // Idempotence check: replaying exact same batch leaves strictly 1 row.
    final uploadedMeasurement = remote.rowsById.values.single;
    await remote.upsertBatch([uploadedMeasurement]);
    expect(remote.calls, equals(3));
    expect(remote.rowsById, hasLength(1));
  });

  testWidgets(
      'US-A7: Benchmark mode runs static, pauses/resumes sync & stores run',
      (tester) async {
    final db = EdgeAssistantDatabase.forTesting();
    final runStore = DriftBenchmarkRunStore(db);
    final metrics = DriftMetricsAdapter(db);
    final outbox = DriftOutboxAdapter(db);
    final gateway = _FakeWorkmanagerGateway();
    final scheduler = BackgroundSyncScheduler(
      runStore: runStore,
      gateway: gateway,
    );
    final deviceState = FakeDeviceStatePort();
    addTearDown(() async {
      await deviceState.dispose();
      await db.close();
    });

    final scope = await buildLocalEnginesEdgeAssistantScope(
      localLlmOverride: FakeLlmPort(
        tokens: const ['Local ', 'benchmark.'],
      ),
      cloudLlmOverride: FakeLlmPort(
        tokens: const ['Cloud ', 'benchmark.'],
        serverDurationMs: 35,
      ),
      speechToTextOverride: FakeSpeechToTextPort(),
      ttsOverride: FakeTextToSpeechPort(),
      phoneActionOverride: FakePhoneActionPort(),
      deviceStateOverride: deviceState,
      databaseOverride: db,
      metricsOverride: metrics,
      outboxOverride: outbox,
      remoteStoreOverride: FakeRemoteMeasurementStorePort(),
      syncSchedulerOverride: scheduler,
    );

    await tester.pumpWidget(scope);
    await tester.pump(const Duration(milliseconds: 20));

    await tester.tap(find.byTooltip('Ouvrir les réglages').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await _scrollSettingsTo(tester, find.text('Lancer une série test'));
    await tester.tap(find.text('Lancer une série test'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump();

    expect(
      find.text('Série terminée : 6 mesures enregistrées.'),
      findsOneWidget,
    );
    expect(await runStore.isBenchmarkRunning(), isFalse);
    expect(
      gateway.events,
      containsAllInOrder([
        'cancel:${BackgroundSyncScheduler.periodicUniqueName}',
        'periodic:unmetered:idle=true',
        'oneOff:unmetered',
      ]),
    );

    final runs = (await runStore.unsyncedTerminalRuns()).valueOrNull!;
    expect(runs, hasLength(1));
    expect(runs.first.status, equals(BenchmarkRunStatus.completed));
    expect((await outbox.pendingCount()).valueOrNull, equals(6));
  });
}
