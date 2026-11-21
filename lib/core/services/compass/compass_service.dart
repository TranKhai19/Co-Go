// Dịch vụ la bàn đa nền tảng: trả về hướng điện thoại (0-360°, 0 = Bắc).
// - Android / iOS: dùng cảm biến qua package flutter_compass.
// - Web (trình duyệt điện thoại): dùng DeviceOrientationEvent.
//   Trên Safari iOS cần gọi [requestCompassPermission] từ một thao tác chạm của người dùng.
export 'compass_stub.dart'
    if (dart.library.io) 'compass_io.dart'
    if (dart.library.js_interop) 'compass_web.dart';
