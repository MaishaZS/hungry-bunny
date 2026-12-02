import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_planner/main.dart';
import 'package:restaurant_planner/menu_database.dart';

void main() {
  testWidgets('Shows the Hungry Bunny menu and planner controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      HungryBunnyApp(
        loadMenu: () async => const [
          MenuItem(
            id: 1,
            name: 'Miso Ramen',
            category: 'Mains',
            priceCents: 1550,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hungry Bunny'), findsOneWidget);
    expect(find.text('Meal Planner'), findsOneWidget);
    expect(find.text('Miso Ramen'), findsOneWidget);
    expect(find.text(r'$15.50'), findsOneWidget);
    expect(find.text('Pick date'), findsOneWidget);
    expect(find.text('Set budget'), findsOneWidget);
    expect(find.text(r'Total $0.00'), findsOneWidget);
    expect(find.text('Save plan'), findsOneWidget);
    expect(find.text('Saved plans'), findsOneWidget);
    expect(find.text('Manage menu'), findsOneWidget);
  });
}
