import 'package:spanner/spanner.dart';

void main() {
  final router = Spanner()
    ..addRoute(HTTPMethod.GET, '/health', 1)
    ..addRoute(HTTPMethod.GET, '/users/<id>', 2)
    ..addRoute(HTTPMethod.GET, '/assets/<name>.<ext>', 3);
  final staticUris = List.generate(
    256,
    (i) => Uri.parse('/health?request=$i'),
  );
  final paramUris = List.generate(
    256,
    (i) => Uri.parse('/users/$i?request=$i'),
  );
  final missUris = List.generate(
    256,
    (i) => Uri.parse('/missing/$i?request=$i'),
  );
  final compositeUris = List.generate(
    256,
    (i) => Uri.parse('/assets/file$i.png?request=$i'),
  );

  int lookup(List<Uri> uris, int iterations, {bool readParams = false}) {
    var checksum = 0;
    for (var i = 0; i < iterations; i++) {
      final result = router.lookup(HTTPMethod.GET, uris[i & 255])!;
      checksum += result.values.length;
      if (readParams) checksum += result.params.length;
    }
    return checksum;
  }

  void measure(String label, List<Uri> uris, {bool readParams = false}) {
    lookup(uris, 100000, readParams: readParams);
    const iterations = 1000000;
    final watch = Stopwatch()..start();
    final checksum = lookup(uris, iterations, readParams: readParams);
    watch.stop();
    final nsPerLookup = watch.elapsedMicroseconds * 1000 / iterations;
    print('$label: ${nsPerLookup.toStringAsFixed(1)} ns/lookup '
        '(checksum $checksum)');
  }

  measure('static', staticUris);
  measure('param', paramUris, readParams: true);
  measure('composite', compositeUris, readParams: true);
  measure('miss', missUris);
}
