import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

/// Hướng điện thoại trên trình duyệt di động.
/// - iOS Safari: `webkitCompassHeading` (đã là hướng so với Bắc).
/// - Android Chrome: sự kiện `deviceorientationabsolute`, heading = 360 - alpha.
Stream<double> compassHeadingStream() {
  late StreamController<double> controller;
  JSFunction? absHandler;
  JSFunction? relHandler;

  void onAbsolute(web.Event e) {
    final alpha = (e as web.DeviceOrientationEvent).alpha;
    if (alpha != null && alpha.isFinite) {
      controller.add((360 - alpha) % 360);
    }
  }

  void onRelative(web.Event e) {
    final obj = e as JSObject;
    final webkit = obj.getProperty<JSAny?>('webkitCompassHeading'.toJS);
    if (webkit != null && webkit.isA<JSNumber>()) {
      final h = (webkit as JSNumber).toDartDouble;
      if (h.isFinite) controller.add(h % 360);
    }
  }

  controller = StreamController<double>.broadcast(
    onListen: () {
      absHandler = onAbsolute.toJS;
      relHandler = onRelative.toJS;
      web.window.addEventListener('deviceorientationabsolute', absHandler);
      web.window.addEventListener('deviceorientation', relHandler);
    },
    onCancel: () {
      if (absHandler != null) {
        web.window.removeEventListener('deviceorientationabsolute', absHandler);
      }
      if (relHandler != null) {
        web.window.removeEventListener('deviceorientation', relHandler);
      }
    },
  );
  return controller.stream;
}

/// Safari iOS 13+ yêu cầu `DeviceOrientationEvent.requestPermission()` từ thao tác chạm.
Future<bool> requestCompassPermission() async {
  try {
    final ctor = globalContext.getProperty<JSObject?>('DeviceOrientationEvent'.toJS);
    if (ctor == null) return false;
    if (!ctor.has('requestPermission')) return true; // Android / desktop: không cần
    final promise = ctor.callMethod<JSPromise<JSString>>('requestPermission'.toJS);
    final result = await promise.toDart;
    return result.toDart == 'granted';
  } catch (_) {
    return false;
  }
}
