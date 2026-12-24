import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'animal_background.dart';
import 'care.dart';
import 'care_core.dart';
import 'data.dart';
import 'focus_animal.dart';
import 'pets.dart';
import 'pro.dart';
import 'game.dart';
import 'cycle.dart';
import 'mood.dart';
import 'review.dart';
import 'shop.dart';
import 'widgets.dart';

const _ch = MethodChannel('focuspet/blocker');
const maxPauses = 3, pauseMinutes = 5;


String _dur(int m) => m >= 60 ? '${m ~/ 60} h ${m % 60} min' : '$m min';

String _fmt(int s) =>
    '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// Elige hasta 3 apps permitidas para un estado (se hace antes de empezar la sesión).
Future<List<Map<String, String>>> _installedApps() async {
  final raw = await _ch.invokeMethod<List<dynamic>>('getApps') ?? <dynamic>[];
  return raw.map((e) => Map<String, String>.from(e as Map)).toList();
}

Future<void> pickApps(BuildContext context, int mode) async {
  final installed = await _installedApps();
  final stored = store.allowedFor(mode);
  // nombres conocidos: instaladas + las guardadas (para no perder la selección aunque Android no liste la app)
  final nm = <String, String>{
    for (final k in stored) k.split('|').first: k.contains('|') ? k.substring(k.indexOf('|') + 1) : k,
    for (final a in installed) a['pkg']!: a['name']!,
  };
  final sel = <String>{for (final k in stored) k.split('|').first};
  final shown = <Map<String, String>>[
    ...installed,
    for (final k in sel)
      if (!installed.any((a) => a['pkg'] == k)) {'pkg': k, 'name': '${nm[k]} (no disponible)'},
  ];
  var full = false;
  if (!context.mounted) return;
  await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
            builder: (c, setS) => AlertDialog(
              title: Text('${mode == 0 ? 'GO AHEAD!' : modeNames[mode]}: apps permitidas (${sel.length}/3)'),
              content: SizedBox(
                width: double.maxFinite,
                height: 380,
                child: Column(children: [
                  Text(full ? 'Máximo 3: desmarca una para elegir otra.' : 'Marca o desmarca hasta 3 apps. Se guardan siempre.',
                      style: TextStyle(fontSize: 12, color: full ? Colors.red : null)),
                  Expanded(
                    child: ListView(children: [
                      for (final a in shown)
                        CheckboxListTile(
                            dense: true,
                            title: Text(a['name']!),
                            value: sel.contains(a['pkg']),
                            onChanged: (v) {
                              final k = a['pkg']!;
                              setS(() {
                                if (v == true) {
                                  if (sel.length >= 3) {
                                    full = true;
                                  } else {
                                    sel.add(k);
                                  }
                                } else {
                                  sel.remove(k);
                                  full = false;
                                }
                              });
                            }),
                    ]),
                  ),
                ]),
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Listo'))],
            ),
          ));
  store.setAllowed(mode, [for (final k in sel) '$k|${nm[k] ?? k}']);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  store = Store(await SharedPreferences.getInstance());
  dimLevel = store.p.getDouble('dim') ?? 0.25;
  darkMode.value = store.p.getBool('dark') ?? true;
  runApp(const FocusPetApp());
}

ThemeData _theme(Brightness b) => ThemeData(
      useMaterial3: true,
      brightness: b,
      colorSchemeSeed: const Color(0xFF7C5CFF),
      appBarTheme: const AppBarTheme(centerTitle: true),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: const StadiumBorder())),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: ZoomPageTransitionsBuilder(),
      }),
    );

class FocusPetApp extends StatelessWidget {
  const FocusPetApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: darkMode,
        builder: (_, dark, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'FOCUS PET!',
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: const HomeScreen(),
        ),
      );
}

