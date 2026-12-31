import 'dart:math';
import 'data.dart';
import 'sprites.dart';
import 'package:flutter/material.dart';
import 'data.dart';

enum Animal { cerdo, unicornio, tigre, cocodrilo }

const animalColors = {
  Animal.cerdo: Color(0xFFFFB3C7),
  Animal.unicornio: Color(0xFFFFB6D5),
  Animal.tigre: Color(0xFFFFC857),
  Animal.cocodrilo: Color(0xFF7BD389),
};

const double _hUp = 6.0; // la cabeza sube para dejar ver el cuello

class _Pal {
  final Color base, light, belly, line, accent;
  const _Pal(this.base, this.light, this.belly, this.line, this.accent);
}

// Etapa bebé: colores pastel kawaii de las imágenes de referencia
const _babyPals = {
  Animal.cerdo: _Pal(Color(0xFFF8BDB8), Color(0xFFFCDAD4), Color(0xFFFBD3CD), Color(0xFFC77D80), Color(0xFFF0A3A8)),
  Animal.unicornio: _Pal(Color(0xFFFFF8F4), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFFC49AAE), Color(0xFFFFB6CB)),
  Animal.tigre: _Pal(Color(0xFFF0C27A), Color(0xFFF8DEA8), Color(0xFFFBEDC8), Color(0xFFB07A3E), Color(0xFFF2B5A0)),
  Animal.cocodrilo: _Pal(Color(0xFFA9E3CA), Color(0xFFCDF2E2), Color(0xFFFFF3C4), Color(0xFF7FA6AE), Color(0xFFF6A9B8)),
};

// Etapa adolescente: colores de las imágenes de referencia (pastel con chaleco de cuero y bandana)
const _teenPals = {
  Animal.cerdo: _Pal(Color(0xFFF6B5AE), Color(0xFFFBD3CC), Color(0xFFFAC9C2), Color(0xFFC07478), Color(0xFFEE9AA2)),
  Animal.unicornio: _Pal(Color(0xFFFFFDFB), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFFB0889F), Color(0xFFFFB6CB)),
  Animal.tigre: _Pal(Color(0xFFE8B363), Color(0xFFF3CF8E), Color(0xFFF7E4B4), Color(0xFF9A6A2E), Color(0xFFE5A58F)),
  Animal.cocodrilo: _Pal(Color(0xFF9FD8BE), Color(0xFFC4EBD9), Color(0xFFFFEFB8), Color(0xFF6F98A0), Color(0xFFF2A0B0)),
};

/// Animal de cuerpo completo. mode: -1 neutro, 0 estudiar, 2 dormir.
class FocusAnimal extends StatefulWidget {
  final Animal animal;
  final double size;
  final double scale; // etapa: bebé, joven, adulto
  final int mode;
  final List<String> acc; // ids de complementos puestos
  final String? emotion; // focus | sad | happy
  final bool aura;
  final bool egg; // huevo (aún no ha nacido)
  final int dirt; // 0 limpio · 1 leve · 2 sucio · 3 muy sucio
  final int stage; // 1 pequeño · 2 mediano · 3 grande (proporciones y rasgos propios)
  final double eggProgress; // 0..1 hacia la eclosión
  const FocusAnimal({
    super.key,
    required this.animal,
    this.size = 240,
    this.scale = 1.0,
    this.mode = -1,
    this.acc = const [],
    this.emotion,
    this.aura = true,
    this.egg = false,
    this.eggProgress = 0,
    this.stage = 2,
    this.dirt = 0,
  });

  @override
  State<FocusAnimal> createState() => _FocusAnimalState();
}

class _FocusAnimalState extends State<FocusAnimal> with TickerProviderStateMixin {
  Duration _dur(int m) => Duration(milliseconds: m == 1 ? 2000 : (m == 2 ? 6000 : 4000));
  late final AnimationController _c = AnimationController(vsync: this, duration: _dur(widget.mode))..repeat();
  // 0..1: se pone las gafas (estudiar) o el antifaz (dormir) al cambiar de modo
  late final AnimationController _put =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1200), value: 1);

  @override
  void didUpdateWidget(FocusAnimal old) {
    super.didUpdateWidget(old);
    if (old.mode != widget.mode) {
      _c.duration = _dur(widget.mode);
      _c.repeat();
      _put.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _put.dispose();
    _c.dispose();
    super.dispose();
  }

  Widget _custom(String id, double sz) {
    final it = itemById(id);
    final b = it.img;
    if (b == null) return const SizedBox();
    const ws = {'eyes': 40.0, 'back': 52.0, 'head': 40.0, 'body': 46.0, 'neck': 32.0, 'feet': 50.0};
    final w = (ws[it.slot] ?? 28.0) * sz / 100;
    const ys = {'eyes': 33.0, 'neck': 55.0, 'face': 46.0, 'back': 70.0, 'hand': 62.0, 'body': 67.0, 'feet': 88.0};
    final cy = (ys[it.slot] ?? 6.0) - (const ['eyes', 'face', 'head'].contains(it.slot) ? _hUp : 0.0);
    final cx = it.slot == 'hand' ? 78.0 : 50.0;
    return Positioned(
      left: 0.2 * sz + cx * sz / 100 - w / 2,
      top: 0.2 * sz + cy * sz / 100 - w / 2,
      child: Image.memory(b, width: w, height: w, filterQuality: FilterQuality.high),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.egg ? const Color(0xFFD1C4E9) : animalColors[widget.animal]!;
    final sz = widget.size;
    final oc = store.p.getInt('ocol_${widget.animal.name}');
    final op = store.p.getInt('opat_${widget.animal.name}') ?? 0;
    final ride = !widget.egg && widget.mode != 2;
    final car = ride && widget.acc.contains('a_car');
    Widget layer(String key, double x, double y, double w) => Positioned(
        left: sz * (0.2 + x / 100),
        top: sz * (0.2 + y / 100),
        width: sz * w / 100,
        child: Image.memory(sprite(key), fit: BoxFit.fitWidth, gaplessPlayback: true, filterQuality: FilterQuality.medium));
    return RepaintBoundary(
        child: SizedBox(
      width: sz * 1.4,
      height: sz * 1.4,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final wave = sin(_c.value * 2 * pi);
          final blink = _c.value > 0.94;
          final clap = widget.emotion == 'happy' ? (DateTime.now().millisecondsSinceEpoch % 700) / 700.0 : -1.0;
          return Stack(alignment: Alignment.center, children: [
            if (widget.aura)
              CustomPaint(
                  size: Size.square(sz * 1.4),
                  painter: widget.animal == Animal.unicornio
                      ? _StarsPainter(_c.value)
                      : _AuraPainter(_c.value, color)),
            Transform.translate(
              offset: Offset.zero,
              child: Transform.scale(
                scale: widget.scale * (1 + 0.02 * wave),
                alignment: const Alignment(0, 0.6),
                child: SizedBox(
                  width: sz * 1.4,
                  height: sz * 1.4,
                  child: Stack(alignment: Alignment.center, children: [
                    if (ride && !car && widget.acc.contains('a_scooter')) layer('scooter', 6.8, 28.7, 80),
                    if (ride && !car && widget.acc.contains('a_surf')) layer('surf', 15, 88, 70),
                    if (car)
                      // el animal va dentro del coche: solo se le ve la cabeza, como en la imagen
                      Positioned(
                          left: 0,
                          right: 0,
                          bottom: sz * 0.2,
                          child: Image.memory(sprite('car_${widget.animal.name}'),
                              fit: BoxFit.fitWidth, gaplessPlayback: true, filterQuality: FilterQuality.medium))
                    else
                    CustomPaint(
                        size: Size.square(sz),
                        painter: _AnimalPainter(
                            widget.animal, widget.mode, blink, widget.acc, widget.emotion, clap, _put.value,
                            egg: widget.egg, eggP: widget.eggProgress, stage: widget.stage, dirt: widget.dirt,
                            ocol: oc == null ? null : Color(oc), opat: op)),
                    for (final id in widget.acc)
                      if (!widget.egg && id.startsWith('c_')) _custom(id, sz),
                  ]),
                ),
              ),
            ),
            if (widget.mode == 2)
              for (int i = 0; i < 3; i++) _zzz((_c.value + i / 3) % 1, color),
          ]);
        },
      ),
    ));
  }

  Widget _zzz(double p, Color color) => Positioned(
        right: widget.size * 0.12 + p * 20,
        top: widget.size * 0.45 - p * widget.size * 0.45,
        child: Opacity(
          opacity: sin(p * pi).clamp(0.0, 1.0).toDouble(),
          child: Text('Z',
              style: TextStyle(
                  fontSize: 14 + p * 16,
                  fontWeight: FontWeight.w800,
                  color: color.withAlpha(230))),
        ),
      );
}

// Estrellitas que parpadean alrededor del unicornio (sin halo)
class _StarsPainter extends CustomPainter {
  final double t;
  _StarsPainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    const pos = [Offset(0.12, 0.3), Offset(0.88, 0.2), Offset(0.84, 0.62), Offset(0.2, 0.7)];
    for (int i = 0; i < pos.length; i++) {
      final k = 0.75 + 0.25 * sin((t + i / 4) * 2 * pi);
      final o = Offset(s.width * pos[i].dx, s.height * pos[i].dy);
      final r = s.width * 0.05 * k;
      final path = Path();
      for (int j = 0; j < 10; j++) {
        final rr = j.isEven ? r : r * 0.45;
        final an = -pi / 2 + j * pi / 5;
        final q = Offset(o.dx + rr * cos(an), o.dy + rr * sin(an));
        j == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = const Color(0xFFFFE066));
      canvas.drawPath(
          path,
          Paint()
            ..color = const Color(0xFFD99A1E)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..strokeJoin = StrokeJoin.round);
    }
  }

  @override
  bool shouldRepaint(_StarsPainter o) => o.t != t;
}

class _AuraPainter extends CustomPainter {
  final double t;
  final Color color;
  _AuraPainter(this.t, this.color);

  @override
  void paint(Canvas canvas, Size s) {
    for (int i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1;
      canvas.drawCircle(
          s.center(Offset.zero),
          s.width * (0.3 + 0.2 * p),
          Paint()
            ..color = color.withAlpha((255 * 0.22 * (1 - p)).round())
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5);
    }
  }

  @override
  bool shouldRepaint(_AuraPainter o) => o.t != t;
}

class _AnimalPainter extends CustomPainter {
  final Animal a;
  final int mode;
  final bool blink;
  final List<String> acc;
  final String? emo;
  final double clap; // aplauso: -1 = no, 0..1 = ciclo
  final double put; // 0..1 animación de ponerse las gafas / el antifaz
  final bool egg;
  final double eggP;
  final int stage;
  final int dirt;
  final Color? ocol; // color elegido del atuendo adulto
  final int opat; // estampado elegido (0 = liso)
  _AnimalPainter(this.a, this.mode, this.blink, this.acc, this.emo, this.clap, this.put,
      {this.egg = false, this.eggP = 0, this.stage = 2, this.dirt = 0, this.ocol, this.opat = 0});

  _Pal get p => stage == 1 ? _babyPals[a]! : _teenPals[a]!; // colores pastel de las imágenes
  Color get _iris => stage >= 1
      ? (a == Animal.tigre ? const Color(0xFFC98A1E) : const Color(0xFF7C6BC4)) // ojos ámbar del león // ojos violeta brillantes de bebé
      : a == Animal.cerdo
      ? const Color(0xFF7A4A33)
      : (a == Animal.unicornio
          ? const Color(0xFF6C8CD5)
          : (a == Animal.tigre ? const Color(0xFFD18B16) : const Color(0xFFF2A11B)));
  static const ink = Color(0xFF3B2A3A);

