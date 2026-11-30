import 'package:flutter_compass/flutter_compass.dart';

/// Hướng điện thoại từ cảm biến từ trường (Android / iOS).
Stream<double> compassHeadingStream() {
  final events = FlutterCompass.events;
  if (events == null) return const Stream<double>.empty();
  return events
      .map((e) => e.heading)
      .where((h) => h != null && h.isFinite)
      .map((h) => (h! % 360 + 360) % 360);
}

/// Mobile native không cần xin quyền riêng cho la bàn.
Future<bool> requestCompassPermission() async => true;
