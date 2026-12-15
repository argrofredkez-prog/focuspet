import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'animal_background.dart';
import 'care_core.dart';
import 'data.dart';
import 'focus_animal.dart';
import 'game.dart';
import 'shop.dart';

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

  static Care of(Animal a) {
    final c = _m.putIfAbsent(a, () => Care._(a));
    c.sync();
    return c;
  }

  void sync() {
    final now = DateTime.now().millisecondsSinceEpoch;
    // solo el animal que está creciendo (y ya nacido) tiene necesidades; los demás quedan congelados
    SimulationEngine.catchUp(s, now, simulate: a == store.growing && stageNow(a) > 0);
    if (now - _lastSave > 15000) save();
  }

  void save() {
    _lastSave = DateTime.now().millisecondsSinceEpoch;
    _db.save(s);
  }
}

// ======================= COLOR DEL CUERPO (rotación de tono) =======================
ColorFilter hueFilter(double deg) {
  final r = deg * pi / 180, c = cos(r), s = sin(r);
  return ColorFilter.matrix(<double>[
    0.213 + c * 0.787 - s * 0.213, 0.715 - c * 0.715 - s * 0.715, 0.072 - c * 0.072 + s * 0.928, 0, 0,
    0.213 - c * 0.213 + s * 0.143, 0.715 + c * 0.285 + s * 0.140, 0.072 - c * 0.072 - s * 0.283, 0, 0,
    0.213 - c * 0.213 - s * 0.787, 0.715 - c * 0.715 + s * 0.715, 0.072 + c * 0.928 + s * 0.072, 0, 0,
    0, 0, 0, 1, 0,
  ]);
}

Widget tinted(Animal a, Widget child) {
  final h = store.p.getInt('hue_${a.name}') ?? 0;
  return h == 0 ? child : ColorFiltered(colorFilter: hueFilter(h.toDouble()), child: child);
}

class _P {
  final String e;
  final double x, y, vx, vy;
  final int t0;
  _P(this.e, this.x, this.y, this.vx, this.vy, this.t0);
}

// ======================= PANTALLA DE CUIDADOS: 4 SALAS =======================
class CareScreen extends StatefulWidget {
  final Animal animal;
  const CareScreen({super.key, required this.animal});
  @override
  State<CareScreen> createState() => _CareState();
}

