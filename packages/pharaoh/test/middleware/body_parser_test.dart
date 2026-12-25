import 'dart:io';

import 'package:pharaoh/pharaoh.dart';
import 'package:spookie/spookie.dart';

void main() {
  group('body_parser', () {
    group('should parse request body ', () {
      test('when content-type not specified', () async {
        final app = Pharaoh()..post('/', (req, res) => res.json(req.body));

        await (await request<Pharaoh>(app))
            .post('/', {'name': 'Chima', 'age': '24'})
            .expectStatus(200)
            .expectBody({'name': 'Chima', 'age': '24'})
            .test();
      });

      test('when content-type is `application/json`', () async {
        final app = Pharaoh()..post('/', (req, res) => res.json(req.body));

        await (await request<Pharaoh>(app))
            .post('/', '{"name":"Chima","age":24}',
                headers: {'Content-Type': 'application/json'})
            .expectStatus(200)
            .expectBody({'name': 'Chima', 'age': 24})
            .test();
      });

      test('when content-type is `application/x-www-form-urlencoded`',
          () async {
        final app = Pharaoh()..post('/', (req, res) => res.json(req.body));

        await (await request<Pharaoh>(app))
            .post('/', 'name=Chima&age=24',
                headers: {'Content-Type': 'application/x-www-form-urlencoded'})
            .expectStatus(200)
            .expectBody({'name': 'Chima', 'age': '24'})
            .test();
      });

      test('preserves encoded form separators inside values', () async {
        final app = Pharaoh()..post('/', (req, res) => res.json(req.body));

        await (await request<Pharaoh>(app))
            .post('/', 'name=Chima%26admin%3Dtrue',
                headers: {'Content-Type': 'application/x-www-form-urlencoded'})
            .expectStatus(200)
            .expectBody({'name': 'Chima&admin=true'})
            .test();
      });
    });

    group('should not parse request body', () {
      test('when request body is null', () async {
        final app = Pharaoh()..post('/', (req, res) => res.json(req.body));

        await (await request<Pharaoh>(app))
            .post('/', null)
            .expectStatus(200)
            .expectBody('null')
            .test();
      });

      test('when request body is empty', () async {
        final app = Pharaoh()..post('/', (req, res) => res.json(req.body));

        await (await request<Pharaoh>(app))
            .post('/', '')
            .expectStatus(200)
            .expectBody('null')
            .test();
      });
    });

    test('rejects bodies exceeding the configured limit', () async {
      final app = Pharaoh(maxBodyBytes: 8)
        ..post('/', (req, res) => res.json(req.body));

      await (await request<Pharaoh>(app))
          .post('/', '123456789', headers: {'Content-Type': 'text/plain'})
          .expectStatus(413)
          .expectJsonBody({'error': 'Payload Too Large'})
          .test();
    });

    test('limits chunked bodies without a content length', () async {
      final app = Pharaoh(maxBodyBytes: 8)
        ..post('/', (req, res) => res.json(req.body));
      await app.listen(port: 0);
      final client = HttpClient();
      try {
        final request = await client
            .postUrl(Uri.parse('http://localhost:${app.uri.port}/'));
        request.headers.contentType = ContentType.text;
        request.headers.chunkedTransferEncoding = true;
        request.write('123456789');
        final response = await request.close();
        expect(response.statusCode, 413);
        await response.drain<void>();
      } finally {
        client.close(force: true);
        await app.shutdown();
      }
    });

    test('returns 400 for malformed JSON', () async {
      final app = Pharaoh()..post('/', (req, res) => res.json(req.body));

      await (await request<Pharaoh>(app))
          .post('/', '{invalid', headers: {'Content-Type': 'application/json'})
          .expectStatus(400)
          .expectJsonBody({'error': 'Invalid request body'})
          .test();
    });
  });
}
