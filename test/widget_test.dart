import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test_app/margin_mate/frontend/margin_mate_app.dart';

void main() {
  testWidgets('MarginMate opens its demo welcome screen', (tester) async {
    await tester.pumpWidget(const MarginMateApp());

    expect(find.text('MarginMate'), findsOneWidget);
    expect(find.text('Demo Seller'), findsOneWidget);
  });
}
