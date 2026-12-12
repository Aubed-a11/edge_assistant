/// In-memory fake implementation of [MetricsPort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/measurement.dart';
import 'package:domain/src/fakes/fake_outbox_port.dart';
import 'package:domain/src/ports/metrics_port.dart';

/// Fake [MetricsPort] recording measurements in memory with CSV export.
class FakeMetricsPort implements MetricsPort {
  /// Creates a [FakeMetricsPort], optionally mirroring into [outbox].
  new({
    this.outbox,
    this.forcedFailure,
  });

  /// Optional linked [FakeOutboxPort] to mirror transactional outbox queuing.
  final FakeOutboxPort? outbox;

  /// Recorded measurements in insertion order.
  final List<Measurement> recorded = [];

  /// Optional failure returned on [record] or [exportCsv].
  Failure? forcedFailure;

  @override
  Future<Result<void>> record(Measurement measurement) async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    recorded.add(measurement);
    outbox?.enqueue(measurement);
    return const Success(null);
  }

  @override
  Future<Result<String>> exportCsv() async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);

    final buffer = StringBuffer(
      'id,use_case,provenance,model,quantization,threads,'
      'first_token_ms,total_ms,generated_tokens,tps,server_duration_ms,'
      'network,thermal,routing_rule,benchmark_run_id,bytes_sent_to_cloud\n',
    );
    for (final m in recorded) {
      buffer.writeln(
        '${m.id.value},${m.useCase.name},${m.provenance.name},${m.model},'
        '${m.quantization},${m.threads},${m.firstTokenMs},${m.totalMs},'
        '${m.generatedTokens},${m.tokensPerSecond.toStringAsFixed(2)},'
        '${m.serverDurationMs ?? ''},${m.network.name},${m.thermal.name},'
        '${m.routingRule.name},${m.benchmarkRunId?.value ?? ''},'
        '${m.bytesSentToCloud}',
      );
    }
    return Success(buffer.toString());
  }
}
