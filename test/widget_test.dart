import 'package:flutter_test/flutter_test.dart';
import 'package:pos_tablet/main.dart';

void main() {
  testWidgets('App starts', (WidgetTester tester) async {
    await tester.pumpWidget(const PosTabletApp());
    expect(find.text('Restaurant POS'), findsOneWidget);
  });
}