class _CareState extends State<CareScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  Animal get a => widget.animal;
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
      if (mounted) setState(() => c = Care.of(a));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _showAbsence());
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
      _showAbsence();
    }
  }

  // ---------- resumen de lo ocurrido durante la ausencia ----------
  void _showAbsence() {
    if (!mounted) return;
    final s = c.s;
    if (s.absenceSeconds < CareCfg.summaryMinSeconds) return;
    const names = {
      'hunger': '🍽️ Hambre',
      'hygiene': '🛁 Higiene',
      'energy': '⚡ Energía',
      'health': '❤️ Salud',
      'happiness': '😊 Felicidad',
    };
    final lines = <String>[];
    names.forEach((k, label) {
      final d = (s.absence[k] ?? 0).round();
      if (d != 0) lines.add('$label ${d > 0 ? '+' : '−'}${d.abs()}');
    });
    final dirt = (s.absence['dirt'] ?? 0).round();
    if (dirt > 0) lines.add('🟤 +$dirt manchas');
    final secs = s.absenceSeconds.round();
    s.absence.clear();
    s.absenceSeconds = 0;
    c.save();
    if (lines.isEmpty) return;
    final h = secs ~/ 3600, m = (secs % 3600) ~/ 60;
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text('Mientras no estabas (${h > 0 ? '$h h ' : ''}$m min)'),
              content: Text(lines.join('\n')),
              actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vale'))],
            ));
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

  void _useItem(CareItem it, Offset at) {
    if (_egg) return;
    if (_level < it.minLevel) {
      _msg('🔒 Se desbloquea en el nivel ${it.minLevel}');
      return;
    }
    final n = store.inv(it.id);
    if (n < 1) {
      _msg('No te queda 🛒');
      return;
    }
    store.setInv(it.id, n - 1);
    final xp = SimulationEngine.useItem(c.s, it);
    c.save();
    _gain(xp);
    _burst(it.emoji, at, 3);
    if (it.happiness > 0) _burst('💗', at, 3);
    if (it.health > 0 || it.energy > 0) _burst('✨', at, 4);
    _emo('happy');
  }

  void _drag(Offset p, double dist, Rect rect, Size sz) {
    if (_egg) return;
    if (room == 1) {
      setState(() => sponge = p);
      final onCreature = rect.contains(p);
      final onStain = c.s.dirtLevel > 0 &&
          _stains(sz.width, sz.height).take(c.s.dirtLevel).any((o) => (o - p).distance < 55);
      final before = c.s.dirtLevel;
      final xp = SimulationEngine.scrub(c.s, dist, onCreature: onCreature, onStain: onStain);
      if ((onCreature || onStain) && _rnd.nextInt(3) == 0) _burst('🫧', p, 1);
      if (c.s.dirtLevel < before) _burst('✨', p, 3);
      _gain(xp);
    } else if (rect.contains(p)) {
      _pet(p);
    }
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
                      _playFruit();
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

  Future<void> _playFruit() async {
    final score = await Navigator.push<int>(
        context, MaterialPageRoute(builder: (_) => FruitGameScreen(animal: a)));
    if (!mounted || score == null) return;
    _reward(score);
  }

  Future<void> _playRun() async {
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

  int _coinsToday() => store.p.getString('mg_day') == _today ? (store.p.getInt('mg_coins') ?? 0) : 0;

  void _addCoinsToday(int n) {
    if (store.p.getString('mg_day') != _today) {
      store.p.setString('mg_day', _today);
      store.p.setInt('mg_coins', 0);
    }
    store.p.setInt('mg_coins', (store.p.getInt('mg_coins') ?? 0) + n);
  }

  void _reward(int score) {
    final r = CareCfg.reward(score, _coinsToday());
    store.coins = store.coins + r.coins;
    _addCoinsToday(r.coins);
    c = Care.of(a);
    SimulationEngine.applyGameResult(c.s);
    c.save();
    _gain(r.xp);
    setState(() {});
    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('¡Bien jugado! 🎉'),
              content: Text('$score puntos\n'
                  '+${r.coins} 🪙${r.capped ? '  (tope diario de minijuegos)' : ''}\n'
                  '+${r.xp} ⭐ XP\n'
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

  // ---------- tienda de cuidados ----------
  List<String> get _ownedHues => store.p.getStringList('hue_owned') ?? <String>[];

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
                                : () {
                                    if (store.coins < it.price) {
                                      _msg('Te faltan monedas 🪙');
                                      return;
                                    }
                                    store.coins = store.coins - it.price;
                                    store.setInv(it.id, store.inv(it.id) + 1);
                                    setS(() {});
                                    setState(() {});
                                  },
                            child: Text(_level < it.minLevel ? '🔒 Nv ${it.minLevel}' : '🪙 ${it.price}')),
                      ),
                    const Divider(),
                    const Text('Color del cuerpo 🎨', style: TextStyle(fontWeight: FontWeight.w700)),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Wrap(spacing: 8, children: [
                        for (final h in CareCfg.hues)
                          ChoiceChip(
                            label: Text(_level < h.minLevel
                                ? '🔒 Nv ${h.minLevel}'
                                : (h.deg == 0 || _ownedHues.contains('${h.deg}')
                                    ? h.name
                                    : '${h.name} · 🪙 ${h.price}')),
                            selected: (store.p.getInt('hue_${a.name}') ?? 0) == h.deg,
                            onSelected: _level < h.minLevel
                                ? null
                                : (_) {
                                    if (h.deg != 0 && !_ownedHues.contains('${h.deg}')) {
                                      if (store.coins < h.price) {
                                        _msg('Te faltan monedas 🪙');
                                        return;
                                      }
                                      store.coins = store.coins - h.price;
                                      store.p.setStringList('hue_owned', [..._ownedHues, '${h.deg}']);
                                    }
                                    store.p.setInt('hue_${a.name}', h.deg);
                                    setS(() {});
                                    setState(() {});
                                  },
                          ),
                      ]),
                    ),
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
        final sad = st.critical || st.hunger < CareCfg.criticalBelow || st.hygiene < CareCfg.criticalBelow ||
            st.energy < CareCfg.criticalBelow;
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
                  onPanUpdate: (d) => _drag(d.localPosition, d.delta.distance, rect, sz),
                  onPanEnd: (_) {
                    c.save();
                    setState(() => sponge = null);
                  },
                  child: ColoredBox(color: _roomTint))),
          for (final o in _stains(w, h).take(st.dirtLevel))
            Positioned(
                left: o.dx - 22,
                top: o.dy - 12,
                child: IgnorePointer(
                    child: Container(
                        width: 44,
                        height: 24,
                        decoration: BoxDecoration(
                            color: const Color(0xAA6B4A2B), borderRadius: BorderRadius.circular(12))))),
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
                        return Stack(children: [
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
        ]);
      });

  // compra rápida con monedas cuando se agota
  void _quickBuy(CareItem it) {
    if (_level < it.minLevel) {
      _msg('🔒 Se desbloquea en el nivel ${it.minLevel}');
      return;
    }
    if (store.coins < it.price) {
      _msg('Te faltan monedas 🪙 (${it.price})');
      return;
    }
    store.coins = store.coins - it.price;
    store.setInv(it.id, store.inv(it.id) + 1);
    setState(() {});
    _msg('Comprado ${it.emoji}  −${it.price} 🪙');
  }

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
      'Frota con la esponja a tu animal y las manchas',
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
                  c.s.lightOn = v;
                  c.save();
                  setState(() {});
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
      Text(hint, style: TextStyle(fontSize: 12, color: ink)),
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
  const FruitGameScreen({super.key, required this.animal});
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
  _GS gs = _GS.playing;

  static const _fruits = ['🍎', '🍌', '🍇', '🍓', '🍒'];
  static const _bads = ['💣', '🧪', '☠️'];

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_frame);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_frame);
    _ctrl.dispose();
    super.dispose();
  }

  void _restart() {
    items.clear();
    score = 0;
    lives = CareCfg.fruitLives;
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

  void _exit() => Navigator.pop(context, score > 0 ? score : null);

  void _frame() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final dt = ((now - _last) / 1000.0).clamp(0.0, 0.05).toDouble();
    _last = now;
    if (gs != _GS.playing || !mounted) return;
    _spawn -= dt;
    if (_spawn <= 0) {
      _spawn = max(CareCfg.fruitSpawnMin, CareCfg.fruitSpawn0 - score * CareCfg.fruitSpawnGain);
      final bad = _r.nextDouble() < min(CareCfg.fruitBadMax, CareCfg.fruitBad0 + score * CareCfg.fruitBadGain);
      items.add(_Fall(0.08 + _r.nextDouble() * 0.84, -0.05, bad,
          bad ? _bads[_r.nextInt(_bads.length)] : _fruits[_r.nextInt(_fruits.length)]));
    }
    final spd = CareCfg.fruitSpeed0 + score * CareCfg.fruitSpeedGain; // fracción de pantalla por segundo
    for (final it in items) {
      it.y += spd * dt;
    }
    items.removeWhere((it) {
      final yy = it.y * _h;
      if (yy > _h - 105 && yy < _h - 25 && (it.x - px).abs() < 0.11) {
        if (it.bad) {
          lives -= 1;
          if (lives <= 0) gs = _GS.over;
        } else {
          score += CareCfg.fruitPoints;
        }
        return true;
      }
      return it.y > 1.05;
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
              Text('Puntuación: $score  ·  ${CareCfg.reward(score, 0).coins} 🪙'),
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
                    Text('🍎 $score', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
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
                _card('Fin de la ronda 💥', [
                  FilledButton(onPressed: _restart, child: const Text('Otra vez')),
                  OutlinedButton(onPressed: _exit, child: const Text('Salir y cobrar')),
                ]),
            ]);
          }),
        ),
      ),
    );
  }
}
