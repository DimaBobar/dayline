import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled Dayline website is included in the iOS app assets', () async {
    final html = await rootBundle.loadString('assets/dayline/index.html');

    expect(html, contains('<!doctype html>'));
    expect(html, contains('<html lang="ru">'));
    expect(html, contains('</html>'));
  });
}
