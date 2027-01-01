import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'animal_background.dart';
import 'care_core.dart';
import 'data.dart';
import 'focus_animal.dart';
import 'game.dart';
import 'minigames.dart';
import 'pets.dart';
import 'shop.dart';
import 'sprites.dart';
import 'widgets.dart';

// ======================= ALMACENAMIENTO SEGURO (con respaldo en memoria) =======================
class _PrefsIo implements CareStorage {
  final Map<String, String> _mem = {};
  @override
  String? read(String key) {
    try {
      final v = store.p.getString(key);
      if (v != null) return v;
    } catch (e) {
      // almacenamiento bloqueado: se usa la memoria
    }
    return _mem[key];
  }

  @override
  void write(String key, String value) {
    _mem[key] = value;
    try {
      store.p.setString(key, value);
    } catch (e) {
      // almacenamiento lleno o bloqueado: la partida sigue en memoria
    }
  }
}

final _io = _PrefsIo();

/// Estado de cuidados de un animal ya puesto al día (también el tiempo con la app cerrada).
class Care {
  final Animal a;
  late final CareStore _db = CareStore(_io, 'care_${a.name}');
  late final CareState s = _db.load(DateTime.now().millisecondsSinceEpoch);
  int _lastSave = 0;
  Care._(this.a);

  static final Map<Animal, Care> _m = {};

  static Care peek(Animal a) => _m.putIfAbsent(a, () => Care._(a));

  static Care of(Animal a) {
    final c = _m.putIfAbsent(a, () => Care._(a));
    c.sync();
    return c;
  }

  void sync() {
    final now = DateTime.now().millisecondsSinceEpoch;
    // solo el animal que está creciendo (y ya nacido) tiene necesidades; los demás quedan congelados
    final sim = store.simulated(a);
    // un animal congelado no acumula tiempo: al empezar a tener necesidades su reloj parte de ahora
    if (sim && !s.wasSim) s.lastUpdatedAt = now;
    s.wasSim = sim;
    SimulationEngine.catchUp(s, now, simulate: sim);
    if (s.dead) _die(now);
    if (now - _lastSave > 15000) save();
  }

  // todas las barras a cero más de 72 h: el animal muere y vuelve a empezar desde el huevo
  void _die(int now) {
    store.p.setString('death_notice', animalLabels[a] ?? '');
    store.p.setInt('xp_${a.name}', 0);
    s.reset(now);
    save();
  }

  void save() {
    _lastSave = DateTime.now().millisecondsSinceEpoch;
    _db.save(s);
    syncCareAlerts(); // reprograma los avisos de «barra a 0»
  }
}

const _careCh = MethodChannel('focuspet/blocker');
int _lastAlertSync = 0;
const _statNames = {'hunger': 'Hambre', 'hygiene': 'Higiene', 'energy': 'Energía', 'health': 'Salud', 'happiness': 'Felicidad'};

/// Programa un aviso del sistema para el momento exacto en que cada barra llegaría a 0 (solo a 0, nunca antes).
Future<void> syncCareAlerts() async {
  final now = DateTime.now().millisecondsSinceEpoch;
  if (now - _lastAlertSync < 20000) return;
  _lastAlertSync = now;
  final list = <Map<String, Object>>[];
  for (final a in Animal.values) {
    if (!store.simulated(a)) continue;
    SimulationEngine.zeroEta(Care.peek(a).s).forEach((k, secs) {
      if (secs > 14 * 86400) return;
      list.add({
        'at': now + (secs * 1000).round(),
        'text': '${animalTitle(a)}: ${_statNames[k]} a 0. Si no lo atiendes, puede desaparecer y volver a ser un huevo.',
      });
    });
  }
  try {
    await _careCh.invokeMethod('scheduleCareAlerts', jsonEncode(list));
  } catch (e) {
    // sin canal nativo: solo avisos dentro de la app
  }
}

/// Barras que acaban de llegar a 0 (cada caída a 0 se avisa una sola vez).
List<String> takeCareAlerts() {
  final out = <String>[];
  for (final a in Animal.values) {
    if (!store.simulated(a)) continue;
    final c = Care.peek(a);
    for (final k in c.s.newZeros) {
      out.add('${animalTitle(a)}: ${_statNames[k]} ha llegado a 0');
    }
    if (c.s.newZeros.isNotEmpty) {
      c.s.newZeros = [];
      c.save();
    }
  }
  return out;
}

Future<void> showCareAlert(BuildContext context, List<String> al) => showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
          title: const Text('⚠️ Atención'),
          content: Text('${al.join('\n')}\n\nSi no lo atiendes, tu animal puede desaparecer y volver a ser un huevo.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vale'))],
        ));

Widget tinted(Animal a, Widget child) => child; // el animal ya no cambia de color

class _P {
  final String e;
  final double x, y, vx, vy;
  final int t0;
  _P(this.e, this.x, this.y, this.vx, this.vy, this.t0);
}

// ======================= PANTALLA DE CUIDADOS: 4 SALAS =======================
class CareScreen extends StatefulWidget {
  final Animal animal;
  final bool shared; // casa compartida (los 4 animales adultos)
  const CareScreen({super.key, required this.animal, this.shared = false});
  @override
  State<CareScreen> createState() => _CareState();
}

