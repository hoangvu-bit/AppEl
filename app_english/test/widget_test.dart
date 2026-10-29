import 'package:flutter_test/flutter_test.dart';
import 'package:app_english/main.dart';

void main() {
  testWidgets('App renders BilingualNewsAiApp test', (WidgetTester tester) async {
    await tester.pumpWidget(const BilingualNewsAiApp());
    expect(find.text('Tin Tức & Báo Song Ngữ'), findsOneWidget);
  });
}
