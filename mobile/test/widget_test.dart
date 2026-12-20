import 'package:flutter_test/flutter_test.dart';
import 'package:dayline_mobile/main.dart';

void main() {
  testWidgets('Dayline app starts', (tester) async {
    await tester.pumpWidget(const DaylineApp());
    expect(find.text('Не удалось открыть Dayline'), findsNothing);
  });
}
