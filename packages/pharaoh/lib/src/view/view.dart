import 'dart:async';
import 'dart:isolate';

import '../http/body.dart';
import '../http/request.dart';
import '../http/response.dart';
import '../http/router.dart';
import '../utils/exceptions.dart';

abstract class ViewEngine {
  String get name;

  FutureOr<String> render(String template, Map<String, dynamic> data);
}

class ViewRenderData {
  final String name;
  final Map<String, dynamic> data;
  const ViewRenderData(this.name, this.data);
}

final viewRenderHook = RequestHook(
  onAfter: (req, res) {
    final viewData = res.viewToRender;
    final reqRes = (req: req, res: res);
    if (viewData == null) return reqRes;

    return _renderView(req, res, viewData);
  },
);

Future<ReqRes> _renderView(
    Request req, Response res, ViewRenderData viewData) async {
  final reqRes = (req: req, res: res);
  final viewEngine = Pharaoh.viewEngine;
  if (viewEngine == null) throw PharaohException('No view engine found');

  try {
    final result = await Isolate.run(
      () => viewEngine.render(viewData.name, viewData.data),
    );
    res = res.end()..body = Body(result);
  } catch (e) {
    throw PharaohException.value('Failed to render view ${viewData.name}', e);
  }

  return reqRes.merge(res);
}
