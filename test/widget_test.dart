import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_planner/main.dart';

void main() {
  testWidgets('Shows the Hungry Bunny home screen', (tester) async {
    await tester.pumpWidget(const HungryBunnyApp());

    expect(find.text('Hungry Bunny'), findsOneWidget);
    expect(find.text('Meal Planner'), findsOneWidget);
  });
}