class _CareState extends State<CareScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  late Animal _cur = widget.animal;
  bool _all = true, _alertOpen = false;
  Animal get a => _cur;
  late Care c;
  Timer? _t, _emoT;
  late final AnimationController _fx =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  final List<_P> fx = [];
  final _rnd = Random();
  int room = 0;
  String? emo;
  Offset? sponge;
  Size _ss = const Size(300, 400);

  bool get _egg => stageNow(a) == 0;
  int get _level => CareCfg.levelOf(store.xp(a));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (store.p.getBool('care_init') != true) {
      store.p.setBool('care_init', true);
      CareCfg.starterInventory.forEach((id, n) => store.setInv(id, store.inv(id) + n));
    }
    c = Care.of(a);
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => c = Care.of(a));
      for (final x in Animal.values) {
        if (x != a && store.simulated(x)) Care.of(x); // pone al día a los demás animales de la casa
      }
      final al = takeCareAlerts();
      if (al.isNotEmpty && !_alertOpen) {
        _alertOpen = true;
        showCareAlert(context, al).then((_) => _alertOpen = false);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t?.cancel();
    _emoT?.cancel();
    _fx.dispose();
    c.save();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => c = Care.of(a));
    }
  }

  void _msg(String t) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t), duration: const Duration(seconds: 2)));

  void _emo(String e, [int ms = 1500]) {
    _emoT?.cancel();
    setState(() => emo = e);
    _emoT = Timer(Duration(milliseconds: ms), () {
      if (mounted) setState(() => emo = null);
    });
  }

  void _burst(String e, Offset o, int n) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (int i = 0; i < n; i++) {
      fx.add(_P(e, o.dx + _rnd.nextDouble() * 40 - 20, o.dy + _rnd.nextDouble() * 20 - 10,
          _rnd.nextDouble() * 40 - 20, -50 - _rnd.nextDouble() * 50, now));
    }
  }

  void _gain(int xp) {
    if (xp <= 0) return;
    final before = store.xp(a);
    store.addXp(a, xp);
    final after = store.xp(a);
    final lb = CareCfg.levelOf(before), la = CareCfg.levelOf(after);
    final sb = CareCfg.stageOfXp(before), sa = CareCfg.stageOfXp(after);
    final evo = evolutionMessage(a, sb, sa);
    if (evo != null) {
      _burst(sa == 3 ? '🎉' : '✨', Offset(_ss.width / 2, _ss.height * 0.4), 8);
      if (sa == 3) {
        showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
                  title: const Text('¡Enhorabuena! 🎉'),
                  content: Text(evo),
                  actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vale'))],
                )).then((_) {
          if (mounted) Navigator.pop(context); // ya es adulto: deja de necesitar cuidados
        });
      } else {
        _msg(evo);
      }
    } else if (la > lb) {
      _burst('⭐', Offset(_ss.width / 2, _ss.height * 0.4), 8);
      _msg('⬆️ ¡Nivel $la!');
    }
  }

  // ---------- acciones ----------
  void _pet(Offset at) {
    if (_egg) return;
    var xp = SimulationEngine.pet(c.s, DateTime.now().millisecondsSinceEpoch);
    if (xp == 0) return; // enfriamiento
    xp = min(xp, max(0, CareCfg.petXpDailyCap - _petXpToday())); // tope diario de XP por caricias
    if (xp > 0) {
      if (store.p.getString('pet_day') != _today) {
        store.p.setString('pet_day', _today);
        store.p.setInt('pet_xp', 0);
      }
      store.p.setInt('pet_xp', (store.p.getInt('pet_xp') ?? 0) + xp);
    }
    c.save();
    _gain(xp);
    _burst('💗', at, 5);
    _emo('happy');
  }

  // en la casa compartida se puede atender a los 4 a la vez (consume una unidad por animal)
  List<Animal> get _targets => (widget.shared && _all) ? [for (final x in store.order) if (stageNow(x) > 0) x] : [a];

  void _useItem(CareItem it, Offset at) {
    if (_egg) return;
    if (_level < it.minLevel) {
      _msg('🔒 Se desbloquea en el nivel ${it.minLevel}');
      return;
    }
    final ts = _targets;
    final n = store.inv(it.id);
    if (n < ts.length) {
      _msg(n < 1 ? 'No te queda 🛒' : 'Necesitas ${ts.length} unidades (tienes $n)');
      return;
    }
    store.setInv(it.id, n - ts.length);
    var xp = 0;
    for (final t in ts) {
      final ct = Care.of(t);
      xp += SimulationEngine.useItem(ct.s, it);
      ct.save();
    }
    c = Care.of(a);
    _gain(xp);
    _burst(it.emoji, at, 3);
    if (it.happiness > 0) _burst('💗', at, 3);
    if (it.health > 0 || it.energy > 0) _burst('✨', at, 4);
    _emo('happy');
  }

  // ---------- limpieza por arrastre ----------
  Offset? _lastP;
  final List<Offset> _stroke = [];
  int _flashUntil = 0;
  Offset? _brush; // cepillo dorado bajo el dedo al acariciar

  void _cleanPoop(int slot, Offset at) {
    final xp = SimulationEngine.cleanPoop(c.s, slot);
    if (xp == 0) return;
    _burst('✨', at, 3);
    _gain(xp);
  }

  void _afterClean() {
    SimulationEngine.syncHygiene(c.s); // la higiene se recalcula según las caquitas que quedan
    c.save();
    if (c.s.poops.isEmpty) {
      _burst('✨', Offset(_ss.width / 2, _ss.height * 0.55), 6);
      _emo('happy');
    }
  }

  void _dragStart(Offset p) {
    _lastP = p;
    _stroke
      ..clear()
      ..add(p);
    if (room != 1 && !_egg) setState(() => _brush = p);
  }

  void _dragMove(Offset p, Rect rect, Size sz) {
    if (_egg) return;
    if (room != 1) {
      setState(() => _brush = p);
      if (rect.contains(p)) _pet(p);
      return;
    }
    final from = _lastP ?? p;
    final dist = (p - from).distance;
    // se comprueba todo el tramo entre la posición anterior y la actual, no solo el punto final
    final steps = max(1, (dist / (CareCfg.toolRadius * 0.4)).ceil());
    final slots = _stains(sz.width, sz.height);
    var creature = 0.0, cleaned = false;
    for (int i = 1; i <= steps; i++) {
      final q = Offset.lerp(from, p, i / steps)!;
      _stroke.add(q);
      if (rect.contains(q)) creature += dist / steps;
      for (final slot in List<int>.from(c.s.poops)) {
        if ((slots[slot] - q).distance <= CareCfg.toolRadius) {
          _cleanPoop(slot, slots[slot]);
          cleaned = true;
        }
      }
    }
    _lastP = p;
    if (creature > 0) {
      SimulationEngine.rub(c.s, creature);
      if (_rnd.nextInt(3) == 0) _burst('🫧', p, 1);
    }
    if (cleaned) _afterClean();
    setState(() => sponge = p);
  }

  // al soltar: se remata lo que quedó rozado y se señala lo que falta
  void _dragEnd(Size sz) {
    if (_brush != null) setState(() => _brush = null);
    if (room == 1 && !_egg) {
      final slots = _stains(sz.width, sz.height);
      var cleaned = false;
      for (final slot in List<int>.from(c.s.poops)) {
        if (_stroke.any((q) => (slots[slot] - q).distance <= CareCfg.toolRadius * 1.25)) {
          _cleanPoop(slot, slots[slot]);
          cleaned = true;
        }
      }
      if (cleaned) _afterClean();
      if (c.s.poops.isNotEmpty) {
        _flashUntil = DateTime.now().millisecondsSinceEpoch + 1600;
        _msg('Quedan ${c.s.poops.length} 💩 por limpiar');
      }
    }
    _lastP = null;
    _stroke.clear();
    c.save();
    setState(() => sponge = null);
  }

  List<Offset> _stains(double w, double h) => [
        Offset(w * .18, h * .88),
        Offset(w * .80, h * .90),
        Offset(w * .36, h * .93),
        Offset(w * .64, h * .86),
        Offset(w * .50, h * .95),
      ];

  // ---------- minijuegos ----------
  void _games() {
    final why = _egg ? '🥚 Aún es un huevo' : SimulationEngine.minigameBlocker(c.s);
    if (why != null) {
      _msg(why);
      return;
    }
    showModalBottomSheet(
        context: context,
        builder: (ctx) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                ListTile(
                    leading: const Text('🍎', style: TextStyle(fontSize: 28)),
                    title: const Text('Recolección'),
                    subtitle: const Text('Atrapa frutas y esquiva lo dañino (3 vidas)'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _game = 'fruit';
                      _playTimed((s) => FruitGameScreen(animal: a, seconds: s));
                    }),
                ListTile(
                    leading: const Text('🧩', style: TextStyle(fontSize: 28)),
                    title: const Text('Encajar piezas'),
                    subtitle: const Text('Completa líneas y no llegues al techo'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _game = 'tetris';
                      _playTimed((s) => TetrisGameScreen(animal: a, seconds: s));
                    }),
                ListTile(
                    leading: const Text('☁️', style: TextStyle(fontSize: 28)),
                    title: const Text('Saltar nubes'),
                    subtitle: const Text('Sube de nube en nube sin caer'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _game = 'jump';
                      _playTimed((s) => JumpGameScreen(animal: a, seconds: s));
                    }),
                ListTile(
                    leading: const Text('🏃', style: TextStyle(fontSize: 28)),
                    title: const Text('Salto cronometrado'),
                    subtitle: const Text('Corre y salta obstáculos'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _playRun();
                    }),
              ]),
            ));
  }

