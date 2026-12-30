import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'runner.dart';
import 'care_core.dart';
import 'data.dart';
import 'focus_animal.dart';
import 'sprites.dart';

const double _sz = 60; // tamaño del animal en el juego
const double _px = 84; // posición horizontal del animal

class _Obs {
  double x;
  final double w, h, base; // base = altura sobre el suelo
  final String e;
  final bool bird;
  bool dead = false;
  _Obs(this.x, this.w, this.h, this.base, this.e, {this.bird = false});
}

class _Puff {
  double x, life;
  _Puff(this.x, this.life);
}

/// Minijuego de descanso estilo dinosaurio: cuantos más metros sin caer, más difícil.
class GameScreen extends StatefulWidget {
  final Animal animal;
  const GameScreen({super.key, required this.animal});
  @override
  State<GameScreen> createState() => _GameState();
}

class _GameState extends State<GameScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _mch = MethodChannel('focuspet/blocker');
  bool musicOn = store.p.getBool('music_on') ?? true;
  // minutos y monedas, a partir de la misma configuración que los demás minijuegos
  static final packs = [
    for (final m in CareCfg.playMinutes) [m, (m * 60 / CareCfg.secondsPerCoin).round()]
  ];
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  final Random rnd = Random();
  final List<_Obs> obs = [];
  final List<_Puff> puffs = [];
  bool playing = false;
  bool paused = false;
  double total = 0, timeLeft = 0, meters = 0, speed = 230, y = 0, vy = 0, spawn = 1.5;
  double stumble = 0, duck = 0, bannerT = 0, dust = 0, scroll = 0, worldW = 400, worldH = 500;
  int level = 0, runBest = 0;
  String bannerMsg = '';
  int cp = 0; // punto de control: nivel desde el que reaparece (cada 3 niveles)
  static const _fallT = 2.4; // tiempo antes de reiniciar tras chocar
  int best = store.p.getInt('bestm') ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadArt();
  }

  bool _cached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_cached) return;
    _cached = true;
    final p = const {
      Animal.cerdo: 'fr_pig',
      Animal.unicornio: 'fr_unicorn',
      Animal.cocodrilo: 'fr_dragon',
      Animal.tigre: 'fr_tiger',
    }[widget.animal]!;
    for (int i = 0; i < 12; i++) {
      precacheImage(MemoryImage(sprite('$p$i')), context);
    }
  }

  final Map<String, ui.Image> art = {};

  Future<void> _loadArt() async {
    for (final k in const ['rn_c1', 'rn_c2', 'rn_c3', 'rn_c4', 'rn_c5', 'rn_b1', 'rn_b2', 'rn_b3', 'rn_weed',
      'fr_bird0', 'fr_bird1', 'fr_bird2', 'fr_bird3', 'fr_bird4', 'fr_bird5',
      'fr_bird6', 'fr_bird7', 'fr_bird8', 'fr_bird9', 'fr_bird10', 'fr_bird11']) {
      final codec = await ui.instantiateImageCodec(sprite(k));
      final frame = await codec.getNextFrame();
      art[k] = frame.image;
    }
    if (mounted) setState(() {});
  }

  static const _cacti = ['rn_c1', 'rn_c2', 'rn_c4', 'rn_c5'];
  static const _bushes = ['rn_c3', 'rn_b1', 'rn_b2', 'rn_b3'];
  String _cactus() => _cacti[rnd.nextInt(_cacti.length)];
  String _bush() => _bushes[rnd.nextInt(_bushes.length)];

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) {
      if (playing && musicOn) _mch.invokeMethod('musicResume');
    } else {
      _mch.invokeMethod('musicPause');
    }
  }

  void _toggleMusic() {
    setState(() => musicOn = !musicOn);
    store.p.setBool('music_on', musicOn);
    if (musicOn && playing) {
      _mch.invokeMethod('musicStart', level);
    } else {
      _mch.invokeMethod('musicStop');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mch.invokeMethod('musicStop');
    _ticker.dispose();
    super.dispose();
  }

  void _start(int mins, int cost) {
    if (store.coins < cost) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Te faltan monedas 🪙')));
      return;
    }
    store.coins = store.coins - cost;
    obs.clear();
    puffs.clear();
    total = timeLeft = mins * 60.0;
    meters = 0;
    speed = 230;
    y = 0;
    vy = 0;
    spawn = 1.5;
    stumble = 0;
    duck = 0;
    level = 0;
    cp = 0;
    jumps = 0;
    glide = 0.7;
    holding = false;
    bannerMsg = 'Nivel 0 · ¡a correr! 🏃';
    bannerT = 1.4;
    runBest = 0;
    playing = true;
    paused = false;
    if (musicOn) _mch.invokeMethod('musicStart', 0);
    _last = Duration.zero;
    _ticker.start();
    setState(() {});
  }

  int jumps = 0; // saltos usados en el aire (máx. 2)
  double glide = 0.7; // tiempo de planeo disponible
  bool holding = false;

  void _jump() {
    if (!playing || paused || stumble > 0) return;
    if (y == 0) {
      vy = 560;
      jumps = 1;
    } else if (jumps < 2) {
      vy = 540; // doble salto
      jumps = 2;
    }
    holding = true;
  }

  void _duck() {
    if (playing && !paused && y == 0 && stumble <= 0) duck = 0.55;
  }

  static const _pit = ['💧', '🔥', '🕳️', '❄️', '🔥'];
  static const _logE = ['🪵', '🪵', '🪵', '🧊', '🔥'];
  static const biomes = ['Pradera ☀️', 'Atardecer 🌇', 'Noche 🌙', 'Nieve ❄️', 'Volcán 🌋'];

  void _spawn() {
    final g = rnd.nextDouble();
    double gap = max(430.0 - level * 20, 220.0) + rnd.nextDouble() * 170;
    if (level >= 2 && g < 0.28) {
      gap = speed * (0.85 + rnd.nextDouble() * 0.25); // muy juntos
    } else if (g > 0.8) {
      gap = speed * (1.5 + rnd.nextDouble() * 0.8); // muy separados
    }
    final b = (level ~/ 3) % 5; // el paisaje cambia cada 3 niveles
    final pool = <int>[0, 1];
    if (level >= 1) pool.addAll([2, 8, 14]); // 14: bola del desierto
    if (level >= 2) pool.add(3);
    if (level >= 3) pool.addAll([4, 12]); // 12: duna alta (doble salto)
    if (level >= 4) pool.add(13); // 13: obstáculo ancho (mantener pulsado para planear)
    if (level >= 4) pool.addAll([5, 7]);
    if (level >= 5) pool.add(10);
    if (level >= 6) pool.addAll([6, 9]);
    if (level >= 8) pool.add(11);
    final x = worldW + 30;
    double extra = 0;
    switch (pool[rnd.nextInt(pool.length)]) {
      case 0:
        obs.add(_Obs(x, 26, 36, 0, _cactus()));
        break;
      case 1:
        obs.add(_Obs(x, 30, 26, 0, _bush()));
        break;
      case 2:
        obs.add(_Obs(x, 28, 54, 0, _cactus()));
        break;
      case 3:
        obs.add(_Obs(x, 54, 36, 0, '${_cactus()},${_bush()}'));
        break;
      case 4:
        obs.add(_Obs(x, 34, 22, 6, 'rn_bird', bird: true)); // saltar
        break;
      case 5:
        obs.add(_Obs(x, 34, 20, 34, 'rn_bird', bird: true)); // agacharse
        break;
      case 6:
        obs.add(_Obs(x, 82, 36, 0, '${_bush()},${_cactus()},${_bush()}'));
        break;
      case 7:
        obs.add(_Obs(x, 58, 54, 0, '${_cactus()},${_cactus()}'));
        break;
      case 8:
        obs.add(_Obs(x, 46, 22, 0, _logE[b]));
        break;
      case 9: // obstáculo y, justo después, un ave: saltar y agacharse
        obs.add(_Obs(x, 28, 54, 0, _cactus()));
        obs.add(_Obs(x + 230, 34, 20, 34, 'rn_bird', bird: true));
        extra = 230;
        break;
      case 10: // escalera: 3 alturas seguidas
        obs.add(_Obs(x, 28, 26, 0, _bush()));
        obs.add(_Obs(x + 28, 28, 40, 0, _cactus()));
        obs.add(_Obs(x + 56, 28, 54, 0, _cactus()));
        extra = 56;
        break;
      case 12: // duna muy alta: hace falta doble salto
        obs.add(_Obs(x, 40, 108, 0, 'dune'));
        extra = 40;
        break;
      case 13: // charco/lava ancho: hay que planear
        {
          final w = min(speed * 0.88, 330.0);
          final n = max(3, (w / 30).round());
          obs.add(_Obs(x, w, 26, 0, List.filled(n, _pit[b]).join()));
          extra = w;
        }
        break;
      case 14: // bola del desierto rodando hacia ti
        obs.add(_Obs(x, 36, 40, 0, 'rn_weed'));
        break;
      default: // dos aves seguidas
        obs.add(_Obs(x, 34, 20, 34, 'rn_bird', bird: true));
        obs.add(_Obs(x + 100, 34, 20, 34, 'rn_bird', bird: true));
        extra = 100;
    }
    spawn = (gap + extra) / speed;
  }

  void _crash() {
    runBest = max(runBest, meters.floor());
    meters = cp * 100.0; // vuelves al último punto de control (niveles 0, 3, 6, 9...)
    level = cp;
    if (musicOn) _mch.invokeMethod('musicLevel', level);
    speed = min(230.0 + meters * 0.42, 680.0);
    holding = false;
    stumble = _fallT;
    bannerT = _fallT;
    bannerMsg = cp == 0 ? '💥 ¡Choque! Vuelves al nivel 0' : '💥 ¡Choque! Vuelves al punto de control 🚩 nivel $cp';
    obs.clear();
    spawn = 1.9;
  }

  void _tick(Duration d) {
    final dt = min((d - _last).inMicroseconds / 1000000.0, 0.05);
    _last = d;
    if (!playing || paused) return;
    timeLeft -= dt;
    if (timeLeft <= 0) {
      _finish();
      return;
    }
    if (duck > 0) duck -= dt;
    if (bannerT > 0) bannerT -= dt;
    final falling = stumble > 0;
    if (falling) {
      stumble -= dt;
      if (stumble <= 0) {
        bannerMsg = 'Nivel $cp · ¡adelante! 🏃';
        bannerT = 1.4;
      }
    }
    final sp = falling ? 70.0 : speed;
    scroll += sp * dt;
    if (!falling) {
      final before = level;
      meters += speed * dt / 50;
      level = meters ~/ 100;
      if (level > before) {
        if (musicOn) _mch.invokeMethod('musicLevel', level);
        bannerT = 1.8;
        if (level % 3 == 0) {
          cp = level;
          bannerMsg = '🚩 ¡Punto de control! Nivel $level · ${biomes[(level ~/ 3) % 5]}';
        } else {
          bannerMsg = '¡Nivel $level! ⚡';
        }
      }
      speed = min(230.0 + meters * 0.42, 680.0); // acelera de forma continua
      spawn -= dt;
      if (spawn <= 0) _spawn();
    }
    y += vy * dt;
    // mantener pulsado en el aire = planear (cae más despacio)
    var grav = 1500.0;
    if (holding && y > 0 && vy < 150 && glide > 0 && !falling) {
      grav = 520;
      glide -= dt;
    }
    vy -= grav * dt;
    if (y <= 0) {
      y = 0;
      vy = 0;
      jumps = 0;
      glide = 0.7;
    }
    dust -= dt;
    if (dust <= 0 && y == 0 && !falling) {
      puffs.add(_Puff(_px - 14, 0.45));
      dust = 0.09;
    }
    for (final p in puffs) {
      p.x -= sp * dt * 0.9;
      p.life -= dt;
    }
    puffs.removeWhere((p) => p.life <= 0);
    final ducking = duck > 0 && y == 0;
    final ph = ducking ? 32.0 : 50.0;
    var crashed = false;
    for (final o in obs) {
      o.x -= sp * dt + (o.bird ? 70 * dt : (o.e == 'rn_weed' && !falling ? 60 * dt : 0));
      if (!falling && o.x + o.w - 4 > _px - 13 && o.x + 4 < _px + 13) {
        if (y < o.base + o.h - 2 && y + ph > o.base + 2) crashed = true;
      }
    }
    obs.removeWhere((o) => o.x < -100);
    if (crashed) _crash();
    setState(() {});
  }

  void _finish() {
    _ticker.stop();
    _mch.invokeMethod('musicStop');
    playing = false;
    paused = false;
    final r = max(runBest, meters.floor());
    final isBest = r > best;
    if (isBest) {
      best = r;
      store.p.setInt('bestm', r);
    }
    store.p.setInt('lastrun', (store.p.getInt('lastrun') ?? 0) + r);
    setState(() {});
    showDialog(
        context: context,
        builder: (_) => AlertDialog(
              title: const Text('¡Descanso terminado! 😌'),
              content: Text('Mejor racha sin caer: $r m${isBest ? ' · ¡récord! 🏆' : ' · récord: $best m'}'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vale'))
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    if (isMystery(widget.animal)) {
      return Scaffold(
          appBar: AppBar(title: const Text('Descanso 🎮')),
          body: const Center(child: Text('🥚 Tu huevo aún no ha nacido', style: TextStyle(fontSize: 18))));
    }
    final mm = (timeLeft.ceil() ~/ 60).toString().padLeft(2, '0');
    final ss = (timeLeft.ceil() % 60).toString().padLeft(2, '0');
    const st = TextStyle(fontSize: 18, fontWeight: FontWeight.w700);
    return Scaffold(
      appBar: AppBar(title: const Text('Descanso 🎮'), actions: [
        if (playing)
          IconButton(
              onPressed: () {
                setState(() => paused = !paused);
                if (musicOn) _mch.invokeMethod(paused ? 'musicPause' : 'musicResume');
              },
              tooltip: paused ? 'Continuar' : 'Pausa',
              icon: Text(paused ? '▶️' : '⏸️', style: const TextStyle(fontSize: 22))),
        IconButton(
            onPressed: _toggleMusic,
            tooltip: 'Música',
            icon: Text(musicOn ? '🎵' : '🔇', style: const TextStyle(fontSize: 22))),
      ]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: playing
              ? Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('⏱️ $mm:$ss', style: st),
                  Text('🏃 ${meters.floor()} m', style: st),
                  Text('Nv $level', style: st),
                  Text('🏆 $best m', style: st),
                ])
              : Column(children: [
                  Text('Tienes 🪙 ${store.coins} · cada moneda = ${CareCfg.secondsPerCoin.round()} s de juego'),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    for (final p in packs)
                      FilledButton.tonal(
                          onPressed: () => _start(p[0], p[1]),
                          child: Text('${p[0]} min · 🪙 ${p[1]}')),
                  ]),
                  const SizedBox(height: 4),
                  Text('Arriba: saltar (2.º toque en el aire: doble salto, mantén: planear) · abajo: agacharte · récord 🏆 $best m',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                  const Text('Cada 100 m sin caer sube el nivel, la velocidad y cambia el paisaje; si caes, vuelves al nivel 0',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                ]),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            worldW = box.maxWidth;
            worldH = box.maxHeight;
            final gy = worldH * 0.72;
            final ducking = playing && duck > 0 && y == 0 && stumble <= 0;
            final bob = (playing && y == 0 && stumble <= 0) ? sin(scroll * 0.06).abs() * 3 : 0.0;
            final ang = stumble > 0 ? -1.2 * sin(pi * min(1.0, (_fallT - stumble) / _fallT)) : 0.0;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => d.localPosition.dy > worldH * 0.62 ? _duck() : _jump(),
              onTapUp: (_) => holding = false,
              onTapCancel: () => holding = false,
              child: Stack(children: [
                Positioned.fill(
                  child: CustomPaint(
                      painter: _GamePainter(
                          widget.animal, gy, scroll, meters, obs, puffs, y, stumble, art)),
                ),
                Positioned(
                  left: _px - 0.7 * _sz,
                  top: gy - y - bob - 1.15 * _sz,
                  child: Transform(
                    transform: Matrix4.diagonal3Values(1.0, ducking ? 0.68 : 1.0, 1.0),
                    alignment: const Alignment(0, 0.64),
                    child: Transform.rotate(
                      angle: ang,
                      child: SideRunner(
                          animal: widget.animal,
                          size: _sz,
                          phase: scroll / 18,
                          air: y > 1,
                          sad: stumble > 0),
                    ),
                  ),
                ),
                if (bannerT > 0)
                  Positioned(
                    top: 20,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(
                            color: const Color(0xFFFFD43B), borderRadius: BorderRadius.circular(20)),
                        child: Text(bannerMsg,
                            style: const TextStyle(
                                color: kInk, fontWeight: FontWeight.w900, fontSize: 18)),
                      ),
                    ),
                  ),
              ]),
            );
          }),
        ),
      ]),
    );
  }
}

