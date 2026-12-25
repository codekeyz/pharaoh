import 'dart:io';

import 'package:pharaoh/src/utils/utils.dart';

import '../http/cookie.dart';
import '../http/request.dart';
import '../http/router.dart';

Middleware cookieParser({CookieOpts opts = const CookieOpts()}) {
  opts.validate();

  return (req, res, next) {
    final rawcookies = req.actual.cookies;
    if (rawcookies.isEmpty) return next();

    final unSignedCookies = <Cookie>[];
    final signedCookies = <Cookie>[];
    final secret = opts.secret;
    for (final cookie in rawcookies) {
      try {
        if (!cookie.signed) {
          unSignedCookies.add(cookie);
          continue;
        }
        // A signed cookie is trusted only after verification with this parser's
        // secret. Without a secret it must not be exposed to request handlers.
        if (secret == null) continue;
        final realValue = unsignValue(cookie.actualStr, secret);
        if (realValue != null) {
          signedCookies
              .add(Cookie(cookie.name, Uri.encodeComponent(realValue)));
        }
      } on FormatException {
        // Ignore malformed percent encoding in a client-supplied cookie.
      }
    }

    req[RequestContext.cookies] = unSignedCookies;
    req[RequestContext.signedCookies] = signedCookies;

    next(req);
  };
}
