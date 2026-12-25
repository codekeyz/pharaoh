import 'dart:async';
import 'dart:io';

import 'package:pharaoh/pharaoh.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';

const _tokenMalformed = 'Format is Authorization: Bearer [token]';
const _tokenNotFound = 'No authorization token was found';

Middleware jwtAuth({required FutureOr<JWTKey> Function() secret}) {
  return (req, res, next) async {
    void reject(String message) {
      next(res.unauthorized(data: message));
    }

    final authorization = req.headers[HttpHeaders.authorizationHeader];
    if (authorization is! Iterable || authorization.isEmpty) {
      return reject(_tokenNotFound);
    }
    final header = authorization.first;
    if (header is! String) return reject(_tokenMalformed);
    final match = RegExp(
      r'^Bearer\s+([^\s]+)$',
      caseSensitive: false,
    ).firstMatch(header);
    if (match == null) return reject(_tokenMalformed);
    final token = match.group(1)!;
    if (token.split('.').length != 3) return reject(_tokenMalformed);

    final key = await Future.sync(secret);
    try {
      final result = JWT.verify(token, key);
      req.auth = result.payload;
    } on JWTException catch (e) {
      return reject(e.message);
    } catch (error) {
      return reject(_tokenMalformed);
    }

    return next(req);
  };
}