class _GamePainter extends CustomPainter {
  final Animal animal;
  final double gy, scroll, meters, y, stumble;
  final List<_Obs> obs;
  final List<_Puff> puffs;
  final Map<String, ui.Image> art;
  _GamePainter(this.animal, this.gy, this.scroll, this.meters, this.obs, this.puffs, this.y, this.stumble, this.art);

  // imagen apoyada en `foot`, con la altura pedida
  void _img(Canvas c, String k, Offset foot, double h, {bool flip = false}) {
    final im = art[k];
    if (im == null) return;
    final w = h * im.width / im.height;
    c.save();
    c.translate(foot.dx, foot.dy);
    if (flip) c.scale(-1, 1);
    c.drawImageRect(im, Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
        Rect.fromLTWH(-w / 2, -h, w, h), Paint()..filterQuality = FilterQuality.medium);
    c.restore();
  }

  // duna: cresta curva con cara en sombra
  void _dune(Canvas c, double cx, double base, double w, double h, Color light, Color shade) {
    final body = Path()
      ..moveTo(cx - w / 2, base)
      ..quadraticBezierTo(cx - w * 0.14, base - h * 0.4, cx + w * 0.04, base - h)
      ..quadraticBezierTo(cx + w * 0.2, base - h * 0.45, cx + w / 2, base)
      ..close();
    c.drawPath(body, Paint()..color = light);
    final side = Path()
      ..moveTo(cx + w * 0.04, base - h)
      ..quadraticBezierTo(cx + w * 0.2, base - h * 0.45, cx + w / 2, base)
      ..lineTo(cx + w * 0.08, base)
      ..quadraticBezierTo(cx + w * 0.16, base - h * 0.55, cx + w * 0.04, base - h)
      ..close();
    c.drawPath(side, Paint()..color = shade);
  }