  Paint _f(Color c) => Paint()..color = c;
  Paint _l(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  Paint _g(Rect r, Color hi, Color lo) => Paint()
    ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.5), radius: 1.0, colors: [hi, lo])
        .createShader(r);

  Offset get _hl => clap >= 0
      ? Offset(50 - (3 + 11 * (0.5 + 0.5 * cos(clap * 2 * pi))), 62)
      : emo == 'fight'
      ? Offset(23 + 3 * sin(DateTime.now().millisecondsSinceEpoch / 140), 34)
      : (mode == 0
          ? Offset.lerp(stage == 1 && !_babyHold ? const Offset(41, 63) : const Offset(22, 56), const Offset(37, 62), Curves.easeOutCubic.transform(min(1.0, put * 1.4)))!
          : (mode == 2 ? const Offset(40, 73) : (stage == 1 && !_babyHold ? const Offset(41, 63) : const Offset(22, 56))));

  // mano a una distancia corta del hombro (brazo de tamaño real)
  Offset get _hand {
    const sh = Offset(34, 58);
    final v = _hl - sh;
    final len = v.distance;
    return len <= 14 ? _hl : sh + v * (14 / len);
  }

  // zarpa con garras (tigre, cocodrilo) o pezuña (cerdo, unicornio)
  void _paw(Canvas c, Offset hand) {
    final ang = atan2(hand.dy - 58, hand.dx - 34);
    c.save();
    c.translate(hand.dx, hand.dy);
    c.rotate(ang);
    final blob = Rect.fromCenter(center: const Offset(1, 0), width: 8, height: 7);
    c.drawOval(blob, _f(p.base));
    c.drawOval(blob, _l(p.line, 1));
    switch (a) {
      case Animal.cerdo:
        for (final dy in [-1.9, 1.9]) {
          final hoofP = Rect.fromCenter(center: Offset(5.5, dy), width: 4.6, height: 3.6);
          c.drawOval(hoofP, _f(p.accent));
          c.drawOval(hoofP, _l(p.line, 0.8));
        }
        break;
      case Animal.unicornio:
        final hoofU = RRect.fromRectAndRadius(
            Rect.fromCenter(center: const Offset(6, 0), width: 5.5, height: 6.5),
            const Radius.circular(2));
        c.drawRRect(hoofU, _f(p.accent));
        c.drawRRect(hoofU, _l(const Color(0xFFD99AB5), 0.8));
        break;
      case Animal.tigre:
      case Animal.cocodrilo:
        for (final dy in [-2.4, 0.0, 2.4]) {
          final claw = Path()
            ..moveTo(4.5, dy - 1.1)
            ..lineTo(8.6, dy)
            ..lineTo(4.5, dy + 1.1)
            ..close();
          c.drawPath(claw, _f(a == Animal.tigre ? const Color(0xFFFFF3E0) : Colors.white));
          c.drawPath(claw, _l(p.line, 0.6));
        }
        break;
    }
    c.restore();
  }

  Path _spark(Offset o, double r) => Path()
    ..moveTo(o.dx, o.dy - r)
    ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
    ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
    ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
    ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r)
    ..close();

  // destellos cuando las manos chocan al aplaudir
  void _claps(Canvas c) {
    if (clap < 0 || 50 - _hand.dx > 6) return;
    final k = _l(const Color(0xFFFFD43B), 1.4);
    c.drawLine(const Offset(50, 54), const Offset(50, 48), k);
    c.drawLine(const Offset(45, 55), const Offset(40, 51), k);
    c.drawLine(const Offset(55, 55), const Offset(60, 51), k);
  }

  // relieve y detalles propios de cada animal: brillo, pelaje, pecas, flequillo, escamas
  void _extras(Canvas c) {
    c.drawOval(Rect.fromCenter(center: const Offset(42, 18), width: 14, height: 6), _f(const Color(0x40FFFFFF)));
    if (a != Animal.cocodrilo) {
      final fur = _l(Color.lerp(p.line, p.base, 0.45)!, 0.7);
      _both(c, () {
        c.drawLine(const Offset(26.5, 38), const Offset(24.5, 40), fur);
        c.drawLine(const Offset(27.5, 43), const Offset(25.2, 44.5), fur);
        c.drawLine(const Offset(30, 47), const Offset(28.2, 49.5), fur);
      });
    }
    switch (a) {
      case Animal.cerdo:
        for (final q in [const Offset(42, 37), const Offset(45, 36), const Offset(55, 37), const Offset(58, 36.5)]) {
          c.drawCircle(q, 0.7, _f(p.line));
        }
        break;
      case Animal.unicornio:
        _both(c, () {
          for (final q in const [[33.5, 27.5, 30.5, 25.5], [32.5, 30.5, 29.0, 29.5]]) {
            c.drawLine(Offset(q[0], q[1]), Offset(q[2], q[3]), _l(p.line, 1.1));
          }
          c.drawOval(Rect.fromCenter(center: const Offset(30.5, 41.5), width: 8.5, height: 5), _f(const Color(0x66FF8FB8)));
          c.drawPath(_spark(const Offset(27, 46.5), 2.4), _f(const Color(0xFFFFE27A)));
        });
        break;
      case Animal.tigre:
        c.drawLine(const Offset(50, 44), const Offset(50, 46.5), _l(p.line, 0.8));
        _both(c, () {
          for (final o in const [Offset(36, 46), Offset(38.5, 47.5), Offset(34, 48.2)]) {
            c.drawCircle(o, 0.55, _f(p.line));
          }
        });
        break;
      case Animal.cocodrilo:
        for (final cr in [const Offset(45, 10), const Offset(50, 7.5), const Offset(55, 10)]) {
          c.drawCircle(cr + const Offset(0, 1), 3.1, _f(p.accent));
          c.drawCircle(cr + const Offset(0, 1), 3.1, _l(p.line, 0.8));
        }
        break;
    }
  }

  // complementos que van detrás del cuerpo (capa y alas)
  void _back(Canvas c) {
    for (final id in acc) {
      if (id == 'a_cape') {
        final cape = Path()
          ..moveTo(34, 52)
          ..lineTo(19, 92)
          ..quadraticBezierTo(50, 101, 81, 92)
          ..lineTo(66, 52)
          ..close();
        c.drawPath(cape, _f(const Color(0xFFD32F2F)));
        c.drawPath(cape, _l(const Color(0xFF8E1B1B), 1.1));
        c.drawPath(
            Path()
              ..moveTo(40, 56)
              ..lineTo(32, 90)
              ..quadraticBezierTo(50, 96, 68, 90)
              ..lineTo(60, 56)
              ..close(),
            _f(const Color(0xFFB71C1C)));
      } else if (id == 'a_butterfly') {
        _both(c, () {
          final up = Path()
            ..moveTo(37, 60)
            ..cubicTo(8, 26, -4, 54, 16, 68)
            ..close();
          final lo = Path()
            ..moveTo(37, 66)
            ..cubicTo(8, 66, 6, 92, 30, 86)
            ..close();
          c.drawPath(up, _g(up.getBounds(), const Color(0xFFFFC2E0), const Color(0xFFFF7EB6)));
          c.drawPath(lo, _g(lo.getBounds(), const Color(0xFFB9E3FF), const Color(0xFF7EB6FF)));
          c.drawPath(up, _l(p.line, 1.1));
          c.drawPath(lo, _l(p.line, 1.1));
          c.drawCircle(const Offset(18, 52), 3, _f(const Color(0xAAFFFFFF)));
          c.drawCircle(const Offset(22, 80), 2.4, _f(const Color(0xAAFFFFFF)));
        });
      } else if (id == 'a_backpack') {
        final pk = RRect.fromRectAndRadius(const Rect.fromLTRB(25, 42, 75, 88), const Radius.circular(10));
        c.drawRRect(pk, _g(pk.outerRect, const Color(0xFFFFB46B), const Color(0xFFE5782A)));
        c.drawRRect(pk, _l(const Color(0xFFA9531A), 1.2));
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(32, 70, 68, 86), const Radius.circular(5)), _f(const Color(0xFFFFC992)));
      } else if (id == 'a_wings') {
        _both(c, () {
          final wing = Path()
            ..moveTo(36, 58)
            ..cubicTo(10, 38, 2, 64, 14, 74)
            ..cubicTo(18, 70, 22, 76, 32, 72)
            ..close();
          c.drawPath(wing, _f(Colors.white));
          c.drawPath(wing, _l(const Color(0xFF9CC9F5), 1.2));
        });
      }
    }
  }

  // dibuja f y su reflejo (lado derecho)
  void _both(Canvas c, void Function() f) {
    f();
    c.save();
    c.translate(100, 0);
    c.scale(-1, 1);
    f();
    c.restore();
  }

  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 100);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 95), width: 54, height: 6),
        _f(const Color(0x22000000)));
    if (egg) {
      _egg(c);
      c.restore();
      return;
    }
    if (stage == 2) _skate(c); // mediano: patinete bajo los pies
    c.save();
    _bodyXf(c);
    _tail(c);
    c.restore();
    if (a == Animal.unicornio) {
      c.save();
      _headXf(c);
      _flameMane(c);
      c.restore();
    }
    c.save();
    _bodyXf(c);
    _back(c);
    _feet(c);
    _boots(c);
    _body(c);
    _neck(c);
    _armLines(c);
    _clothes(c);
    _skirts(c);
    _sleeves(c);
    if (acc.contains('a_skates')) _skates(c); // patines
    if (stage == 1) _babyWear(c); // ropa y objetos de bebé comprados
    if (stage == 2 && mode != 2) _teenGear(c); // adolescente: chaleco, bandana y tatuajes
    if (stage == 3 && mode != 2) _adultGear(c); // adulto: abogado, pintor, maga o atleta
    if (mode == 2) _pillow(c);
    if (mode == 0 && clap < 0) {
      c.save();
      c.translate(0, -10 + (1 - Curves.easeOutCubic.transform(min(1.0, max(0.0, put * 1.4 - 0.2)))) * 30);
      _book(c);
      c.restore();
    }
    if (stage == 1 && mode != 0 && mode != 2 && !_babyHold && !acc.contains('b_teddy') && !acc.contains('b_muslin')) _starProp(c); // bebé: sujeta una estrella sonriente con las dos patitas
    _paws(c);
    if (stage == 1 && mode != 0 && acc.contains('b_muslin')) _muslin(c); // envuelve cuerpo y patitas
    _claps(c);
    _accessories(c, neck: true);
    c.restore();
    c.save();
    _headXf(c);
    _ears(c);
    _head(c);
    if (stage == 1 && acc.contains('b_suit') && !acc.contains('b_bonnet')) _bonnet(c); // gorro del trajecito
    c.save();
    if (stage == 1) {
      c.translate(50, 38); // bebé: ojos y carita más grandes
      c.scale(1.1);
      c.translate(-50, -38);
    }
    _face(c);
    c.restore();
    _extras(c);
    _outfit(c);
    _ageTraits(c);
    c.restore();
    _accessories(c);
    _dirtOverlay(c);
    c.restore();
  }

  // ---------------- proporciones por edad ----------------
  // bebé: cabeza grande y cuerpo pequeño · mediano: normal · adulto: cuerpo más grande y cabeza más pequeña
  double get _bs => stage == 1 ? 0.84 : (stage == 3 ? 1.08 : 1.0);
  double get _hs => stage == 1 ? 1.16 : (stage == 3 ? 0.95 : 1.0);

  void _bodyXf(Canvas c) {
    c.translate(50, 90);
    c.scale(_bs);
    c.translate(-50, -90);
  }

  void _headXf(Canvas c) {
    c.translate(0, -_hUp);
    c.translate(50, 33);
    c.scale(_hs);
    c.translate(-50, -33);
  }

  // rasgos propios: bebé = mechón de pelo · adulto = cejas, colmillos o destellos
  void _ageTraits(Canvas c) {
    if (emo == 'focus') {
      // líneas de tensión de cómic: «estoy concentrado»
      _both(c, () {
        for (final l in const [
          [Offset(22, 15), Offset(16, 11)],
          [Offset(20, 22), Offset(13, 20)],
          [Offset(21, 29), Offset(14, 30)],
        ]) {
          c.drawLine(l[0], l[1], _l(const Color(0xFF8E7CC3), 1.6));
        }
      });
    }
    if (stage == 1) {
      c.drawPath(
          Path()
            ..moveTo(47, 11)
            ..quadraticBezierTo(44, 3, 51, 4)
            ..quadraticBezierTo(48, 7, 53, 11),
          _l(p.line, 1.6));
      _babyDeco(c);
    } else if (stage == 2) {
      _teenDeco(c);
    } else if (stage == 3) {
      if (emo != 'focus' && emo != 'fight' && emo != 'sad') {
        _both(c, () => c.drawPath(
            Path()
              ..moveTo(33, 26.5)
              ..quadraticBezierTo(38.5, 22.5, 44, 26),
            _l(p.line, 1.8)));
      }
      _adultDeco(c);
    }
  }

  bool get _hasGlasses => stage >= 2 && acc.any((id) => id.startsWith('g_'));

  // tela del atuendo con el estampado elegido (recortado a la prenda)
  void _fabric(Canvas c, Path p, Color base) {
    c.drawPath(p, _f(base));
    if (opat == 0) return;
    final pc = base.computeLuminance() > 0.5 ? const Color(0xFF6A5BB0) : const Color(0xFFFFE27A);
    c.save();
    c.clipPath(p);
    final b = p.getBounds();
    if (opat == 3) {
      for (double x = b.left + 2; x < b.right; x += 5) {
        c.drawLine(Offset(x, b.top), Offset(x, b.bottom), _l(pc.withAlpha(150), 1.3));
      }
    } else {
      var row = 0;
      for (double y = b.top + 3; y < b.bottom; y += 8, row++) {
        for (double x = b.left + 3 + (row % 2) * 4; x < b.right; x += 8) {
          final o = Offset(x, y);
          switch (opat) {
            case 1:
              c.drawPath(_starP(o, 1.8), _f(pc));
              break;
            case 2:
              c.drawPath(
                  Path()
                    ..moveTo(o.dx, o.dy - 2.6)
                    ..quadraticBezierTo(o.dx + 2.6, o.dy, o.dx, o.dy + 2)
                    ..quadraticBezierTo(o.dx - 2.6, o.dy, o.dx, o.dy - 2.6),
                  _f(const Color(0xFFFF8A3D)));
              c.drawCircle(o.translate(0, 0.8), 0.8, _f(const Color(0xFFFFE27A)));
              break;
            case 4:
              c.drawPath(_heartP(o, 1.9), _f(const Color(0xFFFF8FB8)));
              break;
            case 5:
              c.drawCircle(o, 1.2, _f(pc.withAlpha(190)));
              break;
            case 6:
              c.drawCircle(o, 1.9, _f(pc));
              c.drawCircle(o.translate(0.9, -0.4), 1.7, _f(base));
              break;
          }
        }
      }
    }
    c.restore();
  }

  // gafas: corazón, estrella, de sol y cuadradas
  void _glasses(Canvas c, String id) {
    const frame = {'g_heart': Color(0xFFE0568F), 'g_star': Color(0xFFE0A93A), 'g_sun': Color(0xFF111111), 'g_square': Color(0xFF3A3640)};
    final fc = frame[id]!;
    _both(c, () {
      const o = Offset(39, 31.5);
      switch (id) {
        case 'g_heart':
          final h = _heartP(o.translate(0, 1.5), 6.4);
          c.drawPath(h, _f(const Color(0x88FFB3D1)));
          c.drawPath(h, _l(fc, 1.5));
          break;
        case 'g_star':
          final st = _starP(o, 7.6);
          c.drawPath(st, _f(const Color(0x88FFE27A)));
          c.drawPath(st, _l(fc, 1.4));
          break;
        case 'g_sun':
          final r = RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: 15, height: 11), const Radius.circular(4.5));
          c.drawRRect(r, _f(const Color(0xEE2B2B33)));
          c.drawRRect(r, _l(fc, 1.5));
          c.drawLine(const Offset(34, 28.5), const Offset(37, 27.8), _l(const Color(0x88FFFFFF), 1.2));
          break;
        default:
          final sq = RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: 15, height: 11), const Radius.circular(1.6));
          c.drawRRect(sq, _f(const Color(0x33FFFFFF)));
          c.drawRRect(sq, _l(fc, 1.7));
      }
      c.drawLine(const Offset(31.5, 30), const Offset(26.5, 27.5), _l(fc, 1.3));
    });
    c.drawLine(const Offset(46.5, 31), const Offset(53.5, 31), _l(fc, 1.5));
  }

  // ---------------- adulto (según las imágenes de referencia) ----------------
  void _sleeve(Canvas c, Color col, double w) {
    final end = Offset.lerp(const Offset(34, 58), _hand, 0.86)!;
    _both(c, () {
      c.drawLine(const Offset(34, 58), end, _l(const Color(0x33000000), w + 2));
      c.drawLine(const Offset(34, 58), end, _l(col, w));
    });
  }

  Path _jacket() => Path()
    ..moveTo(29, 57)
    ..quadraticBezierTo(33, 51, 41, 51)
    ..lineTo(48, 66)
    ..lineTo(47.5, 88)
    ..quadraticBezierTo(37, 90, 31, 86)
    ..quadraticBezierTo(28, 72, 29, 57)
    ..close();

  void _adultGear(Canvas c) {
    switch (a) {
      case Animal.tigre:
        _lawyer(c);
        break;
      case Animal.cocodrilo:
        _painter(c);
        break;
      case Animal.cerdo:
        _wizard(c);
        break;
      case Animal.unicornio:
        _athlete(c);
        break;
    }
  }

  // león abogado: traje oscuro, corbata lila con estrellas y maletín
  void _lawyer(Canvas c) {
    final suit = ocol ?? const Color(0xFF3A3640);
    _sleeve(c, suit, 10.5);
    c.drawRect(const Rect.fromLTRB(46, 53, 54, 88), _f(const Color(0xFFE3DAF5)));
    final jk = _jacket();
    _both(c, () {
      _fabric(c, jk, suit);
      c.drawPath(jk, _l(const Color(0xFF22202A), 1));
      c.drawLine(const Offset(41, 51), const Offset(48, 66), _l(const Color(0xFF5A5565), 1.2));
    });
    final tie = Path()
      ..moveTo(48.4, 55)
      ..lineTo(51.6, 55)
      ..lineTo(52.4, 58)
      ..lineTo(51, 76)
      ..lineTo(50, 78)
      ..lineTo(49, 76)
      ..lineTo(47.6, 58)
      ..close();
    c.drawPath(tie, _f(const Color(0xFF6C5BB5)));
    for (final y in [60.0, 65.0, 70.0]) {
      c.drawCircle(Offset(50, y), 0.7, _f(const Color(0xFFFFE27A)));
    }
    c.drawPath(_starP(const Offset(35, 61), 1.9), _f(const Color(0xFFFFD84D)));
    c.drawPath(_starP(const Offset(33, 66), 1.6), _f(const Color(0xFFFFD84D)));
    c.drawCircle(const Offset(63, 60), 1.9, _f(Colors.white));
    c.drawRect(const Rect.fromLTRB(59, 66, 65, 69), _f(const Color(0xFFE3DAF5)));
    _both(c, () {
      c.drawOval(Rect.fromCenter(center: const Offset(38, 91.5), width: 19, height: 9), _f(const Color(0xFF1F1D26)));
      c.drawLine(const Offset(33, 89.5), const Offset(40, 89), _l(const Color(0x55FFFFFF), 1));
    });
    final hl = _hand;
    final bc = Rect.fromCenter(center: Offset(hl.dx - 1, hl.dy + 15), width: 18, height: 13);
    c.drawLine(Offset(hl.dx - 1, hl.dy + 2), Offset(hl.dx - 1, bc.top), _l(const Color(0xFF4E2E24), 1.6));
    final rr = RRect.fromRectAndRadius(bc, const Radius.circular(2.4));
    c.drawRRect(rr, _f(const Color(0xFF7B4A3A)));
    c.drawRRect(rr, _l(const Color(0xFF4E2E24), 1));
    c.drawRect(Rect.fromCenter(center: Offset(bc.center.dx, bc.top + 3), width: 3, height: 2.4),
        _f(const Color(0xFFE8B23A)));
  }

  // dragón pintor: chaqueta salpicada, bandana, paleta, pincel y bolso
  void _painter(Canvas c) {
    final lil = ocol ?? const Color(0xFFB9A3E3);
    _sleeve(c, lil, 10.5);
    c.drawRect(const Rect.fromLTRB(46, 53, 54, 88), _f(Colors.white));
    for (double y = 57; y < 88; y += 5) {
      c.drawLine(Offset(46, y), Offset(54, y), _l(lil, 1.6));
    }
    final jk = _jacket();
    _both(c, () {
      _fabric(c, jk, lil);
      c.drawPath(jk, _l(const Color(0xFF8E7CC3), 1));
    });
    const dots = [Offset(34, 64), Offset(38, 74), Offset(60, 80), Offset(56, 68), Offset(33, 81), Offset(62, 64)];
    const cols = [0xFFF6A9C8, 0xFF8ED1F2, 0xFFFFE27A, 0xFFA9E3CA, 0xFFF6A9C8, 0xFF8ED1F2];
    for (int i = 0; i < dots.length; i++) {
      c.drawCircle(dots[i], 1.4, _f(Color(cols[i])));
    }
    c.drawCircle(const Offset(61, 60), 1.9, _f(Colors.white));
    final bd = Path()
      ..moveTo(37, 54)
      ..quadraticBezierTo(50, 61, 63, 54)
      ..lineTo(50, 71)
      ..close();
    c.drawPath(bd, _f(lil));
    c.drawPath(bd, _l(const Color(0xFF8E7CC3), 0.9));
    for (final o in const [Offset(44, 58), Offset(56, 58), Offset(50, 64)]) {
      c.drawPath(_starP(o, 1.5), _f(const Color(0xFFFFF1A8)));
    }
    c.drawLine(const Offset(40, 53), const Offset(66, 82), _l(const Color(0xFF8A5A3A), 1.8));
    final bag = RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(67, 84), width: 13, height: 10), const Radius.circular(2));
    c.drawRRect(bag, _f(const Color(0xFFA06A48)));
    c.drawRRect(bag, _l(const Color(0xFF6E4630), 1));
    final hl = _hand;
    final pal = Rect.fromCenter(center: Offset(hl.dx - 2, hl.dy + 10), width: 18, height: 12);
    c.drawOval(pal, _f(const Color(0xFFE8C9A0)));
    c.drawOval(pal, _l(const Color(0xFF9A7B52), 1));
    const bl = [Offset(-6, -2), Offset(-2, -4), Offset(2, -1), Offset(-4, 2)];
    const bc = [0xFFF6A9C8, 0xFF8ED1F2, 0xFFFFE27A, 0xFFA9E3CA];
    for (int i = 0; i < bl.length; i++) {
      c.drawCircle(pal.center + bl[i], 1.8, _f(Color(bc[i])));
    }
    final rx = 100 - hl.dx;
    c.drawLine(Offset(rx + 1, hl.dy + 1), Offset(rx + 9, hl.dy - 20), _l(const Color(0xFF8A5A3A), 1.6));
    c.drawLine(Offset(rx + 9, hl.dy - 20), Offset(rx + 10.4, hl.dy - 24), _l(const Color(0xFFF6A9C8), 2.8));
  }

  // cerdita maga: vestido lila, capa estrellada y varita
  void _wizard(Canvas c) {
    final cape = ocol ?? const Color(0xFF6A5BB0);
    const gold = Color(0xFFE8B23A), ruf = Color(0xFFF3B6D4);
    final dress = Path()
      ..moveTo(33, 70)
      ..lineTo(67, 70)
      ..lineTo(73, 91)
      ..lineTo(27, 91)
      ..close();
    c.drawPath(dress, _f(const Color(0xFFC9B6EA)));
    c.drawPath(dress, _l(const Color(0xFF9C86CC), 0.9));
    for (double x = 30; x <= 70; x += 6.7) {
      c.drawCircle(Offset(x, 91), 3.2, _f(ruf));
    }
    _sleeve(c, cape, 12.5);
    final end = Offset.lerp(const Offset(34, 58), _hand, 0.86)!;
    _both(c, () => c.drawCircle(end, 4.6, _f(ruf)));
    final cp = Path()
      ..moveTo(29, 57)
      ..quadraticBezierTo(33, 51, 41, 51)
      ..lineTo(48, 64)
      ..lineTo(47, 88)
      ..quadraticBezierTo(34, 92, 24, 88)
      ..quadraticBezierTo(25, 70, 29, 57)
      ..close();
    _both(c, () {
      _fabric(c, cp, cape);
      c.drawPath(cp, _l(gold, 1.3));
      c.drawPath(_starP(const Offset(36, 66), 1.8), _f(const Color(0xFFFFE27A)));
      c.drawPath(_starP(const Offset(31, 78), 1.6), _f(const Color(0xFFFFE27A)));
      c.drawCircle(const Offset(40, 76), 2.2, _f(const Color(0xFFFFE27A)));
      c.drawCircle(const Offset(41, 75.4), 2.0, _f(cape));
    });
    c.drawCircle(const Offset(50, 56), 2.4, _l(gold, 1.3));
    final hl = _hand;
    c.drawLine(Offset(hl.dx + 1, hl.dy + 5), Offset(hl.dx - 9, hl.dy - 27), _l(const Color(0xFF8A6A4A), 1.8));
    final tip = Offset(hl.dx - 9.6, hl.dy - 30);
    c.drawPath(_starP(tip, 4.6), _f(const Color(0xFFEBDDFF)));
    c.drawPath(_starP(tip, 4.6), _l(gold, 0.9));
    c.drawPath(_starP(Offset(tip.dx - 7, tip.dy + 6), 1.6), _f(const Color(0xFFFFE27A)));
    c.drawPath(_starP(Offset(tip.dx + 6, tip.dy - 5), 1.4), _f(const Color(0xFFFFE27A)));
  }

  // unicornio atleta: camiseta con dorsal 77, medalla, pantalón corto, muñequeras y zapatillas con alas
  void _athlete(Canvas c) {
    final pur = ocol ?? const Color(0xFF8E6BD0);
    const gold = Color(0xFFE8B23A);
    final tank = Path()
      ..moveTo(36, 53)
      ..lineTo(44, 53)
      ..quadraticBezierTo(50, 60, 56, 53)
      ..lineTo(64, 53)
      ..lineTo(67, 70)
      ..lineTo(66, 84)
      ..lineTo(34, 84)
      ..lineTo(33, 70)
      ..close();
    _fabric(c, tank, pur);
    c.drawPath(tank, _l(const Color(0xFF6A4CAF), 1));
    c.drawLine(const Offset(36, 56), const Offset(34, 82), _l(gold, 1.2));
    c.drawLine(const Offset(64, 56), const Offset(66, 82), _l(gold, 1.2));
    c.drawRect(const Rect.fromLTRB(43, 64, 57, 76), _f(Colors.white));
    c.drawRect(const Rect.fromLTRB(43, 64, 57, 66.4), _f(const Color(0xFFF6A9C8)));
    for (final dx in [46.5, 51.5]) {
      final seven = Path()
        ..moveTo(dx, 68.4)
        ..lineTo(dx + 3.6, 68.4)
        ..lineTo(dx + 1, 74.6);
      c.drawPath(seven, _l(const Color(0xFF6A4CAF), 1.1));
    }
    final sh = Path()
      ..moveTo(33, 82)
      ..lineTo(67, 82)
      ..lineTo(70, 92)
      ..lineTo(52, 92)
      ..lineTo(50, 86)
      ..lineTo(48, 92)
      ..lineTo(30, 92)
      ..close();
    c.drawPath(sh, _f(const Color(0xFF7A5BC4)));
    c.drawPath(sh, _l(const Color(0xFF5B3FA3), 1));
    c.drawLine(const Offset(34, 83), const Offset(31.5, 91), _l(gold, 1.2));
    c.drawLine(const Offset(66, 83), const Offset(68.5, 91), _l(gold, 1.2));
    const rib = [0xFFF6A9C8, 0xFFFFE27A, 0xFFA9E3CA];
    for (int i = 0; i < 3; i++) {
      c.drawLine(Offset(43 + i * 1.6, 53), Offset(48.6 + i * 0.5, 70), _l(Color(rib[i]), 1.6));
      c.drawLine(Offset(57 - i * 1.6, 53), Offset(51.4 - i * 0.5, 70), _l(Color(rib[i]), 1.6));
    }
    c.drawCircle(const Offset(50, 72.6), 3.8, _f(gold));
    c.drawPath(_starP(const Offset(50, 72.6), 2.4), _f(Colors.white));
    final w = Offset.lerp(const Offset(34, 58), _hand, 0.88)!;
    _both(c, () {
      c.drawCircle(w, 3.6, _f(const Color(0xFFF6A9C8)));
      c.drawCircle(w, 3.6, _l(gold, 1));
    });
    _both(c, () {
      c.drawOval(Rect.fromCenter(center: const Offset(38, 91.5), width: 19, height: 9), _f(const Color(0xFFD9CCF7)));
      c.drawOval(Rect.fromCenter(center: const Offset(38, 91.5), width: 19, height: 9), _l(const Color(0xFF8E7CC3), 1));
      c.drawPath(_starP(const Offset(38, 91.5), 2.2), _f(gold));
      c.drawPath(
          Path()
            ..moveTo(29, 89)
            ..lineTo(24, 85)
            ..lineTo(28, 92)
            ..close(),
          _f(gold));
    });
  }

  // accesorios de la cabeza del adulto
  void _adultDeco(Canvas c) {
    const gold = Color(0xFFE8B23A);
    switch (a) {
      case Animal.tigre:
        c.drawCircle(const Offset(73.5, 31), 2.2, _l(gold, 1.2));
        _both(c, () {
          c.drawLine(const Offset(37, 44), const Offset(26, 42), _l(const Color(0xFF8B6B5A), 0.7));
          c.drawLine(const Offset(37, 46.5), const Offset(26, 47.5), _l(const Color(0xFF8B6B5A), 0.7));
        });
        break;
      case Animal.cocodrilo:
        if (_hasGlasses) break;
        _both(c, () {
          c.drawCircle(const Offset(39, 31), 8.4, _f(const Color(0x1AFFFFFF)));
          c.drawCircle(const Offset(39, 31), 8.4, _l(const Color(0xFFD9A441), 1.4));
          c.drawLine(const Offset(30.6, 30), const Offset(26, 27), _l(const Color(0xFFD9A441), 1.2));
        });
        c.drawLine(const Offset(47.4, 30), const Offset(52.6, 30), _l(const Color(0xFFD9A441), 1.4));
        break;
      case Animal.cerdo:
        c.drawCircle(const Offset(73.5, 31), 2.2, _l(gold, 1.2));
        const hat = Color(0xFF7567B8);
        final cone = Path()
          ..moveTo(28, 17)
          ..lineTo(50, -10)
          ..quadraticBezierTo(60, -16, 66, -8)
          ..quadraticBezierTo(62, -9, 60, -4)
          ..lineTo(72, 17)
          ..close();
        c.drawPath(cone, _f(hat));
        c.drawPath(cone, _l(const Color(0xFF4B3F8A), 1));
        final brim = Rect.fromCenter(center: const Offset(50, 17), width: 62, height: 10);
        c.drawOval(brim, _f(hat));
        c.drawOval(brim, _l(const Color(0xFF4B3F8A), 1));
        c.drawLine(const Offset(31, 14.5), const Offset(69, 14.5), _l(const Color(0xFF5B4D9E), 3));
        c.drawPath(_starP(const Offset(46, 4), 2.2), _f(const Color(0xFFFFE27A)));
        c.drawPath(_starP(const Offset(57, 8), 1.8), _f(const Color(0xFFFFE27A)));
        c.drawPath(_starP(const Offset(66, -6), 2.4), _f(const Color(0xFFFFE27A)));
        break;
      case Animal.unicornio:
        final hb = Path()
          ..moveTo(27, 25)
          ..quadraticBezierTo(50, 12, 73, 25);
        c.drawPath(hb, _l(const Color(0xFFC9A6F0), 4.5));
        c.drawPath(hb, _l(gold, 0.9));
        c.drawPath(_starP(const Offset(65, 19), 2.8), _f(const Color(0xFFFFE27A)));
        break;
    }
  }

  // ---------------- adolescente (según las imágenes de referencia) ----------------
  void _teenGear(Canvas c) {
    if (a == Animal.cocodrilo) {
      for (final o in const [Offset(40, 54.5), Offset(44.5, 57), Offset(50, 58), Offset(55.5, 57), Offset(60, 54.5)]) {
        c.drawCircle(o, 1.2, _f(const Color(0xFFC9C9D6)));
      }
    }
    // chaleco de cuero negro
    final panel = Path()
      ..moveTo(30, 58)
      ..quadraticBezierTo(34, 52, 42, 52)
      ..lineTo(47, 62)
      ..lineTo(46, 82)
      ..quadraticBezierTo(37, 84, 32, 80)
      ..quadraticBezierTo(29, 68, 30, 58)
      ..close();
    _both(c, () {
      c.drawPath(panel, _f(const Color(0xFF2B2B33)));
      c.drawPath(panel, _l(const Color(0xFF5A5A68), 1));
      c.drawLine(const Offset(42, 52), const Offset(47, 62), _l(const Color(0xFF7A7A8A), 1.2));
    });
    c.drawLine(const Offset(46.2, 64), const Offset(46.2, 82), _l(const Color(0xFF9A9AAA), 0.8));
    // parches: calavera, estrella y corazón
    c.drawCircle(const Offset(58, 71), 3.2, _f(Colors.white));
    c.drawRect(Rect.fromCenter(center: const Offset(58, 74.2), width: 3.6, height: 2.4), _f(Colors.white));
    c.drawCircle(const Offset(56.8, 70.8), 0.8, _f(const Color(0xFF2B2B33)));
    c.drawCircle(const Offset(59.2, 70.8), 0.8, _f(const Color(0xFF2B2B33)));
    c.drawPath(_starP(const Offset(36, 69), 2.6), _f(const Color(0xFFFFE27A)));
    c.drawPath(_heartP(const Offset(35, 61), 1.8), _f(const Color(0xFFFF8FB8)));
    // bandana lila con estrellas
    final bd = Path()
      ..moveTo(37, 54)
      ..quadraticBezierTo(50, 61, 63, 54)
      ..lineTo(50, 71)
      ..close();
    c.drawPath(bd, _f(const Color(0xFFB9A3E3)));
    c.drawPath(bd, _l(const Color(0xFF8E7CC3), 0.9));
    for (final o in const [Offset(44, 58), Offset(56, 58), Offset(50, 64), Offset(50, 59.6)]) {
      c.drawPath(_starP(o, 1.5), _f(const Color(0xFFFFF1A8)));
    }
    final kn = Path()
      ..moveTo(62, 54)
      ..lineTo(69.5, 50)
      ..lineTo(68.5, 58.5)
      ..close();
    c.drawPath(kn, _f(const Color(0xFFB9A3E3)));
    c.drawPath(kn, _l(const Color(0xFF8E7CC3), 0.9));
    // tatuajes en los brazos: estrella, ancla y llama
    final lm = Offset.lerp(const Offset(34, 58), _hl, 0.5)!;
    c.drawPath(_starP(lm, 2.2), _l(const Color(0xFF7FB4D9), 0.9));
    final rm = Offset(100 - lm.dx, lm.dy);
    final ink2 = _l(const Color(0xFF5B8FBF), 0.9);
    c.drawLine(rm.translate(0, -2.4), rm.translate(0, 2.4), ink2);
    c.drawLine(rm.translate(-1.6, -1.2), rm.translate(1.6, -1.2), ink2);
    c.drawArc(Rect.fromCenter(center: rm.translate(0, 1.2), width: 4.4, height: 3.6), 0.2, pi - 0.4, false, ink2);
    c.drawPath(
        Path()
          ..moveTo(rm.dx + 2.6, rm.dy + 5.6)
          ..quadraticBezierTo(rm.dx + 0.6, rm.dy + 3.6, rm.dx + 2.2, rm.dy + 1.8)
          ..quadraticBezierTo(rm.dx + 2.4, rm.dy + 3.4, rm.dx + 3.8, rm.dy + 3.6)
          ..quadraticBezierTo(rm.dx + 4.6, rm.dy + 5.2, rm.dx + 2.6, rm.dy + 5.6),
        _f(const Color(0xFFFF9F43)));
  }

  void _teenDeco(Canvas c) {
    c.drawCircle(const Offset(73.5, 31), 2.2, _l(const Color(0xFFE8B23A), 1.2)); // aro dorado
    if (a == Animal.unicornio) {
      final h = Rect.fromCenter(center: const Offset(46, -6), width: 22, height: 5); // aureola
      c.drawOval(h, _l(const Color(0x55FFE27A), 3.2));
      c.drawOval(h, _l(const Color(0xFFE8B23A), 1));
    } else if (a == Animal.cocodrilo) {
      c.drawLine(const Offset(57, 18), const Offset(61, 27), _l(const Color(0xFFE58AA0), 1.5)); // cicatriz
      c.drawLine(const Offset(58.2, 21), const Offset(60.6, 20), _l(const Color(0xFFE58AA0), 1));
    }
  }

  // manchas marrones suaves y líneas de mal olor según el nivel de suciedad
  void _dirtOverlay(Canvas c) {
    if (dirt <= 0) return;
    const spots = [Offset(36, 70), Offset(62, 76), Offset(48, 84), Offset(32, 40), Offset(68, 32), Offset(52, 60), Offset(40, 52), Offset(60, 46)];
    final n = dirt == 1 ? 3 : (dirt == 2 ? 6 : 8);
    for (int i = 0; i < n; i++) {
      c.drawCircle(spots[i], 2.2 + dirt * 0.9 + (i % 3) * 0.6, _f(Color(0xFF8B5E3C).withAlpha(55 + dirt * 28)));
    }
    if (dirt >= 2) {
      final t = DateTime.now().millisecondsSinceEpoch / 600.0;
      for (final dx in [-8.0, 0.0, 8.0]) {
        c.drawPath(
            Path()
              ..moveTo(50 + dx, 4)
              ..cubicTo(47 + dx, sin(t + dx) * 1.5, 53 + dx, -4, 50 + dx, -8),
            _l(const Color(0x668B5E3C), 1.1));
      }
    }
  }

  // patines rosas con puño menta y ruedas lilas (según las imágenes)
  void _skates(Canvas c) {
    _both(c, () {
      final plate = RRect.fromRectAndRadius(const Rect.fromLTWH(27, 91.5, 22, 3), const Radius.circular(1.5));
      c.drawRRect(plate, _f(const Color(0xFFC9B6EA)));
      c.drawRRect(plate, _l(const Color(0xFF7E6A9F), 0.8));
      c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(25.5, 92, 3, 3), const Radius.circular(1)),
          _f(const Color(0xFFF3E3C6)));
      for (final x in [30.0, 38.0, 46.0]) {
        c.drawCircle(Offset(x, 97), 2.5, _f(const Color(0xFFC9A6F0)));
        c.drawCircle(Offset(x, 97), 2.5, _l(const Color(0xFF6E5A8E), 0.8));
        c.drawCircle(Offset(x, 97), 0.8, _f(Colors.white));
      }
      final boot = Path()
        ..moveTo(29, 82)
        ..lineTo(44, 82)
        ..lineTo(45, 89)
        ..quadraticBezierTo(48, 90.5, 48, 91.5)
        ..lineTo(28, 91.5)
        ..lineTo(28, 86)
        ..close();
      c.drawPath(boot, _f(const Color(0xFFF6B8D2)));
      c.drawPath(boot, _l(const Color(0xFF8A5A70), 0.9));
      c.drawRect(const Rect.fromLTWH(29, 81.6, 15, 3), _f(const Color(0xFFA9E3CA)));
      for (final y in [86.0, 88.5]) {
        c.drawLine(Offset(33, y), Offset(41, y), _l(const Color(0xFFA9E3CA), 0.9));
      }
      c.drawPath(_starP(const Offset(42, 88.4), 1.5), _f(const Color(0xFFFFE27A)));
    });
  }

  // ---------------- ropa y objetos de bebé comprados en la tienda ----------------
  bool get _babyHold => acc.contains('b_bottle') || acc.contains('b_rattle');

  void _babyWear(Canvas c) {
    if (acc.contains('b_suit')) _suit(c);
    if (acc.contains('b_diaper')) _diaper(c);
    if (mode != 0 && mode != 2) {
      if (acc.contains('b_bottle')) _bottle(c);
      if (acc.contains('b_rattle')) _rattle(c);
      if (acc.contains('b_teddy')) {
        // sobre el brazo, meciéndose; la patita queda por delante
        c.save();
        c.translate(39, 66);
        c.rotate(-0.16 + 0.08 * sin(DateTime.now().millisecondsSinceEpoch / 450));
        c.scale(0.95);
        c.translate(-50, -66);
        _teddy(c);
        c.restore();
      }
    }
  }

  void _suit(Canvas c) {
    const pink = Color(0xFFF9D3DF), mint = Color(0xFFD5EFE6), line = Color(0xFFB98A93);
    final r = Rect.fromCenter(center: const Offset(50, 68), width: 43, height: 41);
    // mangas hasta las patitas
    final hl = _hand;
    for (final side in const [false, true]) {
      final sh = Offset(side ? 66 : 34, 58), end = side ? Offset(100 - hl.dx, hl.dy) : hl;
      c.drawLine(sh, end, _l(line, 10.5));
      c.drawLine(sh, end, _l(side ? mint : pink, 8.5));
    }
    c.save();
    c.clipPath(Path()..addOval(r));
    c.drawRect(const Rect.fromLTRB(28, 57, 50, 90), _f(pink));
    c.drawRect(const Rect.fromLTRB(50, 57, 72, 90), _f(mint));
    c.restore();
    c.drawArc(r, -0.35, pi + 0.7, false, _l(line, 1.1));
    c.drawLine(const Offset(50, 60), const Offset(50, 87), _l(line, 0.8));
    for (final y in const [63.0, 70.0, 77.0, 84.0]) {
      c.drawCircle(Offset(50, y), 1.2, _f(Colors.white));
      c.drawCircle(Offset(50, y), 1.2, _l(line, 0.6));
    }
    for (final o in const [Offset(38, 68), Offset(42, 81), Offset(63, 76)]) {
      c.drawPath(_starP(o, 2.4), _f(const Color(0xFFFFE27A)));
    }
    for (final x in const [44.0, 56.0]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 57), width: 13, height: 6), _f(Colors.white));
      c.drawOval(Rect.fromCenter(center: Offset(x, 57), width: 13, height: 6), _l(line, 0.8));
    }
  }

  void _muslin(Canvas c) {
    const cloth = Color(0xFFFFF6E6), line = Color(0xFFCFAE8C);
    final wrap = Path()
      ..moveTo(28, 57)
      ..quadraticBezierTo(50, 68, 72, 57)
      ..cubicTo(80, 72, 74, 92, 50, 92)
      ..cubicTo(26, 92, 20, 72, 28, 57)
      ..close();
    c.drawPath(wrap, _f(cloth));
    c.drawPath(wrap, _l(line, 1.1));
    // pliegues cruzados
    c.drawPath(Path()..moveTo(28, 60)..quadraticBezierTo(52, 68, 70, 84), _l(line, 0.9));
    c.drawPath(Path()..moveTo(72, 60)..quadraticBezierTo(58, 70, 46, 74), _l(line, 0.9));
    c.drawPath(_starP(const Offset(36, 76), 2.4), _f(const Color(0xFFFFD97A)));
    c.drawPath(_starP(const Offset(61, 68), 2.2), _f(const Color(0xFFF6B7C9)));
    c.drawPath(_starP(const Offset(52, 85), 2.2), _f(const Color(0xFFA9DCCB)));
    c.drawCircle(const Offset(66, 79), 1.8, _f(const Color(0xFFC9C2F0)));
  }

  void _bonnet(Canvas c) {
    final dome = Path()
      ..moveTo(27, 26)
      ..cubicTo(27, 2, 73, 2, 73, 26)
      ..close();
    c.drawPath(dome, _f(const Color(0xFFFFE3EC)));
    c.drawPath(dome, _l(const Color(0xFFE8A0B8), 1));
    for (double x = 30; x <= 70; x += 5.5) {
      c.drawCircle(Offset(x, 23.5), 2.6, _f(Colors.white));
      c.drawCircle(Offset(x, 23.5), 2.6, _l(const Color(0xFFE8A0B8), 0.8));
    }
    c.drawCircle(const Offset(46, 6), 2.4, _f(const Color(0xFFF9C9DC)));
    c.drawCircle(const Offset(54, 6), 2.4, _f(const Color(0xFFF9C9DC)));
    c.drawCircle(const Offset(50, 6.4), 1.5, _f(const Color(0xFFE8A0B8)));
  }

  void _bib(Canvas c) {
    final b = Path()
      ..moveTo(38, 53)
      ..quadraticBezierTo(50, 61, 62, 53)
      ..lineTo(66, 72)
      ..quadraticBezierTo(50, 82, 34, 72)
      ..close();
    c.drawPath(b, _f(Colors.white));
    c.drawPath(b, _l(const Color(0xFFB0D8F0), 1.2));
    c.drawPath(_heartP(const Offset(50, 67), 3.6), _f(const Color(0xFFFF8FB8)));
  }

  void _rattle(Canvas c) {
    c.drawLine(const Offset(80, 58), const Offset(88, 44), _l(const Color(0xFFF9C9DC), 2));
    c.drawCircle(const Offset(89.5, 41.5), 4.6, _f(const Color(0xFFFFE27A)));
    c.drawCircle(const Offset(89.5, 41.5), 4.6, _l(const Color(0xFFE0A93A), 0.9));
    c.drawPath(_starP(const Offset(89.5, 41.5), 2.4), _f(Colors.white));
  }

  void _teddy(Canvas c) {
    const br = Color(0xFFC99A6B), line = Color(0xFF8A6244), muzzle = Color(0xFFF3DCC0);
    void ball(double x, double y, double r, [Color col = br]) {
      c.drawCircle(Offset(x, y), r, _f(col));
      c.drawCircle(Offset(x, y), r, _l(line, 0.8));
    }

    ball(43, 76, 4.5);
    ball(57, 76, 4.5);
    ball(50, 70, 8.5); // cuerpo
    ball(43, 52, 3.5);
    ball(57, 52, 3.5);
    ball(50, 59, 8.5); // cabeza
    ball(50, 62, 3.6, muzzle);
    c.drawCircle(const Offset(46.8, 57.5), 1, _f(line));
    c.drawCircle(const Offset(53.2, 57.5), 1, _f(line));
    c.drawCircle(const Offset(50, 61), 1.1, _f(line));
    c.drawCircle(const Offset(50, 67), 2, _f(const Color(0xFFF6A9C8))); // lazo
  }

  // ---------------- bebé (según las imágenes de referencia) ----------------
  void _starProp(Canvas c) {
    final st = _starP(const Offset(50, 63), 8.2);
    c.drawPath(st, _f(const Color(0xFFFFE27A)));
    c.drawPath(st, _l(const Color(0xFFE0A93A), 0.9));
    c.drawCircle(const Offset(46.9, 62.2), 0.9, _f(ink));
    c.drawCircle(const Offset(53.1, 62.2), 0.9, _f(ink));
    c.drawArc(Rect.fromCenter(center: const Offset(50, 64.6), width: 3.6, height: 2.6), 0.2, pi - 0.4, false,
        _l(ink, 0.8));
    c.drawCircle(const Offset(44.6, 64.4), 1.1, _f(const Color(0x66FF8FAB)));
    c.drawCircle(const Offset(55.4, 64.4), 1.1, _f(const Color(0x66FF8FAB)));
  }

  void _babyDeco(Canvas c) {
    switch (a) {
      case Animal.cerdo:
        const fc = Offset(65, 17); // clip de flor en la oreja
        for (int i = 0; i < 5; i++) {
          final an = i * 2 * pi / 5 - pi / 2;
          c.drawCircle(fc + Offset(cos(an), sin(an)) * 2.4, 1.9, _f(const Color(0xFFF7B0D0)));
        }
        c.drawCircle(fc, 1.5, _f(const Color(0xFFFFE27A)));
        c.drawOval(Rect.fromCenter(center: const Offset(60.5, 19.5), width: 4.6, height: 2.2), _f(const Color(0xFF9ED8A0)));
        c.drawCircle(const Offset(69, 22), 1.8, _f(const Color(0xFFA8D8EA)));
        c.drawCircle(const Offset(69, 22), 0.6, _f(const Color(0xFFFFE27A)));
        break;
      case Animal.tigre:
        _both(c, () {
          final t = Path()
            ..moveTo(26, 38)
            ..lineTo(21, 40)
            ..lineTo(25, 42)
            ..lineTo(21, 45)
            ..lineTo(26, 46)
            ..close();
          c.drawPath(t, _f(const Color(0xFFFFF4E0)));
          c.drawPath(t, _l(p.line, 0.8));
        });
        break;
      case Animal.cocodrilo:
        c.drawPath(
            Path()
              ..moveTo(50, 14)
              ..quadraticBezierTo(46.5, 19, 50, 22)
              ..quadraticBezierTo(53.5, 19, 50, 14),
            _f(const Color(0xFFF6A9B8))); // gema en la frente
        _both(c, () => c.drawCircle(const Offset(43.5, 20), 1.2, _f(const Color(0x66E58AA0))));
        break;
      case Animal.unicornio:
        c.drawPath(_starP(const Offset(31, 18), 3.8), _f(const Color(0xFFFFD84D))); // clip de estrella y florecita
        for (int i = 0; i < 4; i++) {
          final an = i * pi / 2;
          c.drawCircle(Offset(28, 25) + Offset(cos(an), sin(an)) * 1.7, 1.3, _f(const Color(0xFFF7B0D0)));
        }
        c.drawCircle(const Offset(28, 25), 1.0, _f(const Color(0xFFFFE27A)));
        break;
    }
  }

  // ---------------- objetos de cada edad ----------------
  // pequeño: pañal, biberón y chupete
  void _diaper(Canvas c) {
    final d = Path()
      ..moveTo(31, 77)
      ..quadraticBezierTo(50, 84, 69, 77)
      ..lineTo(67, 87)
      ..quadraticBezierTo(59, 94, 50, 87)
      ..quadraticBezierTo(41, 94, 33, 87)
      ..close();
    c.drawPath(d, _f(Colors.white));
    c.drawPath(d, _l(const Color(0xFFB0BEC5), 1));
    for (final dx in [-1.0, 1.0]) {
      c.drawCircle(Offset(50 + dx * 15, 79), 1.8, _f(const Color(0xFF7ED6F5)));
    }
    c.drawPath(_heartP(const Offset(50, 85), 2.6), _f(const Color(0xFFFF8FB8)));
  }

  void _bottle(Canvas c) {
    c.save();
    c.translate(82.1, 53.7);
    c.rotate(0.5);
    final glass = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 10, height: 17), const Radius.circular(3));
    c.drawRRect(glass, _f(const Color(0xDDEAF6FF)));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-4.2, -1, 8.4, 8.6), const Radius.circular(2.4)),
        _f(Colors.white));
    for (final y in [-2.0, 1.0, 4.0]) {
      c.drawLine(Offset(1.6, y), Offset(4.2, y), _l(const Color(0xFF8AA4B8), 0.7));
    }
    c.drawRRect(glass, _l(const Color(0xFF8AA4B8), 1));
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-5.4, -10.4, 10.8, 3.2), const Radius.circular(1.4)),
        _f(const Color(0xFF7ED6F5)));
    final tip = Path()
      ..moveTo(-3, -10.4)
      ..quadraticBezierTo(0, -19, 3, -10.4)
      ..close();
    c.drawPath(tip, _f(const Color(0xFFFFC7A8)));
    c.drawPath(tip, _l(const Color(0xFFD99A78), 0.8));
    c.restore();
  }

  void _pacifier(Canvas c) {
    final shield = Rect.fromCenter(center: const Offset(50, 50.5), width: 12, height: 7.5);
    c.drawOval(shield, _f(const Color(0xFF8ADCF5)));
    c.drawOval(shield, _l(const Color(0xFF3FAACB), 1));
    c.drawCircle(const Offset(50, 50.5), 1.4, _f(Colors.white));
    c.drawCircle(const Offset(50, 57.4), 3.2, _l(const Color(0xFF3FAACB), 1.5));
  }

  void _skate(Canvas c) {
    final deck = RRect.fromRectAndRadius(const Rect.fromLTWH(14, 93.5, 72, 5.6), const Radius.circular(2.8));
    c.drawRRect(deck, _g(deck.outerRect, const Color(0xFFD9CCF7), const Color(0xFFB7A5E6)));
    c.drawRRect(deck, _l(const Color(0xFF8E7CC3), 1));
    c.drawPath(_starP(const Offset(50, 96.3), 2.8), _f(const Color(0xFFFFE27A)));
    c.drawLine(const Offset(30, 99.1), const Offset(30, 101), _l(const Color(0xFF9A9AAA), 1.6));
    c.drawLine(const Offset(70, 99.1), const Offset(70, 101), _l(const Color(0xFF9A9AAA), 1.6));
    for (final x in [30.0, 70.0]) {
      c.drawCircle(Offset(x, 102), 3, _f(const Color(0xFFF6A9C8)));
      c.drawCircle(Offset(x, 102), 3, _l(const Color(0xFFC77AA0), 0.9));
      c.drawCircle(Offset(x, 102), 1, _f(const Color(0xFFD9CCF7)));
    }
  }

  // ---------------- huevo (antes de nacer): se agrieta y se mueve más al acercarse la eclosión ----------------
  void _egg(Canvas c) {
    final t = DateTime.now().millisecondsSinceEpoch / 1000.0;
    final k = eggP.clamp(0.0, 1.0).toDouble();
    c.save();
    c.translate(50, 94);
    c.rotate(0.05 * sin(t * 2.4) * (0.4 + k));
    c.translate(-50, -94);
    final shape = Path()
      ..moveTo(50, 32)
      ..cubicTo(69, 32, 78, 60, 78, 72)
      ..cubicTo(78, 86, 66, 94, 50, 94)
      ..cubicTo(34, 94, 22, 86, 22, 72)
      ..cubicTo(22, 60, 31, 32, 50, 32)
      ..close();
    c.drawPath(shape, _g(shape.getBounds(), const Color(0xFFFFFFFF), const Color(0xFFD9CCF0)));
    c.save();
    c.clipPath(shape);
    // mismo dibujo para todos: no da pistas de qué animal es
    for (final o in const [Offset(32, 80), Offset(62, 72), Offset(48, 88), Offset(68, 86), Offset(40, 70)]) {
      c.drawCircle(o, 3.6, _f(const Color(0x55B39DDB)));
    }
    c.restore();
    c.drawOval(Rect.fromCenter(center: const Offset(37, 50), width: 8, height: 14), _f(const Color(0x66FFFFFF)));
    c.drawPath(shape, _l(const Color(0xFF7B6A94), 1.4));
    // carita dormida
    _both(c, () {
      c.drawArc(Rect.fromCenter(center: const Offset(41, 64), width: 8, height: 5), 0.2, pi - 0.4, false, _l(const Color(0xFF7B6A94), 1.4));
      c.drawCircle(const Offset(34.5, 69), 3.2, _f(const Color(0x66FF6F9C)));
    });
    c.drawArc(Rect.fromCenter(center: const Offset(50, 67), width: 5, height: 3.5), 0.2, pi - 0.4, false, _l(const Color(0xFF7B6A94), 1.2));
    // grietas
    if (k > 0.3) {
      const pts = [Offset(25, 58), Offset(33, 52), Offset(40, 59), Offset(48, 51), Offset(56, 59), Offset(64, 52), Offset(75, 58)];
      final n = (2 + k * 5).round().clamp(2, 7).toInt();
      final cr = Path()..moveTo(pts[0].dx, pts[0].dy);
      for (int i = 1; i < n; i++) {
        cr.lineTo(pts[i].dx, pts[i].dy);
      }
      c.drawPath(cr, _l(const Color(0xFF7A5A48), 1.4));
    }
    c.restore();
  }

  // ---------------- cuello: une cabeza y cuerpo; bufandas y collares se apoyan en él ----------------
  void _neck(Canvas c) {
    final col = Color.lerp(p.light, p.base, 0.4)!;
    final n = Path()
      ..moveTo(42, 42)
      ..lineTo(42, 52)
      ..quadraticBezierTo(41, 56.5, 36.5, 58)
      ..lineTo(63.5, 58)
      ..quadraticBezierTo(59, 56.5, 58, 52)
      ..lineTo(58, 42)
      ..close();
    c.drawPath(n, _f(col));
    final side = _l(p.line, 1.2);
    c.drawPath(Path()..moveTo(42, 48)..lineTo(42, 52)..quadraticBezierTo(41, 56.5, 36.5, 58), side);
    c.drawPath(Path()..moveTo(58, 48)..lineTo(58, 52)..quadraticBezierTo(59, 56.5, 63.5, 58), side);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 51.5), width: 17, height: 6), _f(const Color(0x22000000)));
  }

  // ---------------- cola ----------------
  void _tail(Canvas c) {
    switch (a) {
      case Animal.cerdo:
        c.drawPath(
            Path()
              ..moveTo(66, 80)
              ..cubicTo(80, 80, 86, 68, 78, 64)
              ..cubicTo(72, 61, 70, 69, 76, 70),
            _l(p.line, 3));
        break;
      case Animal.unicornio:
        const cols = [Color(0xFFFFA8CC), Color(0xFFFFE27A), Color(0xFF9AD1FF), Color(0xFFC9B3F5), Color(0xFFFFA8CC)];
        Path tp(int i) => Path()
          ..moveTo(66, 80)
          ..cubicTo(84.0 + i * 1.8, 86, 94, 68.0 - i * 1.6, 85.0 + i * 1.2, 50.0 - i * 2.2);
        for (int i = 0; i < cols.length; i++) {
          c.drawPath(tp(i), _l(p.line, 8.6));
        }
        for (int i = 0; i < cols.length; i++) {
          c.drawPath(tp(i), _l(cols[i], 6.2));
          c.drawCircle(Offset(85.0 + i * 1.2, 50.0 - i * 2.2), 3.4, _f(cols[i]));
        }
        break;
      case Animal.tigre:
        {
          final tp = Path()
            ..moveTo(66, 80)
            ..cubicTo(86, 82, 90, 62, 80, 54);
          c.drawPath(tp, _l(p.line, 6.5));
          c.drawPath(tp, _l(p.base, 4.8));
          // borla de león en la punta de la cola
          final tuft = Path()
            ..moveTo(80, 54)
            ..cubicTo(74, 50, 76, 42, 80, 40)
            ..cubicTo(84, 42, 87, 50, 80, 54)
            ..close();
          c.drawPath(tuft, _f(const Color(0xFFB9772E)));
          c.drawPath(tuft, _l(p.line, 1));
        }
        break;
      case Animal.cocodrilo:
        {
          _both(c, () {
            final w = Path()
              ..moveTo(33, 60)
              ..cubicTo(26, 46, 14, 40, 6, 36)
              ..quadraticBezierTo(10, 44, 9, 50)
              ..quadraticBezierTo(14, 52, 15, 58)
              ..quadraticBezierTo(20, 58, 22, 66)
              ..quadraticBezierTo(28, 66, 33, 72)
              ..close();
            c.drawPath(w, _f(p.accent));
            c.drawPath(w, _l(p.line, 1.2));
            c.drawLine(const Offset(33, 60), const Offset(8, 38), _l(p.line, 1.2));
            c.drawLine(const Offset(30, 64), const Offset(14, 56), _l(p.line, 0.8));
          });
          final tp = Path()
            ..moveTo(66, 82)
            ..cubicTo(84, 88, 94, 74, 90, 60);
          final m = tp.computeMetrics().first;
          final lp = <Offset>[], rp = <Offset>[];
          for (double d = 0; d <= m.length; d += 1.5) {
            final t = m.getTangentForOffset(d)!;
            final w = 5.5 * (1 - d / m.length) + 0.2; // acaba en punta
            final n = Offset(-t.vector.dy, t.vector.dx);
            lp.add(t.position + n * w);
            rp.add(t.position - n * w);
          }
          final poly = Path()..moveTo(lp.first.dx, lp.first.dy);
          for (final q in lp.skip(1)) {
            poly.lineTo(q.dx, q.dy);
          }
          for (final q in rp.reversed) {
            poly.lineTo(q.dx, q.dy);
          }
          poly.close();
          c.drawPath(poly, _f(p.base));
          c.drawPath(poly, _l(p.line, 1.3));
          final te = m.getTangentForOffset(m.length - 0.5)!;
          final tn = Offset(-te.vector.dy, te.vector.dx);
          final spade = Path()
            ..moveTo(te.position.dx + te.vector.dx * 7, te.position.dy + te.vector.dy * 7)
            ..lineTo((te.position - tn * 5).dx, (te.position - tn * 5).dy)
            ..lineTo((te.position - te.vector * 2).dx, (te.position - te.vector * 2).dy)
            ..lineTo((te.position + tn * 5).dx, (te.position + tn * 5).dy)
            ..close();
          c.drawPath(spade, _f(p.accent));
          c.drawPath(spade, _l(p.line, 1));
          for (double d = 6; d < m.length * 0.8; d += 8) {
            final t = m.getTangentForOffset(d)!;
            final n = Offset(-t.vector.dy, t.vector.dx);
            final tip = t.position - n * 8;
            final b1 = t.position - n * 3 - t.vector * 2.5;
            final b2 = t.position - n * 3 + t.vector * 2.5;
            c.drawPath(
                Path()
                  ..moveTo(b1.dx, b1.dy)
                  ..lineTo(tip.dx, tip.dy)
                  ..lineTo(b2.dx, b2.dy)
                  ..close(),
                _f(p.accent));
          }
        }
        break;
    }
  }

  // ---------------- crin arcoíris (unicornio) ----------------
  // crin arcoíris flameante, solo en el lado derecho: nace dentro de la cabeza (sin huecos) y ondula
  void _flameMane(Canvas c) {
    const cols = [
      Color(0xFFFF6B8B), Color(0xFFFFB04C), Color(0xFFFFE066), Color(0xFF7DDFA8),
      Color(0xFF7ED6FF), Color(0xFFB59CFF), Color(0xFFFFA8CC)
    ];
    final tt = DateTime.now().millisecondsSinceEpoch / 1000.0;
    void tongue(int i, double u, double lenK, Color col, double w) {
      final th = -1.15 + u * 1.9;
      final base = Offset(50 + 26 * .86 * cos(th), 33 + 23 * .86 * sin(th));
      final ang = -0.7 + u * 1.0 + 0.14 * sin(tt * 2.6 - i * .55);
      final len = (30.0 - u * 6) * lenK + 2.5 * sin(tt * 3.4 - i * .7);
      final wob = 3.4 * sin(tt * 3.0 - i * .8);
      final d = Offset(cos(ang), sin(ang));
      final n = Offset(-d.dy, d.dx);
      Offset q(double f, double side) => base + d * (len * f) + n * side;
      final a0 = q(0, -w), a1 = q(.3, -w * 1.5 + wob * .4), a2 = q(.68, wob * 1.2 - 2), tip = q(1, wob * 2);
      final b1 = q(.7, wob + 2.5), b2 = q(.32, w * 1.6 + wob * .3), b3 = q(0, w);
      final fl = Path()
        ..moveTo(a0.dx, a0.dy)
        ..cubicTo(a1.dx, a1.dy, a2.dx, a2.dy, tip.dx, tip.dy)
        ..cubicTo(b1.dx, b1.dy, b2.dx, b2.dy, b3.dx, b3.dy)
        ..close();
      c.drawPath(fl, _f(col));
      c.drawPath(fl, _l(Color.lerp(col, Colors.black, .35)!, 0.8));
    }

    for (int i = 0; i < 9; i++) {
      tongue(i, i / 8, 1.0, cols[i % cols.length], 4.4);
    }
    for (int i = 0; i < 6; i++) {
      tongue(i + 9, (i + .5) / 6, .62, Color.lerp(cols[(i + 3) % cols.length], Colors.white, .45)!, 2.6);
    }
  }

  // ---------------- patas ----------------
  void _feet(Canvas c) {
    _both(c, () {
      final r = Rect.fromCenter(center: const Offset(38, 90), width: 19, height: 12);
      c.drawOval(r, _g(r, p.light, p.base));
      c.drawOval(r, _l(p.line, 1.1));
      switch (a) {
        case Animal.cerdo:
        case Animal.unicornio:
          c.drawArc(Rect.fromCenter(center: const Offset(38, 92), width: 15, height: 7), 0, pi, true,
              _f(p.accent));
          break;
        case Animal.tigre:
          for (final dx in [-4.0, 0.0, 4.0]) {
            c.drawLine(Offset(38 + dx, 88), Offset(38 + dx, 91), _l(p.line, 0.9));
          }
          break;
        case Animal.cocodrilo:
          for (final dx in [-5.0, 0.0, 5.0]) {
            c.drawPath(
                Path()
                  ..moveTo(38 + dx - 1.5, 95)
                  ..lineTo(38 + dx, 98)
                  ..lineTo(38 + dx + 1.5, 95)
                  ..close(),
                _f(Colors.white));
          }
          break;
      }
    });
  }

  // ---------------- cuerpo ----------------
  void _body(Canvas c) {
    final r = Rect.fromCenter(center: const Offset(50, 67), width: 42, height: 42);
    c.drawOval(r, _g(r, p.light, p.base));
    c.drawOval(r, _l(p.line, 1.2));
    c.drawOval(Rect.fromCenter(center: const Offset(50, 71), width: 25, height: 28), _f(p.belly));
    c.drawOval(Rect.fromCenter(center: const Offset(50, 57), width: 32, height: 9), _f(const Color(0x22000000)));
    c.drawOval(Rect.fromCenter(center: const Offset(44, 66), width: 8, height: 14), _f(const Color(0x22FFFFFF)));
    switch (a) {
      case Animal.tigre:
        final fur = Path()
          ..moveTo(36, 54)
          ..lineTo(40, 58)
          ..lineTo(44, 54)
          ..lineTo(47, 60)
          ..lineTo(50, 54)
          ..lineTo(53, 60)
          ..lineTo(56, 54)
          ..lineTo(60, 58)
          ..lineTo(64, 54)
          ..lineTo(50, 68)
          ..close();
        c.drawPath(fur, _f(const Color(0xFFFBEFC8)));
        break;
      case Animal.cocodrilo:
        for (final y in [62.0, 68.0, 74.0, 80.0]) {
          c.drawArc(Rect.fromCenter(center: Offset(50, y), width: 20, height: 5), 0.15, pi - 0.3,
              false, _l(p.line, 0.8));
        }
        break;
      default:
        break;
    }
  }

  // ---------------- almohada (dormir): queda entre los brazos ----------------
  // almohada grande que tapa las patas y desea buenas noches
  void _pillow(Canvas c) {
    c.save();
    c.translate(50, 72);
    c.rotate(-0.04);
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 48, height: 25), const Radius.circular(11));
    c.drawRRect(r.shift(const Offset(0, 1.2)), _f(const Color(0x22000000)));
    c.drawRRect(r, _g(r.outerRect, const Color(0xFFF4F8FF), const Color(0xFF9CC4F5)));
    c.drawRRect(r, _l(const Color(0xFF5B8DC9), 1.2));
    c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 42, height: 19), const Radius.circular(8)),
        _l(const Color(0x99FFFFFF), 0.8));
    for (final x in [-22.0, 22.0]) {
      c.drawCircle(Offset(x, 0), 1.1, _f(const Color(0xFF5B8DC9)));
    }
    c.drawCircle(const Offset(-17, -1), 4, _f(const Color(0xFFFFE066)));
    c.drawCircle(const Offset(-15.2, -2.2), 3.5, _f(const Color(0xFFD5E6FA)));
    _pilText(c, 'Buenas noches', const Offset(3, 0), 5.2, const Color(0xFF3A5A8C));
    c.drawPath(_spark(const Offset(18, -6), 1.6), _f(const Color(0xFFFFE066)));
    c.restore();
  }

  void _pilText(Canvas c, String t, Offset ctr, double fs, Color col) {
    final tp = TextPainter(
        text: TextSpan(text: t, style: TextStyle(fontSize: fs, fontWeight: FontWeight.w800, color: col)),
        textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(c, ctr - Offset(tp.width / 2, tp.height / 2));
  }

  // ---------------- libro (estudiar) ----------------
  void _book(Canvas c) {
    final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(50, 72), width: 28, height: 18), const Radius.circular(2));
    c.drawRRect(r, _f(const Color(0xFF5B8DEF)));
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: const Offset(50, 72), width: 24, height: 14), const Radius.circular(1)),
        _f(Colors.white));
    c.drawLine(const Offset(50, 65), const Offset(50, 79), _l(const Color(0xFF9CB4F5), 0.9));
    for (final y in [69.0, 72.0, 75.0]) {
      c.drawLine(Offset(39, y), Offset(48, y), _l(const Color(0xFFB8C6EA), 0.6));
      c.drawLine(Offset(52, y), Offset(61, y), _l(const Color(0xFFB8C6EA), 0.6));
    }
    c.drawRRect(r, _l(const Color(0xFF2F4FA0), 1));
  }

  // ---------------- brazos ----------------
  void _armLines(Canvas c) {
    final hl = _hand;
    _both(c, () {
      c.drawLine(const Offset(34, 58), hl, _l(p.line, 9));
      c.drawLine(const Offset(34, 58), hl, _l(p.base, 7));
    });
  }

  // pezuñas / zarpas: por encima de las mangas, asoman por el puño
  void _paws(Canvas c) {
    if (mode == 2) return; // la almohada las tapa
    final hl = _hand;
    _both(c, () => _paw(c, hl));
  }

  // melena del león: mechones redondeados detrás de la cabeza (más pequeña en el bebé)
  void _mane(Canvas c) {
    final k = stage == 1 ? 0.82 : 1.0;
    for (final layer in const [0, 1]) {
      const n = 14;
      final rx = (layer == 0 ? 31.0 : 26.5) * k, ry = (layer == 0 ? 29.0 : 24.5) * k;
      final pts = [
        for (int i = 0; i < n; i++) Offset(50 + rx * cos(-pi / 2 + i * 2 * pi / n), 35 + ry * sin(-pi / 2 + i * 2 * pi / n))
      ];
      final path = Path()..moveTo(pts[0].dx, pts[0].dy);
      for (int i = 1; i <= n; i++) {
        path.arcToPoint(pts[i % n], radius: Radius.circular(7.5 * k), clockwise: true);
      }
      c.drawPath(path, _f(layer == 0 ? const Color(0xFFC8883A) : const Color(0xFFDDA45A)));
      if (layer == 0) c.drawPath(path, _l(p.line, 1.1));
    }
  }

  // ---------------- orejas ----------------
  void _ears(Canvas c) {
    switch (a) {
      case Animal.cerdo:
        _both(c, () {
          final path = Path()
            ..moveTo(31, 22)
            ..quadraticBezierTo(17, 12, 21, 31)
            ..quadraticBezierTo(29, 33, 37, 24)
            ..close();
          c.drawPath(path, _f(p.base));
          c.drawPath(path, _l(p.line, 1.1));
          c.drawPath(
              Path()
                ..moveTo(30, 24)
                ..quadraticBezierTo(23, 19, 25, 29)
                ..quadraticBezierTo(29, 30, 33, 26)
                ..close(),
              _f(p.accent));
        });
        break;
      case Animal.unicornio:
        _both(c, () {
          final ear = Path()
            ..moveTo(31, 24)
            ..quadraticBezierTo(24, 12, 29, 1)
            ..quadraticBezierTo(38, 10, 41, 21)
            ..close();
          c.drawPath(ear, _f(p.base));
          c.drawPath(ear, _l(p.line, 1.1));
          c.drawPath(
              Path()
                ..moveTo(32, 20)
                ..quadraticBezierTo(28, 12, 30, 6)
                ..quadraticBezierTo(35, 12, 37, 19)
                ..close(),
              _f(const Color(0xFFFFC2DB)));
        });
        break;
      case Animal.tigre:
        _mane(c);
        _both(c, () {
          c.drawCircle(const Offset(31, 18), 6.8, _f(p.base));
          c.drawCircle(const Offset(31, 18), 6.8, _l(p.line, 1.1));
          c.drawCircle(const Offset(31, 18), 3.6, _f(p.accent));
        });
        break;
      case Animal.cocodrilo:
        _both(c, () {
          final horn = Path()
            ..moveTo(34, 19)
            ..cubicTo(30, 15, 29, 10, 25, 7)
            ..cubicTo(32, 7, 38, 11, 41, 17)
            ..close();
          c.drawPath(horn, _f(const Color(0xFFF5E6B8)));
          c.drawPath(horn, _l(p.line, 1.1));
          
        });
        break;
    }
  }

  // ---------------- cabeza ----------------
  void _head(Canvas c) {
    final r = Rect.fromCenter(center: const Offset(50, 33), width: 52, height: 46);
    c.drawOval(r, _g(r, p.light, p.base));
    c.drawOval(r, _l(p.line, 1.3));
    if (a == Animal.unicornio) {
      final h = Path()
        ..moveTo(45, 14)
        ..cubicTo(46, 7, 48.5, 0, 50, -11)
        ..cubicTo(51.5, 0, 54, 7, 55, 14)
        ..close();
      c.drawPath(h, _g(h.getBounds(), const Color(0xFFFFFBEA), const Color(0xFFE9D59A)));
      c.save();
      c.clipPath(h);
      for (int i = 0; i < 6; i++) {
        final y0 = 13.0 - i * 3.6;
        c.drawLine(Offset(43, y0 + 3), Offset(57, y0 - 3), _l(const Color(0x66B8964A), 1.0));
      }
      c.restore();
      c.drawPath(h, _l(const Color(0xFFB8964A), 1.0));
    }
    if (a == Animal.tigre) {
      // flequillo de melena sobre la frente
      final fr = Path()
        ..moveTo(36, 13)
        ..quadraticBezierTo(42, 20, 50, 14)
        ..quadraticBezierTo(58, 20, 64, 13)
        ..quadraticBezierTo(50, 8, 36, 13)
        ..close();
      c.drawPath(fr, _f(const Color(0xFFC8883A)));
      c.drawPath(fr, _l(p.line, 0.9));
      if (stage >= 2) {
        // trenzas con cuentas (según la imagen del león)
        _both(c, () {
          for (int i = 0; i < 3; i++) {
            c.drawOval(Rect.fromCenter(center: Offset(27.5, 47 + i * 3.4), width: 4.2, height: 3.8), _f(const Color(0xFFC8883A)));
          }
          c.drawCircle(const Offset(27.5, 57.8), 1.4, _f(const Color(0xFFC9B6EA)));
        });
      }
    }
  }

  // ---------------- cara ----------------
  void _face(Canvas c) {
    _both(c, () {
      final cr = Rect.fromCircle(center: const Offset(33.5, 42), radius: 6);
      c.drawCircle(
          const Offset(33.5, 42),
          6,
          Paint()
            ..shader = const RadialGradient(colors: [Color(0x99FF6F9C), Color(0x00FF6F9C)])
                .createShader(cr));
    });
    switch (a) {
      case Animal.cerdo:
        {
          final r = Rect.fromCenter(center: const Offset(50, 43), width: 18, height: 12);
          c.drawOval(r, _f(p.accent));
          c.drawOval(r, _l(p.line, 1));
          _both(c, () => c.drawOval(
              Rect.fromCenter(center: const Offset(46.5, 43), width: 2.6, height: 4.2), _f(p.line)));
        }
        break;
      case Animal.unicornio:
        {
          final r = Rect.fromCenter(center: const Offset(50, 43.5), width: 22, height: 14);
          c.drawOval(r, _g(r, const Color(0xFFFFF1F6), const Color(0xFFF3DCE8)));
          c.drawOval(r, _l(p.line, 0.9));
          _both(c, () => c.drawOval(Rect.fromCenter(center: const Offset(45.5, 42.5), width: 2.2, height: 3.4), _f(p.line)));
        }
        break;
      case Animal.tigre:
        _both(c, () => c.drawOval(
            Rect.fromCenter(center: const Offset(45, 44), width: 12, height: 10), _f(p.belly)));
        c.drawPath(
            Path()
              ..moveTo(47, 40)
              ..lineTo(53, 40)
              ..lineTo(50, 44)
              ..close(),
            _f(p.accent));
        _both(c, () {
          c.drawLine(const Offset(37, 43), const Offset(27, 41), _l(p.line, 0.6));
          c.drawLine(const Offset(37, 45), const Offset(27, 46), _l(p.line, 0.6));
        });
        break;
      case Animal.cocodrilo:
        {
          final r = Rect.fromCenter(center: const Offset(50, 46), width: 28, height: 18);
          c.drawOval(r, _g(r, p.light, const Color(0xFF8EDC96)));
          c.drawOval(r, _l(p.line, 1.1));
          _both(c, () => c.drawCircle(const Offset(45, 43.2), 1.3, _f(p.line)));
        }
        break;
    }

    final closed = (mode == 2 && emo == null && put > .6) || blink;
    _both(c, () {
      const e = Offset(39, 31);
      if (emo == 'happy') {
        c.drawArc(Rect.fromCenter(center: e, width: 11, height: 8), pi, pi, false, _l(ink, 1.8));
      } else if (closed) {
        c.drawArc(Rect.fromCenter(center: e, width: 11, height: 7), 0.15, pi - 0.3, false, _l(ink, 1.6));
      } else if (a == Animal.unicornio && stage == 0) {
        c.drawOval(Rect.fromCenter(center: e.translate(0, 0.8), width: 12, height: 14.5), _f(const Color(0xFF2B2140)));
        c.drawCircle(e.translate(-2.2, -2.2), 3.2, _f(Colors.white));
        c.drawCircle(e.translate(2.3, 3.4), 1.6, _f(const Color(0xDDFFFFFF)));
        c.drawLine(e.translate(-5.4, -4.6), e.translate(-8.2, -6.8), _l(ink, 1.1));
        c.drawLine(e.translate(-5.8, -2.4), e.translate(-8.8, -3.4), _l(ink, 1.1));
      } else {
        c.drawOval(Rect.fromCenter(center: e, width: 11.5, height: 13), _f(const Color(0xFFFDFBFF)));
        final iris = Rect.fromCenter(center: e.translate(0.3, 1), width: 9, height: 11);
        c.drawOval(
            iris,
            Paint()
              ..shader = RadialGradient(colors: [Color.lerp(_iris, Colors.white, 0.35)!, _iris])
                  .createShader(iris));
        c.drawOval(Rect.fromCenter(center: e.translate(0.3, 1.2), width: 5, height: 6.6), _f(ink));
        c.drawCircle(e.translate(-1.6, -1.8), 2.2, _f(Colors.white));
        c.drawCircle(e.translate(2, 3.2), 1.1, _f(const Color(0xCCFFFFFF)));
        c.drawArc(Rect.fromCenter(center: e, width: 12, height: 13.4), pi * 1.05, pi * 0.9, false,
            _l(const Color(0x55000000), 1.0));
        if (a == Animal.cerdo || a == Animal.unicornio || (a == Animal.cocodrilo && (stage == 1 || stage == 2))) {
          c.drawLine(e.translate(-5, -5), e.translate(-7.4, -7), _l(ink, 0.9));
          c.drawLine(e.translate(-4, -6), e.translate(-5.8, -8.4), _l(ink, 0.9));
        }
      }
      if ((stage == 2 || (stage == 3 && a == Animal.tigre)) && !closed && (emo == null || emo == 'talk')) {
        final lid = Path()
          ..moveTo(e.dx - 6.4, e.dy - 7.4)
          ..lineTo(e.dx + 6.4, e.dy - 7.4)
          ..lineTo(e.dx + 6.4, e.dy - 1.4)
          ..lineTo(e.dx - 6.4, e.dy - 4.6)
          ..close();
        c.drawPath(lid, _f(Color.lerp(p.light, p.base, 0.55)!));
        c.drawLine(Offset(e.dx - 6.4, e.dy - 4.6), Offset(e.dx + 6.4, e.dy - 1.4), _l(ink, 1.6));
      }
      if ((emo == 'focus' || emo == 'fight') && emo != 'happy' && emo != 'sad') {
        c.drawLine(const Offset(33.5, 23.8), const Offset(43.5, 27.4), _l(ink, emo == 'focus' ? 2.6 : 1.8));
      } else if (emo == 'sad') {
        c.drawLine(const Offset(34, 26.5), const Offset(43.5, 22.5), _l(ink, 1.8));
      }
    });

    final my = a == Animal.cocodrilo ? 50.0 : 49.0;
    if (emo == 'sad') {
      final dy = (DateTime.now().millisecondsSinceEpoch % 1200) / 1200 * 8;
      _both(c, () {
        c.drawPath(
            Path()
              ..moveTo(35, 36 + dy)
              ..quadraticBezierTo(32.5, 40 + dy, 35, 42 + dy)
              ..quadraticBezierTo(37.5, 40 + dy, 35, 36 + dy),
            _f(const Color(0xFF6EC6FF)));
      });
    }
    if (emo == 'happy') {
      c.drawArc(Rect.fromCenter(center: Offset(50, my - 1.5), width: 13, height: 8), 0, pi, true,
          _f(const Color(0xFF7A2E45)));
    } else if (emo == 'talk') {
      c.drawOval(
          Rect.fromCenter(
              center: Offset(50, my),
              width: 8,
              height: 2 + 4 * sin(DateTime.now().millisecondsSinceEpoch / 110).abs()),
          _f(const Color(0xFF7A2E45)));
    } else if (emo == 'sad') {
      c.drawArc(Rect.fromCenter(center: Offset(50, my + 2.5), width: 9, height: 5), pi + 0.2, pi - 0.4,
          false, _l(ink, 1.4));
    } else if (emo == 'fight') {
      c.drawArc(Rect.fromCenter(center: Offset(50, my + 1.5), width: 11, height: 6), 0.2, pi - 0.4,
          false, _l(ink, 1.5));
    } else if (emo == 'focus') {
      c.drawLine(Offset(46.5, my), Offset(53.5, my), _l(ink, 1.5));
    } else {
      c.drawArc(Rect.fromCenter(center: Offset(50, my - 1), width: 9, height: 5), 0.2, pi - 0.4,
          false, _l(ink, 1.3));
    }
    if (a == Animal.cocodrilo) {
      for (final dx in [-10.0, 10.0]) {
        c.drawPath(
            Path()
              ..moveTo(50 + dx - 1.6, 52.4)
              ..lineTo(50 + dx, 55)
              ..lineTo(50 + dx + 1.6, 52.4)
              ..close(),
            _f(Colors.white));
      }
    }
  }

  // ---------------- prendas de cada estado ----------------
  void _outfit(Canvas c) {
    final moving = put < 1 && (mode == 0 || mode == 2);
    if (moving) {
      final e = Curves.easeOutBack.transform(min(1.0, max(0.0, put)));
      c.save();
      c.translate(50, 31 + (1 - e) * (mode == 0 ? -34.0 : -22.0));
      c.rotate((1 - e) * (mode == 0 ? .5 : 0.0));
      c.scale(1 + (1 - e) * (mode == 2 ? .25 : .35), 1 + (1 - e) * .15);
      c.translate(-50, -31);
    }
    _outfitBody(c);
    if (moving) {
      c.restore();
      if (put > .7) {
        final k = (put - .7) / .3;
        c.drawPath(_spark(const Offset(29, 22), 3.2 * (1 - k)), _f(const Color(0xFFFFF3B0)));
        c.drawPath(_spark(const Offset(72, 20), 2.6 * (1 - k)), _f(Colors.white));
        c.drawPath(_spark(const Offset(50, 15), 2.2 * (1 - k)), _f(const Color(0xFFFFF3B0)));
      }
    }
  }

  void _outfitBody(Canvas c) {
    if (mode == 0 && !_hasGlasses) {
      // gafas de estudio transparentes
      _both(c, () {
        c.drawCircle(const Offset(39, 31), 9.2, _f(const Color(0x33BFE3FF)));
        c.drawCircle(const Offset(39, 31), 9.2, _l(const Color(0xFF4A5A78), 1.3));
        c.drawArc(Rect.fromCenter(center: const Offset(35, 27.5), width: 7, height: 5), pi * 1.05,
            pi * 0.6, false, _l(const Color(0xAAFFFFFF), 1));
        c.drawLine(const Offset(30, 30), const Offset(26.5, 29), _l(const Color(0xFF4A5A78), 1.1));
      });
      c.drawArc(Rect.fromCenter(center: const Offset(50, 31), width: 6, height: 4), pi, pi, false,
          _l(const Color(0xFF4A5A78), 1.2));
    } else if (mode == 2) {
      // antifaz
      final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(50, 31), width: 42, height: 15), const Radius.circular(7.5));
      c.drawRRect(r, _f(const Color(0xFF5B4B8A)));
      c.drawRRect(r, _l(const Color(0xFF3A2E63), 1.1));
      _both(c, () => c.drawArc(
          Rect.fromCenter(center: const Offset(39, 31.5), width: 10, height: 6), 0.2, pi - 0.4, false,
          _l(const Color(0xCCFFFFFF), 1.3)));
      _both(c, () => c.drawLine(const Offset(29, 30), const Offset(25, 28.5), _l(const Color(0xFF5B4B8A), 1.6)));
    }
  }

  // ---------------- botas y zapatos ----------------
  void _boot(Canvas c, Color col, Color edge, double top) {
    _both(c, () {
      final foot = Rect.fromCenter(center: const Offset(38, 90), width: 23, height: 14);
      final shaft = RRect.fromRectAndRadius(Rect.fromLTRB(31, top, 45, 91), const Radius.circular(3.5));
      c.drawOval(foot, _l(edge, 2));
      c.drawRRect(shaft, _l(edge, 2));
      c.drawOval(foot, _f(col));
      c.drawRRect(shaft, _f(col));
    });
  }

  void _boots(Canvas c) {
    for (final id in acc) {
      switch (id) {
        case 'a_rainboots':
          _boot(c, const Color(0xFFFFD43B), const Color(0xFFC99A00), 79);
          _both(c, () {
            c.drawLine(const Offset(33, 82), const Offset(43, 82), _l(const Color(0xAAFFFFFF), 1.6));
            c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(27, 94, 23, 3), const Radius.circular(1.5)),
                _f(const Color(0xFF3A3A4E)));
          });
          break;
        case 'a_cowboots':
          _boot(c, const Color(0xFFA9622B), const Color(0xFF6B3F1D), 78);
          _both(c, () {
            c.drawRect(const Rect.fromLTWH(31, 78, 14, 3.5), _f(const Color(0xFF6B3F1D)));
            c.drawPath(_spark(const Offset(38, 86), 2.6), _f(const Color(0xFFFFD43B)));
            c.drawRect(const Rect.fromLTWH(30, 95, 8, 3), _f(const Color(0xFF3A2A1E)));
          });
          break;
        case 'a_sneakers':
          _boot(c, Colors.white, const Color(0xFFB7B7C9), 86);
          _both(c, () {
            c.drawArc(Rect.fromCenter(center: const Offset(40, 91), width: 12, height: 8), pi, pi, false,
                _l(const Color(0xFFE8445A), 2));
            for (final y in [86.5, 88.5]) {
              c.drawLine(Offset(34, y), Offset(40, y), _l(const Color(0xFFB7B7C9), 0.9));
            }
            c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(27, 94.5, 23, 3), const Radius.circular(1.5)),
                _f(const Color(0xFFE8445A)));
          });
          break;
        case 'a_snowboots':
          _boot(c, const Color(0xFF7FB7E8), const Color(0xFF3F7FB8), 80);
          _both(c, () {
            c.drawOval(Rect.fromCenter(center: const Offset(38, 81), width: 18, height: 6), _f(Colors.white));
            c.drawCircle(const Offset(35, 87), 1.2, _f(Colors.white));
            c.drawCircle(const Offset(41, 86), 1.2, _f(Colors.white));
          });
          break;
        case 'a_shoes':
          _boot(c, const Color(0xFF1F1B2E), const Color(0xFF0F0C18), 88);
          _both(c, () {
            c.drawArc(Rect.fromCenter(center: const Offset(35, 89), width: 9, height: 6), pi * 1.1, pi * 0.7, false,
                _l(const Color(0xAAFFFFFF), 1));
            c.drawCircle(const Offset(41, 87.5), 1.7, _f(const Color(0xFFE8445A)));
          });
          break;
        default:
          break;
      }
    }
  }

  // ---------------- ropa ----------------
  static const _clothIds = [
    'a_tshirt', 'a_dress', 'a_sweater', 'a_hoodie', 'a_overalls', 'a_kimono', 'a_tux',
    'a_tee_heart', 'a_tee_star', 'a_tee_rainbow', 'a_tee_berry',
    'a_dress_princess', 'a_dress_flower', 'a_dress_tutu', 'a_dress_party'
  ];

  void _clothes(Canvas c) {
    final body = Rect.fromCenter(center: const Offset(50, 67), width: 42, height: 42);
    for (final id in acc) {
      if (!_clothIds.contains(id)) continue;
      c.save();
      // holgada: más grande que el cuerpo
      c.translate(50, 68);
      c.scale(1.2, 1.1);
      c.translate(-50, -68);
      c.save();
      c.clipPath(Path()..addOval(body));
      switch (id) {
        case 'a_tshirt':
          c.drawRect(body, _f(Colors.white));
          for (double y = 54; y < 90; y += 7) {
            c.drawRect(Rect.fromLTRB(28, y, 72, y + 3.4), _f(const Color(0xFF3F9BE0)));
          }
          c.drawArc(Rect.fromCenter(center: const Offset(50, 51), width: 15, height: 11), 0, pi, false,
              _l(const Color(0xFF2F78BD), 2.4));
          break;
        case 'a_dress':
          c.drawRect(const Rect.fromLTRB(28, 52, 72, 90), _f(const Color(0xFFFF8FB8)));
          c.drawRect(const Rect.fromLTRB(28, 65, 72, 70), _f(const Color(0xFFE8587F)));
          c.drawPath(Path()..moveTo(50, 67.5)..lineTo(43, 62.5)..lineTo(43, 72.5)..close(), _f(const Color(0xFFFFD6E6)));
          c.drawPath(Path()..moveTo(50, 67.5)..lineTo(57, 62.5)..lineTo(57, 72.5)..close(), _f(const Color(0xFFFFD6E6)));
          c.drawCircle(const Offset(50, 67.5), 2, _f(const Color(0xFFE8587F)));
          for (final x in [38.0, 46.0, 54.0, 62.0]) {
            c.drawCircle(Offset(x, 59), 1.3, _f(Colors.white));
          }
          for (final x in [44.0, 56.0]) {
            c.drawOval(Rect.fromCenter(center: Offset(x, 53), width: 9, height: 6), _f(Colors.white));
          }
          break;
        case 'a_sweater':
          c.drawRect(const Rect.fromLTRB(28, 52, 72, 90), _f(const Color(0xFF4FA765)));
          c.drawRect(const Rect.fromLTRB(28, 83, 72, 90), _f(const Color(0xFFE8445A)));
          final zz = Path()..moveTo(28, 72);
          for (double x = 28; x < 72; x += 6) {
            zz.lineTo(x + 3, 66);
            zz.lineTo(x + 6, 72);
          }
          zz..lineTo(72, 74)..lineTo(28, 74)..close();
          c.drawPath(zz, _f(Colors.white));
          for (final x in [34.0, 46.0, 58.0]) {
            c.drawCircle(Offset(x, 79), 1.3, _f(Colors.white));
          }
          c.drawArc(Rect.fromCenter(center: const Offset(50, 51), width: 18, height: 12), 0, pi, false,
              _l(const Color(0xFF2F7D4F), 3));
          break;
        case 'a_hoodie':
          c.drawRect(const Rect.fromLTRB(28, 54, 72, 90), _f(const Color(0xFF8E5BD9)));
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(37, 73, 26, 10), const Radius.circular(3)),
              _f(const Color(0xFF6F42B8)));
          c.drawArc(Rect.fromCenter(center: const Offset(50, 53), width: 30, height: 12), 0, pi, false,
              _l(const Color(0xFF6F42B8), 4));
          for (final x in [46.0, 54.0]) {
            c.drawLine(Offset(x, 57), Offset(x, 67), _l(Colors.white, 1.2));
            c.drawCircle(Offset(x, 67.5), 1.1, _f(Colors.white));
          }
          break;
        case 'a_overalls':
          c.drawRect(body, _f(const Color(0xFFFFF4E0)));
          c.drawRect(const Rect.fromLTRB(28, 66, 72, 90), _f(const Color(0xFF3F7FD0)));
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(40, 58, 20, 12), const Radius.circular(2)),
              _f(const Color(0xFF3F7FD0)));
          for (final x in [42.0, 58.0]) {
            c.drawLine(Offset(x, 50), Offset(x, 60), _l(const Color(0xFF3F7FD0), 3));
            c.drawCircle(Offset(x, 61), 1.6, _f(const Color(0xFFFFD43B)));
          }
          c.drawRect(const Rect.fromLTWH(45, 63, 10, 5), _l(const Color(0xFF6FA2EA), 0.8));
          break;
        case 'a_kimono':
          c.drawRect(const Rect.fromLTRB(28, 50, 72, 92), _f(const Color(0xFFE8445A)));
          c.drawPath(Path()..moveTo(57, 50)..lineTo(50, 72)..lineTo(54, 92)..lineTo(72, 92)..lineTo(72, 50)..close(),
              _f(const Color(0xFFF0586F)));
          c.drawPath(Path()..moveTo(39, 50)..lineTo(44, 50)..lineTo(54, 71)..lineTo(49.5, 71)..close(),
              _f(const Color(0xFFFFF4E0)));
          c.drawPath(Path()..moveTo(61, 50)..lineTo(56, 50)..lineTo(46, 71)..lineTo(50.5, 71)..close(),
              _f(Colors.white));
          for (final o in const [Offset(36, 60), Offset(63, 58), Offset(35, 85), Offset(46, 87), Offset(60, 83), Offset(67, 87)]) {
            for (int k = 0; k < 5; k++) {
              c.drawCircle(o + Offset(1.9 * cos(k * 1.2566), 1.9 * sin(k * 1.2566)), 1.5, _f(const Color(0xFFFFD6E6)));
            }
            c.drawCircle(o, 0.9, _f(const Color(0xFFFFD43B)));
          }
          c.drawRect(const Rect.fromLTRB(28, 89, 72, 92), _f(const Color(0xFFFFF4E0)));
          c.drawRect(const Rect.fromLTRB(28, 70, 72, 81), _f(const Color(0xFFF2B134)));
          c.drawRect(const Rect.fromLTRB(28, 70, 72, 72), _f(const Color(0xFFC98A1E)));
          c.drawRect(const Rect.fromLTRB(28, 79, 72, 81), _f(const Color(0xFFC98A1E)));
          for (final x in [34.0, 42.0, 58.0, 66.0]) {
            c.drawLine(Offset(x, 72.5), Offset(x, 78.5), _l(const Color(0x66FFFFFF), 1.2));
          }
          c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(46, 69, 8, 13), const Radius.circular(2)),
              _f(const Color(0xFFE8445A)));
          break;
        case 'a_tux':
          c.drawRect(const Rect.fromLTRB(28, 52, 72, 90), _f(const Color(0xFF1F1B2E)));
          c.drawPath(Path()..moveTo(43, 52)..lineTo(57, 52)..lineTo(50, 76)..close(), _f(Colors.white));
          c.drawLine(const Offset(43, 52), const Offset(47.5, 70), _l(const Color(0xFF3A3A4E), 1.2));
          c.drawLine(const Offset(57, 52), const Offset(52.5, 70), _l(const Color(0xFF3A3A4E), 1.2));
          for (final y in [64.0, 69.0]) {
            c.drawCircle(Offset(50, y), 1, _f(const Color(0xFF1F1B2E)));
          }
          c.drawPath(Path()..moveTo(50, 57)..lineTo(43.5, 53.5)..lineTo(43.5, 60.5)..close(), _f(const Color(0xFFE8445A)));
          c.drawPath(Path()..moveTo(50, 57)..lineTo(56.5, 53.5)..lineTo(56.5, 60.5)..close(), _f(const Color(0xFFE8445A)));
          c.drawCircle(const Offset(50, 57), 1.8, _f(const Color(0xFFB82E44)));
          break;
        case 'a_tee_heart':
          c.drawRect(body, _f(Colors.white));
          c.drawPath(_heartP(const Offset(50, 68), 9), _f(const Color(0xFFFF4F86)));
          c.drawPath(_heartP(const Offset(47, 65), 2.2), _f(const Color(0x99FFFFFF)));
          c.drawArc(Rect.fromCenter(center: const Offset(50, 51), width: 15, height: 11), 0, pi, false,
              _l(const Color(0xFFFF8FB8), 2.4));
          break;
        case 'a_tee_star':
          c.drawRect(body, _f(const Color(0xFF5BA8F0)));
          c.drawPath(_starP(const Offset(50, 68), 11), _f(const Color(0xFFFFE066)));
          c.drawPath(_starP(const Offset(50, 68), 11), _l(const Color(0xFFD99A1E), 1));
          c.drawArc(Rect.fromCenter(center: const Offset(50, 51), width: 15, height: 11), 0, pi, false,
              _l(const Color(0xFF2F78BD), 2.4));
          break;
        case 'a_tee_rainbow':
          c.drawRect(body, _f(Colors.white));
          const rbw = [Color(0xFFFF6B8B), Color(0xFFFFB04C), Color(0xFFFFE066), Color(0xFF7DDFA8), Color(0xFF7ED6FF), Color(0xFFB59CFF)];
          for (int i = 0; i < 6; i++) {
            c.drawArc(Rect.fromCircle(center: const Offset(50, 80), radius: 20.0 - i * 2.6), pi, pi, false, _l(rbw[i], 2.8));
          }
          c.drawArc(Rect.fromCenter(center: const Offset(50, 51), width: 15, height: 11), 0, pi, false,
              _l(const Color(0xFFB59CFF), 2.4));
          break;
        case 'a_tee_berry':
          c.drawRect(body, _f(const Color(0xFFFFE9F0)));
          final bp = Path()
            ..moveTo(50, 83)
            ..cubicTo(34, 74, 37, 59, 50, 62)
            ..cubicTo(63, 59, 66, 74, 50, 83)
            ..close();
          c.drawPath(bp, _f(const Color(0xFFFF4F6E)));
          c.drawPath(Path()..moveTo(50, 62)..lineTo(44, 58)..lineTo(48, 62)..lineTo(50, 56)..lineTo(52, 62)..lineTo(56, 58)..close(),
              _f(const Color(0xFF4FA765)));
          for (final o in const [Offset(46, 68), Offset(54, 68), Offset(50, 73), Offset(45, 75), Offset(55, 75)]) {
            c.drawCircle(o, 0.9, _f(const Color(0xFFFFE066)));
          }
          c.drawArc(Rect.fromCenter(center: const Offset(50, 51), width: 15, height: 11), 0, pi, false,
              _l(const Color(0xFFFF8FB8), 2.4));
          break;
        case 'a_dress_princess':
          c.drawRect(const Rect.fromLTRB(28, 52, 72, 90), _f(const Color(0xFF9B7BFF)));
          c.drawRect(const Rect.fromLTRB(28, 65, 72, 70), _f(const Color(0xFFFFD84D)));
          c.drawPath(_starP(const Offset(50, 67.5), 3.4), _f(Colors.white));
          c.drawPath(Path()..moveTo(38, 52)..lineTo(50, 63)..lineTo(62, 52)..close(), _f(const Color(0xFFFFE9F6)));
          for (final o in const [Offset(40, 59), Offset(60, 59)]) {
            c.drawPath(_spark(o, 2), _f(Colors.white));
          }
          break;
        case 'a_dress_flower':
          c.drawRect(const Rect.fromLTRB(28, 52, 72, 90), _f(const Color(0xFFFFE066)));
          c.drawRect(const Rect.fromLTRB(28, 66, 72, 69.5), _f(const Color(0xFF4FA765)));
          for (final x in [41.0, 59.0]) {
            c.drawLine(Offset(x, 49), Offset(x, 62), _l(const Color(0xFF4FA765), 2.6));
          }
          for (final o in const [Offset(36, 59), Offset(50, 58), Offset(64, 59), Offset(44, 76), Offset(58, 78)]) {
            for (int k = 0; k < 5; k++) {
              c.drawCircle(o + Offset(2.2 * cos(k * 1.2566), 2.2 * sin(k * 1.2566)), 1.6, _f(const Color(0xFFFF8FB8)));
            }
            c.drawCircle(o, 1.2, _f(Colors.white));
          }
          break;
        case 'a_dress_tutu':
          c.drawRect(const Rect.fromLTRB(28, 52, 72, 90), _f(const Color(0xFFFFB6D5)));
          c.drawRect(const Rect.fromLTRB(28, 66, 72, 70), _f(const Color(0xFFFF7EB6)));
          c.drawPath(Path()..moveTo(40, 52)..lineTo(50, 66)..lineTo(60, 52)..close(), _f(Colors.white));
          c.drawCircle(const Offset(50, 68), 2.4, _f(const Color(0xFFFF7EB6)));
          for (final o in const [Offset(36, 76), Offset(64, 78), Offset(50, 82)]) {
            c.drawPath(_spark(o, 2), _f(Colors.white));
          }
          break;
        case 'a_dress_party':
          c.drawRect(const Rect.fromLTRB(28, 52, 72, 90), _f(const Color(0xFF3A3F8F)));
          c.drawRect(const Rect.fromLTRB(28, 65, 72, 68.5), _f(const Color(0xFFFFD84D)));
          c.drawArc(Rect.fromCenter(center: const Offset(50, 52), width: 24, height: 14), 0, pi, false,
              _l(const Color(0xFFFFD84D), 2));
          for (int i = 0; i < 14; i++) {
            c.drawCircle(Offset(31.0 + (i * 7) % 38, 56.0 + (i * 5) % 32), 1, _f(const Color(0xFFFFE27A)));
          }
          break;
      }
      c.restore();
      c.drawOval(body, _l(p.line, 1.2));
      // arrugas de tela suelta
      c.drawPath(Path()..moveTo(36, 80)..quadraticBezierTo(40, 84, 38, 90), _l(p.line.withAlpha(70), 0.8));
      c.drawPath(Path()..moveTo(64, 78)..quadraticBezierTo(60, 83, 63, 89), _l(p.line.withAlpha(70), 0.8));
      c.restore();
    }
  }

  // faldas de vestidos (por fuera del cuerpo)
  void _skirts(Canvas c) {
    for (final id in acc) {
      Color? m;
      Color? d;
      double hem = 88;
      switch (id) {
        case 'a_dress':
          m = const Color(0xFFFF8FB8);
          d = const Color(0xFFE8587F);
          break;
        case 'a_dress_princess':
          m = const Color(0xFF8FB8FF);
          d = const Color(0xFF5A82D6);
          hem = 90;
          break;
        case 'a_dress_flower':
          m = const Color(0xFFFFE066);
          d = const Color(0xFFD9A81E);
          break;
        case 'a_dress_tutu':
          m = const Color(0xFFFFB6D5);
          d = const Color(0xFFE880AB);
          break;
        case 'a_dress_party':
          m = const Color(0xFF3A3F8F);
          d = const Color(0xFFFFD84D);
          hem = 84;
          break;
        default:
          break;
      }
      if (m == null || d == null) continue;
      final w2 = id == 'a_dress_party' ? 26.0 : 33.0;
      final sk = Path()
        ..moveTo(31, 70)
        ..quadraticBezierTo(50 - w2 * .65, 78, 50 - w2, hem)
        ..quadraticBezierTo(50, hem + 8, 50 + w2, hem)
        ..quadraticBezierTo(50 + w2 * .65, 78, 69, 70)
        ..close();
      if (id == 'a_dress_tutu') {
        for (final k in [4.0, 0.0]) {
          final tl = Rect.fromCenter(center: Offset(50, hem - 3 + k), width: w2 * 2 + 8, height: 12);
          c.drawOval(tl, _f(const Color(0xFFFFC9E0)));
          c.drawOval(tl, _l(d, 0.9));
        }
      }
      c.drawPath(sk, _g(sk.getBounds(), Color.lerp(m, Colors.white, .35)!, m));
      c.drawPath(sk, _l(d, 1.2));
      for (int i = 0; i < 5; i++) {
        c.drawLine(Offset(50 + (i - 2) * 7.0, 74), Offset(50 + (i - 2) * w2 * .62, hem + 3), _l(d.withAlpha(110), 0.9));
      }
      if (id == 'a_dress') {
        for (final o in const [Offset(38, 80), Offset(50, 84), Offset(62, 80), Offset(30, 86), Offset(70, 86)]) {
          c.drawCircle(o, 1.6, _f(Colors.white));
        }
      } else if (id == 'a_dress_princess') {
        for (final o in const [Offset(36, 82), Offset(52, 86), Offset(66, 80), Offset(28, 88)]) {
          c.drawPath(_spark(o, 2.6), _f(Colors.white));
        }
        c.drawArc(Rect.fromCenter(center: Offset(50, hem), width: w2 * 2, height: 14), 0.15, pi - 0.3, false,
            _l(const Color(0xFFFFD84D), 1.6));
      } else if (id == 'a_dress_flower') {
        for (final o in const [Offset(36, 82), Offset(52, 85), Offset(66, 81)]) {
          for (int k = 0; k < 5; k++) {
            c.drawCircle(o + Offset(2.4 * cos(k * 1.2566), 2.4 * sin(k * 1.2566)), 1.7, _f(const Color(0xFFFF8FB8)));
          }
          c.drawCircle(o, 1.3, _f(Colors.white));
        }
      } else if (id == 'a_dress_party') {
        for (int i = 0; i < 9; i++) {
          c.drawCircle(Offset(34.0 + (i * 7) % 32, 76.0 + (i * 5) % 8), 1, _f(const Color(0xFFFFE27A)));
        }
      }
    }
  }

  static const _sleeveCol = {
    'a_tshirt': 0xFFFFFFFF,
    'a_tee_heart': 0xFFFFFFFF,
    'a_tee_star': 0xFF5BA8F0,
    'a_tee_rainbow': 0xFFFFFFFF,
    'a_tee_berry': 0xFFFFE9F0,
    'a_sweater': 0xFF4FA765,
    'a_hoodie': 0xFF8E5BD9,
    'a_dress': 0xFFFF8FB8,
    'a_dress_princess': 0xFFB9D0FF,
    'a_dress_party': 0xFF3A3F8F,
    'a_tux': 0xFF1F1B2E,
  };

  // mangas: cubren el brazo y la pezuña asoma por el puño
  void _sleeves(Canvas c) {
    final hl = _hand;
    const sh = Offset(34, 58);
    final ang = atan2(hl.dy - sh.dy, hl.dx - sh.dx);
    final armLen = (hl - sh).distance;
    for (final id in acc) {
      final kim = id == 'a_kimono';
      final v = kim ? 0xFFE8445A : _sleeveCol[id];
      if (v == null) continue;
      final col = Color(v);
      final long = kim || id == 'a_sweater' || id == 'a_hoodie' || id == 'a_tux';
      final len = armLen * (long ? .85 : .5) + 7;
      final w = kim ? 17.0 : (long ? 11.5 : 12.5);
      _both(c, () {
        c.save();
        c.translate(sh.dx - 1.5, sh.dy - 1);
        c.rotate(ang);
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(-7, -w / 2, len + 7, w), Radius.circular(w * .42));
        c.drawRRect(r, _f(col));
        c.drawRRect(r, _l(p.line, 1));
        c.drawRect(Rect.fromLTWH(len - 3.4, -w / 2 + .6, 3.4, w - 1.2),
            _f(kim ? const Color(0xFFFFF4E0) : Color.lerp(col, Colors.black, .22)!));
        if (kim) c.drawCircle(Offset(len / 2 - 2, 0), 1.7, _f(const Color(0xFFFFB6D5)));
        c.restore();
      });
      if (kim) {
        final gold = _f(const Color(0xFFF2B134));
        for (final dx in [-1.0, 1.0]) {
          c.save();
          c.translate(69, 76);
          c.rotate(dx * 0.5);
          c.drawOval(Rect.fromCenter(center: const Offset(6, 0), width: 11, height: 7), gold);
          c.drawOval(Rect.fromCenter(center: const Offset(6, 0), width: 11, height: 7), _l(const Color(0xFFC98A1E), 0.9));
          c.restore();
        }
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(66, 74, 5, 5), const Radius.circular(1.5)), _f(const Color(0xFFE8445A)));
      }
    }
  }

  Path _heartP(Offset o, double r) => Path()
    ..moveTo(o.dx, o.dy + r * .9)
    ..cubicTo(o.dx - r * 1.6, o.dy - r * .2, o.dx - r * .7, o.dy - r * 1.2, o.dx, o.dy - r * .4)
    ..cubicTo(o.dx + r * .7, o.dy - r * 1.2, o.dx + r * 1.6, o.dy - r * .2, o.dx, o.dy + r * .9)
    ..close();

  Path _starP(Offset o, double ro) {
    final sp = Path();
    for (int i = 0; i < 10; i++) {
      final r = i.isEven ? ro : ro * .45;
      final an = -pi / 2 + i * pi / 5;
      final q = Offset(o.dx + r * cos(an), o.dy + r * sin(an));
      i == 0 ? sp.moveTo(q.dx, q.dy) : sp.lineTo(q.dx, q.dy);
    }
    return sp..close();
  }

  // punto de la curva de las diademas (de oreja a oreja)
  Offset _bz(double u) => Offset(
      (1 - u) * (1 - u) * 26 + 2 * u * (1 - u) * 50 + u * u * 74,
      (1 - u) * (1 - u) * 25 + 2 * u * (1 - u) * -3 + u * u * 25);

  void _band(Canvas c, Color col) {
    final bp = Path()
      ..moveTo(26, 25)
      ..quadraticBezierTo(50, -3, 74, 25);
    c.drawPath(bp, _l(Color.lerp(col, Colors.black, 0.3)!, 5.6));
    c.drawPath(bp, _l(col, 4));
    c.drawPath(bp, _l(const Color(0x66FFFFFF), 1.2));
  }

  void _capGen(Canvas c, Color m, Color d, [void Function()? deco]) {
    final dm = Path()
      ..moveTo(32, 18)
      ..cubicTo(31, -5, 69, -5, 68, 18)
      ..close();
    c.drawPath(dm, _g(dm.getBounds(), Color.lerp(m, Colors.white, 0.45)!, m));
    if (deco != null) {
      c.save();
      c.clipPath(dm);
      deco();
      c.restore();
    }
    c.drawPath(dm, _l(d, 1));
    c.drawLine(const Offset(50, 0), const Offset(50, 16), _l(const Color(0x33FFFFFF), 1));
    c.drawCircle(const Offset(50, 0.5), 2, _f(d));
    c.drawOval(Rect.fromCenter(center: const Offset(50, 18), width: 40, height: 7), _f(d));
    c.drawOval(Rect.fromCenter(center: const Offset(50, 20.5), width: 28, height: 5),
        _f(Color.lerp(d, Colors.black, 0.18)!));
  }

  // ---------------- complementos de la tienda ----------------
  // neck = true: objetos del cuello (se pintan DEBAJO de la cabeza, rodeando el cuerpo); false: el resto, encima
  void _accessories(Canvas c, {bool neck = false}) {
    for (final id in acc) {
      final sl = itemById(id).slot;
      if ((sl == 'neck') != neck) continue;
      final shiftUp = sl == 'head' || sl == 'eyes' || sl == 'face' || sl == 'glasses';
      final scaleBody = !shiftUp && !neck;
      if (shiftUp) {
        c.save();
        _headXf(c);
      } else if (scaleBody) {
        c.save();
        _bodyXf(c);
      }
      switch (id) {
        case 'a_glasses':
          _both(c, () {
            c.drawRRect(
                RRect.fromRectAndRadius(
                    Rect.fromCenter(center: const Offset(39, 31), width: 17, height: 12),
                    const Radius.circular(4.5)),
                _f(const Color(0xFF1F1B2E)));
            c.drawLine(const Offset(33, 27.5), const Offset(37, 26.5), _l(const Color(0x88FFFFFF), 1.2));
            c.drawLine(const Offset(30.5, 30), const Offset(26.5, 29), _l(const Color(0xFF1F1B2E), 1.4));
          });
          c.drawLine(const Offset(46.5, 30), const Offset(53.5, 30), _l(const Color(0xFF1F1B2E), 1.6));
          break;
        case 'a_hat':
          c.drawOval(Rect.fromCenter(center: const Offset(50, 13), width: 38, height: 8),
              _f(const Color(0xFF2B2B3A)));
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(38, -4, 62, 12), const Radius.circular(3)),
              _f(const Color(0xFF2B2B3A)));
          c.drawRect(Rect.fromLTRB(38, 6, 62, 10), _f(const Color(0xFFE8445A)));
          c.drawOval(Rect.fromCenter(center: const Offset(50, -4), width: 24, height: 5),
              _f(const Color(0xFF3A3A4E)));
          break;
        case 'a_crown':
          final cr = Path()
            ..moveTo(37, 14)
            ..lineTo(36, -1)
            ..lineTo(43, 7)
            ..lineTo(50, -4)
            ..lineTo(57, 7)
            ..lineTo(64, -1)
            ..lineTo(63, 14)
            ..close();
          c.drawPath(cr, _f(const Color(0xFFFFD43B)));
          c.drawPath(cr, _l(const Color(0xFFC99A00), 1.1));
          for (final x in [43.0, 50.0, 57.0]) {
            c.drawCircle(Offset(x, 9), 1.6, _f(const Color(0xFFE8445A)));
          }
          break;
        case 'a_bow':
          final col = _f(const Color(0xFFFF5C8A));
          c.drawPath(
              Path()
                ..moveTo(68, 16)
                ..lineTo(78, 9)
                ..lineTo(78, 23)
                ..close(),
              col);
          c.drawPath(
              Path()
                ..moveTo(68, 16)
                ..lineTo(58, 9)
                ..lineTo(58, 23)
                ..close(),
              col);
          c.drawCircle(const Offset(68, 16), 3, _f(const Color(0xFFD63A6B)));
          break;
        case 'a_flower':
          for (int i = 0; i < 5; i++) {
            final ang = i * 2 * pi / 5;
            c.drawCircle(Offset(66 + cos(ang) * 4.3, 15 + sin(ang) * 4.3), 3.3, _f(const Color(0xFFFF8FB8)));
          }
          c.drawCircle(const Offset(66, 15), 2.6, _f(const Color(0xFFFFD43B)));
          break;
        case 'a_headphones':
          c.drawArc(Rect.fromCenter(center: const Offset(50, 33), width: 58, height: 54), pi * 1.08,
              pi * 0.84, false, _l(const Color(0xFF3B3F5C), 3.2));
          _both(c, () {
            final r = RRect.fromRectAndRadius(
                Rect.fromCenter(center: const Offset(23, 33), width: 8, height: 16), const Radius.circular(4));
            c.drawRRect(r, _f(const Color(0xFFE8445A)));
            c.drawRRect(r, _l(const Color(0xFF3B3F5C), 1.2));
          });
          break;
        case 'a_scarf':
          {
            final band = Path()
              ..moveTo(37, 46)
              ..quadraticBezierTo(50, 57, 63, 46)
              ..lineTo(63, 52)
              ..quadraticBezierTo(50, 64, 37, 52)
              ..close();
            c.drawPath(band, _f(const Color(0xFFE8445A)));
            for (final x in [41.0, 46.0, 51.0, 56.0, 60.0]) {
              final t = (x - 37) / 26;
              final yt = 46 + 22 * t * (1 - t);
              c.drawLine(Offset(x, yt), Offset(x + 1.2, yt + 5.5), _l(const Color(0x66FFFFFF), 1.4));
            }
            c.drawPath(band, _l(const Color(0xFFB82E44), 1));
            final tail = RRect.fromRectAndRadius(const Rect.fromLTWH(54, 55, 8, 17), const Radius.circular(3));
            c.drawRRect(tail, _f(const Color(0xFFE8445A)));
            c.drawRRect(tail, _l(const Color(0xFFB82E44), 1));
            for (final x in [56.3, 58.0, 59.7]) {
              c.drawLine(Offset(x, 58), Offset(x, 70), _l(const Color(0x55FFFFFF), 1.2));
            }
          }
          break;
        case 'a_bowtie':
          {
            final tieCol = _f(const Color(0xFF3F51B5));
            for (final d in [-1.0, 1.0]) {
              final w = Path()
                ..moveTo(50, 55.5)
                ..lineTo(50 + d * 10, 50)
                ..lineTo(50 + d * 10, 61)
                ..close();
              c.drawPath(w, tieCol);
              c.drawPath(w, _l(const Color(0xFF2A3790), 0.8));
            }
            c.drawCircle(const Offset(50, 55.5), 3, _f(const Color(0xFF2A3790)));
          }
          break;
        case 'a_wizard':
          final wz = Path()
            ..moveTo(36, 13)
            ..lineTo(51, -24)
            ..lineTo(64, 13)
            ..close();
          c.drawOval(Rect.fromCenter(center: const Offset(50, 13), width: 42, height: 7),
              _f(const Color(0xFF4B3FA0)));
          c.drawPath(wz, _f(const Color(0xFF5B4BC8)));
          c.drawPath(wz, _l(const Color(0xFF3A2E8A), 1));
          c.drawRect(Rect.fromLTRB(40, 6, 61, 10), _f(const Color(0xFFFFD43B)));
          c.drawPath(_spark(const Offset(50, -6), 3.2), _f(const Color(0xFFFFE066)));
          c.drawPath(_spark(const Offset(46, 1), 2.2), _f(const Color(0xFFFFE066)));
          break;
        case 'a_chef':
          final chefP = _f(Colors.white);
          for (final x in [42.0, 50.0, 58.0]) {
            c.drawCircle(Offset(x, x == 50.0 ? -3.0 : 1.0), 8, chefP);
            c.drawCircle(Offset(x, x == 50.0 ? -3.0 : 1.0), 8, _l(const Color(0xFFC9CED8), 0.8));
          }
          final chefBase = RRect.fromRectAndRadius(Rect.fromLTRB(41, 4, 59, 14), const Radius.circular(2));
          c.drawRRect(chefBase, chefP);
          c.drawRRect(chefBase, _l(const Color(0xFFC9CED8), 0.8));
          break;
        case 'a_antlers':
          _both(c, () {
            final br = _l(const Color(0xFF8B5A3C), 2.4);
            c.drawLine(const Offset(40, 13), const Offset(34, -6), br);
            c.drawLine(const Offset(37, 4), const Offset(29, 0), br);
            c.drawLine(const Offset(35, -1), const Offset(35, -10), br);
          });
          break;
        case 'a_halo':
          final haloR = Rect.fromCenter(center: const Offset(50, 2), width: 30, height: 8);
          c.drawOval(haloR, _l(const Color(0x66FFD43B), 5));
          c.drawOval(haloR, _l(const Color(0xFFFFD43B), 2.4));
          break;
        case 'a_pirate':
          c.drawLine(const Offset(27, 25), const Offset(73, 33), _l(const Color(0xFF1F1B2E), 1.4));
          c.drawCircle(const Offset(61, 31), 7, _f(const Color(0xFF1F1B2E)));
          break;
        case 'a_mustache':
          _both(c, () {
            final ms = Path()
              ..moveTo(50, 44)
              ..quadraticBezierTo(46, 39.5, 37, 44.5)
              ..quadraticBezierTo(44, 47, 50, 46)
              ..close();
            c.drawPath(ms, _f(const Color(0xFF4A2E1F)));
          });
          break;
        case 'a_beanie':
          {
            final dm = Path()
              ..moveTo(33, 17)
              ..cubicTo(33, -6, 67, -6, 67, 17)
              ..close();
            c.drawPath(dm, _f(const Color(0xFF5BA8E8)));
            c.drawPath(dm, _l(const Color(0xFF2F78BD), 1));
            c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(31, 12, 38, 7), const Radius.circular(3.5)),
                _f(const Color(0xFFA8D4FA)));
            for (final x in [40.0, 50.0, 60.0]) {
              c.drawLine(Offset(x, 12), Offset(x, 3 + (x - 50).abs() * 0.35), _l(const Color(0x552F78BD), 1));
            }
            c.drawCircle(const Offset(50, -2), 5.5, _f(Colors.white));
            c.drawCircle(const Offset(50, -2), 5.5, _l(const Color(0xFFB7C7D8), 0.8));
          }
          break;
        case 'a_cap':
          {
            final dm = Path()
              ..moveTo(34, 16)
              ..cubicTo(34, -2, 66, -2, 66, 16)
              ..close();
            c.drawPath(dm, _f(const Color(0xFFE8445A)));
            c.drawPath(dm, _l(const Color(0xFFB82E44), 1));
            c.drawOval(Rect.fromCenter(center: const Offset(50, 16.5), width: 36, height: 7), _f(const Color(0xFFB82E44)));
            c.drawCircle(const Offset(50, 1.5), 2, _f(const Color(0xFFB82E44)));
            c.drawLine(const Offset(50, 3), const Offset(50, 13), _l(const Color(0x44FFFFFF), 1));
          }
          break;
        case 'a_santa':
          {
            final dm = Path()
              ..moveTo(33, 16)
              ..cubicTo(33, 2, 50, -9, 68, -3)
              ..quadraticBezierTo(65, 6, 67, 16)
              ..close();
            c.drawPath(dm, _f(const Color(0xFFE8445A)));
            c.drawPath(dm, _l(const Color(0xFFB82E44), 1));
            c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(30, 12, 40, 7), const Radius.circular(3.5)), _f(Colors.white));
            c.drawCircle(const Offset(69, -3), 4.5, _f(Colors.white));
          }
          break;
        case 'a_cowboy':
          {
            c.drawOval(Rect.fromCenter(center: const Offset(50, 13), width: 50, height: 8), _f(const Color(0xFFB07A3C)));
            final cr = RRect.fromRectAndRadius(const Rect.fromLTWH(39, -3, 22, 16), const Radius.circular(5));
            c.drawRRect(cr, _f(const Color(0xFFB07A3C)));
            c.drawRRect(cr, _l(const Color(0xFF7A4F1F), 1));
            c.drawRect(const Rect.fromLTWH(39, 7, 22, 3.5), _f(const Color(0xFF6B3F1D)));
            c.drawPath(_spark(const Offset(50, 8.8), 2.4), _f(const Color(0xFFFFD43B)));
            c.drawOval(Rect.fromCenter(center: const Offset(50, -2), width: 14, height: 4), _f(const Color(0xFF8E5E2B)));
          }
          break;
        case 'a_sunhat':
          {
            c.drawOval(Rect.fromCenter(center: const Offset(50, 12.5), width: 54, height: 11), _f(const Color(0xFFF4D58D)));
            c.drawOval(Rect.fromCenter(center: const Offset(50, 12.5), width: 54, height: 11), _l(const Color(0xFFD9B35E), 1));
            final dm = Path()
              ..moveTo(37, 12)
              ..cubicTo(37, -4, 63, -4, 63, 12)
              ..close();
            c.drawPath(dm, _f(const Color(0xFFF8E3A8)));
            c.drawPath(dm, _l(const Color(0xFFD9B35E), 1));
            c.drawRect(const Rect.fromLTWH(37.5, 6, 25, 3.5), _f(const Color(0xFFFF8FB8)));
            c.drawCircle(const Offset(63, 8), 2.6, _f(const Color(0xFFFF8FB8)));
            c.drawCircle(const Offset(66, 11), 2, _f(const Color(0xFFFF8FB8)));
          }
          break;
        case 'a_bunny':
          _both(c, () {
            c.save();
            c.translate(41.5, 6);
            c.rotate(-0.2);
            final ear = Rect.fromCenter(center: Offset.zero, width: 9.5, height: 28);
            c.drawOval(ear, _f(Colors.white));
            c.drawOval(ear, _l(const Color(0xFFD6C2D8), 1));
            c.drawOval(Rect.fromCenter(center: const Offset(0, 1), width: 4.5, height: 20), _f(const Color(0xFFFFB6D5)));
            c.restore();
          });
          break;
        case 'a_graduate':
          {
            c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(39, 7, 22, 9), const Radius.circular(3)), _f(const Color(0xFF2B2B3A)));
            final bd = Path()
              ..moveTo(50, -2)
              ..lineTo(73, 5)
              ..lineTo(50, 12)
              ..lineTo(27, 5)
              ..close();
            c.drawPath(bd, _f(const Color(0xFF3A3A4E)));
            c.drawPath(bd, _l(const Color(0xFF1F1B2E), 1));
            c.drawLine(const Offset(50, 5), const Offset(68, 7.5), _l(const Color(0xFFFFD43B), 1.2));
            c.drawLine(const Offset(68, 7.5), const Offset(68, 17), _l(const Color(0xFFFFD43B), 1.5));
            c.drawCircle(const Offset(68, 18), 1.8, _f(const Color(0xFFFFD43B)));
            c.drawCircle(const Offset(50, 5), 1.6, _f(const Color(0xFFFFD43B)));
          }
          break;
        case 'a_balloon':
          final hr = Offset(100 - _hand.dx, _hand.dy);
          c.drawLine(hr, const Offset(82, 30), _l(const Color(0xFF7A7A8C), 0.8));
          final bl = Rect.fromCenter(center: const Offset(82, 21), width: 15, height: 19);
          c.drawOval(bl, _g(bl, const Color(0xFFFF8A8A), const Color(0xFFE8445A)));
          c.drawOval(bl, _l(const Color(0xFFB82E44), 0.9));
          c.drawCircle(const Offset(79, 16), 1.8, _f(const Color(0x99FFFFFF)));
          c.drawPath(
              Path()
                ..moveTo(82, 30.5)
                ..lineTo(80.5, 33)
                ..lineTo(83.5, 33)
                ..close(),
              _f(const Color(0xFFB82E44)));
          break;
        case 'a_hb_star':
          {
            _band(c, const Color(0xFFB59CFF));
            for (final u in [0.2, 0.5, 0.8]) {
              final sp = _starP(_bz(u).translate(0, -1.5), u == 0.5 ? 5.4 : 4.2);
              c.drawPath(sp, _f(const Color(0xFFFFD84D)));
              c.drawPath(sp, _l(const Color(0xFFD99A1E), 0.8));
            }
          }
          break;
        case 'a_hb_heart':
          {
            _band(c, const Color(0xFFFF8FB8));
            for (final u in [0.2, 0.5, 0.8]) {
              final hp = _heartP(_bz(u).translate(0, -3), u == 0.5 ? 4.2 : 3.2);
              c.drawPath(hp, _f(const Color(0xFFFF4F86)));
              c.drawPath(hp, _l(const Color(0xFFB82E5E), 0.8));
            }
          }
          break;
        case 'a_hb_flower':
          {
            _band(c, const Color(0xFF5DB86A));
            for (final u in [0.15, 0.38, 0.62, 0.85]) {
              final o = _bz(u).translate(0, -1.5);
              for (int k = 0; k < 5; k++) {
                c.drawCircle(o + Offset(2.6 * cos(k * 1.2566), 2.6 * sin(k * 1.2566)), 2.1,
                    _f(u < 0.5 ? const Color(0xFFFF8FB8) : Colors.white));
              }
              c.drawCircle(o, 1.8, _f(const Color(0xFFFFD84D)));
            }
          }
          break;
        case 'a_hb_cat':
          {
            // orejitas sobre el contorno de la cabeza y la cinta por encima de su base
            _both(c, () {
              c.drawPath(Path()..moveTo(29, 21)..lineTo(32, -2)..lineTo(46, 11)..close(), _f(const Color(0xFF3B3B4E)));
              c.drawPath(Path()..moveTo(33, 16)..lineTo(34.5, 3)..lineTo(42, 10.5)..close(), _f(const Color(0xFFFF8FB8)));
            });
            _band(c, const Color(0xFF3B3B4E));
          }
          break;
        case 'a_hb_rainbow':
          {
            const rbh = [Color(0xFFFF6B8B), Color(0xFFFFB04C), Color(0xFFFFE066), Color(0xFF7DDFA8), Color(0xFF7ED6FF), Color(0xFFB59CFF)];
            for (int i = 0; i < rbh.length; i++) {
              final bp = Path()
                ..moveTo(26, 25 + i * 0.9)
                ..quadraticBezierTo(50, -3 + i * 0.9, 74, 25 + i * 0.9);
              c.drawPath(bp, _l(rbh[i], 1.1));
            }
          }
          break;
        case 'a_tiara':
          {
            final tp = Path()
              ..moveTo(35, 16)
              ..lineTo(37, 6)
              ..lineTo(43, 10)
              ..lineTo(50, -1)
              ..lineTo(57, 10)
              ..lineTo(63, 6)
              ..lineTo(65, 16)
              ..quadraticBezierTo(50, 9, 35, 16)
              ..close();
            c.drawPath(tp, _g(tp.getBounds(), const Color(0xFFFFF3B0), const Color(0xFFE8B52E)));
            c.drawPath(tp, _l(const Color(0xFFC99A00), 1));
            c.drawCircle(const Offset(50, 5), 2.2, _f(const Color(0xFFFF5C9A)));
            for (final x in [42.0, 58.0]) {
              c.drawCircle(Offset(x, 12), 1.5, _f(const Color(0xFF6CC6FF)));
            }
            for (final x in [37.0, 63.0]) {
              c.drawCircle(Offset(x, 6), 1.3, _f(Colors.white));
            }
          }
          break;
        case 'a_cap_pink':
          _capGen(c, const Color(0xFFFF8FB8), const Color(0xFFD9578A));
          c.drawPath(_heartP(const Offset(50, 8), 3.4), _f(Colors.white));
          break;
        case 'a_cap_blue':
          _capGen(c, const Color(0xFF4FA3FF), const Color(0xFF2B72C9));
          c.drawPath(_starP(const Offset(50, 8), 4.6), _f(const Color(0xFFFFE066)));
          break;
        case 'a_cap_rainbow':
          _capGen(c, Colors.white, const Color(0xFF8A78B8), () {
            const rbc = [Color(0xFFFF6B8B), Color(0xFFFFB04C), Color(0xFFFFE066), Color(0xFF7DDFA8), Color(0xFF7ED6FF), Color(0xFFB59CFF)];
            for (int i = 0; i < 6; i++) {
              c.drawRect(Rect.fromLTWH(31 + i * 6.2, -8, 6.3, 30), _f(rbc[i]));
            }
          });
          break;
        case 'a_pompom':
          {
            final dm = Path()
              ..moveTo(32, 17)
              ..cubicTo(31, -8, 69, -8, 68, 17)
              ..close();
            c.drawPath(dm, _f(const Color(0xFFFF8FB8)));
            c.save();
            c.clipPath(dm);
            for (final y in [2.0, 8.0]) {
              c.drawRect(Rect.fromLTWH(30, y, 40, 3), _f(Colors.white));
            }
            c.restore();
            c.drawPath(dm, _l(const Color(0xFFD9578A), 1));
            final cuff = RRect.fromRectAndRadius(const Rect.fromLTWH(30, 12, 40, 8), const Radius.circular(4));
            c.drawRRect(cuff, _f(Colors.white));
            c.drawRRect(cuff, _l(const Color(0xFFD6C2D8), 0.9));
            c.drawCircle(const Offset(50, -3), 6.5, _f(Colors.white));
            c.drawCircle(const Offset(50, -3), 6.5, _l(const Color(0xFFD6C2D8), 0.9));
          }
          break;
        case 'a_beret':
          {
            c.save();
            c.translate(54, 8);
            c.rotate(-0.12);
            final bp = Rect.fromCenter(center: Offset.zero, width: 44, height: 17);
            c.drawOval(bp, _g(bp, const Color(0xFFFF6F7F), const Color(0xFFC93A4E)));
            c.drawOval(bp, _l(const Color(0xFF9A2A3A), 1));
            c.drawLine(const Offset(0, -8.5), const Offset(0.5, -12), _l(const Color(0xFF9A2A3A), 2));
            c.restore();
          }
          break;
        case 'a_bucket':
          {
            c.drawOval(Rect.fromCenter(center: const Offset(50, 17), width: 50, height: 9), _f(const Color(0xFFF2C84B)));
            final bk = Path()
              ..moveTo(36, 17)
              ..lineTo(38, 2)
              ..quadraticBezierTo(50, -1, 62, 2)
              ..lineTo(64, 17)
              ..close();
            c.drawPath(bk, _f(const Color(0xFFFFDC6B)));
            c.drawPath(bk, _l(const Color(0xFFC99A1E), 1));
            c.drawRect(const Rect.fromLTWH(37.5, 9, 25, 3.2), _f(const Color(0xFF4FA3FF)));
            c.drawOval(Rect.fromCenter(center: const Offset(50, 17), width: 50, height: 9), _l(const Color(0xFFC99A1E), 1));
          }
          break;
        case 'a_necklace':
          for (int i = 0; i < 9; i++) {
            final an = pi * (0.1 + i * 0.1);
            final o = Offset(50 + 13 * cos(an), 49 + 11 * sin(an));
            c.drawCircle(o, 2, _f(const Color(0xFFFFF8F0)));
            c.drawCircle(o, 2, _l(const Color(0xFFD6C2D8), 0.7));
          }
          break;
        case 'a_neck_heart':
          c.drawArc(Rect.fromCenter(center: const Offset(50, 49), width: 26, height: 22), 0.15, pi - 0.3, false,
              _l(const Color(0xFFE8B52E), 1.1));
          c.drawPath(_heartP(const Offset(50, 63.5), 3.4), _f(const Color(0xFFFF4F86)));
          c.drawPath(_heartP(const Offset(50, 63.5), 3.4), _l(const Color(0xFFB82E5E), 0.7));
          break;
        case 'a_neck_bell':
          {
            final bd = Path()
              ..moveTo(39, 49)
              ..quadraticBezierTo(50, 59, 61, 49)
              ..lineTo(61, 53.5)
              ..quadraticBezierTo(50, 64, 39, 53.5)
              ..close();
            c.drawPath(bd, _f(const Color(0xFFE8445A)));
            c.drawPath(bd, _l(const Color(0xFFB82E44), 0.8));
            for (final x in [43.0, 50.0, 57.0]) {
              final t = (x - 39) / 22;
              c.drawCircle(Offset(x, 51.2 + 10 * t * (1 - t) * 2.2), 0.8, _f(Colors.white));
            }
            c.drawCircle(const Offset(50, 62), 3.2, _f(const Color(0xFFFFD84D)));
            c.drawCircle(const Offset(50, 62), 3.2, _l(const Color(0xFFC99A1E), 0.8));
            c.drawLine(const Offset(46.9, 62.5), const Offset(53.1, 62.5), _l(const Color(0xFFC99A1E), 0.8));
          }
          break;
        case 'a_gl_heart':
          _both(c, () {
            c.drawPath(_heartP(const Offset(39, 30.5), 6.4), _f(const Color(0x88FF5C8A)));
            c.drawPath(_heartP(const Offset(39, 30.5), 6.4), _l(const Color(0xFFD9336E), 1.5));
            c.drawLine(const Offset(30, 30), const Offset(26.5, 29), _l(const Color(0xFFD9336E), 1.2));
          });
          c.drawLine(const Offset(46, 29), const Offset(54, 29), _l(const Color(0xFFD9336E), 1.4));
          break;
        case 'a_wand':
          {
            final hnd = Offset(100 - _hand.dx, _hand.dy);
            final tip = hnd + const Offset(12, -20);
            c.drawLine(hnd, tip, _l(const Color(0xFFE8B8FF), 2.4));
            c.drawLine(hnd, tip, _l(const Color(0x66FFFFFF), 0.8));
            c.drawPath(_starP(tip, 6.5), _f(const Color(0xFFFFE066)));
            c.drawPath(_starP(tip, 6.5), _l(const Color(0xFFD99A1E), 0.9));
            c.drawPath(_spark(tip + const Offset(8, -3), 2.4), _f(Colors.white));
          }
          break;
        case 'a_lolli':
          {
            final hnd = Offset(100 - _hand.dx, _hand.dy);
            final ctr = hnd + const Offset(5, -16);
            c.drawLine(hnd, ctr, _l(const Color(0xFFF2EEF8), 2));
            c.drawCircle(ctr, 8.5, _f(const Color(0xFFFF8FB8)));
            for (int i = 0; i < 3; i++) {
              c.drawArc(Rect.fromCircle(center: ctr, radius: 2.4 + i * 2.4), i * 1.2, 4.2, false, _l(Colors.white, 1.3));
            }
            c.drawCircle(ctr, 8.5, _l(const Color(0xFFD9578A), 1));
          }
          break;
        case 'a_backpack':
          _both(c, () {
            c.drawLine(const Offset(38, 52), const Offset(36, 76), _l(const Color(0xFFC96A1E), 3));
            c.drawLine(const Offset(38, 52), const Offset(36, 76), _l(const Color(0x55FFFFFF), 0.8));
          });
          break;
        case 'a_stickers':
          _both(c, () {
            c.drawPath(_starP(const Offset(29.5, 40), 3.2), _f(const Color(0xFFFFE066)));
            c.drawPath(_heartP(const Offset(34, 47), 1.8), _f(const Color(0xFFFF4F86)));
          });
          break;
        case 'a_freckles':
          _both(c, () {
            for (final o in const [Offset(32, 38.5), Offset(35.5, 40), Offset(30.5, 41.8), Offset(34.5, 43.5)]) {
              c.drawCircle(o, 0.8, _f(const Color(0xFFB9784A)));
            }
          });
          break;
        case 'g_heart':
        case 'g_star':
        case 'g_sun':
        case 'g_square':
          if (stage >= 2) _glasses(c, id);
          break;
        case 'b_bonnet':
          if (stage == 1) _bonnet(c);
          break;
        case 'b_bib':
          if (stage == 1) _bib(c);
          break;
        case 'b_pacifier':
          if (stage == 1) _pacifier(c);
          break;
        default:
          break;
      }
      if (shiftUp || scaleBody) c.restore();
    }
  }

  @override
  bool shouldRepaint(_AnimalPainter o) => true;
}
