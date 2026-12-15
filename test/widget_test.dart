import 'package:flutter_test/flutter_test.dart';

import 'package:cat_moving_center/main.dart';

void main() {
  testWidgets('shows Hello World', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Hello World'), findsWidgets);
  });
}
