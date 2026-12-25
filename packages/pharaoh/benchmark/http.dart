import 'dart:async';
import 'dart:io';

import 'package:pharaoh/pharaoh.dart';

Future<void> main() async {
  final app = Pharaoh()
    ..get('/plain', (req, res) => res.ok('hello'))
    ..get('/json', (req, res) => res.json({'ok': true}));
  await app.listen(port: 0);
  final client = HttpClient()..maxConnectionsPerHost = 32;
  final origin = Uri.parse('http://localhost:${app.uri.port}');

  Future<void> send(String path) async {
    final request = await client.getUrl(origin.resolve(path));
    final response = await request.close();
    if (response.statusCode != 200) {
      throw StateError('Unexpected status: ${response.statusCode}');
    }
    await response.drain<void>();
  }

  Future<void> measure(String path) async {
    for (var i = 0; i < 1000; i++) {
      await send(path);
    }
    const requests = 10000;
    const concurrency = 32;
    var next = 0;
    final watch = Stopwatch()..start();
    await Future.wait(List.generate(concurrency, (_) async {
      while (true) {
        final index = next++;
        if (index >= requests) break;
        await send(path);
      }
    }));
    watch.stop();
    final rps = requests * 1000000 / watch.elapsedMicroseconds;
    print('$path: ${rps.toStringAsFixed(0)} requests/s '
        '(${watch.elapsedMilliseconds} ms for $requests requests)');
  }

  try {
    await measure('/plain');
    await measure('/json');
  } finally {
    client.close(force: true);
    await app.shutdown();
  }
}
