import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:co_dtu/presentation/screens/map/widgets/geofence_warning_banner.dart';
import 'package:co_dtu/presentation/screens/map/widgets/mock_location_banner.dart';

import 'package:co_dtu/presentation/screens/catch/widgets/classroom_background.dart';

void main() {
  testWidgets('ClassroomBackground2D renders without errors on mobile canvas',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 800,
            child: ClassroomBackground2D(),
          ),
        ),
      ),
    );

    expect(find.byType(ClassroomBackground2D), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('GeofenceWarningBanner renders distance correctly',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GeofenceWarningBanner(distanceMeters: 310.0),
        ),
      ),
    );

    expect(find.text('Bạn đang ở ngoài cơ sở Hòa Khánh Nam!'), findsOneWidget);
    expect(find.textContaining('310m'), findsOneWidget);
  });

  testWidgets('MockLocationBanner renders anti-cheat message',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MockLocationBanner(),
        ),
      ),
    );

    expect(find.text('Phát hiện giả lập GPS (Mock Location)!'), findsOneWidget);
  });
}