// el tiempo de juego se paga con monedas (como en el minijuego de correr)
  Future<void> _playTimed(Widget Function(int secs) build) async {
    final secs = await buyPlayTime(context);
    if (secs == null || !mounted) return;
    setState(() {});
    await _playScreen(build(secs));
  }

  Future<void> _playScreen(Widget screen) async {
    final score = await Navigator.push<int>(context, MaterialPageRoute(builder: (_) => screen));
    if (!mounted || score == null) return;
    _reward(score);
  }

  String _game = 'run'; // minijuego en curso, para su récord

  Future<void> _playRun() async {
    _game = 'run';
    store.p.setInt('lastrun', 0);
    await Navigator.push(context, MaterialPageRoute(builder: (_) => GameScreen(animal: a)));
    if (!mounted) return;
    final r = store.p.getInt('lastrun') ?? 0;
    store.p.setInt('lastrun', 0);
    if (r > 0) _reward(r);
  }

  String get _today {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  int _petXpToday() => store.p.getString('pet_day') == _today ? (store.p.getInt('pet_xp') ?? 0) : 0;

  void _reward(int score) {
    final r = CareCfg.reward(score, 0);
    for (final t in _targets) {
      final ct = Care.of(t);
      SimulationEngine.applyGameResult(ct.s);
      ct.save();
    }
    c = Care.of(a);
    // récord por minijuego: la primera partida lo fija; superarlo da XP extra
    final key = 'rec_$_game';
    final old = store.p.getInt(key) ?? 0;
    if (score > old) store.p.setInt(key, score);
    final beaten = old > 0 && score > old;
    final xp = r.xp + (beaten ? CareCfg.recordXp : 0);
    _gain(xp);
    setState(() {});
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('¡Bien jugado! 🎉'),
              content: Text('$score puntos · récord ${max(score, old)}\n'
                  '${beaten ? '🏆 ¡Nuevo récord! +${CareCfg.recordXp} XP\n' : ''}'
                  '+$xp ⭐ XP\n'
                  '+${CareCfg.gameHappiness.round()} 😊   ${CareCfg.gameEnergy.round()} ⚡'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
                FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _shop();
                    },
                    child: const Text('🛒 Tienda')),
              ],
            ));
  }

  void _shop() {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => StatefulBuilder(
              builder: (ctx, setS) => SafeArea(
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text('Tienda 🛒   🪙 ${store.coins}   ·   Nv $_level',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                    for (final it in CareCfg.items)
                      ListTile(
                        dense: true,
                        leading: Text(it.emoji, style: const TextStyle(fontSize: 26)),
                        title: Text(it.name),
                        subtitle: Text(_effects(it) + ' · tienes ${store.inv(it.id)}'),
                        trailing: FilledButton.tonal(
                            onPressed: _level < it.minLevel
                                ? null
                                : () => _askQty(it, () {
                                      setS(() {});
                                      setState(() {});
                                    }),
                            child: Text(_level < it.minLevel ? '🔒 Nv ${it.minLevel}' : '🪙 ${it.price} ▾')),
                      ),
                    const Divider(),
                    TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          Navigator.push(context, MaterialPageRoute(builder: (_) => ShopScreen(animal: a)))
                              .then((_) {
                            if (mounted) setState(() {});
                          });
                        },
                        child: const Text('🎩 Sombreros, ropa y fondos')),
                    const SizedBox(height: 8),
                  ]),
                ),
              ),
            ));
  }

  String _effects(CareItem it) {
    final p = <String>[];
    if (it.hunger > 0) p.add('🍽️+${it.hunger.round()}');
    if (it.happiness > 0) p.add('😊+${it.happiness.round()}');
    if (it.health > 0) p.add('❤️+${it.health.round()}');
    if (it.energy > 0) p.add('⚡+${it.energy.round()}');
    return p.join(' ');
  }

  // ---------- interfaz ----------
  String _dot(Animal x) {
    final s = Care.of(x).s;
    final m = [s.hunger, s.hygiene, s.energy, s.health, s.happiness].reduce(min);
    return m <= 0.001 ? '🔴' : (m < CareCfg.criticalBelow ? '🟡' : '🟢');
  }

  // casa compartida: elegir animal o atender a todos a la vez
  Widget _strip(Color ink) => SizedBox(
      height: 46,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
        for (final x in store.order)
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ChoiceChip(
                  label: Row(mainAxisSize: MainAxisSize.min, children: [
                    isMystery(x) ? const Text('🥚') : AnimalIcon(x, 20),
                    const SizedBox(width: 4),
                    Text(_dot(x)),
                  ]),
                  selected: !_all && x == a,
                  onSelected: (_) => setState(() {
                        _cur = x;
                        _all = false;
                        c = Care.of(x);
                      }))),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: ChoiceChip(
                label: const Text('👥 Todos'), selected: _all, onSelected: (_) => setState(() => _all = true))),
      ]));

  Widget _bar(String e, String name, double v) {
    final col = v > 50
        ? const Color(0xFF4CAF50)
        : (v >= CareCfg.criticalBelow ? const Color(0xFFFFC107) : const Color(0xFFE53935));
    return Expanded(
      child: Semantics(
        label: '$name ${v.round()} por ciento',
        child: Column(children: [
          Text(v < CareCfg.criticalBelow ? '$e⚠️' : e, style: const TextStyle(fontSize: 16)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: v / 100),
                duration: const Duration(milliseconds: 500),
                builder: (_, t, __) =>
                    LinearProgressIndicator(value: t, minHeight: 8, color: col, backgroundColor: Colors.white38),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _hud(Color ink) {
    final xp = store.xp(a);
    final lv = CareCfg.levelOf(xp), into = CareCfg.xpIntoLevel(xp), need = CareCfg.xpNeeded(lv);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Column(children: [
        Row(children: [
          IconButton(
              tooltip: 'Volver',
              onPressed: () => Navigator.pop(context),
              icon: const Text('⬅️', style: TextStyle(fontSize: 22))),
          Text('🪙 ${store.coins}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
          const Spacer(),
          IconButton(
              tooltip: 'Minijuegos',
              onPressed: _games,
              icon: const Text('🎮', style: TextStyle(fontSize: 24))),
          IconButton(
              tooltip: 'Tienda',
              onPressed: _shop,
              icon: const Text('🛒', style: TextStyle(fontSize: 24))),
        ]),
        Row(children: [
          _bar('🍽️', 'Hambre', c.s.hunger),
          _bar('🛁', 'Higiene', c.s.hygiene),
          _bar('⚡', 'Energía', c.s.energy),
          _bar('❤️', 'Salud', c.s.health),
          _bar('😊', 'Felicidad', c.s.happiness),
        ]),
        Semantics(
          label: 'Nivel $lv, $into de $need de experiencia',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
            child: Row(children: [
              Text('Nv $lv · ${stageNames[stageNow(a)]}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ink)),
              const SizedBox(width: 8),
              Expanded(
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                          value: into / need, minHeight: 8, color: ink, backgroundColor: Colors.white38))),
              const SizedBox(width: 8),
              Text('$into/$need ⭐', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ink)),
            ]),
          ),
        ),
      ]),
    );
  }

  Color get _roomTint =>
      const [Color(0x22FFB74D), Color(0x2264B5F6), Color(0x33A5D6A7), Color(0x228E7CC3)][room];

  Widget _stage(Color ink) => LayoutBuilder(builder: (ctx, cons) {
        final w = cons.maxWidth, h = cons.maxHeight;
        final sz = Size(w, h);
        _ss = sz;
        final s = min(w, h) * 0.5;
        final cen = Offset(w / 2, h * 0.56);
        final box = s * 1.4;
        final rect = Rect.fromCenter(center: cen, width: s * 0.95, height: s * 0.95);
        final egg = _egg;
        final st = c.s;
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final tier = SimulationEngine.dirtTier(st, nowMs);
        final sad = st.critical || st.hunger < CareCfg.criticalBelow || st.hygiene < CareCfg.criticalBelow ||
            st.energy < CareCfg.criticalBelow || tier >= 2;
        final creature = tinted(
            a,
            FocusAnimal(
                animal: a,
                size: s,
                mode: st.lightOn ? -1 : 2,
                acc: store.accIds(a),
                scale: animalScale(a),
                egg: egg,
                stage: dressStage(a),
                dirt: tier,
                eggProgress: eggProg(a),
                emotion: emo ?? (sad && st.lightOn ? 'sad' : null)));
        final sp = sponge ?? Offset(w * .5, h * .80);
        return Stack(children: [
          Positioned.fill(
              child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) {
                    if (!egg && room != 1 && rect.contains(d.localPosition)) _pet(d.localPosition);
                  },
                  onPanStart: (d) => _dragStart(d.localPosition),
                  onPanUpdate: (d) => _dragMove(d.localPosition, rect, sz),
                  onPanEnd: (_) => _dragEnd(sz),
                  onPanCancel: () => _dragEnd(sz),
                  child: ColoredBox(color: _roomTint))),
          for (final slot in st.poops)
            Positioned(
                left: _stains(w, h)[slot].dx - 22,
                top: _stains(w, h)[slot].dy - 40,
                width: 44,
                height: 44,
                child: IgnorePointer(
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: nowMs < _flashUntil && (nowMs ~/ 250) % 2 == 0
                                ? Border.all(color: const Color(0xFFE53935), width: 3)
                                : null),
                        child: Image.memory(sprite('poop'), fit: BoxFit.contain, gaplessPlayback: true)))),
          Positioned(
              left: cen.dx - box / 2,
              top: cen.dy - box / 2,
              width: box,
              height: box,
              child: IgnorePointer(child: creature)),
          if (!egg && (st.critical || st.health < 30))
            Positioned(
                left: cen.dx - 14,
                top: cen.dy - s * 0.62,
                child: const IgnorePointer(child: Text('🤒', style: TextStyle(fontSize: 28)))),
          if (room == 0 && !egg)
            Positioned.fromRect(
                rect: rect.inflate(18),
                child: DragTarget<String>(
                  onWillAcceptWithDetails: (_) => true,
                  onAcceptWithDetails: (d) => _useItem(CareCfg.item(d.data), rect.center),
                  builder: (_, cand, __) => cand.isEmpty
                      ? const SizedBox.expand()
                      : Container(
                          decoration: BoxDecoration(
                              border: Border.all(color: Colors.white70, width: 3),
                              borderRadius: BorderRadius.circular(24))),
                )),
          if (room == 1 && !egg)
            Positioned(
                left: sp.dx - 20,
                top: sp.dy - 20,
                child: const IgnorePointer(child: Text('🧽', style: TextStyle(fontSize: 40)))),
          Positioned.fill(
              child: IgnorePointer(
                  child: AnimatedBuilder(
                      animation: _fx,
                      builder: (_, __) {
                        final now = DateTime.now().millisecondsSinceEpoch;
                        fx.removeWhere((p) => now - p.t0 > 1400);
                        final nf = SimulationEngine.flies(st, now);
                        final fl = _stains(w, h);
                        final targets = st.poops.isEmpty ? [cen] : [for (final sl in st.poops) fl[sl].translate(0, -20)];
                        return Stack(children: [
                          for (int i = 0; i < nf; i++)
                            Positioned(
                                left: targets[i % targets.length].dx + cos(now / 700.0 * (1 + 0.15 * i) + i * 2.1) * (28 + 8 * sin(now / 900.0 + i)) - 14,
                                top: targets[i % targets.length].dy + sin(now / 520.0 * (1 + 0.15 * i) + i * 2.1) * 18 - 12,
                                child: Image.memory(sprite('fly${(now ~/ 140 + i) % 3}'), width: 28, gaplessPlayback: true)),
                          for (final p in fx)
                            Positioned(
                                left: p.x + p.vx * (now - p.t0) / 1000,
                                top: p.y + p.vy * (now - p.t0) / 1000,
                                child: Opacity(
                                    opacity: (1 - (now - p.t0) / 1400).clamp(0.0, 1.0).toDouble(),
                                    child: Text(p.e, style: const TextStyle(fontSize: 22)))),
                        ]);
                      }))),
          // luz apagada: transición a ambiente nocturno
          Positioned.fill(
              child: IgnorePointer(
                  child: AnimatedOpacity(
                      opacity: st.lightOn ? 0.0 : 0.6,
                      duration: const Duration(milliseconds: 400),
                      child: const ColoredBox(color: Color(0xFF050818))))),
          if (egg)
            Positioned(
                left: 16,
                right: 16,
                bottom: 8,
                child: IgnorePointer(
                    child: Text(
                        '🥚 Aún es un huevo: completa sesiones de estudio para incubarlo (${store.xp(a)}/${CareCfg.hatchXp} XP)',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: ink, fontWeight: FontWeight.w700)))),
          if (_brush != null && room != 1)
            Positioned(
                left: _brush!.dx - 55,
                top: _brush!.dy - 165, // por encima del dedo, para que no lo tape
                child: IgnorePointer(
                    child: Image.memory(sprite('brush'), width: 160, gaplessPlayback: true))),
        ]);
      });

  // compra de varias unidades de una vez
  void _buy(CareItem it, int n) {
    final cost = CareCfg.bulkPrice(it.price, n);
    if (store.coins < cost) {
      _msg('Te faltan monedas 🪙 ($cost)');
      return;
    }
    store.coins = store.coins - cost;
    store.setInv(it.id, store.inv(it.id) + n);
    setState(() {});
    _msg('Comprado ${it.emoji} ×$n  −$cost 🪙');
  }

  void _askQty(CareItem it, [VoidCallback? done]) {
    if (_level < it.minLevel) {
      _msg('🔒 Se desbloquea en el nivel ${it.minLevel}');
      return;
    }
    showModalBottomSheet(
        context: context,
        builder: (ctx) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('${it.emoji} ${it.name} · tienes ${store.inv(it.id)}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                for (final n in const [1, 3, 5, 10])
                  ListTile(
                      dense: true,
                      title: Text(n < 3 ? '×$n' : '×$n  (−${(CareCfg.bulkDiscount(n) * 100).round()} %)'),
                      trailing: Text('🪙 ${CareCfg.bulkPrice(it.price, n)}'),
                      enabled: store.coins >= CareCfg.bulkPrice(it.price, n),
                      onTap: () {
                        Navigator.pop(ctx);
                        _buy(it, n);
                        done?.call();
                      }),
              ]),
            ));
  }

  void _quickBuy(CareItem it) => _askQty(it);

  Widget _food(CareItem it) {
    final n = store.inv(it.id);
    final locked = _level < it.minLevel;
    final item = Container(
        width: 84,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(color: Colors.white70, borderRadius: BorderRadius.circular(16)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(locked ? '🔒' : it.emoji, style: const TextStyle(fontSize: 30)),
          Text(locked ? 'Nv ${it.minLevel}' : (n < 1 ? '🪙 ${it.price}\ncomprar' : '${_effects(it)} x$n'),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: kInk)),
        ]));
    if (locked) return Opacity(opacity: 0.45, child: item);
    if (n < 1) return GestureDetector(onTap: () => _quickBuy(it), child: Opacity(opacity: 0.8, child: item));
    return Semantics(
      label: '${it.name}, arrastra hasta la boca',
      child: Draggable<String>(
          data: it.id,
          feedback: Material(color: Colors.transparent, child: Text(it.emoji, style: const TextStyle(fontSize: 52))),
          childWhenDragging: Opacity(opacity: 0.3, child: item),
          child: item),
    );
  }

  Widget _potionBtn(CareItem it) => FilledButton.tonal(
      onPressed: () => store.inv(it.id) < 1
          ? _quickBuy(it)
          : _useItem(it, Offset(_ss.width / 2, _ss.height * 0.5)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(it.emoji, style: const TextStyle(fontSize: 26)),
        Text(store.inv(it.id) < 1 ? '🪙 ${it.price} comprar' : '${_effects(it)} · x${store.inv(it.id)}',
            style: const TextStyle(fontSize: 11)),
      ]));

  Widget _tray(Color ink) {
    final hint = const [
      'Arrastra la comida hasta la boca',
      'Pasa la esponja por las caquitas 💩 y por tu animal',
      'Dale una poción para curarlo',
      'Apaga la luz para que duerma y recupere energía',
    ][room];
    Widget body;
    switch (room) {
      case 0:
        body = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              for (final it in CareCfg.items.where((i) => i.kind == 'food'))
                Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: _food(it)),
            ]));
        break;
      case 2:
        body = Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final it in CareCfg.items.where((i) => i.kind == 'potion'))
            Padding(padding: const EdgeInsets.symmetric(horizontal: 7), child: _potionBtn(it)),
        ]);
        break;
      case 3:
        body = Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(c.s.lightOn ? '💡' : '🌙', style: const TextStyle(fontSize: 30)),
          Semantics(
            label: 'Interruptor de luz',
            child: Switch(
                value: c.s.lightOn,
                onChanged: (v) {
                  for (final t in _targets) {
                    final ct = Care.of(t);
                    ct.s.lightOn = v;
                    ct.save();
                  }
                  setState(() => c = Care.of(a));
                }),
          ),
          Text(c.s.lightOn ? 'Luz encendida' : 'Luz apagada',
              style: TextStyle(color: ink, fontWeight: FontWeight.w700)),
        ]);
        break;
      default:
        body = const SizedBox(height: 4);
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(hint + (widget.shared && _all ? ' · se aplica a los 4' : ''), style: TextStyle(fontSize: 12, color: ink)),
      const SizedBox(height: 4),
      body,
      const SizedBox(height: 6),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final scene = effScene(a);
    final ink = inkFor(a, scene);
    return Scaffold(
      body: AnimalBackground(
        animal: a,
        scene: scene,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            _hud(ink),
            if (widget.shared) _strip(ink),
            Expanded(child: _stage(ink)),
            if (!_egg) _tray(ink),
          ]),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: room,
        onDestinationSelected: (i) => setState(() {
          room = i;
          sponge = null;
        }),
        destinations: const [
          NavigationDestination(icon: Text('🍽️', style: TextStyle(fontSize: 22)), label: 'Comedor'),
          NavigationDestination(icon: Text('🛁', style: TextStyle(fontSize: 22)), label: 'Baño'),
          NavigationDestination(icon: Text('💊', style: TextStyle(fontSize: 22)), label: 'Enfermería'),
          NavigationDestination(icon: Text('🛏️', style: TextStyle(fontSize: 22)), label: 'Dormitorio'),
        ],
      ),
    );
  }
}