  // 5 paisajes: pradera, atardecer, noche, nieve, volcán
  static const _top = [Color(0xFF8EC9F5), Color(0xFFFF9A6B), Color(0xFF1B1F4F), Color(0xFFA9C7E8), Color(0xFF3A0D12)];
  static const _bot = [Color(0xFFDFF3FF), Color(0xFFFFD9A8), Color(0xFF4A3F8F), Color(0xFFF2F8FF), Color(0xFFFF6A2B)];
  static const _nt = [0.0, 0.25, 1.0, 0.15, 0.35];
  static const _sun = [Color(0xFFFFE066), Color(0xFFFF8A3D), Color(0xFFFFF3B0), Color(0xFFFFFFFF), Color(0xFFFF3B1F)];
  static const _gnd = [Color(0x00000000), Color(0xFFD9A066), Color(0xFF3E3A66), Color(0xFFEAF3FA), Color(0xFF4A2B2B)];

  void _emoji(Canvas c, String e, Offset center, double size) {
    final tp = TextPainter(
        text: TextSpan(text: e, style: TextStyle(fontSize: size)), textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas c, Size s) {
    // cielo: día -> atardecer -> noche según los metros sin caer
    final cyc = meters / 300;
    final i = cyc.floor() % 5;
    final f = ((cyc - cyc.floor() - 0.6) / 0.4).clamp(0.0, 1.0).toDouble();
    final j = (i + 1) % 5;
    final top = Color.lerp(_top[i], _top[j], f)!;
    final bot = Color.lerp(_bot[i], _bot[j], f)!;
    final night = _nt[i] + (_nt[j] - _nt[i]) * f;
    final rect = Offset.zero & s;
    c.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bot])
              .createShader(rect));
    for (int k = 0; k < 30; k++) {
      final r1 = (sin(k * 12.9898) * 43758.5453).abs() % 1.0;
      final r2 = (sin(k * 78.233) * 43758.5453).abs() % 1.0;
      c.drawCircle(Offset(s.width * r1, gy * 0.8 * r2), 1.4,
          Paint()..color = Colors.white.withAlpha((night * 220).round()));
    }
    final cel = Offset(s.width * 0.8, s.height * 0.16);
    final sunC = Color.lerp(_sun[i], _sun[j], f)!;
    c.drawCircle(cel, 44, Paint()..color = sunC.withAlpha(((1 - night) * 50).round()));
    c.drawCircle(cel, 24, Paint()..color = sunC.withAlpha(((1 - night) * 255).round()));
    c.drawCircle(cel, 22, Paint()..color = const Color(0xFFFFF3B0).withAlpha((night * 255).round()));
    c.drawCircle(cel.translate(8, -3), 19,
        Paint()..color = Color.lerp(top, bot, 0.3)!.withAlpha((night * 255).round()));
    // montañas con paralaje
    for (int layer = 0; layer < 2; layer++) {
      final w = layer == 0 ? 220.0 : 150.0;
      final hgt = layer == 0 ? 95.0 : 60.0;
      final col = Color.lerp(bot, const Color(0xFFD99A5B), layer == 0 ? 0.45 : 0.7)!;
      final off = (scroll * (layer == 0 ? 0.05 : 0.12)) % w;
      for (double x = -w; x < s.width + w; x += w) {
        _dune(c, x - off + w, gy, w * 1.5, hgt * 1.5, col, Color.lerp(col, const Color(0xFF8A5230), 0.3)!);
      }
    }
    // nubes
    final cloud = Paint()..color = Colors.white.withAlpha((170 - night * 120).round());
    for (int k = 0; k < 4; k++) {
      final x = (((k * 0.27 + 0.1) * (s.width + 140) - scroll * 0.18 * (1 + k * 0.3)) % (s.width + 140)) - 70;
      final yy = s.height * (0.1 + 0.07 * k);
      c.drawOval(Rect.fromCenter(center: Offset(x, yy), width: 80, height: 24), cloud);
      c.drawOval(Rect.fromCenter(center: Offset(x + 18, yy - 9), width: 46, height: 22), cloud);
    }
    // nieve y brasas según el paisaje
    final ws = (i == 3 ? 1 - f : 0.0) + (j == 3 ? f : 0.0);
    final we = (i == 4 ? 1 - f : 0.0) + (j == 4 ? f : 0.0);
    for (int k = 0; k < 36; k++) {
      final r1 = (sin(k * 12.9898) * 43758.5453).abs() % 1.0;
      final r2 = (sin(k * 78.233) * 43758.5453).abs() % 1.0;
      final r3 = (sin(k * 39.346) * 43758.5453).abs() % 1.0;
      if (ws > 0) {
        final yy = (r2 * gy + scroll * (0.25 + r3 * 0.3)) % gy;
        final xx = (r1 * s.width - scroll * 0.15 + sin(scroll * 0.02 + k) * 12) % s.width;
        c.drawCircle(Offset(xx, yy), 1.6 + r3 * 1.6, Paint()..color = Colors.white.withAlpha((ws * 230).round()));
      }
      if (we > 0) {
        final yy = gy - ((r2 * gy + scroll * (0.2 + r3 * 0.3)) % gy);
        final xx = (r1 * s.width - scroll * 0.1) % s.width;
        c.drawCircle(Offset(xx, yy), 1.4 + r3 * 1.8,
            Paint()..color = Color.lerp(const Color(0xFFFFD43B), const Color(0xFFFF4D1F), r3)!.withAlpha((we * 220).round()));
      }
    }
    // suelo
    final base = animalColors[animal]!;
    final g0 = Color.lerp(base, const Color(0xFF8B5A3C), 0.55)!;
    final ground = Color.lerp(i == 0 ? g0 : _gnd[i], j == 0 ? g0 : _gnd[j], f)!;
    c.drawRect(Rect.fromLTWH(0, gy, s.width, s.height - gy), Paint()..color = ground);
    c.drawRect(Rect.fromLTWH(0, gy, s.width, 6),
        Paint()..color = Color.lerp(ground, Colors.white, 0.25)!);
    final mark = Paint()
      ..color = const Color(0x33000000)
      ..strokeWidth = 2;
    for (int k = 0; k < 16; k++) {
      final x = (k * 83.0 - scroll) % (s.width + 83);
      final yy = gy + 16 + (k % 4) * 14;
      c.drawLine(Offset(x, yy), Offset(x + 14 + (k % 3) * 8, yy), mark);
      c.drawCircle(Offset((x + 40) % s.width, yy + 5), 2, Paint()..color = const Color(0x22000000));
    }
    for (int k = 0; k < 4; k++) {
      final x = (k * 260.0 - scroll) % (s.width + 260);
      _img(c, k.isEven ? 'rn_b3' : 'rn_b2', Offset(x, gy + 34), 22);
    }
    // sombras y obstáculos
    for (final o in obs) {
      if (o.base == 0) {
        c.drawOval(Rect.fromCenter(center: Offset(o.x + o.w / 2, gy + 3), width: o.w, height: 6),
            Paint()..color = const Color(0x33000000));
      }
      final cx = o.x + o.w / 2;
      if (o.bird) {
        // aleteo con 12 fotogramas; volando hacia la izquierda
        final frame = ((scroll + o.x) / 22).floor() % 12;
        _img(c, 'fr_bird$frame', Offset(cx, gy - o.base - o.h / 2 + o.h), o.h * 3.0, flip: true);
      } else if (o.e == 'dune') {
        _dune(c, cx, gy + 2, o.w * 2.8, o.h + 10, const Color(0xFFF0B870), const Color(0xFFB9743F));
      } else if (o.e == 'rn_weed') {
        final hop = sin(scroll * 0.07).abs() * 5;
        _img(c, 'rn_weed', Offset(cx, gy - hop + 4), o.h * 1.3, flip: true);
      } else if (o.e.startsWith('rn_')) {
        final list = o.e.split(',');
        final slot = o.w / list.length;
        for (int n = 0; n < list.length; n++) {
          _img(c, list[n], Offset(o.x + slot * (n + 0.5), gy + 6), o.h * 1.3);
        }
      } else {
        _emoji(c, o.e, Offset(cx, gy - o.base - o.h / 2 - 2), o.h * 1.1);
      }
    }
    // sombra y polvo del animal
    c.drawOval(
        Rect.fromCenter(
            center: const Offset(_px, 0).translate(0, gy + 4),
            width: 44 * (1 - min(y, 120) / 240),
            height: 8),
        Paint()..color = const Color(0x33000000));
    for (final p in puffs) {
      c.drawCircle(Offset(p.x, gy - 2), 3 + (0.45 - p.life) * 9,
          Paint()..color = Colors.white.withAlpha((p.life / 0.45 * 150).round()));
    }
    if (stumble > _GameState._fallT - 0.3) _emoji(c, '✨', const Offset(_px + 6, 0).translate(0, gy - 70), 24);
  }

  @override
  bool shouldRepaint(_GamePainter o) => true;
}
