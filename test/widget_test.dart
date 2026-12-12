import 'package:flutter_test/flutter_test.dart';
import 'package:mini_katalog_app/main.dart';

void main() {
  testWidgets('Mini Katalog açılış testi', (WidgetTester tester) async {
    await tester.pumpWidget(const MiniKatalogApp());
    await tester.pump();

    expect(find.text('Mini Katalog'), findsOneWidget);
  });
}