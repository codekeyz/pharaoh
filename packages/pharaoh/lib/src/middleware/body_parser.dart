import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:mime/mime.dart';

import '../http/request.dart';
import '../http/response.dart';
import '../http/router.dart';

sealed class MimeType {
  static const String multiPartForm = 'multipart/form-data';
  static const String applicationFormUrlEncoded =
      'application/x-www-form-urlencoded';
  static const String applicationJson = 'application/json';
  static const String textPlain = 'text/plain';
}

bodyParser(Request req, Response res, NextFunction next,
    {int maxBodyBytes = 1024 * 1024}) {
  if (maxBodyBytes <= 0) {
    throw ArgumentError.value(maxBodyBytes, 'maxBodyBytes', 'Must be positive');
  }
  if (req.actual.contentLength > maxBodyBytes) {
    return next(res
        .status(HttpStatus.requestEntityTooLarge)
        .json({'error': 'Payload Too Large'}));
  }

  if (req.actual.contentLength == 0) {
    return next(req..body = null);
  }
  final mimeType = req.mediaType?.mimeType;
  if (mimeType == null) return next(req..body = null);

  return _parseBody(req, res, next, mimeType, maxBodyBytes);
}

Future<void> _parseBody(Request req, Response res, NextFunction next,
    String mimeType, int maxBodyBytes) async {
  final stream = _limitedBody(req.actual, maxBodyBytes);
  try {
    if (mimeType == MimeType.multiPartForm) {
      final boundary = req.mediaType!.parameters['boundary'];
      if (boundary == null) return next(req..body = null);

      final parts = MimeMultipartTransformer(boundary).bind(stream);
      final dataBag = <String, String>{};

      await for (final part in parts) {
        final disposition = part.headers['content-disposition'];
        if (disposition == null) {
          await part.drain<void>();
          continue;
        }
        final header = HeaderValue.parse(disposition);
        final name = header.parameters['name'];
        final filename = header.parameters['filename'];
        if (filename != null || name == null) {
          await part.drain<void>();
          continue;
        }
        dataBag[name] = await utf8.decodeStream(part);
      }

      return next(req..body = dataBag);
    }

    final body = await utf8.decodeStream(stream);

    switch (mimeType) {
      case MimeType.applicationFormUrlEncoded:
        req.body = Uri.splitQueryString(body);
        break;
      case MimeType.applicationJson:
        if (body.isNotEmpty) req.body = json.decode(body);
        break;
      case MimeType.textPlain:
        req.body = body;
        break;
    }

    next(req);
  } on _BodyTooLarge {
    return next(res
        .status(HttpStatus.requestEntityTooLarge)
        .json({'error': 'Payload Too Large'}));
  } on FormatException {
    return next(res
        .status(HttpStatus.badRequest)
        .json({'error': 'Invalid request body'}));
  }
}

class _BodyTooLarge implements Exception {}

Stream<List<int>> _limitedBody(Stream<List<int>> input, int maxBytes) async* {
  var total = 0;
  await for (final chunk in input) {
    total += chunk.length;
    if (total > maxBytes) throw _BodyTooLarge();
    yield chunk;
  }
}
