import 'package:dayline_mobile/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('dashboard renders the Dayline brand and main sections', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('ru');
    await tester.pumpWidget(const DaylineApp());
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('DAYLINE'), findsOneWidget);
    expect(find.text('План на сегодня'), findsOneWidget);
    expect(find.text('Привычки'), findsOneWidget);
    expect(find.text('Шаги'), findsOneWidget);
  });
}
