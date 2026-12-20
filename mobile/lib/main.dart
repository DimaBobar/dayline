import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:pedometer/pedometer.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DaylineApp());
}

class DaylineApp extends StatefulWidget {
  const DaylineApp({super.key});

  @override
  State<DaylineApp> createState() => _DaylineAppState();
}

class _DaylineAppState extends State<DaylineApp> {
  late final WebViewController _controller;
  bool _loading = true;
  String? _error;
  StreamSubscription<StepCount>? _stepSubscription;
  bool _nativeStepRunning = false;
  int? _lastSensorCount;
  String? _lastSensorDay;
  int _lastTodaySteps = 0;
  static const _stepCountKey = 'dayline.native.lastSensorCount';
  static const _stepDayKey = 'dayline.native.lastSensorDay';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF101513))
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) => setState(() { _loading = true; _error = null; }),
        onPageFinished: (_) => setState(() => _loading = false),
        onWebResourceError: (error) {
          if (error.isForMainFrame == true) {
            setState(() { _loading = false; _error = error.description; });
          }
        },
      ))
      ..loadFlutterAsset('assets/dayline/index.html');
    _controller.addJavaScriptChannel(
      'DaylineSteps',
      onMessageReceived: (message) => _handleStepCommand(message.message),
    );
  }

  String _todayKey() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _handleStepCommand(String command) async {
    if (command == 'start') {
      await _startNativeSteps();
    } else if (command == 'pause') {
      _nativeStepRunning = false;
      await _stepSubscription?.cancel();
      _stepSubscription = null;
      await _sendStepStatus('Подсчёт приостановлен. Нажмите «Старт», чтобы продолжить.');
    } else if (command == 'reset') {
      final prefs = await SharedPreferences.getInstance();
      if (_lastSensorCount != null) {
        await prefs.setInt(_stepCountKey, _lastSensorCount!);
        await prefs.setString(_stepDayKey, _todayKey());
      }
    }
  }

  Future<void> _startNativeSteps() async {
    if (_nativeStepRunning) return;
    _nativeStepRunning = true;
    final prefs = await SharedPreferences.getInstance();
    _lastSensorCount = prefs.getInt(_stepCountKey);
    _lastSensorDay = prefs.getString(_stepDayKey);
    _lastTodaySteps = 0;
    try {
      await _stepSubscription?.cancel();
      _stepSubscription = Pedometer.stepCountStream.listen((event) async {
        if (!_nativeStepRunning) return;
        final today = _todayKey();
        final previous = _lastSensorCount;
        final sameDay = _lastSensorDay == today;
        var delta = 0;
        if (previous != null && sameDay && event.steps >= previous) {
          delta = event.steps - previous;
        }
        // A reboot/reset of the system counter establishes a new baseline.
        if (previous != null && event.steps < previous) delta = 0;
        _lastSensorCount = event.steps;
        _lastSensorDay = today;
        await prefs.setInt(_stepCountKey, event.steps);
        await prefs.setString(_stepDayKey, today);
        if (delta > 0) {
          await _controller.runJavaScript(
            'window.daylineNativeStepDelta && window.daylineNativeStepDelta($delta);',
          );
        }
        await _sendStepStatus('Подсчёт шагов через датчик iPhone активен.');
      }, onError: (Object error) async {
        _nativeStepRunning = false;
        await _sendStepStatus('Не удалось получить данные датчика движения. Проверьте разрешение «Движение и фитнес» в настройках iPhone.');
      });
      await _sendStepStatus('Подключаем датчик движения iPhone…');
    } catch (_) {
      _nativeStepRunning = false;
      await _sendStepStatus('Датчик движения недоступен. Проверьте разрешение «Движение и фитнес» в настройках iPhone.');
    }
  }

  Future<void> _sendStepStatus(String status) async {
    final safe = status.replaceAll(r'\\', r'\\\\').replaceAll("'", r"\\'");
    try {
      await _controller.runJavaScript(
        "window.daylineNativeStepStatus && window.daylineNativeStepStatus('$safe');",
      );
    } catch (_) {
      // The page may not have finished loading yet.
    }
  }

  @override
  void dispose() {
    _nativeStepRunning = false;
    _stepSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dayline',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF101513),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB9F36A),
          brightness: Brightness.dark,
        ),
      ),
      home: Scaffold(
        body: SafeArea(
          top: false,
          bottom: false,
          child: Stack(
            children: [
              WebViewWidget(controller: _controller),
              if (_loading)
                const Center(
                  child: CircularProgressIndicator(color: Color(0xFFB9F36A)),
                ),
              if (_error != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.wifi_off, size: 42),
                        const SizedBox(height: 12),
                        const Text('Не удалось открыть Dayline'),
                        const SizedBox(height: 8),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => _controller.reload(),
                          child: const Text('Повторить'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
