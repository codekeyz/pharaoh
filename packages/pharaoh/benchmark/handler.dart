import 'dart:async';
import 'dart:io';

import 'package:pharaoh/pharaoh.dart';

Future<void> main() async {
  final app = Pharaoh()
    ..get('/plain', (req, res) => res.ok('hello'))
    ..get('/json', (req, res) => res.json({'ok': true}));
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final done = Completer<void>();

  server.listen((raw) async {
    try {
      final request = Request.from(raw);
      Future<void> measure(String label, int iterations) async {
        for (var i = 0; i < 10000; i++) {
          await (app as dynamic)
              .resolveAndExecuteHandlers(request, Response.create());
        }
        final watch = Stopwatch()..start();
        for (var i = 0; i < iterations; i++) {
          await (app as dynamic)
              .resolveAndExecuteHandlers(request, Response.create());
        }
        watch.stop();
        print('$label: '
            '${(watch.elapsedMicroseconds / iterations).toStringAsFixed(2)} '
            'us/dispatch');
      }

      await measure('plain handler', 100000);
      await raw.response.close();
      done.complete();
    } catch (error, trace) {
      done.completeError(error, trace);
    }
  });

  final client = HttpClient();
  try {
    final request =
        await client.getUrl(Uri.parse('http://127.0.0.1:${server.port}/plain'));
    final response = await request.close();
    await response.drain<void>();
    await done.future;
  } finally {
    client.close(force: true);
    await server.close();
  }
}