// ======================= INICIO =======================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  bool _deathShown = false, _alertShown = false;
  Animal animal = store.pickable(store.p.getInt('animal'));
  int mode = (DateTime.now().hour >= 22 || DateTime.now().hour < 6) ? 2 : 0;
  late double minutes = mode == 2 ? 480.0 : 25.0;
  String? bubble;
  bool mouth = false; // la boca solo se mueve un ratito
  Timer? _bt;
  Timer? _mt;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _ch.invokeMethod('setupBedtime'); // pide permiso de notificaciones
    syncPetReminders(); // reprograma los avisos de las mascotas
    WidgetsBinding.instance.addPostFrameCallback((_) => _resumeSession());
    for (final k in const ['r2', 'r6']) {
      store.p.remove(k); // restos del modo entrenar
    }
    _ch.invokeMethod('cancelReminder', 2);
    _ch.invokeMethod('cancelReminder', 6);
    _ch.invokeMethod('setBrightness', store.bright);
    _ch.invokeMethod('dndRestore');
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    for (final id in [1, 3, 4, 5, 7, 8]) {
      final v = store.rem(id);
      if (v >= 0) _ch.invokeMethod('setReminder', {'id': id, 'h': v ~/ 60, 'm': v % 60});
    }
  }

  @override
  void dispose() {
    _bt?.cancel();
    _mt?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  // Al tocar al animal dice una frase en un bocadillo
  void _talk() {
    final p = loadPhrases();
    if (p.isEmpty) return;
    final t = p[Random().nextInt(p.length)];
    setState(() {
      bubble = t;
      mouth = mode != 2;
    });
    _mt?.cancel();
    _mt = Timer(Duration(milliseconds: min(2200, 400 + t.length * 55)), () {
      if (mounted) setState(() => mouth = false);
    });
    _bt?.cancel();
    _bt = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => bubble = null);
    });
  }

  void _mysteryMsg() => ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('🥚 Tu huevo aún no ha nacido: estudia para incubarlo')));

  // Menú con las herramientas extra
  void _more() {
    showModalBottomSheet(
      context: context,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Text('🏆', style: TextStyle(fontSize: 26)),
              title: const Text('Progreso y logros'),
              subtitle: Text('🔥 ${streakDays()} días de racha · meta ${fmtMin(goalMin)}'),
              onTap: () {
                Navigator.pop(c);
                _go(const ProgressScreen());
              }),
          ListTile(
              leading: const Text('🧠', style: TextStyle(fontSize: 26)),
              title: const Text('Curva del olvido'),
              subtitle: Text(store.dueCount > 0 ? '${store.dueCount} para repasar hoy' : 'Nada pendiente'),
              onTap: () {
                Navigator.pop(c);
                _go(const ReviewScreen());
              }),
          ListTile(
              leading: const Text('💬', style: TextStyle(fontSize: 26)),
              title: const Text('Frases'),
              onTap: () {
                Navigator.pop(c);
                _go(PhrasesScreen(animal: animal));
              }),
          ListTile(
              leading: const Text('🐾', style: TextStyle(fontSize: 26)),
              title: const Text('Mascota y avisos'),
              onTap: () {
                Navigator.pop(c);
                if (isMystery(animal)) {
                  _mysteryMsg();
                } else {
                  _go(PetsScreen(animal: animal));
                }
              }),
          ListTile(
              leading: const Text('😊', style: TextStyle(fontSize: 26)),
              title: const Text('Estados de ánimo'),
              onTap: () {
                Navigator.pop(c);
                _go(const MoodScreen());
              }),
          ListTile(
              leading: const Text('🌸', style: TextStyle(fontSize: 26)),
              title: const Text('Ciclo: regla y ovulación'),
              onTap: () {
                Navigator.pop(c);
                _go(const CycleScreen());
              }),
        ])),
      ),
    );
  }

  Future<void> _go(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    if (mounted) setState(() {});
  }

  // si la app se cerró en mitad de una sesión, se retoma donde estaba (o se cobra si ya terminó)
  Future<void> _resumeSession() async {
    final s = store.p.getString('active_session');
    if (s == null || !mounted) return;
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      final end = DateTime.fromMillisecondsSinceEpoch(j['end'] as int);
      if (DateTime.now().difference(end).inHours >= 12) {
        store.p.remove('active_session');
        return;
      }
      final again = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
              builder: (_) => FocusScreen(
                  animal: Animal.values[j['a'] as int],
                  minutes: j['m'] as int,
                  phrases: loadPhrases(),
                  mode: j['mode'] as int,
                  strict: j['strict'] as bool,
                  resumeEnd: end)));
      if (mounted) setState(() {});
      if (again == true && mounted) _start();
    } catch (_) {
      store.p.remove('active_session');
    }
  }

  Future<void> _start() async {
    if (!store.strict && mode != 2 && store.allowedFor(mode).isEmpty) {
      await pickApps(context, mode);
      if (!mounted) return;
    }
    if (!(store.p.getBool('asked_bat') ?? false)) {
      store.p.setBool('asked_bat', true);
      await _ch.invokeMethod('batteryOpt'); // pide que Android no cierre la app durante la sesión
    }
    final ok = await _ch.invokeMethod<bool>('isEnabled') ?? false;
    if (!ok) {
      if (!mounted) return;
      await showDialog(
          context: context,
          builder: (_) => AlertDialog(
                title: const Text('Activa el bloqueo 🔒'),
                content: const Text(
                    'En Accesibilidad busca "FOCUS PET!" y actívalo. Solo se usa para saber qué app está abierta.'),
                actions: [
                  TextButton(
                      onPressed: () {
                        _ch.invokeMethod('openSettings');
                        Navigator.pop(context);
                      },
                      child: const Text('Abrir ajustes'))
                ],
              ));
      return;
    }
    if (store.blockNotifs && (mode == 2 || store.strict) && !(await _ch.invokeMethod<bool>('hasDnd') ?? false)) {
      if (!mounted) return;
      final go = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
                title: const Text('Bloquear notificaciones 🔕'),
                content: const Text(
                    'Para silenciar todo menos las llamadas, permite a FOCUS PET! el acceso a "No molestar".'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Abrir ajustes')),
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Seguir sin bloquear')),
                ],
              ));
      if (go == true) {
        _ch.invokeMethod('openDndSettings');
        return;
      }
    }
    final strict = mode == 2 ? true : store.strict;
    final pkgs = strict
        ? <String>[]
        : store.allowedFor(mode).map((e) => e.substring(0, e.indexOf('|'))).toList();
    await _ch.invokeMethod('setAllowed', pkgs);
    if (!mounted) return;
    final again = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => FocusScreen(
                animal: animal,
                minutes: minutes.round(),
                phrases: loadPhrases(),
                mode: mode,
                strict: strict)));
    if (mounted) setState(() {});
    if (again == true && mounted) _start();
  }

  @override
  Widget build(BuildContext context) {
    for (final x in Animal.values) {
      if (store.simulated(x)) Care.of(x); // pone al día a los animales con necesidades (también la ausencia) y detecta si murieron
    }
    syncCareAlerts();
    final al = takeCareAlerts();
    if (al.isNotEmpty && !_alertShown) {
      _alertShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showCareAlert(context, al).then((_) => _alertShown = false);
      });
    }
    final dn = store.p.getString('death_notice');
    if (dn != null && !_deathShown) {
      _deathShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        store.p.remove('death_notice');
        if (!mounted) return;
        showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
                  title: const Text('💀 Tu animal ha muerto'),
                  content: Text('Tu $dn pasó más de 72 horas sin cuidados. Ha aparecido un nuevo huevo misterioso.'),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vale'))],
                )).then((_) => _deathShown = false);
      });
    }
    final scene = effScene(animal);
    final ink = inkFor(animal, scene);
    Widget icon(String e, VoidCallback f) => IconButton(
        onPressed: f,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        icon: Text(e, style: const TextStyle(fontSize: 24)));
    return Scaffold(
      body: AnimalBackground(
        animal: animal,
        scene: scene,
        child: SafeArea(
          child: SingleChildScrollView(
            child: Column(children: [
              Row(children: [
                const SizedBox(width: 12),
                Text('🪙 ${store.coins}',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: ink)),
                const Spacer(),
                icon('🏠', () {
                  final g = store.growing;
                  if (g == null) {
                    _go(CareScreen(animal: animal, shared: true)); // casa compartida de los 4 adultos
                  } else {
                    _go(CareScreen(animal: g));
                  }
                }),
                icon('🛒', () => isMystery(animal) ? _mysteryMsg() : _go(ShopScreen(animal: animal))),
                IconButton(
                    onPressed: _more,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 40),
                    icon: const SizedBox(
                        width: 34,
                        height: 30,
                        child: Stack(clipBehavior: Clip.none, children: [
                          Center(child: Text('❤️', style: TextStyle(fontSize: 24))),
                          Positioned(right: -2, top: -4, child: Text('✨', style: TextStyle(fontSize: 13))),
                          Positioned(left: -2, bottom: -3, child: Text('✨', style: TextStyle(fontSize: 10))),
                        ]))),
                icon('⚙️', () => _go(const SettingsScreen())),
              ]),
              GoalBar(ink: ink, onTap: () => _go(const ProgressScreen())),
              PetStage(
                animal: animal,
                ink: ink,
                onStart: _start,
                child: GestureDetector(
                  onTap: _talk,
                  child: Center(
                    child: FittedBox(
                      child: tinted(animal, FocusAnimal(
                          animal: animal,
                          size: 200,
                          mode: mode == 0 ? -1 : mode, // el equipo de estudio se pone al empezar la sesión
                          acc: store.accIds(animal),
                          scale: animalScale(animal),
                          egg: stageNow(animal) == 0,
                          stage: dressStage(animal),
                          eggProgress: eggProg(animal),
                          emotion: mouth ? 'talk' : null)),
                    ),
                  ),
                ),
              ),
              SizedBox(
                  height: 70,
                  child: bubble == null ? null : Center(child: ComicBubble(text: bubble!))),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final a in store.order.where((x) => store.unlocked(x)))
                  ChoiceChip(
                      label: isMystery(a) ? const Text('🥚', style: TextStyle(fontSize: 22)) : AnimalIcon(a, 26),
                      selected: a == animal,
                      onSelected: (_) {
                        setState(() => animal = a);
                        store.p.setInt('animal', a.index);
                      }),
              ]),
              Wrap(spacing: 8, children: [
                for (final i in const [0, 2])
                  ChoiceChip(
                      label: Text(i == 0 ? '📚 GO AHEAD!' : '${modeEmoji[i]} ${modeNames[i]}'),
                      selected: mode == i,
                      onSelected: (_) => setState(() {
                            mode = i;
                            minutes = i == 2 ? 480.0 : 25.0;
                          })),
              ]),
              Text(_dur(minutes.round()),
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: ink)),
              Slider(
                  value: minutes,
                  min: mode == 2 ? 240.0 : 15.0,
                  max: mode == 2 ? 600.0 : 180.0,
                  divisions: mode == 2 ? 24 : 33,
                  activeColor: ink,
                  inactiveColor: Colors.white54,
                  onChanged: (v) => setState(() => minutes = v)),
              if (mode == 2)
                Text('🔒 Todo bloqueado mientras duermes',
                    style: TextStyle(fontSize: 14, color: ink))
              else
                Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                  ChoiceChip(
                      label: const Text('🔒 Estricto'),
                      selected: store.strict,
                      onSelected: (_) {
                        store.p.setBool('strict', true);
                        setState(() {});
                      }),
                  ChoiceChip(
                      label: const Text('🔓 No estricto'),
                      selected: !store.strict,
                      onSelected: (_) async {
                        store.p.setBool('strict', false);
                        setState(() {});
                        if (store.allowedFor(mode).isEmpty) {
                          await pickApps(context, mode);
                          if (mounted) setState(() {});
                        }
                      }),
                  if (!store.strict)
                    ActionChip(
                        label: Text('📱 Apps (${store.allowedFor(mode).length}/3)'),
                        onPressed: () async {
                          await pickApps(context, mode);
                          if (mounted) setState(() {});
                        }),
                ]),
              if (!store.strict && mode != 2) ...[
                Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
                  for (final k in store.allowedFor(mode))
                    InputChip(
                        label: Text(k.split('|').last),
                        onPressed: () async {
                          await pickApps(context, mode);
                          if (mounted) setState(() {});
                        },
                        onDeleted: () {
                          store.setAllowed(mode, [for (final x in store.allowedFor(mode)) if (x != k) x]);
                          setState(() {});
                        }),
                ]),
                Text('Mitad de monedas · toca una app para cambiarla',
                    style: TextStyle(fontSize: 12, color: ink)),
              ],
              const SizedBox(height: 8),
              FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: ink,
                      foregroundColor: ink == Colors.white ? kInk : Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16)),
                  onPressed: _start,
                  child: Text(mode == 2 ? 'Buenas noches 🌙' : 'Concentrarme ✨',
                      style: const TextStyle(fontSize: 20))),
              const SizedBox(height: 24),
            ]),
          ),
        ),
      ),
    );
  }
}

