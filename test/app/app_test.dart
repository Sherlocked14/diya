import 'package:diya/app/app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the app opens', (tester) async {
    await tester.pumpWidget(const DiyaApp());
    expect(find.text('Diya'), findsOneWidget);
  });
}
