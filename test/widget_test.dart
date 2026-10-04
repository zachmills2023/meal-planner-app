import 'package:flutter_test/flutter_test.dart';
import 'package:meal_planner_app/main.dart';

void main() {
  testWidgets('shows a Hello World greeting', (tester) async {
    await tester.pumpWidget(const HelloWorldApp());

    expect(find.text('Hello, world!'), findsOneWidget);
  });
}