// ======================= MINIJUEGO 1: RECOLECCIÓN CON RIESGO =======================
class _Fall {
  double x, y;
  final bool bad;
  final String e;
  _Fall(this.x, this.y, this.bad, this.e);
}

enum _GS { playing, paused, over }

class FruitGameScreen extends StatefulWidget {
  final Animal animal;
  final int seconds; // tiempo de juego comprado con monedas
  const FruitGameScreen({super.key, required this.animal, this.seconds = 60});
  @override
  State<FruitGameScreen> createState() => _FruitState();
}

class _FruitState extends State<FruitGameScreen> with SingleTickerProviderStateMixin {
  Animal get a => widget.animal;
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  final _r = Random();
  final List<_Fall> items = [];
  double px = 0.5, _w = 300, _h = 600, _spawn = 0.5;
  int _last = DateTime.now().millisecondsSinceEpoch;
  int score = 0, lives = CareCfg.fruitLives;
  double timeLeft = 0, _inv = 0;
  int bank = 0; // puntos de rondas anteriores
  String endReason = '';
  int _combo = 0; // frutas seguidas sin fallar
  _GS gs = _GS.playing;

  static const _fruits = ['🍎', '🍌', '🍇', '🍓', '🍒'];
  static const _bads = ['💣', '🧪', '☠️'];

