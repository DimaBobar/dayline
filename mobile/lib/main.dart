import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pedometer/pedometer.dart';
import 'package:health/health.dart';
import 'package:home_widget/home_widget.dart';
import 'dart:async';
import 'dart:ui';
import 'dart:io' show Platform;
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru');
  runApp(const DaylineApp());
}

final Health _health = Health();

const _green = Color(0xFFB9F36A);
const _quotes = <(String, String)>[
  ('Великие дела складываются из маленьких шагов.', 'Винсент ван Гог'),
  ('Начни там, где ты находишься. Используй то, что у тебя есть. Делай то, что можешь.', 'Артур Эш'),
  ('Не обязательно видеть всю лестницу. Достаточно сделать первый шаг.', 'Мартин Лютер Кинг'),
  ('Дисциплина — это выбор между тем, чего хочешь сейчас, и тем, чего хочешь больше всего.', 'Приписывается Аврааму Линкольну'),
  ('Лучшее время посадить дерево было двадцать лет назад. Следующее лучшее время — сегодня.', 'Пословица'),
  ('Простота — это высшая степень утончённости.', 'Приписывается Леонардо да Винчи'),
  ('Сосредоточься на прогрессе, а не на совершенстве.', 'Напоминание себе'),
];

const _defaultHabits = <Map<String, dynamic>>[
  {'id': 'water', 'name': 'Выпить достаточно воды', 'emoji': '💧'},
  {'id': 'move', 'name': 'Движение / зарядка', 'emoji': '🏃'},
  {'id': 'read', 'name': 'Читать 10 минут', 'emoji': '📚'},
  {'id': 'focus', 'name': 'Фокус без отвлечений', 'emoji': '🎯'},
  {'id': 'outside', 'name': 'Побыть на свежем воздухе', 'emoji': '🌿'},
  {'id': 'sleep', 'name': 'Лечь вовремя', 'emoji': '🌙'},
];

String _dayKey([DateTime? value]) => DateFormat('yyyy-MM-dd').format(value ?? DateTime.now());
String _uid() => '${DateTime.now().microsecondsSinceEpoch}';
String _dateLabel(DateTime date) => DateFormat('d MMMM yyyy', 'ru').format(date);

class DaylineApp extends StatefulWidget {
  const DaylineApp({super.key});
  @override
  State<DaylineApp> createState() => _DaylineAppState();
}