// ======================= AJUSTES =======================
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsScreen> {
  Future<void> _pickRem(int id) async {
    final cur = store.rem(id);
    final t = await showTimePicker(
        context: context,
        initialTime: cur < 0
            ? const TimeOfDay(hour: 18, minute: 0)
            : TimeOfDay(hour: cur ~/ 60, minute: cur % 60));
    if (t == null) return;
    store.p.setInt('r$id', t.hour * 60 + t.minute);
    _ch.invokeMethod('setReminder', {'id': id, 'h': t.hour, 'm': t.minute});
    if (mounted) setState(() {});
  }

  Future<void> _backup() async {
    final ctrl = TextEditingController();
    await showDialog(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Copia de seguridad 💾'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('COPIAR guarda todo en el portapapeles (pégalo en tus notas). Para restaurar, pega el texto aquí y pulsa RESTAURAR.'),
                TextField(controller: ctrl, maxLines: 3, decoration: const InputDecoration(hintText: 'Pega aquí para restaurar')),
              ]),
              actions: [
                TextButton(
                    onPressed: () async {
                      final m = <String, dynamic>{};
                      for (final k in store.p.getKeys()) {
                        m[k] = store.p.get(k);
                      }
                      await Clipboard.setData(ClipboardData(text: jsonEncode(m)));
                      if (c.mounted) Navigator.pop(c);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copiado ✅')));
                      }
                    },
                    child: const Text('COPIAR')),
                TextButton(
                    onPressed: () async {
                      try {
                        final m = jsonDecode(ctrl.text.trim()) as Map<String, dynamic>;
                        for (final e in m.entries) {
                          final v = e.value;
                          if (v is bool) {
                            await store.p.setBool(e.key, v);
                          } else if (v is int) {
                            await store.p.setInt(e.key, v);
                          } else if (v is double) {
                            await store.p.setDouble(e.key, v);
                          } else if (v is String) {
                            await store.p.setString(e.key, v);
                          } else if (v is List) {
                            await store.p.setStringList(e.key, v.map((x) => x.toString()).toList());
                          }
                        }
                        if (c.mounted) Navigator.pop(c);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Restaurado ✅ Cierra y abre la app')));
                        }
                      } catch (_) {
                        if (mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(const SnackBar(content: Text('Texto no válido')));
                        }
                      }
                    },
                    child: const Text('RESTAURAR')),
              ],
            ));
  }

  Widget _remTile(int id, String name, String hint) {
    final v = store.rem(id);
    return ListTile(
      title: Text('Aviso de $name'),
      subtitle: Text(v < 0 ? 'Desactivado · toca para elegir hora' : '${_fmt(v)} cada día$hint'),
      trailing: v < 0
          ? const Icon(Icons.chevron_right)
          : IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                store.p.setInt('r$id', -1);
                _ch.invokeMethod('cancelReminder', id);
                setState(() {});
              }),
      onTap: () => _pickRem(id),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes ⚙️')),
      body: ListView(children: [
        ListTile(
          leading: const Text('💾', style: TextStyle(fontSize: 24)),
          title: const Text('Copia de seguridad'),
          subtitle: const Text('Copiar o restaurar monedas, objetos y dibujos'),
          onTap: _backup,
        ),
        ListTile(
          leading: const Text('💾', style: TextStyle(fontSize: 26)),
          title: const Text('Copia de seguridad'),
          subtitle: const Text('Guarda o recupera tus monedas, accesorios y fondos'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            OutlinedButton(
                onPressed: () async {
                  final data = jsonEncode({for (final k in store.p.getKeys()) k: store.p.get(k)});
                  await Clipboard.setData(ClipboardData(text: data));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copiada: pégala en un chat o nota para guardarla')));
                  }
                },
                child: const Text('Copiar')),
            const SizedBox(width: 6),
            FilledButton.tonal(
                onPressed: () async {
                  final t = (await Clipboard.getData('text/plain'))?.text ?? '';
                  try {
                    final mp = jsonDecode(t) as Map<String, dynamic>;
                    for (final e in mp.entries) {
                      final v = e.value;
                      if (v is bool) {
                        await store.p.setBool(e.key, v);
                      } else if (v is int) {
                        await store.p.setInt(e.key, v);
                      } else if (v is double) {
                        await store.p.setDouble(e.key, v);
                      } else if (v is String) {
                        await store.p.setString(e.key, v);
                      } else if (v is List) {
                        await store.p.setStringList(e.key, v.map((x) => '$x').toList());
                      }
                    }
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Recuperado ✅ Cierra y abre la app')));
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('No hay una copia válida en el portapapeles')));
                    }
                  }
                },
                child: const Text('Recuperar')),
          ]),
        ),
        ListTile(
          title: Text('Brillo de la app 🔆 ${(store.bright * 100).round()}%'),
          subtitle: Slider(
              value: store.bright,
              min: 0.1,
              max: 1.0,
              onChanged: (v) {
                store.p.setDouble('bright', v);
                _ch.invokeMethod('setBrightness', v);
                setState(() {});
              }),
        ),
        ListTile(
          title: Text('Atenuar colores ${(dimLevel * 100).round()}%'),
          subtitle: Slider(
              value: dimLevel,
              min: 0,
              max: 0.6,
              onChanged: (v) {
                dimLevel = v;
                store.p.setDouble('dim', v);
                setState(() {});
              }),
        ),
        SwitchListTile(
          title: const Text('Tema oscuro 🌙'),
          value: darkMode.value,
          onChanged: (v) {
            darkMode.value = v;
            store.p.setBool('dark', v);
            setState(() {});
          },
        ),
        SwitchListTile(
          title: const Text('Bloquear notificaciones 🔕'),
          subtitle: const Text('En la sesión solo suenan las llamadas (y las alarmas)'),
          value: store.blockNotifs,
          onChanged: (v) {
            store.p.setBool('dnd', v);
            setState(() {});
          },
        ),
        SwitchListTile(
          title: const Text('Modo estricto 🔒'),
          subtitle: const Text(
              'Desactivado: puedes usar hasta 3 apps durante la sesión y ganas la mitad de monedas.'),
          value: store.strict,
          onChanged: (v) {
            store.p.setBool('strict', v);
            setState(() {});
          },
        ),
        for (final md in [0])
          ListTile(
            title: Text('Apps permitidas al estudiar 📚 (${store.allowedFor(md).length}/3)'),
            subtitle: Text(store.allowedFor(md).isEmpty
                ? 'Toca para elegir (se usan en modo no estricto)'
                : store.allowedFor(md).map((e) => e.substring(e.indexOf('|') + 1)).join(', ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await pickApps(context, md);
              if (mounted) setState(() {});
            },
          ),
        _remTile(3, 'estudiar 📚 · 1.º', ''),
        _remTile(7, 'estudiar 📚 · 2.º', ''),
        _remTile(1, 'dormir 🌙 · 1.º', ' (menos viernes y sábado)'),
        _remTile(5, 'dormir 🌙 · 2.º', ' (menos viernes y sábado)'),
        _remTile(4, 'repasar 🧠', ''),
        _remTile(8, 'registrar ánimo 😊', ''),
      ]),
    );
  }
}

