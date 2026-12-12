// Spike jetable : Qwen3.5-0.8B (GGUF) via fllama_cpp sur le Tecno Spark 10.
// Question à lever : Flutter peut-il faire tourner Qwen en local, en streaming,
// avec annulation, à une vitesse proche de llama-bench (≈ 5–7 t/s) ?
import 'dart:io';

import 'package:fllama_cpp/fllama_cpp.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:spike_llm/thread_benchmark_page.dart';

void main() => runApp(const SpikeApp());

class SpikeApp extends StatelessWidget {
  const SpikeApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Spike LLM',
        theme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
        home: const SpikePage(),
      );
}

class SpikePage extends StatefulWidget {
  const SpikePage({super.key});

  @override
  State<SpikePage> createState() => _SpikePageState();
}

class _SpikePageState extends State<SpikePage> {
  static const _question = "C'est quoi l'edge computing ?";
  static const _maxTokens = 64;

  String _output = '';
  final List<String> _runs = []; // un résultat par essai (1er = à froid)
  int? _requestId;
  bool _running = false;

  Future<String> _modelPath() async {
    final dir = await getApplicationSupportDirectory();
    final file = File('${dir.path}/model.gguf');
    if (!await file.exists()) {
      throw StateError('Modèle introuvable : ${file.path}');
    }
    return file.path;
  }

  Future<void> _run() async {
    setState(() {
      _running = true;
      _output = '';
    });
    try {
      final path = await _modelPath();
      final sw = Stopwatch()..start();
      int? firstMs;
      var updates = 0;

      final request = OpenAiRequest(
        modelPath: path,
        messages: [
          Message(Role.system,
              'Tu es un assistant. Réponds en français, en une ou deux phrases.'),
          Message(Role.user, _question),
        ],
        maxTokens: _maxTokens,
        contextSize: 2048,
        numGpuLayers: 0, // CPU uniquement : GPU PowerVR trop faible
        temperature: 0, // réponses reproductibles
        enableThinking: false, // pas de mode réflexion
        logger: (log) => debugPrint(log),
      );

      _requestId = await fllamaChat(request, (response, json, done, error) {
        if (response.isNotEmpty && firstMs == null) {
          firstMs = sw.elapsedMilliseconds;
        }
        updates++;
        if (!mounted) return;
        setState(() => _output = error?.message ?? response);

        if (done) {
          sw.stop();
          final total = sw.elapsedMilliseconds;
          final first = firstMs ?? total;
          final genMs = total - first;
          final tps = genMs > 0 ? (updates - 1) * 1000 / genMs : 0.0;
          final label = _runs.isEmpty ? 'à froid (chargement inclus)' : 'à chaud';
          setState(() {
            _running = false;
            _requestId = null;
            _runs.add('Essai ${_runs.length + 1} — $label\n'
                '1er mot : $first ms · total : $total ms · '
                '≈ ${tps.toStringAsFixed(1)} t/s');
          });
        }
      });
    } catch (e) {
      setState(() {
        _running = false;
        _output = 'Erreur : $e';
      });
    }
  }

  void _cancel() {
    final id = _requestId;
    if (id != null) fllamaCancelInference(id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Spike — Qwen local'),
          actions: [
            TextButton(
              onPressed: _running
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ThreadBenchmarkPage(),
                        ),
                      ),
              child: const Text('Benchmark threads'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Question : $_question'),
            const SizedBox(height: 12),
            Row(children: [
              FilledButton(
                onPressed: _running ? null : _run,
                child: const Text('Générer'),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: _running ? _cancel : null,
                child: const Text('Annuler'),
              ),
            ]),
            const SizedBox(height: 16),
            Text(_output.isEmpty ? '—' : _output),
            const Divider(height: 32),
            for (final r in _runs)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(r, style: const TextStyle(fontFamily: 'monospace')),
              ),
          ],
        ),
      );
}