class _DaylineAppState extends State<DaylineApp> {
  bool _ready = false;
  Map<String, dynamic> _data = {};
  static const _storageKey = 'dayline.mobile.v1';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      _data = jsonDecode(prefs.getString(_storageKey) ?? '{}') as Map<String, dynamic>;
    } catch (_) {
      _data = {};
    }
    _data.putIfAbsent('tasks', () => <dynamic>[]);
    _data.putIfAbsent('events', () => <dynamic>[]);
    _data.putIfAbsent('dates', () => <dynamic>[]);
    _data.putIfAbsent('moods', () => <String, dynamic>{});
    _data.putIfAbsent('habits', () => _defaultHabits.map((h) => {...h, 'history': <String, dynamic>{}}).toList());
    _data.putIfAbsent('settings', () => <String, dynamic>{
      'theme': 'night', 'glass': 72, 'city': 'Moscow', 'units': 'celsius',
      'base': 'EUR', 'targets': ['USD', 'GBP', 'CNY'], 'weight': 75.0,
      'height': 175.0, 'age': 25, 'sex': 'other', 'stride': 0.75, 'goal': 10000,
      'moodNotes': true,
    });
    _data.putIfAbsent('steps', () => <String, dynamic>{});
    _data.putIfAbsent('weatherCache', () => <String, dynamic>{});
    _data.putIfAbsent('rateCache', () => <String, dynamic>{});
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_data));
    if (mounted) setState(() {});
  }

  ThemeData _theme() {
    final theme = (_data['settings']?['theme'] ?? 'night').toString();
    final colors = <String, Color>{
      'light': const Color(0xFFF0F4EF),
      'night': const Color(0xFF101513),
      'ocean': const Color(0xFF071923),
      'aurora': const Color(0xFF111526),
      'sunset': const Color(0xFF211512),
      'mint': const Color(0xFF0C201A),
    };
    final accent = <String, Color>{
      'light': const Color(0xFF367A35),
      'night': _green,
      'ocean': const Color(0xFF65D7F2),
      'aurora': const Color(0xFFB9A1FF),
      'sunset': const Color(0xFFFFAC75),
      'mint': const Color(0xFF80E4B0),
    }[theme] ?? _green;
    final bg = colors[theme] ?? colors['night']!;
    final light = theme == 'light';
    return ThemeData(
      useMaterial3: true,
      brightness: light ? Brightness.light : Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: light ? Brightness.light : Brightness.dark),
      appBarTheme: AppBarTheme(backgroundColor: bg, foregroundColor: light ? const Color(0xFF172019) : const Color(0xFFF0F4F0), elevation: 0),
      cardColor: light ? Colors.white.withOpacity(.82) : const Color(0xFF1A221E).withOpacity(.88),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: light ? const Color(0xFFE7ECE7) : Colors.white.withOpacity(.055),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return MaterialApp(theme: _theme(), home: const Scaffold(body: Center(child: CircularProgressIndicator())));
    return MaterialApp(
      title: 'Dayline',
      debugShowCheckedModeBanner: false,
      theme: _theme(),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: DashboardPage(data: _data, save: _save, setData: (key, value) { _data[key] = value; _save(); }),
    );
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key, required this.data, required this.save, required this.setData});
  final Map<String, dynamic> data;
  final Future<void> Function() save;
  final void Function(String, dynamic) setData;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> with WidgetsBindingObserver {
  Map<String, dynamic> get settings => Map<String, dynamic>.from(widget.data['settings'] as Map);
  List<Map<String, dynamic>> get tasks => (widget.data['tasks'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  List<Map<String, dynamic>> get events => (widget.data['events'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  List<Map<String, dynamic>> get dates => (widget.data['dates'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  List<Map<String, dynamic>> get habits => (widget.data['habits'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  Map<String, dynamic> get moods => Map<String, dynamic>.from(widget.data['moods'] as Map);
  Map<String, dynamic> get todayMood => Map<String, dynamic>.from(moods[_dayKey()] as Map? ?? {});
  Map<String, dynamic> get steps => Map<String, dynamic>.from(widget.data['steps'] as Map);
  String? _weatherText;
  String? _weatherError;
  String? _ratesText;
  String? _ratesError;
  bool _weatherBusy = false;
  bool _ratesBusy = false;
  final TextEditingController _amountController = TextEditingController(text: '1');
  String _convertFrom = 'EUR';
  String _convertTo = 'USD';
  int _quoteIndex = (DateTime.now().year * 1000 + DateTime.now().month * 31 + DateTime.now().day) % _quotes.length;
  StreamSubscription<StepCount>? _stepSubscription;
  String _stepStatus = 'Проверяем доступ к шагам…';
  bool _stepBusy = false;
  bool _healthReady = false;
  bool _healthConfigured = false;
  bool _sensorBaselineReady = false;
  int _sensorBaseline = 0;
  int _sensorBaseSteps = 0;
  String _baselineDay = _dayKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadWeather();
    _loadRates();
    final baseline = widget.data['sensorBaseline'] as Map?;
    if (baseline != null && baseline['day'] == _dayKey()) {
      _baselineDay = _dayKey();
      _sensorBaseline = (baseline['steps'] as num?)?.toInt() ?? 0;
      _sensorBaseSteps = (baseline['baseSteps'] as num?)?.toInt() ?? _stepsToday();
      _sensorBaselineReady = true;
    }
    _initSteps();
  }

  Future<void> _loadWeather() async {
    if (_weatherBusy) return;
    setState(() { _weatherBusy = true; _weatherError = null; });
    try {
      final city = (settings['city'] ?? 'Moscow').toString();
      Map<String, dynamic> place;
      final savedLat = double.tryParse((settings['latitude'] ?? '').toString());
      final savedLon = double.tryParse((settings['longitude'] ?? '').toString());
      if (savedLat != null && savedLon != null) {
        place = {'name': city, 'country': '', 'latitude': savedLat, 'longitude': savedLon};
      } else {
        final geoUri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {'name': city, 'count': '1', 'language': 'ru', 'format': 'json'});
        final geoResponse = await http.get(geoUri).timeout(const Duration(seconds: 12));
        if (geoResponse.statusCode != 200) throw Exception('Не удалось найти город');
        final geo = jsonDecode(geoResponse.body) as Map<String, dynamic>;
        final results = geo['results'] as List? ?? [];
        if (results.isEmpty) throw Exception('Город не найден');
        place = Map<String, dynamic>.from(results.first as Map);
      }
      final weatherUri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': '${place['latitude']}', 'longitude': '${place['longitude']}',
        'current': 'temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code',
        'hourly': 'temperature_2m,apparent_temperature,precipitation_probability,wind_speed_10m,weather_code',
        'daily': 'temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code',
        'temperature_unit': settings['units'] == 'fahrenheit' ? 'fahrenheit' : 'celsius',
        'forecast_days': '7', 'timezone': 'auto',
      });
      final response = await http.get(weatherUri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw Exception('Сервис погоды недоступен');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final current = Map<String, dynamic>.from(json['current'] as Map);
      final unit = settings['units'] == 'fahrenheit' ? '°F' : '°C';
      final temp = (current['temperature_2m'] as num).toDouble();
      final apparent = (current['apparent_temperature'] as num).toDouble();
      final humidity = current['relative_humidity_2m'];
      final wind = current['wind_speed_10m'];
      final code = current['weather_code'] as int? ?? 0;
      final description = _weatherCode(code);
      _weatherText = '${place['name']}, ${place['country'] ?? ''} — $temp$unit · $description — Ощущается как $apparent$unit · влажность $humidity% · ветер $wind км/ч';
      final daily = Map<String, dynamic>.from(json['daily'] as Map);
      final times = daily['time'] as List? ?? [];
      final max = daily['temperature_2m_max'] as List? ?? [];
      final min = daily['temperature_2m_min'] as List? ?? [];
      final forecast = <String>[];
      for (var i = 0; i < times.length && i < 7; i++) {
        forecast.add('${DateFormat('EEE d.MM', 'ru').format(DateTime.parse(times[i] as String))}: ${min[i]}° / ${max[i]}°');
      }
      _weatherText = '$_weatherText · Прогноз на 7 дней: ${forecast.join(' · ')}';
      widget.data['weatherData'] = {'place': place, 'current': current, 'hourly': json['hourly'], 'daily': daily, 'timezone': json['timezone'], 'at': DateTime.now().toIso8601String()};
      widget.data['weatherCache'] = {'at': DateTime.now().toIso8601String(), 'text': _weatherText};
      await widget.save();
    } catch (e) {
      final cache = widget.data['weatherCache'] as Map? ?? {};
      _weatherText = cache['text']?.toString();
      _weatherError = _weatherText == null ? 'Погода пока недоступна: ${e.toString().replaceFirst('Exception: ', '')}' : 'Нет связи · показан сохранённый прогноз';
    } finally {
      if (mounted) setState(() => _weatherBusy = false);
    }
  }

  String _weatherCode(int code) => switch (code) {
    0 => 'Ясно', 1 || 2 => 'Переменная облачность', 3 => 'Облачно',
    45 || 48 => 'Туман', 51 || 53 || 55 => 'Морось', 61 || 63 || 65 => 'Дождь',
    71 || 73 || 75 => 'Снег', 80 || 81 || 82 => 'Ливень', 95 || 96 || 99 => 'Гроза',
    _ => 'Погодные условия',
  };


  Future<void> _showWeatherDetails() async {
    final data = widget.data['weatherData'] as Map? ?? {};
    final current = Map<String, dynamic>.from(data['current'] as Map? ?? {});
    final hourly = Map<String, dynamic>.from(data['hourly'] as Map? ?? {});
    final daily = Map<String, dynamic>.from(data['daily'] as Map? ?? {});
    final times = hourly['time'] as List? ?? [];
    var start = 0;
    final nowText = current['time']?.toString() ?? '';
    for (var i = 0; i < times.length; i++) {
      if (times[i].toString().compareTo(nowText) >= 0) { start = i; break; }
    }
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (ctx) {
      final dailyTimes = daily['time'] as List? ?? [];
      final max = daily['temperature_2m_max'] as List? ?? [];
      final min = daily['temperature_2m_min'] as List? ?? [];
      final rain = daily['precipitation_probability_max'] as List? ?? [];
      final unit = settings['units'] == 'fahrenheit' ? '°F' : '°C';
      return SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Подробная погода', style: Theme.of(ctx).textTheme.headlineSmall),
        Text((data['place'] as Map?)?['name']?.toString() ?? settings['city']?.toString() ?? 'Погода'),
        const SizedBox(height: 12),
        if (current.isNotEmpty) Text('${current['temperature_2m'] ?? '—'}$unit · ${_weatherCode((current['weather_code'] as num?)?.toInt() ?? 0)}', style: Theme.of(ctx).textTheme.titleLarge),
        if (current.isNotEmpty) Text('Ощущается как ${current['apparent_temperature'] ?? '—'}$unit · влажность ${current['relative_humidity_2m'] ?? '—'}% · ветер ${current['wind_speed_10m'] ?? '—'} км/ч'),
        const SizedBox(height: 20), Text('Ближайшие 24 часа', style: Theme.of(ctx).textTheme.titleMedium),
        const SizedBox(height: 8),
        ...List.generate((times.length - start).clamp(0, 24).toInt(), (n) {
          final i = start + n;
          final time = times[i].toString();
          final temps = hourly['temperature_2m'] as List? ?? [];
          final feels = hourly['apparent_temperature'] as List? ?? [];
          final codes = hourly['weather_code'] as List? ?? [];
          final precipitation = hourly['precipitation_probability'] as List? ?? [];
          final wind = hourly['wind_speed_10m'] as List? ?? [];
          final dt = DateTime.tryParse(time);
          return ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: SizedBox(width: 48, child: Text(dt == null ? time : DateFormat('HH:mm').format(dt))), title: Text('${i < temps.length ? temps[i] : '—'}$unit · ${_weatherCode(i < codes.length ? (codes[i] as num).toInt() : 0)}'), subtitle: Text('Ощущается ${i < feels.length ? feels[i] : '—'}$unit · осадки ${i < precipitation.length ? precipitation[i] : '—'}% · ветер ${i < wind.length ? wind[i] : '—'} км/ч'));
        }),
        const SizedBox(height: 12), Text('Прогноз на 7 дней', style: Theme.of(ctx).textTheme.titleMedium),
        ...List.generate(dailyTimes.length, (i) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(DateFormat('EEEE, d MMMM', 'ru').format(DateTime.parse('${dailyTimes[i]}T12:00:00'))), subtitle: Text(_weatherCode(((daily['weather_code'] as List?)?[i] as num?)?.toInt() ?? 0) + ' · осадки ' + (((rain.length > i) ? rain[i] : '—').toString()) + '%'), trailing: Text('${min.length > i ? min[i] : '—'}° / ${max.length > i ? max[i] : '—'}°'))),
        Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: () async { await _loadWeather(); if (ctx.mounted) Navigator.pop(ctx); }, icon: const Icon(Icons.refresh), label: const Text('Обновить'))),
      ]))));
    });
  }

  Future<void> _loadRates() async {
    if (_ratesBusy) return;
    setState(() { _ratesBusy = true; _ratesError = null; });
    try {
      final base = (settings['base'] ?? 'EUR').toString();
      final targets = (settings['targets'] as List? ?? ['USD', 'GBP', 'CNY']).map((e) => e.toString()).where((e) => e != base).toList();
      final uri = Uri.https('api.frankfurter.app', '/latest', {'from': base, 'to': targets.join(',')});
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw Exception('Курсы недоступны');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final rates = Map<String, dynamic>.from(json['rates'] as Map? ?? {});
      _ratesText = 'К 1 $base · дата курса ${json['date']} · ${rates.entries.map((e) => '${e.key}: ${e.value}').join('   ·   ')}';
      widget.data['rateData'] = {'base': base, 'date': json['date'], 'rates': rates};
      widget.data['rateCache'] = {'at': DateTime.now().toIso8601String(), 'text': _ratesText};
      await widget.save();
    } catch (e) {
      final cache = widget.data['rateCache'] as Map? ?? {};
      _ratesText = cache['text']?.toString();
      _ratesError = _ratesText == null ? 'Курсы пока недоступны' : 'Нет связи · показаны сохранённые курсы';
    } finally {
      if (mounted) setState(() => _ratesBusy = false);
    }
  }


  Future<void> _showCurrencyDetails() async {
    final amount = TextEditingController(text: '1');
    final rateData = Map<String, dynamic>.from(widget.data['rateData'] as Map? ?? {});
    final base = (rateData['base'] ?? settings['base'] ?? 'EUR').toString();
    final rates = Map<String, dynamic>.from(rateData['rates'] as Map? ?? {});
    final currencies = <String>{base, ...rates.keys}.toList()..sort();
    String from = currencies.contains(base) ? base : currencies.first;
    String to = currencies.firstWhere((c) => c != from, orElse: () => from);
    List<MapEntry<String, dynamic>> history = [];
    String? historyError;
    try {
      final end = DateTime.now();
      final start = end.subtract(const Duration(days: 30));
      String key(DateTime d) => _dayKey(d);
      final uri = Uri.https('api.frankfurter.app', '/${key(start)}..${key(end)}', {'from': base, 'to': currencies.where((c) => c != base).join(',')});
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw Exception('История курсов недоступна');
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final data = Map<String, dynamic>.from(json['rates'] as Map? ?? {});
      history = data.entries.toList()..sort((a,b) => b.key.compareTo(a.key));
    } catch (_) {
      historyError = 'Не удалось загрузить историю за 30 дней.';
    }
    if (!mounted) { amount.dispose(); return; }
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) {
      final liveRates = Map<String, dynamic>.from(widget.data['rateData']?['rates'] as Map? ?? rates);
      double rate(String currency) => currency == base ? 1 : (liveRates[currency] as num?)?.toDouble() ?? double.nan;
      final n = double.tryParse(amount.text.replaceAll(',', '.')) ?? 0;
      final result = n / rate(from) * rate(to);
      return SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(ctx).viewInsets.bottom + 24), child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Валюты', style: Theme.of(ctx).textTheme.headlineSmall),
        Text('Базовая валюта: $base · курс на ${rateData['date'] ?? '—'}', style: Theme.of(ctx).textTheme.bodySmall),
        const SizedBox(height: 12),
        ...currencies.where((c) => c != base).map((c) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(c), subtitle: Text(_currencyName(c)), trailing: Text((liveRates[c] as num?)?.toStringAsFixed(4) ?? '—'))),
        const Divider(), Text('Конвертер', style: Theme.of(ctx).textTheme.titleMedium),
        TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Сумма'), onChanged: (_) => setDialog(() {})),
        Row(children: [
          Expanded(child: DropdownButtonFormField<String>(value: from, decoration: const InputDecoration(labelText: 'Из'), items: currencies.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(), onChanged: (v) => setDialog(() => from = v ?? from))),
          const SizedBox(width: 8), const Icon(Icons.arrow_forward),
          const SizedBox(width: 8), Expanded(child: DropdownButtonFormField<String>(value: to, decoration: const InputDecoration(labelText: 'В'), items: currencies.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(), onChanged: (v) => setDialog(() => to = v ?? to))),
        ]),
        const SizedBox(height: 12), Text(result.isFinite ? '${NumberFormat('#,##0.00##', 'ru').format(result)} $to' : 'Курс для выбранной валюты недоступен', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const Divider(), Text('История за 30 дней', style: Theme.of(ctx).textTheme.titleMedium),
        if (historyError != null) Text(historyError!),
        if (history.isEmpty && historyError == null) const Text('История пока недоступна.'),
        ...history.take(30).map((e) {
          final values = Map<String, dynamic>.from(e.value as Map? ?? {});
          return ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(e.key), trailing: Text(values[to]?.toString() ?? (values.isNotEmpty ? values.values.first.toString() : '—')));
        }),
        SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () async { await _loadRates(); if (ctx.mounted) Navigator.pop(ctx); }, icon: const Icon(Icons.refresh), label: const Text('Обновить курсы'))),
      ]))));
    }));
    amount.dispose();
  }

  String _currencyName(String code) => const {
    'EUR': 'Евро', 'USD': 'Доллар США', 'GBP': 'Фунт стерлингов', 'CNY': 'Китайский юань',
    'RUB': 'Российский рубль', 'CHF': 'Швейцарский франк', 'JPY': 'Японская иена',
    'CAD': 'Канадский доллар', 'AUD': 'Австралийский доллар',
  }[code] ?? code;

  Future<void> _editText({required String title, required String hint, required Future<void> Function(String) onSave, String initial = ''}) async {
    final controller = TextEditingController(text: initial);
    await showDialog<void>(context: context, builder: (context) => AlertDialog(
      title: Text(title), content: TextField(controller: controller, autofocus: true, decoration: InputDecoration(hintText: hint), textCapitalization: TextCapitalization.sentences, onSubmitted: (_) => Navigator.pop(context)),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')), FilledButton(onPressed: () async { final value = controller.text.trim(); if (value.isNotEmpty) await onSave(value); if (context.mounted) Navigator.pop(context); }, child: const Text('Сохранить'))],
    ));
  }

  Future<void> _addTask() async {
    await _editText(title: 'Новая задача', hint: 'Что нужно сделать?', onSave: (value) async {
      final list = tasks..add({'id': _uid(), 'text': value, 'done': false, 'createdAt': DateTime.now().toIso8601String()});
      widget.data['tasks'] = list.map((e) => e).toList(); await widget.save();
    });
  }

  Future<void> _addSimpleRecord({required String title, required String hint, required String listKey, required String textKey, String? dateKey, String? initialDate}) async {
    await _editText(title: title, hint: hint, onSave: (value) async {
      final list = (widget.data[listKey] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      list.add({'id': _uid(), textKey: value, if (dateKey != null) dateKey: initialDate ?? _dayKey()});
      widget.data[listKey] = list; await widget.save();
    });
  }

  Future<void> _addEvent() async {
    final name = TextEditingController();
    final place = TextEditingController();
    DateTime date = DateTime.now();
    TimeOfDay time = TimeOfDay.now();
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
      title: const Text('Новое событие'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Название')),
        TextField(controller: place, decoration: const InputDecoration(labelText: 'Место (необязательно)')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime(2000), lastDate: DateTime(2200)); if (d != null) setDialog(() => date = d); }, icon: const Icon(Icons.calendar_month), label: Text(_dateLabel(date))),
        OutlinedButton.icon(onPressed: () async { final t = await showTimePicker(context: ctx, initialTime: time); if (t != null) setDialog(() => time = t); }, icon: const Icon(Icons.schedule), label: Text(time.format(ctx))),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')), FilledButton(onPressed: () async {
        if (name.text.trim().isNotEmpty) {
          final list = events..add({'id': _uid(), 'name': name.text.trim(), 'place': place.text.trim(), 'date': _dayKey(date), 'time': '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'});
          widget.data['events'] = list; await widget.save();
        }
        if (ctx.mounted) Navigator.pop(ctx);
      }, child: const Text('Сохранить'))],
    )));
  }

  Future<void> _addImportantDate() async {
    final name = TextEditingController();
    DateTime selected = DateTime.now();
    String kind = 'other';
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
      title: const Text('Важная дата'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'Название')),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(value: kind, decoration: const InputDecoration(labelText: 'Тип даты'), items: const [DropdownMenuItem(value: 'birthday', child: Text('День рождения')), DropdownMenuItem(value: 'trip', child: Text('Поездка')), DropdownMenuItem(value: 'deadline', child: Text('Дедлайн')), DropdownMenuItem(value: 'other', child: Text('Другое'))], onChanged: (v) => setDialog(() => kind = v ?? kind)),
        const SizedBox(height: 12),
        OutlinedButton.icon(onPressed: () async { final d = await showDatePicker(context: ctx, initialDate: selected, firstDate: DateTime(1900), lastDate: DateTime(2200)); if (d != null) setDialog(() => selected = d); }, icon: const Icon(Icons.calendar_month), label: Text(_dateLabel(selected))),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')), FilledButton(onPressed: () async {
        if (name.text.trim().isNotEmpty) {
          final list = dates..add({'id': _uid(), 'name': name.text.trim(), 'date': _dayKey(selected), 'kind': kind});
          widget.data['dates'] = list; await widget.save();
        }
        if (ctx.mounted) Navigator.pop(ctx);
      }, child: const Text('Сохранить'))],
    )));
  }

  Future<void> _chooseMood(String id, String label) async {
    String note = (todayMood['note'] ?? '').toString();
    final controller = TextEditingController(text: note);
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Настроение: $label'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Хотите записать, что повлияло на самочувствие?'),
        if (settings['moodNotes'] != false) ...[const SizedBox(height: 12), TextField(controller: controller, maxLines: 3, decoration: const InputDecoration(hintText: 'Заметка (необязательно)'))],
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
        FilledButton(onPressed: () async {
          final all = moods;
          all[_dayKey()] = {'mood': id, 'label': label, 'note': controller.text.trim(), 'updatedAt': DateTime.now().toIso8601String()};
          widget.data['moods'] = all; await widget.save(); if (ctx.mounted) Navigator.pop(ctx);
        }, child: const Text('Сохранить')),
      ],
    ));
  }


  Future<void> _showMoodHistory() async {
    final records = moods.entries.where((e) => e.value is Map && (e.value as Map)['mood'] != null).toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    await showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (ctx) => SafeArea(
      child: Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('История настроения', style: Theme.of(ctx).textTheme.headlineSmall),
        const SizedBox(height: 8),
        if (records.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Пока нет записей.')),
        if (records.isNotEmpty) ConstrainedBox(constraints: const BoxConstraints(maxHeight: 450), child: ListView(shrinkWrap: true, children: records.take(90).map((e) {
          final value = Map<String, dynamic>.from(e.value as Map);
          final note = (value['note'] ?? '').toString();
          final mood = (value['label'] ?? 'Настроение').toString();
          final emoji = const {'Ужасно':'😞','Плохо':'😕','Не очень':'🙁','Нормально':'😐','Хорошо':'🙂','Отлично':'😄','Великолепно':'🤩'}[mood] ?? '•';
          return ListTile(contentPadding: EdgeInsets.zero, leading: Text(emoji, style: const TextStyle(fontSize: 24)), title: Text(mood), subtitle: note.isEmpty ? null : Text(note), trailing: Text(DateFormat('d MMM', 'ru').format(DateTime.parse(e.key + 'T12:00:00'))));
        }).toList())),
      ])),
    ));
  }

  Future<void> _settings() async {
    final city = TextEditingController(text: settings['city']?.toString() ?? 'Moscow');
    final latitude = TextEditingController(text: settings['latitude']?.toString() ?? '');
    final longitude = TextEditingController(text: settings['longitude']?.toString() ?? '');
    final weight = TextEditingController(text: '${settings['weight'] ?? 75}');
    final height = TextEditingController(text: '${settings['height'] ?? 175}');
    final age = TextEditingController(text: '${settings['age'] ?? 25}');
    final stride = TextEditingController(text: '${settings['stride'] ?? 0.75}');
    final goal = TextEditingController(text: '${settings['goal'] ?? 10000}');
    String theme = (settings['theme'] ?? 'night').toString();
    String base = (settings['base'] ?? 'EUR').toString();
    String units = (settings['units'] ?? 'celsius').toString();
    double glassStrength = ((settings['glass'] ?? 72) as num).toDouble();
    bool glass = glassStrength > 0;
    String sex = (settings['sex'] ?? 'other').toString();
    String calorieFormula = (settings['calorieFormula'] ?? 'simple').toString();
    String historyPeriod = (settings['historyPeriod'] ?? '7').toString();
    List<String> targets = (settings['targets'] as List? ?? ['USD','GBP','CNY']).map((e) => e.toString()).toList();
    bool moodNotes = settings['moodNotes'] != false;
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => SafeArea(
      child: Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(ctx).viewInsets.bottom + 24), child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Настройки', style: Theme.of(ctx).textTheme.headlineSmall), const SizedBox(height: 18),
        const Text('Внешний вид', style: TextStyle(fontWeight: FontWeight.w700)),
        DropdownButtonFormField<String>(value: theme, decoration: const InputDecoration(labelText: 'Тема'), items: const [
          DropdownMenuItem(value: 'light', child: Text('Светлая')), DropdownMenuItem(value: 'night', child: Text('Ночная')),
          DropdownMenuItem(value: 'ocean', child: Text('Океан')), DropdownMenuItem(value: 'aurora', child: Text('Аврора')),
          DropdownMenuItem(value: 'sunset', child: Text('Закат')), DropdownMenuItem(value: 'mint', child: Text('Мята')),
        ], onChanged: (v) => setDialog(() => theme = v ?? theme)),
        SwitchListTile(value: glass, onChanged: (v) => setDialog(() { glass = v; if (v && glassStrength == 0) glassStrength = 72; if (!v) glassStrength = 0; }), title: const Text('Стеклянные панели'), contentPadding: EdgeInsets.zero),
        Text('Интенсивность стекла · ${glassStrength.round()}%', style: Theme.of(ctx).textTheme.bodySmall),
        Slider(value: glassStrength.clamp(0, 100).toDouble(), min: 0, max: 100, divisions: 20, onChanged: (v) => setDialog(() { glassStrength = v; glass = v > 0; })),
        const SizedBox(height: 12), const Text('Погода', style: TextStyle(fontWeight: FontWeight.w700)),
        TextField(controller: city, decoration: const InputDecoration(labelText: 'Город')),
        Row(children: [Expanded(child: TextField(controller: latitude, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Широта (необязательно)'))), const SizedBox(width: 8), Expanded(child: TextField(controller: longitude, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Долгота (необязательно)')))]),
        DropdownButtonFormField<String>(value: units, decoration: const InputDecoration(labelText: 'Единицы температуры'), items: const [DropdownMenuItem(value: 'celsius', child: Text('Цельсий')), DropdownMenuItem(value: 'fahrenheit', child: Text('Фаренгейт'))], onChanged: (v) => setDialog(() => units = v ?? units)),
        const SizedBox(height: 12), const Text('Валюты', style: TextStyle(fontWeight: FontWeight.w700)),
        DropdownButtonFormField<String>(value: base, decoration: const InputDecoration(labelText: 'Базовая валюта'), items: const ['EUR','USD','GBP','CNY','RUB','CHF','JPY','CAD','AUD'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setDialog(() => base = v ?? base)),
        const SizedBox(height: 8), Text('Валюты для отображения', style: Theme.of(ctx).textTheme.bodySmall),
        Wrap(spacing: 4, children: ['EUR','USD','GBP','CNY','RUB','CHF','JPY','CAD','AUD'].where((v) => v != base).map((v) => FilterChip(label: Text(v), selected: targets.contains(v), onSelected: (yes) => setDialog(() { if (yes) { if (!targets.contains(v)) targets.add(v); } else { targets.remove(v); } }))).toList()),
        const SizedBox(height: 12), const Text('Профиль шагомера', style: TextStyle(fontWeight: FontWeight.w700)),
        Row(children: [Expanded(child: TextField(controller: weight, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Вес, кг'))), const SizedBox(width: 8), Expanded(child: TextField(controller: height, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Рост, см')))]),
        Row(children: [Expanded(child: TextField(controller: age, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Возраст'))), const SizedBox(width: 8), Expanded(child: TextField(controller: stride, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Шаг, м')))]),
        DropdownButtonFormField<String>(value: sex, decoration: const InputDecoration(labelText: 'Пол (для оценки калорий)'), items: const [DropdownMenuItem(value: 'other', child: Text('Не указывать')), DropdownMenuItem(value: 'male', child: Text('Мужской')), DropdownMenuItem(value: 'female', child: Text('Женский'))], onChanged: (v) => setDialog(() => sex = v ?? sex)),
        DropdownButtonFormField<String>(value: calorieFormula, decoration: const InputDecoration(labelText: 'Расчёт калорий'), items: const [DropdownMenuItem(value: 'simple', child: Text('Упрощённая оценка')), DropdownMenuItem(value: 'profile', child: Text('С учётом веса и длины шага'))], onChanged: (v) => setDialog(() => calorieFormula = v ?? calorieFormula)),
        DropdownButtonFormField<String>(value: historyPeriod, decoration: const InputDecoration(labelText: 'Период истории шагов'), items: const [DropdownMenuItem(value: '7', child: Text('7 дней')), DropdownMenuItem(value: '30', child: Text('30 дней'))], onChanged: (v) => setDialog(() => historyPeriod = v ?? historyPeriod)),
        TextField(controller: goal, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Цель шагов')),
        SwitchListTile(value: moodNotes, onChanged: (v) => setDialog(() => moodNotes = v), title: const Text('Заметки к настроению'), contentPadding: EdgeInsets.zero),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: () async {
          final s = settings;
          s.addAll({'theme': theme, 'glass': glass ? glassStrength : 0, 'city': city.text.trim().isEmpty ? 'Moscow' : city.text.trim(), 'latitude': double.tryParse(latitude.text.replaceAll(',', '.')), 'longitude': double.tryParse(longitude.text.replaceAll(',', '.')), 'units': units, 'base': base, 'targets': targets, 'sex': sex, 'calorieFormula': calorieFormula, 'historyPeriod': historyPeriod,
            'weight': double.tryParse(weight.text) ?? 75.0, 'height': double.tryParse(height.text) ?? 175.0,
            'age': int.tryParse(age.text) ?? 25, 'stride': double.tryParse(stride.text.replaceAll(',', '.')) ?? 0.75,
            'goal': int.tryParse(goal.text) ?? 10000, 'moodNotes': moodNotes});
          widget.data['settings'] = s; await widget.save();
          if (mounted) { Navigator.pop(ctx); setState(() {}); _loadWeather(); _loadRates(); }
        }, child: const Text('Сохранить настройки'))),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _exportData, icon: const Icon(Icons.ios_share), label: const Text('Экспортировать JSON'), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48))),
        OutlinedButton.icon(onPressed: _importData, icon: const Icon(Icons.file_open), label: const Text('Импортировать JSON'), style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48))),
        TextButton.icon(onPressed: _clearData, icon: const Icon(Icons.delete_outline), label: const Text('Сбросить все данные'), style: TextButton.styleFrom(foregroundColor: Colors.red)),
      ])),
    )));
  }

  Future<void> _exportData() async {
    await Share.shareXFiles([XFile.fromData(utf8.encode(const JsonEncoder.withIndent('  ').convert(widget.data)), mimeType: 'application/json', name: 'dayline-backup.json')], text: 'Резервная копия Dayline');
  }

  Future<void> _importData() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['json'], withData: true);
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.single.bytes;
      if (bytes == null) throw const FormatException('Не удалось прочитать файл');
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic>) throw const FormatException('Ожидался JSON-объект Dayline');
      final webStorage = decoded['localStorage'];
      if (webStorage is Map) {
        dynamic readWeb(String key) {
          final raw = webStorage[key];
          if (raw is! String) return raw;
          try { return jsonDecode(raw); } catch (_) { return raw; }
        }
        final importedSettings = Map<String, dynamic>.from(readWeb('dayline.settings.v1') as Map? ?? {});
        final profile = Map<String, dynamic>.from(readWeb('dayline.walk.profile.v1') as Map? ?? {});
        final appearance = Map<String, dynamic>.from(readWeb('dayline.appearance.v1') as Map? ?? {});
        final palette = (appearance['palette'] ?? appearance['theme'] ?? 'night').toString();
        final mappedTheme = const {'dark':'night','light':'light','ocean':'ocean','aurora':'aurora','sunset':'sunset','mint':'mint'}[palette] ?? 'night';
        importedSettings.addAll(profile);
        importedSettings.addAll({
          'theme': mappedTheme,
          'glass': appearance['glass'] == false ? 0 : (appearance['glassStrength'] as num?)?.toInt() ?? 72,
          'moodNotes': readWeb('dayline.moodNotesEnabled') != false,
          'calorieFormula': readWeb('dayline.calorieFormula') ?? 'simple',
          'historyPeriod': (readWeb('dayline.historyPeriod') ?? '7').toString(),
        });
        widget.data['settings'] = importedSettings;
        widget.data['tasks'] = readWeb('dayline.tasks.v1') is List ? readWeb('dayline.tasks.v1') : <dynamic>[];
        widget.data['events'] = readWeb('dayline.events.v1') is List ? readWeb('dayline.events.v1') : <dynamic>[];
        widget.data['dates'] = readWeb('dayline.dates.v1') is List ? readWeb('dayline.dates.v1') : <dynamic>[];
        widget.data['habits'] = readWeb('dayline.habits.v1') is List ? readWeb('dayline.habits.v1') : _defaultHabits.map((h) => {...h, 'history': <String, dynamic>{}}).toList();
        final webMoods = Map<String, dynamic>.from(readWeb('dayline.mood.v1') as Map? ?? {});
        const labels = {'awful':'Ужасно','very-bad':'Ужасно','very_bad':'Ужасно','bad':'Плохо','low':'Не очень','neutral':'Нормально','okay':'Нормально','good':'Хорошо','great':'Отлично','amazing':'Великолепно','excellent':'Великолепно'};
        widget.data['moods'] = webMoods.map((date, value) {
          if (value is! Map) return MapEntry(date, value);
          final record = Map<String, dynamic>.from(value);
          final mood = (record['mood'] ?? '').toString();
          return MapEntry(date, {...record, 'label': record['label'] ?? labels[mood] ?? mood});
        });
        final webHistory = Map<String, dynamic>.from(readWeb('dayline.walk.history.v1') as Map? ?? {});
        widget.data['steps'] = webHistory.map((date, value) => MapEntry(date, value is Map ? (value['steps'] as num?)?.toInt() ?? 0 : (value as num?)?.toInt() ?? 0));
        final rates = Map<String, dynamic>.from(readWeb('dayline.rates.v1') as Map? ?? {});
        if (rates['data'] is Map) {
          widget.data['rateData'] = rates['data'];
          widget.data['rateCache'] = {'text': 'Курсы валют импортированы', 'at': rates['at']};
        }
        final weather = Map<String, dynamic>.from(readWeb('dayline.weather.v1') as Map? ?? {});
        if (weather['data'] is Map) widget.data['weatherData'] = weather['data'];
      } else {
        for (final key in ['tasks', 'events', 'dates', 'habits', 'moods', 'settings', 'steps', 'rateData', 'weatherData']) {
          if (decoded.containsKey(key)) widget.data[key] = decoded[key];
        }
      }
      await widget.save();
      await _publishWidgetData();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Резервная копия Dayline импортирована')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось импортировать JSON: $e')));
    }
  }

  Future<void> _clearData() async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Сбросить данные?'), content: const Text('Все задачи, привычки, события, заметки и настройки будут удалены.'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Сбросить'))]));
    if (ok == true) {
      widget.data.clear();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('dayline.mobile.v1');
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const DaylineApp()), (_) => false);
      }
    }
  }

  Future<void> _deleteFrom(String key, String id) async {
    widget.data[key] = (widget.data[key] as List).where((e) => (e as Map)['id'] != id).toList();
    await widget.save();
  }

  Future<void> _toggleTask(String id, bool value) async {
    final list = tasks.map((e) => e['id'] == id ? {...e, 'done': value} : e).toList();
    widget.data['tasks'] = list; await widget.save();
  }

  Future<void> _toggleHabit(String id, bool value) async {
    final list = habits.map((h) {
      if (h['id'] != id) return h;
      final history = Map<String, dynamic>.from(h['history'] as Map? ?? {});
      if (value) { history[_dayKey()] = true; } else { history.remove(_dayKey()); }
      return {...h, 'history': history};
    }).toList();
    widget.data['habits'] = list; await widget.save();
  }

  int _habitStreak(Map<String, dynamic> habit) {
    final history = Map<String, dynamic>.from(habit['history'] as Map? ?? {});
    var day = DateTime.now();
    if (history[_dayKey(day)] != true) day = day.subtract(const Duration(days: 1));
    var count = 0;
    for (var i = 0; i < 366; i++) {
      if (history[_dayKey(day)] == true) { count++; day = day.subtract(const Duration(days: 1)); } else { break; }
    }
    return count;
  }

  String _dateKindLabel(Object? kind) => const {'birthday': 'День рождения', 'trip': 'Поездка', 'deadline': 'Дедлайн', 'other': 'Другое'}[kind] ?? 'Другое';

  int _stepsToday() => (steps[_dayKey()] as num?)?.toInt() ?? 0;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncStepHistory();
  }

  Future<void> _initSteps() async {
    try { await HomeWidget.setAppGroupId('group.com.dayline.mobile'); } catch (_) {}
    if (Platform.isAndroid) {
      final permission = await Permission.activityRecognition.request();
      if (!permission.isGranted && mounted) setState(() => _stepStatus = 'Разрешите распознавание активности в настройках Android.');
    }
    try {
      await _health.configure();
      _healthConfigured = true;
      _healthReady = await _health.requestAuthorization([HealthDataType.STEPS], permissions: [HealthDataAccess.READ]);
      if (_healthReady && Platform.isIOS) {
        try { await const MethodChannel('dayline/native_steps').invokeMethod<bool>('startHealthBackgroundUpdates'); } catch (_) {}
      }
    } catch (_) {
      _healthReady = false;
    }
    await _syncStepHistory();
    try {
      _stepSubscription = Pedometer.stepCountStream.listen(
        (event) => _onSensorSteps(event.steps),
        onError: (Object error) {
          if (mounted) setState(() => _stepStatus = 'Датчик шагов недоступен. Проверяем данные здоровья.');
        },
        cancelOnError: false,
      );
    } catch (_) {
      if (mounted) setState(() => _stepStatus = 'Нет доступа к датчику. Разрешите движение в настройках устройства.');
    }
  }

  Future<void> _syncStepHistory() async {
    if (_stepBusy || !_healthConfigured) return;
    _stepBusy = true;
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final fetched = <String, int>{};
      final period = int.tryParse((settings['historyPeriod'] ?? '7').toString()) ?? 7;
      for (var i = 0; i < period.clamp(7, 30); i++) {
        final day = today.subtract(Duration(days: i));
        final total = await _health.getTotalStepsInInterval(day, day.add(const Duration(days: 1)));
        if (total != null) fetched[_dayKey(day)] = total;
      }
      if (fetched.isNotEmpty) {
        final existing = Map<String, dynamic>.from(widget.data['steps'] as Map? ?? {});
        fetched.forEach((key, value) { existing[key] = value; });
        widget.data['steps'] = existing;
        if (_sensorBaselineReady && _baselineDay == _dayKey() && _stepsToday() > _sensorBaseSteps) {
          _sensorBaseSteps = _stepsToday();
          widget.data['sensorBaseline'] = {'day': _baselineDay, 'steps': _sensorBaseline, 'baseSteps': _sensorBaseSteps};
        }
        _healthReady = true;
        _stepStatus = 'Синхронизировано с данными здоровья';
        await widget.save();
        await _publishWidgetData();
      } else {
        _stepStatus = _healthReady ? 'В истории пока нет шагов' : 'Разрешите доступ к шагам для истории';
      }
    } catch (_) {
      _stepStatus = 'Показаны сохранённые данные · проверьте разрешения';
    } finally {
      _stepBusy = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _onSensorSteps(int sensorSteps) async {
    final today = _dayKey();
    if (_baselineDay != today || !_sensorBaselineReady) {
      _baselineDay = today;
      _sensorBaseline = sensorSteps;
      _sensorBaseSteps = _stepsToday();
      _sensorBaselineReady = true;
      widget.data['sensorBaseline'] = {'day': today, 'steps': sensorSteps, 'baseSteps': _sensorBaseSteps};
      await widget.save();
      await _publishWidgetData();
      if (!_healthReady) { _stepStatus = 'Датчик подключён · синхронизируем историю'; if (mounted) setState(() {}); }
      return;
    }
    if (sensorSteps < _sensorBaseline) {
      _sensorBaseline = sensorSteps;
      _sensorBaseSteps = _stepsToday();
      widget.data['sensorBaseline'] = {'day': today, 'steps': sensorSteps, 'baseSteps': _sensorBaseSteps};
      await widget.save();
      await _publishWidgetData();
    }
    final sensorToday = (_sensorBaseSteps + sensorSteps - _sensorBaseline).clamp(0, 1000000);
    final current = _stepsToday();
    if (sensorToday > current) {
      final all = Map<String, dynamic>.from(widget.data['steps'] as Map? ?? {});
      all[today] = sensorToday;
      widget.data['steps'] = all;
      await widget.save();
      await _publishWidgetData();
    }
    if (mounted) setState(() => _stepStatus = _healthReady ? 'История синхронизируется с системой здоровья' : 'Подсчёт по датчику активен');
  }

  Future<void> _publishWidgetData() async {
    try {
      await HomeWidget.saveWidgetData<String>('dayline_steps_date', _dayKey());
      await HomeWidget.saveWidgetData<int>('dayline_steps_today', _stepsToday());
      await HomeWidget.saveWidgetData<int>('dayline_steps_goal', (settings['goal'] as num?)?.toInt() ?? 10000);
      await HomeWidget.saveWidgetData<String>('dayline_steps_updated', DateTime.now().toIso8601String());
      await HomeWidget.saveWidgetData<int>('dayline_sensor_baseline', _sensorBaseline);
      await HomeWidget.saveWidgetData<int>('dayline_sensor_base_steps', _sensorBaseSteps);
      await HomeWidget.saveWidgetData<String>('dayline_sensor_baseline_day', _baselineDay);
      await HomeWidget.updateWidget(name: 'DaylineStepsWidget', iOSName: 'DaylineStepsWidget');
    } catch (_) {}
  }

  List<MapEntry<String, int>> _stepHistory() {
    final all = Map<String, dynamic>.from(widget.data['steps'] as Map? ?? {});
    final period = (int.tryParse((settings['historyPeriod'] ?? '7').toString()) ?? 7).clamp(7, 30);
    return List.generate(period, (i) {
      final day = DateTime.now().subtract(Duration(days: period - 1 - i));
      return MapEntry(_dayKey(day), (all[_dayKey(day)] as num?)?.toInt() ?? 0);
    });
  }

  Future<void> _showStepDetails() async {
    await _syncStepHistory();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, showDragHandle: true,
      builder: (ctx) {
        final history = _stepHistory();
        final configuredGoal = (settings['goal'] as num?)?.toInt() ?? 10000;
        final maxSteps = history.fold<int>(configuredGoal, (max, e) => e.value > max ? e.value : max).clamp(1, 1000000);
        final calories = settings['calorieFormula'] == 'profile' ? (_stepsToday() * ((settings['stride'] as num?)?.toDouble() ?? .75) * ((settings['weight'] as num?)?.toDouble() ?? 75) * .0005).round() : (_stepsToday() * .04).round();
        return SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('История шагов', style: Theme.of(ctx).textTheme.headlineSmall),
            const SizedBox(height: 4), Text(_stepStatus, style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 20),
            SingleChildScrollView(scrollDirection: Axis.horizontal, child: SizedBox(width: history.length * 48.0, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: history.map((e) {
              final day = DateTime.parse(e.key + 'T12:00:00');
              final height = (e.value / maxSteps * 100).clamp(4.0, 100.0).toDouble();
              return SizedBox(width: 48, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Column(children: [
                Text(e.value >= 10000 ? (e.value / 1000).toStringAsFixed(0) + 'k' : e.value.toString(), style: Theme.of(ctx).textTheme.labelSmall),
                const SizedBox(height: 6), Container(height: height, decoration: BoxDecoration(color: Theme.of(ctx).colorScheme.primary, borderRadius: BorderRadius.circular(7))),
                const SizedBox(height: 6), Text(DateFormat('EE', 'ru').format(day), style: Theme.of(ctx).textTheme.labelSmall),
              ])));
            }).toList()))),
            const SizedBox(height: 16),
            ...history.reversed.map((e) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(_dateLabel(DateTime.parse(e.key + 'T12:00:00'))), trailing: Text(NumberFormat.decimalPattern('ru').format(e.value) + ' шагов'))),
            const Divider(),
            Text('Расстояние: ' + (_stepsToday() * ((settings['stride'] as num?)?.toDouble() ?? .75) / 1000).toStringAsFixed(2) + ' км', style: Theme.of(ctx).textTheme.titleMedium),
            Text('Оценка калорий: $calories ккал', style: Theme.of(ctx).textTheme.bodyMedium),
            Text('Активность (приблизительно): ${(_stepsToday() / 100).round()} мин', style: Theme.of(ctx).textTheme.bodyMedium),
            const SizedBox(height: 8), SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: () async { await _syncStepHistory(); if (ctx.mounted) Navigator.pop(ctx); }, icon: const Icon(Icons.sync), label: const Text('Обновить историю'))),
          ])),
        ));
      },
    );
  }


  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stepSubscription?.cancel();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final hour = now.hour;
    final greeting = hour < 5 ? 'Доброй ночи.' : hour < 12 ? 'Доброе утро.' : hour < 18 ? 'Добрый день.' : 'Добрый вечер.';
    final completed = tasks.where((t) => t['done'] == true).length;
    final completedHabits = habits.where((h) => (h['history'] as Map?)?[_dayKey()] == true).length;
    final moodsList = <(String, String, String)>[('awful','😞','Ужасно'),('bad','😕','Плохо'),('low','🙁','Не очень'),('okay','😐','Нормально'),('good','🙂','Хорошо'),('great','😄','Отлично'),('amazing','🤩','Великолепно')];
    final moodRecords = moods.entries.where((e) => e.value is Map && (e.value as Map)['mood'] != null).toList()..sort((a,b) => b.key.compareTo(a.key));
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [Icon(Icons.wb_sunny_outlined, size: 23), SizedBox(width: 9), Text('DAYLINE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 2))]),
        actions: [IconButton(onPressed: _settings, icon: const Icon(Icons.tune), tooltip: 'Настройки'), const SizedBox(width: 8)],
      ),
      body: RefreshIndicator(
        onRefresh: () async { await Future.wait([_loadWeather(), _loadRates()]); },
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
          Text(DateFormat('EEEE, d MMMM', 'ru').format(now), style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
          const SizedBox(height: 8),
          Text(greeting, style: theme.textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1)),
          Text('Вот что важно сегодня.', style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurface.withOpacity(.68))),
          const SizedBox(height: 20),
          _sectionCard(context, title: 'Погода', icon: Icons.cloud_outlined, trailing: Row(mainAxisSize: MainAxisSize.min, children: [IconButton(onPressed: _loadWeather, icon: const Icon(Icons.refresh)), IconButton(onPressed: _showWeatherDetails, icon: const Icon(Icons.open_in_new))]), child: _weatherBusy && _weatherText == null ? const LinearProgressIndicator() : Text(_weatherText ?? _weatherError ?? 'Загружаем прогноз…', style: theme.textTheme.bodyMedium?.copyWith(height: 1.6))),
          const SizedBox(height: 12),
          _sectionCard(context, title: 'Курсы валют', icon: Icons.currency_exchange, trailing: Row(mainAxisSize: MainAxisSize.min, children: [IconButton(onPressed: _loadRates, icon: const Icon(Icons.refresh)), IconButton(onPressed: _showCurrencyDetails, icon: const Icon(Icons.open_in_new))]), child: _ratesBusy && _ratesText == null ? const LinearProgressIndicator() : Text(_ratesText ?? _ratesError ?? 'Загружаем курсы…', style: theme.textTheme.bodyMedium?.copyWith(height: 1.6))),
          const SizedBox(height: 12),
          _sectionCard(context, title: 'Шаги', icon: Icons.directions_walk, trailing: IconButton(onPressed: _showStepDetails, icon: const Icon(Icons.open_in_new)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(NumberFormat.decimalPattern('ru').format(_stepsToday()), style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
            Text('из ${settings['goal'] ?? 10000} шагов · ${(_stepsToday() * ((settings['stride'] as num?)?.toDouble() ?? .75)).round()} м', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8), ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: (_stepsToday() / ((settings['goal'] as num?)?.toDouble() ?? 10000)).clamp(0, 1).toDouble(), minHeight: 8)),
            const SizedBox(height: 8), Text(_stepStatus, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(.65))),
            Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _showStepDetails, icon: const Icon(Icons.bar_chart), label: const Text('История за 7 дней'))),
          ])),
          const SizedBox(height: 12),
          _sectionCard(context, title: 'Настроение', icon: Icons.mood, trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text(DateFormat('d MMM', 'ru').format(now)), IconButton(onPressed: _showMoodHistory, icon: const Icon(Icons.history))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(todayMood['label']?.toString() ?? 'Как вы себя чувствуете?', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: moodsList.map((m) => ChoiceChip(label: Text('${m.$2} ${m.$3}'), selected: todayMood['mood'] == m.$1, onSelected: (_) => _chooseMood(m.$1, m.$3))).toList()),
            if (moodRecords.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Записей в истории: ${moodRecords.length} · за 7 дней: ${moodRecords.where((e) => DateTime.tryParse('${e.key}T12:00:00')?.isAfter(now.subtract(const Duration(days: 7))) ?? false).length}', style: theme.textTheme.bodySmall)),
            if ((todayMood['note'] ?? '').toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('«${todayMood['note']}»', style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic))),
          ])),
          const SizedBox(height: 12),
          _sectionCard(context, title: 'План на сегодня', icon: Icons.check_circle_outline, trailing: IconButton(onPressed: _addTask, icon: const Icon(Icons.add)), child: Column(children: [
            Row(children: [Expanded(child: Text('${tasks.length} задач', style: theme.textTheme.bodySmall)), Text('$completed / ${tasks.length} выполнено', style: theme.textTheme.bodySmall)]),
            if (tasks.isEmpty) const Padding(padding: EdgeInsets.all(14), child: Text('Пока нет задач. Добавьте первую — и начните с неё.')),
            ...tasks.map((t) => CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: t['done'] == true, title: Text(t['text'].toString(), style: TextStyle(decoration: t['done'] == true ? TextDecoration.lineThrough : null)), onChanged: (v) => _toggleTask(t['id'].toString(), v ?? false), secondary: IconButton(onPressed: () => _deleteFrom('tasks', t['id'].toString()), icon: const Icon(Icons.close, size: 19)))),
            Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _addTask, icon: const Icon(Icons.add), label: const Text('Добавить задачу')),
          ])),
          const SizedBox(height: 12),
          _sectionCard(context, title: 'Привычки', icon: Icons.auto_awesome, trailing: Text('$completedHabits / ${habits.length}'), child: Column(children: habits.map((h) {
            final checked = (h['history'] as Map?)?[_dayKey()] == true;
            return CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: checked, title: Text('${h['emoji'] ?? '•'}  ${h['name']}'), subtitle: Text('Серия: ${_habitStreak(h)} дн.'), onChanged: (v) => _toggleHabit(h['id'].toString(), v ?? false));
          }).toList())),
          const SizedBox(height: 12),
          _sectionCard(context, title: 'Мысль дня', icon: Icons.format_quote, trailing: IconButton(onPressed: () => setState(() { _quoteIndex = (_quoteIndex + 1) % _quotes.length; }), icon: const Icon(Icons.refresh)), child: Builder(builder: (context) {
            final q = _quotes[_quoteIndex % _quotes.length];
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('“${q.$1}”', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)), const SizedBox(height: 8), Text('— ${q.$2}', style: theme.textTheme.bodySmall)]);
          })),
          const SizedBox(height: 12),
          _sectionCard(context, title: 'События', icon: Icons.event_note, trailing: IconButton(onPressed: _addEvent, icon: const Icon(Icons.add)), child: Column(children: [
            final todaysEvents = events.where((e) => e['date'] == _dayKey()).toList()..sort((a,b) => (a['time'] ?? '').toString().compareTo((b['time'] ?? '').toString()));
            if (todaysEvents.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('На сегодня событий нет. Добавьте встречу или напоминание.')),
            ...todaysEvents.map((e) => ListTile(contentPadding: EdgeInsets.zero, leading: Text((e['time'] ?? '—').toString(), style: theme.textTheme.labelLarge), title: Text(e['name'].toString()), subtitle: Text((e['place'] ?? 'Место не указано').toString()), trailing: IconButton(onPressed: () => _deleteFrom('events', e['id'].toString()), icon: const Icon(Icons.close)))),
          ])),
          const SizedBox(height: 12),
          _sectionCard(context, title: 'Важные даты', icon: Icons.calendar_month, trailing: IconButton(onPressed: _addImportantDate, icon: const Icon(Icons.add)), child: Column(children: [
            if (dates.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Дни рождения, поездки, дедлайны — всё в одном месте.')),
            ...dates.map((d) {
              final date = DateTime.tryParse('${d['date']}T12:00:00') ?? now;
              final diff = DateTime(date.year, date.month, date.day).difference(DateTime(now.year, now.month, now.day)).inDays;
              final label = diff > 0 ? 'Через $diff дн.' : diff == 0 ? 'Сегодня' : 'Прошло ${diff.abs()} дн.';
              return ListTile(contentPadding: EdgeInsets.zero, title: Text(d['name'].toString()), subtitle: Text('${_dateLabel(date)} · ${_dateKindLabel(d['kind'])}'), trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text(label, style: theme.textTheme.labelSmall), IconButton(onPressed: () => _deleteFrom('dates', d['id'].toString()), icon: const Icon(Icons.close))]));
            }),
          ])),
          const SizedBox(height: 24),
          Center(child: Text('DAYLINE · твой день без лишнего', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(.5)))),
        ]),
      ),
    );
  }

  Widget _sectionCard(BuildContext context, {required String title, required IconData icon, required Widget child, Widget? trailing}) {
    final theme = Theme.of(context);
    final glass = ((settings['glass'] ?? 72) as num).toDouble() > 0;
    return ClipRRect(borderRadius: BorderRadius.circular(22), child: BackdropFilter(filter: ImageFilter.blur(sigmaX: glass ? 18 : 0, sigmaY: glass ? 18 : 0), child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: theme.colorScheme.onSurface.withOpacity(glass ? .10 : .04)),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [
          theme.cardColor.withOpacity(glass ? .90 : 1),
          theme.cardColor.withOpacity(glass ? .70 : 1),
        ]),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(.12), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(icon, size: 19, color: theme.colorScheme.primary), const SizedBox(width: 9), Expanded(child: Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))), if (trailing != null) trailing]),
        const SizedBox(height: 12), child,
      ]),
    )));
  }
}
