import 'package:flutter_test/flutter_test.dart';
import 'package:smart_dormitory/main.dart';
import 'package:smart_dormitory/services/mock_dorm_service.dart';

void main() {
  testWidgets('SmartDormApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(SmartDormApp(dormService: MockDormService()));

    expect(find.text('Smart Dormitory'), findsOneWidget);
  });
}