  @override
  void initState() {
    super.initState();
    timeLeft = widget.seconds.toDouble();
    _ctrl.addListener(_frame);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_frame);
    _ctrl.dispose();
    super.dispose();
  }

  void _restart() {
    bank += score;
    items.clear();
    score = 0;
    lives = CareCfg.fruitLives;
    _inv = 0;
    _combo = 0;
    endReason = '';
    _spawn = 0.5;
    px = 0.5;
    _last = DateTime.now().millisecondsSinceEpoch;
    gs = _GS.playing;
    setState(() {});
  }

  void _pause(bool p) {
    _last = DateTime.now().millisecondsSinceEpoch;
    gs = p ? _GS.paused : _GS.playing;
    setState(() {});
  }

  void _exit() => Navigator.pop(context, (bank + score) > 0 ? bank + score : null);

  void _frame() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final dt = ((now - _last) / 1000.0).clamp(0.0, 0.05).toDouble();
    _last = now;
    if (gs != _GS.playing || !mounted) return;
    timeLeft -= dt;
    _inv = max(0.0, _inv - dt);
    if (timeLeft <= 0) {
      timeLeft = 0;
      gs = _GS.over;
      endReason = 'time';
      setState(() {});
      return;
    }
    _spawn -= dt;
    if (_spawn <= 0) {
      _spawn = max(CareCfg.fruitSpawnMin, CareCfg.fruitSpawn0 - score * CareCfg.fruitSpawnGain);
      final bad = _r.nextDouble() < min(CareCfg.fruitBadMax, CareCfg.fruitBad0 + score * CareCfg.fruitBadGain);
      items.add(_Fall(0.08 + _r.nextDouble() * 0.84, -0.05, bad,
          bad ? _bads[_r.nextInt(_bads.length)] : (_r.nextDouble() < 0.08 ? '🌟' : _fruits[_r.nextInt(_fruits.length)])));
    }
    final spd = min(CareCfg.fruitSpeedMax, CareCfg.fruitSpeed0 + score * CareCfg.fruitSpeedGain); // fracción de pantalla por segundo
    for (final it in items) {
      it.y += spd * dt;
    }
    items.removeWhere((it) {
      final yy = it.y * _h;
      if (yy > _h - 105 && yy < _h - 25 && (it.x - px).abs() < 0.13) {
        if (it.bad) {
          if (_inv <= 0) {
            _combo = 0;
            lives -= 1;
            _inv = CareCfg.fruitInvulnerable;
            if (lives <= 0) {
              gs = _GS.over;
              endReason = 'lives';
            }
          }
        } else {
          _combo++;
          // estrella ×3; cada 5 seguidas, puntos extra
          score += CareCfg.fruitPoints * (it.e == '🌟' ? 3 : 1);
          if (_combo % 5 == 0) score += CareCfg.fruitPoints * 2;
        }
        return true;
      }
      final missed = it.y > 1.05;
      if (missed && !it.bad) _combo = 0;
      return missed;
    });
    setState(() {});
  }

  Widget _card(String title, List<Widget> buttons) => Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Puntuación: ${bank + score}  ·  +${CareCfg.reward(bank + score, 0).xp} ⭐'),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: buttons),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scene = effScene(a);
    final ink = inkFor(a, scene);
    return Scaffold(
      body: AnimalBackground(
        animal: a,
        scene: scene,
        child: SafeArea(
          child: LayoutBuilder(builder: (ctx, cons) {
            _w = cons.maxWidth;
            _h = cons.maxHeight;
            return Stack(children: [
              Positioned.fill(
                  child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanDown: (d) {
                        if (gs == _GS.playing) px = (d.localPosition.dx / _w).clamp(0.05, 0.95).toDouble();
                      },
                      onPanUpdate: (d) {
                        if (gs == _GS.playing) px = (px + d.delta.dx / _w).clamp(0.05, 0.95).toDouble();
                      },
                      child: const SizedBox.expand())),
              for (final it in items)
                Positioned(
                    left: it.x * _w - 16,
                    top: it.y * _h - 16,
                    child: IgnorePointer(child: Text(it.e, style: const TextStyle(fontSize: 30)))),
              Positioned(
                  left: px * _w - 49,
                  bottom: 8,
                  child: IgnorePointer(
                      child: tinted(
                          a,
                          FocusAnimal(
                              animal: a,
                              size: 70,
                              aura: false,
                              acc: store.accIds(a),
                              scale: dressScale(a),
                              stage: dressStage(a))))),
              Positioned(
                  top: 4,
                  left: 8,
                  right: 8,
                  child: Row(children: [
                    Text('🍎 ${bank + score}${_combo > 1 ? '  🔥$_combo' : ''}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
                    const Spacer(),
                    Text('⏱️ ${mgClock(timeLeft)}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
                    const Spacer(),
                    Semantics(
                        label: 'Vidas: $lives',
                        child: Text('❤️' * lives + '🖤' * (CareCfg.fruitLives - lives),
                            style: const TextStyle(fontSize: 18))),
                    IconButton(
                        tooltip: 'Pausa',
                        onPressed: gs == _GS.playing ? () => _pause(true) : null,
                        icon: const Text('⏸️', style: TextStyle(fontSize: 22))),
                  ])),
              if (gs == _GS.paused)
                _card('Pausa ⏸️', [
                  FilledButton(onPressed: () => _pause(false), child: const Text('Continuar')),
                  OutlinedButton(onPressed: _restart, child: const Text('Reiniciar')),
                  OutlinedButton(onPressed: _exit, child: const Text('Salir y cobrar')),
                ]),
              if (gs == _GS.over)
                _card(endReason == 'time' ? '¡Tiempo agotado! ⏱️' : 'Sin corazones 💔', [
                  if (endReason != 'time') FilledButton(onPressed: _restart, child: const Text('Otra vez')),
                  OutlinedButton(onPressed: _exit, child: const Text('Salir y cobrar')),
                ]),
            ]);
          }),
        ),
      ),
    );
  }
}