// ======================= FRASES =======================
class PhrasesScreen extends StatefulWidget {
  final Animal animal;
  const PhrasesScreen({super.key, required this.animal});
  @override
  State<PhrasesScreen> createState() => _PhrasesState();
}

class _PhrasesState extends State<PhrasesScreen> {
  List<String> phrases = loadPhrases();
  final ctrl = TextEditingController();

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void _add() {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    setState(() {
      phrases.add(t);
      ctrl.clear();
    });
    savePhrases(phrases);
  }

  void _del(int i) {
    setState(() => phrases.removeAt(i));
    savePhrases(phrases);
  }

  @override
  Widget build(BuildContext context) {
    final scene = effScene(widget.animal);
    final ink = inkFor(widget.animal, scene);
    return Scaffold(
      appBar: AppBar(
          title: const Text('Mis frases 💬'),
          backgroundColor: isMystery(widget.animal) ? const Color(0xFFD1C4E9) : animalColors[widget.animal],
          foregroundColor: ink),
      body: AnimalBackground(
        animal: widget.animal,
        scene: scene,
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: ctrl,
                    maxLength: 80,
                    onSubmitted: (_) => _add(),
                    decoration: InputDecoration(
                        hintText: 'Una frase que te anime…',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide.none)),
                  ),
                ),
                IconButton.filled(onPressed: _add, icon: const Icon(Icons.add)),
              ]),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: phrases.length,
                itemBuilder: (_, i) => Row(children: [
                  Expanded(child: ChatBubble(animal: widget.animal, text: phrases[i])),
                  IconButton(onPressed: () => _del(i), icon: Icon(Icons.close, color: ink)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ======================= SESIÓN =======================
class FocusScreen extends StatefulWidget {
  final Animal animal;
  final int minutes;
  final List<String> phrases;
  final bool strict;
  final int mode; // 0 estudiar, 2 dormir
  final DateTime? resumeEnd; // al recuperar una sesión interrumpida
  const FocusScreen({
    super.key,
    required this.animal,
    required this.minutes,
    required this.phrases,
    required this.mode,
    required this.strict,
    this.resumeEnd,
  });
  @override
  State<FocusScreen> createState() => _FocusState();
}

class _FocusState extends State<FocusScreen> with WidgetsBindingObserver {
  late DateTime endAt = widget.resumeEnd ?? DateTime.now().add(Duration(minutes: widget.minutes));
  late final int total = widget.minutes * 60;
  late int remaining = total;
  late final List<String> phrases = List<String>.from(widget.phrases);
  final List<MapEntry<int, String>> chat = [];
  final Random _rnd = Random();
  DateTime? pauseStart;
  int pausesUsed = 0;
  Timer? _t;
  Timer? _chatT;
  bool done = false;
  bool _closed = false;

  void _close(bool again) {
    if (_closed) return;
    _closed = true;
    Navigator.pop(context, again);
  }
  String? speech; // frase que dice el animal desde la boca
  Timer? _speechT;
  Timer? _mouthT;
  bool talking = false; // boca en movimiento solo unos segundos
  String? emotion; // focus | sad | happy
  Timer? _emoT;
  late bool _geared = widget.mode != 0 || widget.resumeEnd != null; // false: aún sin gafas ni cuaderno

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.mode == 0 && !_geared) {
      // al empezar: se pone las gafas, coge el cuaderno y pone cara de concentración
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!mounted) return;
        setState(() {
          _geared = true;
          emotion = 'focus';
        });
        _emoT?.cancel();
        _emoT = Timer(const Duration(seconds: 5), () {
          if (mounted && emotion == 'focus') setState(() => emotion = null);
        });
      });
    } else if (widget.mode != 2) {
      emotion = 'focus';
      _emoT = Timer(const Duration(seconds: 3), () {
        if (mounted && emotion == 'focus') setState(() => emotion = null);
      });
    }
    // modo flexible: ni "No molestar" ni apagar la pantalla (se pueden ver vídeos en las apps permitidas)
    _ch.invokeMethod('setDnd', _soft ? false : store.blockNotifs);
    _ch.invokeMethod('setBlocking', true);
    _ch.invokeMethod('sessionOn');
    if (!_soft && widget.resumeEnd == null) {
      // apaga la pantalla (en estudio, tras 4 s para que se vea cómo se pone el equipo de estudio)
      if (widget.mode == 0) {
        Future.delayed(const Duration(seconds: 4), () {
          if (mounted && !done) _ch.invokeMethod('lockScreen');
        });
      } else {
        _ch.invokeMethod('lockScreen');
      }
    }
    _scheduleEnd();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    if (widget.mode != 2) {
      _chatT = Timer.periodic(const Duration(seconds: 12), (_) => _say(null, true));
      Future.delayed(const Duration(milliseconds: 2500), () => _say(null, true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t?.cancel();
    _chatT?.cancel();
    _emoT?.cancel();
    _speechT?.cancel();
    _mouthT?.cancel();
    _focusT?.cancel();
    _ch.invokeMethod('cancelEnd');
    _ch.invokeMethod('setBlocking', false);
    _ch.invokeMethod('sessionOff');
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  // Avisa (y vibra) al terminar aunque la pantalla esté apagada
  void _scheduleEnd() {
    // se guarda la sesión: si el sistema reinicia la app (p. ej. al enchufar el cable), se recupera
    store.p.setString(
        'active_session',
        jsonEncode({
          'a': widget.animal.index,
          'm': widget.minutes,
          'mode': widget.mode,
          'strict': widget.strict,
          'end': endAt.millisecondsSinceEpoch,
        }));
    _ch.invokeMethod('scheduleEnd',
        {'at': endAt.millisecondsSinceEpoch, 'v': widget.mode != 2, 'mode': widget.mode});
  }

  int _auto = 0;
  Timer? _focusT;

  // cada 2 frases seguidas: gesto de ánimo y la pantalla se apaga para seguir enfocado
  void _focusOn() {
    if (!mounted || done || pauseStart != null || widget.mode == 2) return;
    setState(() {
      emotion = 'fight';
      speech = '¡Sigue enfocado! 💪';
      talking = true;
    });
    _mouthT?.cancel();
    _mouthT = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => talking = false);
    });
    _focusT?.cancel();
    _focusT = Timer(const Duration(milliseconds: 3200), () {
      if (!mounted) return;
      setState(() {
        emotion = null;
        speech = null;
      });
      if (!done && pauseStart == null && !_soft) _ch.invokeMethod('lockScreen');
    });
  }

  void _say([String? text, bool auto = false]) {
    if (!mounted) return;
    if (auto && (emotion == 'fight' || pauseStart != null)) return;
    if (text == null && phrases.isEmpty) return;
    final msg = text ?? phrases[_rnd.nextInt(phrases.length)];
    setState(() {
      speech = msg;
      talking = true;
    });
    _mouthT?.cancel();
    _mouthT = Timer(Duration(milliseconds: min(6500, 900 + msg.length * 110)), () {
      if (mounted) setState(() => talking = false);
    });
    _speechT?.cancel();
    _speechT = Timer(const Duration(seconds: 8), () {
      if (mounted) setState(() => speech = null);
    });
    if (auto && ++_auto % 2 == 0) {
      Future.delayed(const Duration(seconds: 7), _focusOn);
    }
  }

  Future<void> _addPhrase() async {
    final ctrl = TextEditingController();
    final text = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Nueva frase 💬'),
              content: TextField(
                  controller: ctrl,
                  autofocus: true,
                  maxLength: 80,
                  decoration: const InputDecoration(hintText: 'Escribe algo que te anime…')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
                TextButton(
                    onPressed: () => Navigator.pop(c, ctrl.text.trim()),
                    child: const Text('Guardar')),
              ],
            ));
    if (text == null || text.isEmpty || !mounted) return;
    phrases.add(text);
    savePhrases(phrases);
    _say(text);
  }

  void _tick() {
    if (done) return;
    final now = DateTime.now();
    if (pauseStart != null) {
      if (now.difference(pauseStart!).inSeconds >= pauseMinutes * 60) {
        _resume();
      } else {
        setState(() {});
      }
      return;
    }
    final r = (endAt.difference(now).inMilliseconds / 1000).ceil();
    if (r <= 0) {
      _complete();
    } else {
      setState(() => remaining = r);
    }
  }

  // 3 pausas gratis de 5 min; de la 4.ª a la 6.ª cuestan monedas; después = abandonar
  int get _pauseCost => pausesUsed < maxPauses ? 0 : 10;

  void _pause() {
    if (widget.mode == 2 && pausesUsed >= 1) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('En modo dormir solo hay 1 pausa 😴')));
      return;
    }
    if (pausesUsed >= maxPauses + 3) {
      _abandon();
      return;
    }
    final cost = _pauseCost;
    if (cost > 0) {
      if (store.coins < cost) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Te faltan monedas 🪙')));
        return;
      }
      store.coins = store.coins - cost;
    }
    _ch.invokeMethod('pause', pauseMinutes * 60 * 1000);
    _ch.invokeMethod('cancelEnd');
    setState(() {
      pausesUsed++;
      pauseStart = DateTime.now();
    });
  }

  void _resume() {
    endAt = endAt.add(DateTime.now().difference(pauseStart!)); // la pausa no cuenta
    _scheduleEnd();
    _ch.invokeMethod('setBlocking', true);
    setState(() => pauseStart = null);
  }

  bool get _soft => widget.mode != 2 && !widget.strict;

  Future<void> _complete() async {
    if (done) return;
    done = true;
    store.p.remove('active_session');
    _t?.cancel();
    setState(() {
      remaining = 0;
      pauseStart = null;
    });
    // vibración y aviso al terminar (no depende de la alarma programada)
    _ch.invokeMethod('endBuzz', {'v': widget.mode != 2, 'mode': widget.mode});
    _ch.invokeMethod('cancelEnd');
    try {
      await _ch.invokeMethod('setBlocking', false).timeout(const Duration(seconds: 2));
    } catch (_) {} // un fallo nativo no debe dejar la sesión colgada
    // el tiempo de estudio da monedas y XP (todo el balance está en CareCfg)
    final m = widget.minutes;
    final earned = CareCfg.studyCoins(m, sleep: widget.mode == 2, strict: widget.strict);
    store.coins = store.coins + earned;
    store.addMins(widget.mode, widget.minutes);
    // XP para la evolución
    final xa = store.xpAnimal; // la XP va siempre al animal que está creciendo
    final stBefore = stageNow(xa);
    store.addXp(xa, CareCfg.studyXp(m, sleep: widget.mode == 2, strict: widget.strict));
    final stAfter = stageNow(xa);
    final evo = evolutionMessage(xa, stBefore, stAfter);
    const extra = '';
    if (!mounted || _closed) return;
    setState(() => emotion = 'happy');
    await Future.delayed(const Duration(milliseconds: 3200));
    if (!mounted || _closed) return;
    if (widget.mode == 0) {
      await dailyReward(context);
      if (!mounted) return;
    }
    final again = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(widget.mode == 2 ? '¡Buenos días! ☀️' : '¡Sesión completada! 🎉'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Has ganado $earned 🪙$extra'),
                if (evo != null) Text(evo, textAlign: TextAlign.center),
                if (widget.mode != 2) Text('Hoy ${fmtMin(studyOn(DateTime.now()))} de ${fmtMin(goalMin)} · 🔥 ${streakDays()} días'),
                if (loadPet(widget.animal) != null) ComicBubble(text: petPhrase()),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Descansar')),
                if (widget.mode != 2)
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Otra sesión 🚀')),
              ],
            ));
    if (mounted && !_closed) _close(again == true);
  }

  Widget _banner(String t) => TweenAnimationBuilder<double>(
        key: ValueKey(t),
        tween: Tween<double>(begin: 0.5, end: 1.0),
        duration: const Duration(milliseconds: 500),
        curve: Curves.elasticOut,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
              color: const Color(0xFFFFD43B), borderRadius: BorderRadius.circular(20)),
          child: Text(t,
              style: const TextStyle(color: kInk, fontWeight: FontWeight.w900, fontSize: 16)),
        ),
      );

  // Para abandonar hay que resolver una operación
  Future<void> _abandon() async {
    final msg = phrases.isEmpty
        ? '¿Seguro? Estás muy cerca 🥺'
        : phrases[_rnd.nextInt(phrases.length)];
    var q = '';
    var ans = 0;
    var err = '';
    void newQ() {
      final t = _rnd.nextInt(3);
      final a = 12 + _rnd.nextInt(38), b = 3 + _rnd.nextInt(7), n = 10 + _rnd.nextInt(90);
      if (t == 0) {
        q = '$a × $b + $n';
        ans = a * b + n;
      } else if (t == 1) {
        q = '($a + $n) × $b';
        ans = (a + n) * b;
      } else {
        q = '$a × $b − $n';
        ans = a * b - n;
      }
    }

    newQ();
    final ctrl = TextEditingController();
    final yes = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (c) => StatefulBuilder(
              builder: (c, setS) => AlertDialog(
                title: const Text('¿Abandonar? 🥺'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  ComicBubble(text: msg),
                  const SizedBox(height: 8),
                  const Text('Resuelve para poder salir:'),
                  Text('$q = ?', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                  TextField(
                      controller: ctrl,
                      keyboardType: const TextInputType.numberWithOptions(signed: true),
                      decoration: InputDecoration(
                          hintText: 'Resultado', errorText: err.isEmpty ? null : err)),
                ]),
                actions: [
                  FilledButton(
                      onPressed: () => Navigator.pop(c, false), child: const Text('Seguir 💪')),
                  TextButton(
                      onPressed: () {
                        if (int.tryParse(ctrl.text.trim()) == ans) {
                          Navigator.pop(c, true);
                        } else {
                          setS(() {
                            err = 'Incorrecto, prueba con esta';
                            newQ();
                            ctrl.clear();
                          });
                        }
                      },
                      child: const Text('Abandonar')),
                ],
              ),
            ));
    if (yes == true && mounted) {
      done = true;
      store.p.remove('active_session');
      _t?.cancel();
      setState(() => emotion = 'sad');
      await Future.delayed(const Duration(milliseconds: 2400));
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paused = pauseStart != null;
    final left = (widget.mode == 2 ? 1 : maxPauses) - pausesUsed;
    final scene = widget.mode == 2 ? 2 : effScene(widget.animal);
    final ink = inkFor(widget.animal, scene);
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: AnimalBackground(
          animal: widget.animal,
          scene: scene,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                    SizedBox(
                        width: 250,
                        height: 250,
                        child: CircularProgressIndicator(
                            value: 1 - remaining / total,
                            strokeWidth: 10,
                            strokeCap: StrokeCap.round,
                            color: ink,
                            backgroundColor: Colors.white38)),
                    tinted(widget.animal, FocusAnimal(
                        animal: widget.animal,
                        size: 150,
                        mode: _geared ? widget.mode : -1,
                        acc: store.accIds(widget.animal),
                        scale: animalScale(widget.animal),
                        egg: stageNow(widget.animal) == 0,
                        stage: dressStage(widget.animal),
                        eggProgress: eggProg(widget.animal),
                        emotion: emotion ?? ((talking && widget.mode != 2) ? 'talk' : null))),
                    if (emotion == 'focus' || emotion == 'fight' || emotion == 'happy')
                      Positioned(
                          top: 0,
                          child: _banner(emotion == 'happy' ? '¡Lo lograste! 👏' : 'FOCUS ON ⚡')),
                    if (speech != null && emotion == null && widget.mode != 2)
                      Positioned(
                          bottom: 127,
                          left: 85,
                          width: 170,
                          child: MouthBubble(text: speech!, tipDx: 50, tipDy: 63, baseX: 98)),
                  ]),
                  const SizedBox(height: 12),
                  Text(_fmt(remaining),
                      style: TextStyle(fontSize: 52, fontWeight: FontWeight.w800, color: ink)),
                  Text(
                      paused
                          ? 'Pausa: ${_fmt(pauseMinutes * 60 - DateTime.now().difference(pauseStart!).inSeconds)}'
                          : ['Estudiando 📚', 'Estudiando 📚', 'Durmiendo 😴 Buenas noches'][widget.mode],
                      style: TextStyle(fontSize: 16, color: ink)),
                  const SizedBox(height: 12),
                  const SizedBox(height: 12),
                  if (!widget.strict && store.allowedFor(widget.mode).isNotEmpty)
                    Wrap(spacing: 6, children: [
                      for (final e in store.allowedFor(widget.mode))
                        ActionChip(
                            label: Text('📱 ${e.substring(e.indexOf('|') + 1)}'),
                            onPressed: () =>
                                _ch.invokeMethod('launchApp', e.substring(0, e.indexOf('|')))),
                    ]),
                  // salida garantizada al llegar a cero
                  if (done && remaining == 0)
                    FilledButton(
                        onPressed: () => _close(false),
                        child: Text(widget.mode == 2 ? 'Terminar sueño ☀️' : 'Terminar sesión')),
                  if (!done) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    FilledButton.tonal(
                        onPressed: paused ? _resume : _pause,
                        child: Text(paused
                            ? 'Reanudar'
                            : (left > 0
                                ? (widget.mode == 2 ? 'Pausar 5 min (1 sola vez)' : 'Pausar 5 min ($left gratis)')
                                : (widget.mode == 2
                                    ? 'Sin más pausas'
                                    : (pausesUsed < maxPauses + 3 ? 'Pausar 5 min (10 🪙)' : 'Pausar = abandonar'))))),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                        onPressed: _addPhrase, icon: const Icon(Icons.chat_bubble_outline)),
                  ]),
                  if (!done) TextButton(
                      onPressed: _abandon,
                      child: Text('Abandonar', style: TextStyle(color: ink))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
