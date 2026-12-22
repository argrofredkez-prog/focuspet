import 'dart:math';
import 'package:flutter/material.dart';
import 'data.dart';
import 'focus_animal.dart';

const _skies = {
  Animal.cerdo: [Color(0xFF8ECDF5), Color(0xFFDFF3FF)],
  Animal.unicornio: [Color(0xFFB9CCF7), Color(0xFFDCCBF2)],
  Animal.tigre: [Color(0xFFBDE8E2), Color(0xFFE8F7E0)],
  Animal.cocodrilo: [Color(0xFF7CC8F5), Color(0xFF2B6BC4)],
};

/// Fondo animado por animal: granja, nubes kawaii, selva y fondo marino.
/// scene: 0 día, 1 atardecer, 2 noche.
class AnimalBackground extends StatefulWidget {
  final Animal animal;
  final Widget child;
  final int scene;
  const AnimalBackground(
      {super.key, required this.animal, required this.child, this.scene = 0});

  @override
  State<AnimalBackground> createState() => _AnimalBackgroundState();
}

class _AnimalBackgroundState extends State<AnimalBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(seconds: 30))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => CustomPaint(
                  painter: _BgPainter(widget.animal, _c.value, widget.scene,
                      neutral: isMystery(widget.animal))),
            ),
          ),
        ),
        widget.child,
      ]);
}

class _BgPainter extends CustomPainter {
  final Animal animal;
  final double t;
  final int scene;
  final bool useNight;
  final bool neutral; // huevo misterioso: fondo igual para todos
  _BgPainter(this.animal, this.t, this.scene, {this.useNight = true, this.neutral = false});

  double _r(int i, int k) =>
      (sin(i * 12.9898 + k * 78.233) * 43758.5453).abs() % 1.0;

  // De noche cualquier fondo se oscurece (menos el de dormir, que ya es nocturno)
  void _nightShade(Canvas c, Size s) {
    if (!useNight || scene == 2) return;
    final d = nightLevel();
    if (d <= 0) return;
    c.drawRect(Offset.zero & s, Paint()..color = Color.fromARGB((d * 140).round(), 8, 12, 48));
  }

  @override
  void paint(Canvas canvas, Size s) {
    if (neutral) {
      _neutralBg(canvas, s);
    } else {
      _paintBase(canvas, s);
    }
    _nightShade(canvas, s);
  }

  void _neutralBg(Canvas c, Size s) {
    final r = Offset.zero & s;
    c.drawRect(
        r,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF3EEFB), Color(0xFFD9CCF0)]).createShader(r));
    for (int i = 0; i < 12; i++) {
      final f = (t * 2 + i / 12) % 1.0;
      final x = s.width * ((i * 0.37 + 0.11) % 1.0);
      final y = s.height * (1 - f);
      c.drawCircle(Offset(x, y), 3 + (i % 3) * 2.0,
          Paint()..color = Color.fromARGB((90 * sin(f * pi)).round(), 255, 255, 255));
    }
  }

  void _paintBase(Canvas canvas, Size s) {
    if (scene >= 4) {
      _kawaii(canvas, s);
      return;
    }
    final rect = Offset.zero & s;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: _skies[animal]!)
              .createShader(rect));
    if (scene == 0 || scene == 1) _sun(canvas, s);
    switch (animal) {
      case Animal.cerdo:
        _farm(canvas, s);
        break;
      case Animal.unicornio:
        _uni(canvas, s);
        break;
      case Animal.tigre:
        _jungle(canvas, s);
        break;
      case Animal.cocodrilo:
        _sea(canvas, s);
        break;
    }
    _tint(canvas, s);
    if (dimLevel > 0) {
      canvas.drawRect(rect, Paint()..color = Color.fromARGB((dimLevel * 255).round(), 0, 0, 0));
    }
  }

  // ---------- piezas comunes ----------
  void _cloud(Canvas c, Offset o, double k, Paint p) {
    c.drawCircle(o, 22 * k, p);
    c.drawCircle(o.translate(24 * k, -8 * k), 28 * k, p);
    c.drawCircle(o.translate(52 * k, 0), 22 * k, p);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(o.dx - 22 * k, o.dy, 96 * k, 22 * k), Radius.circular(11 * k)),
        p);
  }

  void _clouds(Canvas c, Size s, int n, int alpha) {
    final p = Paint()..color = Colors.white.withAlpha(alpha);
    for (int i = 0; i < n; i++) {
      final x = ((_r(i, 1) + t * (1 + i % 2)) % 1.0) * (s.width + 240) - 120;
      _cloud(c, Offset(x, s.height * (0.07 + 0.1 * i)), 0.8 + 0.4 * _r(i, 2), p);
    }
  }

  Path _sparkle(Offset c, double r) {
    final p = Path();
    p.moveTo(c.dx, c.dy - r);
    p.quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy);
    p.quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r);
    p.quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy);
    p.quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r);
    p.close();
    return p;
  }

  void _leaf(Canvas c, Offset b, double len, double ang, Color col) {
    c.save();
    c.translate(b.dx, b.dy);
    c.rotate(ang);
    final p = Path()
      ..quadraticBezierTo(len * 0.3, -len * 0.28, len, 0)
      ..quadraticBezierTo(len * 0.3, len * 0.28, 0, 0);
    c.drawPath(p, Paint()..color = col);
    c.restore();
  }

  Path _wave(Size s, double y, double amp, double phase, double freq) {
    final p = Path()
      ..moveTo(0, s.height)
      ..lineTo(0, y);
    for (double x = 0; x <= s.width; x += 8) {
      p.lineTo(x, y + sin((x / s.width * freq + phase) * 2 * pi) * amp);
    }
    p.lineTo(s.width, s.height);
    p.close();
    return p;
  }

  void _mountain(Canvas c, double cx, double baseY, double w, double h, Color col) {
    c.drawPath(
        Path()
          ..moveTo(cx - w / 2, baseY)
          ..lineTo(cx, baseY - h)
          ..lineTo(cx + w / 2, baseY)
          ..close(),
        Paint()..color = col);
  }

  // ---------- 🐷 Granja ----------
  void _farm(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _clouds(c, s, 3, 235);

    final bird = Paint()
      ..color = const Color(0xFF55606E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final x = ((_r(i, 8) + t * (1 + i % 2)) % 1.0) * (w + 80) - 40;
      final y = h * (0.1 + 0.07 * i) + sin((t * 3 + i) * 2 * pi) * 5;
      c.drawPath(
          Path()
            ..moveTo(x - 8, y)
            ..quadraticBezierTo(x - 4, y - 6, x, y)
            ..quadraticBezierTo(x + 4, y - 6, x + 8, y),
          bird);
    }

    c.drawOval(
        Rect.fromCenter(center: Offset(w * 0.7, h * 0.66), width: w * 1.5, height: h * 0.26),
        Paint()..color = const Color(0xFFB9E37E));

    // granero
    final bx = w * 0.7, by = h * 0.6, bw = w * 0.3, bh = h * 0.1;
    final red = Paint()
      ..color = const Color(0xFFE04B4B)
      ..strokeWidth = 2;
    c.drawRect(Rect.fromLTWH(bx - bw / 2, by - bh, bw, bh), red);
    c.drawPath(
        Path()
          ..moveTo(bx - bw / 2 - 6, by - bh)
          ..lineTo(bx - bw * 0.35, by - bh - h * 0.045)
          ..lineTo(bx + bw * 0.35, by - bh - h * 0.045)
          ..lineTo(bx + bw / 2 + 6, by - bh)
          ..close(),
        Paint()..color = const Color(0xFFB83232));
    c.drawRect(Rect.fromLTWH(bx - bw * 0.14, by - bh * 0.7, bw * 0.28, bh * 0.7),
        Paint()..color = Colors.white);
    c.drawLine(Offset(bx - bw * 0.14, by - bh * 0.7), Offset(bx + bw * 0.14, by), red);
    c.drawLine(Offset(bx + bw * 0.14, by - bh * 0.7), Offset(bx - bw * 0.14, by), red);

    c.drawOval(
        Rect.fromCenter(center: Offset(w * 0.2, h * 0.78), width: w * 1.5, height: h * 0.3),
        Paint()..color = const Color(0xFF8ED46B));
    c.drawOval(
        Rect.fromCenter(center: Offset(w * 0.8, h * 1.0), width: w * 1.6, height: h * 0.36),
        Paint()..color = const Color(0xFF6CC35C));

    // camino
    c.drawPath(
        Path()
          ..moveTo(w * 0.40, h)
          ..quadraticBezierTo(w * 0.5, h * 0.8, w * 0.64, h * 0.62)
          ..lineTo(w * 0.70, h * 0.62)
          ..quadraticBezierTo(w * 0.62, h * 0.82, w * 0.78, h)
          ..close(),
        Paint()..color = const Color(0xFFF3D9A4));

    // árboles con flores blancas
    void tree(double x, double y, double k) {
      c.drawRect(Rect.fromLTWH(x - 6 * k, y - 40 * k, 12 * k, 40 * k),
          Paint()..color = const Color(0xFF8B5A3C));
      final leaf = Paint()..color = const Color(0xFF9BD96A);
      c.drawCircle(Offset(x, y - 70 * k), 38 * k, leaf);
      c.drawCircle(Offset(x - 30 * k, y - 50 * k), 28 * k, leaf);
      c.drawCircle(Offset(x + 30 * k, y - 50 * k), 28 * k, leaf);
      final fl = Paint()..color = Colors.white;
      for (int i = 0; i < 7; i++) {
        c.drawCircle(
            Offset(x + (_r(i, 11) - 0.5) * 90 * k, y - 45 * k - _r(i, 12) * 50 * k),
            4 * k,
            fl);
      }
    }

    tree(w * 0.14, h * 0.62, 1.4);
    tree(w * 0.38, h * 0.56, 0.9);

    // ovejas
    final wool = Paint()..color = Colors.white;
    for (int i = 0; i < 2; i++) {
      final x = w * (0.45 + 0.22 * i);
      final y = h * (0.74 + 0.03 * i) + sin((t * 2 + i) * 2 * pi) * 1.5;
      c.drawCircle(Offset(x, y), 16, wool);
      c.drawCircle(Offset(x - 12, y + 2), 12, wool);
      c.drawCircle(Offset(x + 12, y + 2), 12, wool);
      c.drawCircle(Offset(x + 20, y - 4), 8, Paint()..color = const Color(0xFF55606E));
    }

    // valla y florecitas
    final fence = Paint()..color = Colors.white;
    for (double x = w * 0.58; x < w; x += 24) {
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, h * 0.9, 10, 46), const Radius.circular(3)),
          fence);
    }
    c.drawRect(Rect.fromLTWH(w * 0.58, h * 0.915, w * 0.42, 6), fence);
    c.drawRect(Rect.fromLTWH(w * 0.58, h * 0.945, w * 0.42, 6), fence);
    for (int i = 0; i < 10; i++) {
      final x = w * _r(i, 13);
      final y = h * (0.86 + 0.1 * _r(i, 14));
      c.drawCircle(Offset(x, y), 4, Paint()..color = Colors.white);
      c.drawCircle(Offset(x, y), 1.8, Paint()..color = const Color(0xFFFFD166));
    }
  }

  // ---------- 🦄 Nubes kawaii pastel ----------
  void _kawaiiCloud(Canvas c, Offset o, double k, Color col) {
    _cloud(c, o, k, Paint()..color = col);
    final cx = o.dx + 26 * k, cy = o.dy + 4 * k;
    final line = Paint()
      ..color = const Color(0xFF6B5B95)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * k
      ..strokeCap = StrokeCap.round;
    for (final d in [-1, 1]) {
      c.drawArc(Rect.fromCenter(center: Offset(cx + d * 13 * k, cy), width: 9 * k, height: 7 * k),
          0, pi, false, line);
      c.drawCircle(Offset(cx + d * 22 * k, cy + 8 * k), 5 * k,
          Paint()..color = const Color(0xFFFFA3C7).withAlpha(170));
    }
    c.drawArc(Rect.fromCenter(center: Offset(cx, cy + 6 * k), width: 8 * k, height: 6 * k),
        0, pi, false, line);
  }

  void _uni(Canvas c, Size s) {
    final w = s.width, h = s.height;
    for (int i = 0; i < 40; i++) {
      c.drawCircle(Offset(w * _r(i, 1), h * _r(i, 2)), 1.5 + 2 * _r(i, 3),
          Paint()..color = Colors.white.withAlpha(190));
    }
    for (int i = 0; i < 9; i++) {
      final tw = 0.5 + 0.5 * sin((t * 2 + _r(i, 4)) * 2 * pi);
      final base = i.isEven ? Colors.white : const Color(0xFFFFB6D5);
      c.drawPath(_sparkle(Offset(w * _r(i, 5), h * _r(i, 6)), 5 + 5 * _r(i, 7)),
          Paint()..color = base.withAlpha((120 + 135 * tw).round()));
    }
    for (int i = 0; i < 8; i++) {
      final x = w * (0.02 + 0.62 * ((i * 0.37) % 1.0)) + sin((t + _r(i, 8)) * 2 * pi) * 10;
      final y = h * (0.04 + 0.115 * i) + cos((t + _r(i, 9)) * 2 * pi) * 5;
      _kawaiiCloud(c, Offset(x, y), 0.8 + 0.4 * _r(i, 10),
          i % 3 == 1 ? const Color(0xFFFFC6DD) : Colors.white);
    }
  }

  // ---------- 🦁 Selva con río y montañas (entorno del león) ----------
  void _jungle(Canvas c, Size s) {
    final w = s.width, h = s.height;
    _clouds(c, s, 2, 210);
    _mountain(c, w * 0.30, h * 0.46, w * 0.7, h * 0.2, const Color(0xFF9AD6B0));
    _mountain(c, w * 0.72, h * 0.46, w * 0.8, h * 0.26, const Color(0xFF7CC59A));
    _mountain(c, w * 0.5, h * 0.5, w * 0.9, h * 0.16, const Color(0xFF4FA878));
    c.drawRect(Rect.fromLTWH(0, h * 0.48, w, h * 0.52), Paint()..color = const Color(0xFF58B36A));

    c.drawPath(
        Path()
          ..moveTo(w * 0.47, h * 0.48)
          ..quadraticBezierTo(w * 0.15, h * 0.62, w * 0.36, h * 0.76)
          ..quadraticBezierTo(w * 0.5, h * 0.9, w * 0.28, h)
          ..lineTo(w * 0.88, h)
          ..quadraticBezierTo(w * 0.62, h * 0.86, w * 0.72, h * 0.72)
          ..quadraticBezierTo(w * 0.84, h * 0.58, w * 0.53, h * 0.48)
          ..close(),
        Paint()..color = const Color(0xFF6EDCC8));
    final shine = Paint()
      ..color = Colors.white.withAlpha(150)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 6; i++) {
      final p = (_r(i, 3) + t * (1 + i % 2)) % 1.0;
      final y = h * (0.52 + 0.46 * p);
      final x = w * (0.42 + 0.2 * _r(i, 4)) + p * w * 0.05;
      c.drawLine(Offset(x, y), Offset(x + 18 + 20 * p, y), shine);
    }

    final rock = Paint()..color = const Color(0xFF5C6F8A);
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.2, h * 0.78), width: 80, height: 46), rock);
    c.drawOval(Rect.fromCenter(center: Offset(w * 0.7, h * 0.9), width: 100, height: 56), rock);

    void palm(double x, double y, double k, int seed) {
      final trunk = Paint()
        ..color = const Color(0xFF8B5E3C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9 * k
        ..strokeCap = StrokeCap.round;
      final top = Offset(x + 14 * k, y - 150 * k);
      c.drawPath(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x - 10 * k, y - 80 * k, top.dx, top.dy),
          trunk);
      for (int i = 0; i < 6; i++) {
        final ang = -pi * (0.1 + 0.16 * i) + sin((t + i * 0.1 + seed * 0.3) * 2 * pi) * 0.05;
        _leaf(c, top, 70 * k, ang,
            i.isEven ? const Color(0xFF2E9B5F) : const Color(0xFF3DB06E));
      }
    }

    palm(w * 0.82, h * 0.7, 1.0, 1);
    palm(w * 0.12, h * 0.6, 0.9, 2);
    palm(w * 0.93, h * 0.55, 0.7, 3);

    final dark = Paint()..color = const Color(0xFF2F8F52);
    c.drawCircle(Offset(w * 0.02, h * 0.1), 80, dark);
    c.drawCircle(Offset(w * 0.98, h * 0.08), 90, dark);

    for (int side = 0; side < 2; side++) {
      final b = Offset(side == 0 ? w * 0.08 : w * 0.92, h + 8);
      for (int i = 0; i < 4; i++) {
        final ang = -pi / 2 + (i - 1.5) * 0.4 + sin((t + i * 0.15 + side * 0.5) * 2 * pi) * 0.05;
        _leaf(c, b, 110.0 + 25 * (i % 2), ang,
            i.isEven ? const Color(0xFF3FA35F) : const Color(0xFF2E8B57));
      }
    }
    for (int i = 0; i < 6; i++) {
      final x = w * (0.04 + 0.16 * i);
      final y = h * (0.94 + 0.03 * sin(i * 2.1));
      c.drawCircle(Offset(x, y), 7,
          Paint()..color = i.isEven ? const Color(0xFFFF8A3D) : const Color(0xFFE8445A));
      c.drawCircle(Offset(x, y), 2.5, Paint()..color = const Color(0xFFFFE08A));
    }
  }

  // ---------- 🐊 Fondo marino ----------
  void _sea(Canvas c, Size s) {
    final w = s.width, h = s.height;
    const up = [Color(0xFF8AD3F7), Color(0xFF66BDF2), Color(0xFF47A2E6)];
    for (int i = 0; i < 3; i++) {
      c.drawPath(_wave(s, h * (0.05 + 0.09 * i), 9.0 + 3 * i, t * (1 + i % 2) + i * 0.3, 2.0),
          Paint()..color = up[i]);
    }
    c.drawPath(_wave(s, h * 0.40, 14, t + 0.6, 1.5), Paint()..color = const Color(0xFF3585D6));

    for (int i = 0; i < 7; i++) {
      final base = Offset(w * (0.05 + 0.15 * i), h * 0.9);
      final ang = -pi / 2 + (i.isEven ? -0.25 : 0.25) + sin((t + i * 0.2) * 2 * pi) * 0.1;
      _leaf(c, base, 120.0 + 60 * _r(i, 2), ang, const Color(0xFF2FA39F).withAlpha(210));
    }
    c.drawPath(_wave(s, h * 0.82, 12, t * 2 + 0.2, 2.0), Paint()..color = const Color(0xFF2A62C0));
    c.drawPath(_wave(s, h * 0.92, 10, t + 0.5, 2.5), Paint()..color = const Color(0xFF1F4FA0));

    for (int i = 0; i < 14; i++) {
      final p = (_r(i, 3) + t * (1 + i % 3)) % 1.0;
      final x = w * _r(i, 4) + sin((p + _r(i, 5)) * 2 * pi) * 8;
      final y = h * (1.05 - 1.1 * p);
      final r = 6 + 16 * _r(i, 6);
      c.drawCircle(Offset(x, y), r, Paint()..color = Colors.white.withAlpha(45));
      c.drawCircle(
          Offset(x, y),
          r,
          Paint()
            ..color = Colors.white.withAlpha(150)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
      c.drawCircle(Offset(x - r * 0.35, y - r * 0.35), r * 0.2,
          Paint()..color = Colors.white.withAlpha(200));
    }
  }

  // Sol que recorre el cielo de 8:00 a 16:00 y se pone hasta las 20:00 (detrás de colinas y olas)
  void _sun(Canvas c, Size s) {
    final now = DateTime.now();
    final hf = now.hour + now.minute / 60;
    double x, y, r;
    Color core, glow;
    if (scene == 0) {
      final u = ((hf - 8) / 8).clamp(0.0, 1.0).toDouble();
      x = s.width * (0.1 + 0.8 * u);
      y = s.height * (0.2 - 0.1 * sin(pi * u));
      r = 20;
      core = const Color(0xFFFFE066);
      glow = const Color(0xFFFFD43B);
    } else {
      final u = ((hf - 16) / 4).clamp(0.0, 1.0).toDouble();
      x = s.width * (0.25 + 0.5 * u);
      y = s.height * (0.42 + 0.16 * u);
      r = 30;
      core = const Color(0xFFFF9A3D);
      glow = const Color(0xFFFF6B3D);
    }
    final o = Offset(x, y);
    c.drawCircle(o, r * 2.6, Paint()..color = glow.withAlpha(40));
    c.drawCircle(o, r * 1.8, Paint()..color = glow.withAlpha(70));
    if (scene == 0) {
      final ray = Paint()
        ..color = core
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 12; i++) {
        final a = i * pi / 6 + t * 2 * pi;
        final dir = Offset(cos(a), sin(a));
        c.drawLine(o + dir * (r + 5), o + dir * (r + 13), ray);
      }
    }
    c.drawCircle(o, r, Paint()..color = core);
  }

  // ---------- fondos kawaii (tienda) ----------
  Paint _p(Color c) => Paint()..color = c;

  Paint _st(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round;

  void _gradBg(Canvas c, Size s, List<Color> cols) {
    final r = Offset.zero & s;
    c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols)
              .createShader(r));
  }

  void _kface(Canvas c, Offset o, double r) {
    final eye = _p(const Color(0xFF4A3B5C));
    c.drawCircle(o + Offset(-r * .32, -r * .05), r * .09 + .6, eye);
    c.drawCircle(o + Offset(r * .32, -r * .05), r * .09 + .6, eye);
    c.drawArc(Rect.fromCenter(center: o + Offset(0, r * .08), width: r * .26, height: r * .2), 0.2, pi - 0.4, false,
        _st(const Color(0xFF4A3B5C), max(1.0, r * .06)));
    final bl = _p(const Color(0x66FF8FB8));
    c.drawOval(Rect.fromCenter(center: o + Offset(-r * .55, r * .12), width: r * .3, height: r * .17), bl);
    c.drawOval(Rect.fromCenter(center: o + Offset(r * .55, r * .12), width: r * .3, height: r * .17), bl);
  }

  void _blob(Canvas c, Offset o, double r, Color col) {
    final p = _p(col);
    c.drawCircle(o, r, p);
    c.drawCircle(o + Offset(-r * .9, r * .25), r * .7, p);
    c.drawCircle(o + Offset(r * .9, r * .25), r * .7, p);
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTRB(o.dx - r * 1.6, o.dy + r * .2, o.dx + r * 1.6, o.dy + r * .95), Radius.circular(r * .4)),
        p);
  }

  void _hill(Canvas c, Size s, Color col, double yf, double amp, double ph) {
    final p = Path()..moveTo(0, s.height);
    for (double x = 0; x <= s.width; x += 6) {
      p.lineTo(x, s.height * yf + amp * sin(x / s.width * 2 * pi * 1.5 + ph));
    }
    p
      ..lineTo(s.width, s.height)
      ..close();
    c.drawPath(p, _p(col));
  }

  Path _heartP(Offset o, double r) => Path()
    ..moveTo(o.dx, o.dy + r * .9)
    ..cubicTo(o.dx - r * 1.6, o.dy - r * .2, o.dx - r * .7, o.dy - r * 1.2, o.dx, o.dy - r * .4)
    ..cubicTo(o.dx + r * .7, o.dy - r * 1.2, o.dx + r * 1.6, o.dy - r * .2, o.dx, o.dy + r * .9);

  Path _sparkP(Offset o, double r) => Path()
    ..moveTo(o.dx, o.dy - r)
    ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
    ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
    ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
    ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r);

  void _sparkles(Canvas c, Size s, Color col, int n) {
    for (int i = 0; i < n; i++) {
      final tw = 0.5 + 0.5 * sin((t + _r(i, 7)) * 2 * pi);
      c.drawPath(_sparkP(Offset(s.width * _r(i, 5), s.height * .8 * _r(i, 6)), 3 + 4 * tw),
          _p(col.withAlpha((120 + 135 * tw).round())));
    }
  }

  void _toucan(Canvas c, Offset tb) {
    c.drawLine(Offset(tb.dx - _w * .14, tb.dy + 18), Offset(tb.dx + _w * .16, tb.dy + 18), _st(const Color(0xFF8B5A3C), 5));
    c.drawOval(Rect.fromCenter(center: tb, width: 26, height: 34), _p(const Color(0xFF2B2B3A)));
    c.drawOval(Rect.fromCenter(center: tb.translate(0, 4), width: 14, height: 20), _p(Colors.white));
    c.drawCircle(tb.translate(-6, -16), 9, _p(const Color(0xFF2B2B3A)));
    c.drawPath(Path()..moveTo(tb.dx - 12, tb.dy - 20)..quadraticBezierTo(tb.dx - 40, tb.dy - 16, tb.dx - 38, tb.dy - 4)..quadraticBezierTo(tb.dx - 22, tb.dy - 8, tb.dx - 12, tb.dy - 12)..close(), _p(const Color(0xFFFF9F43)));
    c.drawCircle(tb.translate(-8, -18), 2.2, _p(Colors.white));
    c.drawCircle(tb.translate(-8, -18), 1, _p(const Color(0xFF3B2A3A)));
  }

  void _cow(Canvas c, Offset o, double ph) {
    final b = sin(ph) * 2;
    for (final dx in [-18.0, -8.0, 8.0, 18.0]) {
      c.drawRect(Rect.fromLTWH(o.dx + dx - 2, o.dy + 8, 4, 12 + (dx > 0 ? b : -b)), _p(const Color(0xFF5A4A5E)));
    }
    c.drawOval(Rect.fromCenter(center: o, width: 56, height: 32), _p(Colors.white));
    c.drawCircle(o.translate(-8, -3), 6, _p(const Color(0xFF3B2A3A)));
    c.drawCircle(o.translate(10, 4), 5, _p(const Color(0xFF3B2A3A)));
    final h = o.translate(32, -10 + b * .5);
    c.drawCircle(h, 14, _p(Colors.white));
    c.drawOval(Rect.fromCenter(center: h.translate(2, 7), width: 18, height: 11), _p(const Color(0xFFFFB6C8)));
    c.drawCircle(h.translate(-10, -10), 4, _p(const Color(0xFF3B2A3A)));
    c.drawLine(h.translate(-6, -12), h.translate(-8, -20), _st(const Color(0xFFF2D49B), 3));
    c.drawLine(h.translate(6, -12), h.translate(8, -20), _st(const Color(0xFFF2D49B), 3));
    _kface(c, h.translate(0, -2), 14);
  }

  void _pig(Canvas c, Offset o, double ph) {
    final b = sin(ph) * 2;
    for (final dx in [-12.0, 12.0]) {
      c.drawRect(Rect.fromLTWH(o.dx + dx - 2, o.dy + 8, 4, 10 + (dx > 0 ? b : -b)), _p(const Color(0xFFFF8FB8)));
    }
    c.drawOval(Rect.fromCenter(center: o, width: 44, height: 28), _p(const Color(0xFFFFB6D5)));
    c.drawCircle(o.translate(24, -4), 12, _p(const Color(0xFFFFB6D5)));
    c.drawOval(Rect.fromCenter(center: o.translate(32, 0), width: 9, height: 7), _p(const Color(0xFFFF8FB8)));
    c.drawPath(Path()..moveTo(o.dx + 17, o.dy - 12)..lineTo(o.dx + 19, o.dy - 20)..lineTo(o.dx + 25, o.dy - 13)..close(), _p(const Color(0xFFFF8FB8)));
    c.drawArc(Rect.fromCenter(center: o.translate(-24, -2), width: 10, height: 10), 0, 5, false, _st(const Color(0xFFFF8FB8), 2));
    _kface(c, o.translate(23, -6), 11);
  }

  void _chick(Canvas c, Offset o, double ph) {
    final b = sin(ph).abs() * 3;
    final q = o.translate(0, -b);
    c.drawLine(q.translate(-3, 8), q.translate(-3, 14 + b), _st(const Color(0xFFFF9F43), 2));
    c.drawLine(q.translate(3, 8), q.translate(3, 14 + b), _st(const Color(0xFFFF9F43), 2));
    c.drawCircle(q, 10, _p(const Color(0xFFFFE066)));
    c.drawPath(Path()..moveTo(q.dx + 8, q.dy - 1)..lineTo(q.dx + 15, q.dy + 2)..lineTo(q.dx + 8, q.dy + 5)..close(), _p(const Color(0xFFFF9F43)));
    c.drawCircle(q.translate(0, -10), 3, _p(const Color(0xFFE8445A)));
    c.drawCircle(q.translate(4, -3), 1.6, _p(const Color(0xFF3B2A3A)));
    c.drawOval(Rect.fromCenter(center: q.translate(-3, 3), width: 9, height: 6), _p(const Color(0xFFFFC93C)));
  }

  void _palm(Canvas c, Offset b, double hgt, double sw, Color trunk, Color leaf) {
    final top = Offset(b.dx + sw * .5 + hgt * .12, b.dy - hgt);
    c.drawPath(
        Path()
          ..moveTo(b.dx - 5, b.dy)
          ..quadraticBezierTo(b.dx + hgt * .05, b.dy - hgt * .5, top.dx - 3, top.dy)
          ..lineTo(top.dx + 3, top.dy)
          ..quadraticBezierTo(b.dx + hgt * .08 + 5, b.dy - hgt * .5, b.dx + 5, b.dy)
          ..close(),
        _p(trunk));
    for (int k = 0; k < 6; k++) {
      final an = -pi / 2 + (k - 2.5) * .55 + sw * .01;
      final e = top + Offset(cos(an) * hgt * .5, sin(an) * hgt * .35 + hgt * .18);
      c.drawPath(
          Path()
            ..moveTo(top.dx, top.dy)
            ..quadraticBezierTo((top.dx + e.dx) / 2, top.dy - hgt * .24, e.dx, e.dy)
            ..quadraticBezierTo((top.dx + e.dx) / 2, top.dy - hgt * .02, top.dx, top.dy),
          _p(leaf));
    }
    c.drawCircle(top.translate(-4, 4), 4.5, _p(const Color(0xFF8B5A3C)));
    c.drawCircle(top.translate(4, 4), 4.5, _p(const Color(0xFF8B5A3C)));
  }

  void _swan(Canvas c, Offset o, double ph) {
    final b = o.translate(0, sin(ph) * 1.5);
    c.drawPath(Path()..moveTo(b.dx - 32, b.dy - 4)..quadraticBezierTo(b.dx - 46, b.dy - 22, b.dx - 28, b.dy - 12)..close(), _p(Colors.white));
    c.drawOval(Rect.fromCenter(center: b, width: 64, height: 30), _p(Colors.white));
    c.drawOval(Rect.fromCenter(center: b.translate(-4, -2), width: 34, height: 18), _p(const Color(0xFFE6EEF8)));
    c.drawPath(Path()..moveTo(b.dx + 20, b.dy - 6)..cubicTo(b.dx + 38, b.dy - 20, b.dx + 14, b.dy - 36, b.dx + 30, b.dy - 50), _st(Colors.white, 9));
    final hd = b.translate(32, -52);
    c.drawCircle(hd, 8, _p(Colors.white));
    c.drawPath(Path()..moveTo(hd.dx + 6, hd.dy - 2)..lineTo(hd.dx + 17, hd.dy + 2)..lineTo(hd.dx + 6, hd.dy + 5)..close(), _p(const Color(0xFFFF9F43)));
    c.drawCircle(hd.translate(2, -2), 1.8, _p(const Color(0xFF3B2A3A)));
    c.drawCircle(hd.translate(-2, 3), 2.6, _p(const Color(0x55FF6F9F)));
  }

  void _duck(Canvas c, Offset o, double ph) {
    final b = o.translate(0, sin(ph) * 1.2);
    c.drawOval(Rect.fromCenter(center: b, width: 24, height: 14), _p(const Color(0xFFFFE066)));
    c.drawOval(Rect.fromCenter(center: b.translate(-2, 0), width: 12, height: 8), _p(const Color(0xFFFFC93C)));
    c.drawCircle(b.translate(9, -8), 6.5, _p(const Color(0xFFFFE066)));
    c.drawPath(Path()..moveTo(b.dx + 14, b.dy - 9)..lineTo(b.dx + 21, b.dy - 7)..lineTo(b.dx + 14, b.dy - 5)..close(), _p(const Color(0xFFFF9F43)));
    c.drawCircle(b.translate(10, -10), 1.4, _p(const Color(0xFF3B2A3A)));
  }

  void _crab(Canvas c, Offset o, double ph) {
    final lg = sin(ph) * 3;
    const red = Color(0xFFE8445A);
    for (final d in [-1.0, 1.0]) {
      for (int k = 0; k < 3; k++) {
        c.drawLine(o.translate(d * 10, 4.0 + k * 3), o.translate(d * (20.0 + k * 2), 8.0 + k * 4 + lg * (k.isEven ? 1 : -1)), _st(const Color(0xFFD9344B), 2));
      }
      c.drawLine(o.translate(d * 12, -2), o.translate(d * 20, -7), _st(red, 3));
      c.drawCircle(o.translate(d * 22, -9 + lg * d * .5), 6, _p(red));
      c.drawLine(o.translate(d * 5, -8), o.translate(d * 5, -14), _st(red, 2));
      c.drawCircle(o.translate(d * 5, -15), 3.2, _p(Colors.white));
      c.drawCircle(o.translate(d * 5, -15), 1.4, _p(const Color(0xFF3B2A3A)));
    }
    c.drawOval(Rect.fromCenter(center: o, width: 30, height: 20), _p(red));
    c.drawArc(Rect.fromCenter(center: o.translate(0, 2), width: 8, height: 5), 0.2, pi - 0.4, false, _st(const Color(0xFF7A1F30), 1.4));
  }

  void _flamingo(Canvas c, Offset o, double ph, double dir) {
    final sw = sin(ph) * 3;
    const pk = Color(0xFFFFA8C8);
    c.save();
    c.translate(o.dx, o.dy);
    c.scale(dir, 1);
    c.drawLine(const Offset(0, 0), const Offset(0, -44), _st(const Color(0xFFFF8FB8), 3));
    c.drawLine(const Offset(0, -30), const Offset(10, -26), _st(const Color(0xFFFF8FB8), 3));
    c.drawOval(Rect.fromCenter(center: const Offset(0, -56), width: 40, height: 26), _p(pk));
    c.drawOval(Rect.fromCenter(center: const Offset(-4, -56), width: 22, height: 14), _p(const Color(0xFFFF8FB8)));
    c.drawPath(Path()..moveTo(12, -60)..cubicTo(26 + sw, -76, 4 + sw, -88, 18 + sw, -100), _st(pk, 6));
    final hd = Offset(18 + sw, -102);
    c.drawCircle(hd, 7, _p(pk));
    c.drawPath(Path()..moveTo(hd.dx + 5, hd.dy - 1)..quadraticBezierTo(hd.dx + 15, hd.dy, hd.dx + 11, hd.dy + 8)..lineTo(hd.dx + 4, hd.dy + 4)..close(), _p(const Color(0xFF3B2A3A)));
    c.drawCircle(hd.translate(1, -2), 1.8, _p(Colors.white));
    c.restore();
  }

  void _fish(Canvas c, Offset o, Color col, double ph) {
    final tw = sin(ph) * 4;
    c.drawPath(Path()..moveTo(o.dx - 8, o.dy)..lineTo(o.dx - 17, o.dy - 6 + tw)..lineTo(o.dx - 17, o.dy + 6 + tw)..close(), _p(col));
    c.drawOval(Rect.fromCenter(center: o, width: 22, height: 14), _p(col));
    c.drawOval(Rect.fromCenter(center: o.translate(2, 3), width: 12, height: 6), _p(const Color(0x78FFFFFF)));
    c.drawCircle(o.translate(6, -2), 2.4, _p(Colors.white));
    c.drawCircle(o.translate(6.6, -2), 1.2, _p(const Color(0xFF3B2A3A)));
  }

  void _turtle(Canvas c, Offset o, double ph) {
    final fl = sin(ph) * 6;
    const gr = Color(0xFF8FD66E);
    c.drawOval(Rect.fromCenter(center: o.translate(12 + fl, 16), width: 24, height: 8), _p(gr));
    c.drawOval(Rect.fromCenter(center: o.translate(-12 - fl, 16), width: 24, height: 8), _p(gr));
    c.drawOval(Rect.fromCenter(center: o.translate(34, 0), width: 24, height: 20), _p(gr));
    c.drawCircle(o.translate(40, -3), 3, _p(Colors.white));
    c.drawCircle(o.translate(41, -3), 1.4, _p(const Color(0xFF3B2A3A)));
    c.drawArc(Rect.fromCenter(center: o.translate(36, 3), width: 8, height: 5), 0.2, pi - 0.4, false, _st(const Color(0xFF3B6B3A), 1.2));
    c.drawPath(Path()..addArc(Rect.fromCenter(center: o, width: 64, height: 58), pi, pi)..close(), _p(const Color(0xFF4FB06A)));
    for (final x in [-16.0, 0.0, 16.0]) {
      c.drawCircle(o.translate(x, -10), 6, _st(const Color(0xFF2E8049), 1.6));
    }
  }

  void _dolphin(Canvas c, Offset o, double ang) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(ang);
    const bl = Color(0xFF7FA8E0);
    c.drawPath(Path()..moveTo(-34, 4)..lineTo(-46, -6)..lineTo(-44, 8)..close(), _p(bl));
    c.drawPath(Path()..moveTo(-34, 4)..quadraticBezierTo(-10, -22, 30, -6)..lineTo(44, -8)..lineTo(32, 2)..quadraticBezierTo(0, 16, -34, 4)..close(), _p(bl));
    c.drawPath(Path()..moveTo(-24, 6)..quadraticBezierTo(0, 14, 28, 0)..quadraticBezierTo(0, 8, -24, 6)..close(), _p(const Color(0xFFD8E8FF)));
    c.drawPath(Path()..moveTo(-4, -14)..lineTo(-12, -26)..lineTo(6, -12)..close(), _p(bl));
    c.drawCircle(const Offset(24, -4), 2, _p(const Color(0xFF3B2A3A)));
    c.restore();
  }

  Path _star5(Offset o, double ro) {
    final sp = Path();
    for (int i = 0; i < 10; i++) {
      final r = i.isEven ? ro : ro * .45;
      final an = -pi / 2 + i * pi / 5;
      final q = Offset(o.dx + r * cos(an), o.dy + r * sin(an));
      i == 0 ? sp.moveTo(q.dx, q.dy) : sp.lineTo(q.dx, q.dy);
    }
    return sp..close();
  }

  double _w = 360;

  void _kawaii(Canvas c, Size s) {
    _w = s.width;
    final w = s.width, h = s.height;
    switch (scene) {
      case 4: // mundo de caramelo
        _gradBg(c, s, const [Color(0xFFFFD6EC), Color(0xFFD6F0FF), Color(0xFFD9FFEB)]);
        for (int i = 0; i < 4; i++) {
          final x = ((_r(i, 1) + t * (1 + i % 2)) % 1.0) * (w + 140) - 70;
          final y = h * (0.08 + 0.26 * _r(i, 3));
          final rr = 20 + 10 * _r(i, 4);
          _blob(c, Offset(x, y), rr, i.isEven ? const Color(0xFFFFB8DC) : const Color(0xFFBDE6FF));
          _kface(c, Offset(x, y + rr * .25), rr * .8);
        }
        const lc = [Color(0xFFFF7EB6), Color(0xFFFFD166), Color(0xFF7ED6FF), Color(0xFFB59CFF), Color(0xFF7DDFA8)];
        for (int i = 0; i < 5; i++) {
          final x = w * (0.1 + 0.2 * i) + 6 * sin(t * 2 * pi + i);
          final y = h * 0.52 + 6 * sin((t + i * .2) * 2 * pi);
          c.drawLine(Offset(x, y), Offset(x, h * 0.9), _st(Colors.white, 4));
          c.drawCircle(Offset(x, y), 17, _p(lc[i]));
          c.drawCircle(Offset(x, y), 11, _p(const Color(0x99FFFFFF)));
          c.drawCircle(Offset(x, y), 6, _p(lc[i]));
        }
        for (int i = 0; i < 24; i++) {
          final y = ((_r(i, 8) + t) % 1.0) * h;
          c.drawCircle(Offset(w * _r(i, 9) + 5 * sin(t * 2 * pi + i), y), 2.2, _p(lc[i % 5].withAlpha(190)));
        }
        _hill(c, s, const Color(0xFFBFF3DC), 0.86, 7, 0);
        _hill(c, s, const Color(0xFFFFC4E1), 0.92, 6, 2);
        break;
      case 5: // nubes de algodón
        _gradBg(c, s, const [Color(0xFF9BD8FF), Color(0xFFDDF3FF), Color(0xFFFFEFF8)]);
        const rb = [Color(0xFFFF8FA3), Color(0xFFFFC27A), Color(0xFFFFF29C), Color(0xFFA8E6A1), Color(0xFF9AD1FF), Color(0xFFC3A6FF)];
        for (int i = 0; i < rb.length; i++) {
          c.drawArc(Rect.fromCenter(center: Offset(w * .5, h * .8), width: w * .95 - i * 14, height: h * 1.0 - i * 14),
              pi, pi, false, _st(rb[i].withAlpha(210), 8));
        }
        for (int i = 0; i < 5; i++) {
          final x = ((_r(i, 1) + t * (1 + i % 2)) % 1.0) * (w + 160) - 80;
          final y = h * (0.1 + 0.55 * _r(i, 3));
          final rr = 22 + 12 * _r(i, 4);
          _blob(c, Offset(x, y), rr, Colors.white);
          _kface(c, Offset(x, y + rr * .25), rr * .8);
        }
        for (int i = 0; i < 8; i++) {
          final y = h - ((t + _r(i, 1)) % 1.0) * h * 1.1;
          c.drawPath(_heartP(Offset(w * _r(i, 2) + 8 * sin(t * 2 * pi + i), y), 5 + 3 * _r(i, 3)),
              _p(const Color(0xFFFF8FB8).withAlpha(190)));
        }
        _sparkles(c, s, Colors.white, 8);
        _hill(c, s, const Color(0xFFFFFFFF), 0.93, 5, 1);
        break;
      case 6: // galaxia kawaii
        _gradBg(c, s, const [Color(0xFF1B1048), Color(0xFF3F2A9E), Color(0xFF7A4FD0)]);
        for (int i = 0; i < 40; i++) {
          final tw = 0.5 + 0.5 * sin((t + _r(i, 1)) * 2 * pi);
          c.drawCircle(Offset(w * _r(i, 2), h * _r(i, 3)), 0.8 + 1.4 * _r(i, 4),
              _p(Colors.white.withAlpha((90 + 165 * tw).round())));
        }
        final pl = Offset(w * .78, h * .27);
        c.drawOval(Rect.fromCenter(center: pl, width: 112, height: 26), _st(const Color(0xFFFFE27A), 5));
        c.drawCircle(pl, 31, _p(const Color(0xFFFF9ACB)));
        c.drawCircle(pl.translate(-10, -12), 6, _p(const Color(0x44FFFFFF)));
        c.drawArc(Rect.fromCenter(center: pl, width: 112, height: 26), 0, pi, false, _st(const Color(0xFFFFE27A), 5));
        _kface(c, pl.translate(0, 4), 30);
        final mn = Offset(w * .2, h * .3 + 5 * sin(t * 2 * pi));
        c.drawCircle(mn, 23, _p(const Color(0xFFFFF3B0)));
        c.drawCircle(mn.translate(8, 8), 4, _p(const Color(0x33C9A93A)));
        _kface(c, mn.translate(0, 3), 22);
        c.drawCircle(Offset(w * .55, h * .13), 12, _p(const Color(0xFF7ED6FF)));
        c.drawCircle(Offset(w * .55 - 3, h * .13 - 2), 3, _p(const Color(0x66FFFFFF)));
        final u = (t * 2) % 1.0;
        if (u < 0.45) {
          final o = Offset(w * (0.9 - 0.8 * u / 0.45), h * (0.08 + 0.35 * u / 0.45));
          c.drawLine(o, o + const Offset(34, -14), _st(Colors.white.withAlpha(200), 2.2));
          c.drawPath(_sparkP(o, 5), _p(Colors.white));
        }
        _sparkles(c, s, const Color(0xFFFFE27A), 8);
        _hill(c, s, const Color(0xFF2B1B6B), 0.9, 6, 0.5);
        break;
      case 7: // fondo del mar
        _gradBg(c, s, const [Color(0xFF8FE9F7), Color(0xFF3FA0E6), Color(0xFF1B58B0)]);
        for (int i = 0; i < 3; i++) {
          c.drawPath(
              Path()
                ..moveTo(w * (0.15 + 0.3 * i), 0)
                ..lineTo(w * (0.25 + 0.3 * i), 0)
                ..lineTo(w * (0.4 + 0.3 * i), h * .8)
                ..lineTo(w * (0.1 + 0.3 * i), h * .8)
                ..close(),
              _p(const Color(0x14FFFFFF)));
        }
        for (int i = 0; i < 16; i++) {
          final y = h - ((t + _r(i, 1)) % 1.0) * h * 1.05;
          c.drawCircle(Offset(w * _r(i, 2) + 6 * sin(t * 2 * pi * 2 + i), y), 2 + 4 * _r(i, 3), _st(const Color(0xAAFFFFFF), 1.4));
        }
        const fc = [Color(0xFFFFA24C), Color(0xFFFF7EB6), Color(0xFFFFE066)];
        for (int i = 0; i < 3; i++) {
          final x = (((t * (1 + i % 2)) + _r(i, 1)) % 1.0) * (w + 90) - 45;
          final y = h * (0.2 + 0.18 * i) + 6 * sin((t + i * .3) * 2 * pi);
          final o = Offset(x, y);
          c.drawPath(Path()..moveTo(o.dx - 14, o.dy)..lineTo(o.dx - 28, o.dy - 9)..lineTo(o.dx - 28, o.dy + 9)..close(), _p(fc[i]));
          c.drawOval(Rect.fromCenter(center: o, width: 36, height: 26), _p(fc[i]));
          c.drawCircle(o.translate(8, -3), 3.4, _p(Colors.white));
          c.drawCircle(o.translate(9, -3), 1.8, _p(const Color(0xFF4A3B5C)));
          c.drawArc(Rect.fromCenter(center: o.translate(10, 4), width: 8, height: 5), 0.2, pi - 0.4, false, _st(const Color(0xFF4A3B5C), 1.2));
        }
        final jf = Offset(w * .78, h * .5 + 10 * sin(t * 2 * pi));
        for (int k = -2; k <= 2; k++) {
          c.drawPath(
              Path()
                ..moveTo(jf.dx + k * 6, jf.dy + 10)
                ..quadraticBezierTo(jf.dx + k * 6 + 5 * sin(t * 4 * pi + k), jf.dy + 24, jf.dx + k * 6, jf.dy + 36),
              _st(const Color(0xFFFFB6D5), 2.4));
        }
        c.drawArc(Rect.fromCenter(center: jf, width: 46, height: 40), pi, pi, true, _p(const Color(0xFFFFB6D5)));
        _kface(c, jf.translate(0, -2), 26);
        for (int i = 0; i < 5; i++) {
          final x = w * (0.08 + 0.2 * i);
          final p = Path()..moveTo(x, h);
          for (int k = 1; k <= 6; k++) {
            p.lineTo(x + 6 * sin(t * 2 * pi + i + k), h - k * 12);
          }
          c.drawPath(p, _st(const Color(0xFF4FD08E), 5));
        }
        _hill(c, s, const Color(0xFFF6E1A8), 0.94, 4, 0);
        break;
      case 8: // bosque de setas
        _gradBg(c, s, const [Color(0xFFE3F8D0), Color(0xFFB4EAA4), Color(0xFF8ED38A)]);
        _hill(c, s, const Color(0xFFA6E39C), 0.72, 10, 0);
        const cap = [Color(0xFFFF6B8B), Color(0xFFFFB04C), Color(0xFF8E7BFF)];
        for (int i = 0; i < 3; i++) {
          final x = w * (0.2 + 0.3 * i);
          final y = h * (0.82 + 0.03 * (i % 2));
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 10, y - 30, 20, 32), const Radius.circular(8)), _p(const Color(0xFFFFF4E0)));
          c.drawArc(Rect.fromCenter(center: Offset(x, y - 28), width: 62, height: 50), pi, pi, true, _p(cap[i]));
          for (final d in const [Offset(-16, -40), Offset(4, -48), Offset(18, -38)]) {
            c.drawCircle(Offset(x + d.dx, y + d.dy), 4.5, _p(Colors.white));
          }
          _kface(c, Offset(x, y - 14), 11);
        }
        for (int i = 0; i < 14; i++) {
          final a = (t + _r(i, 2)) * 2 * pi;
          final o = Offset(w * _r(i, 1) + 12 * sin(a), h * (0.2 + 0.5 * _r(i, 3)) + 8 * cos(a));
          final g = 0.5 + 0.5 * sin(a * 2);
          c.drawCircle(o, 9, _p(const Color(0xFFFFF29C).withAlpha((40 * g).round() + 20)));
          c.drawCircle(o, 2.4, _p(const Color(0xFFFFE066)));
        }
        for (int i = 0; i < 6; i++) {
          final o = Offset(w * (0.08 + 0.17 * i), h * .93);
          for (int k = 0; k < 5; k++) {
            c.drawCircle(o + Offset(4 * cos(k * 1.2566), 4 * sin(k * 1.2566)), 2.6, _p(const Color(0xFFFFB6D5)));
          }
          c.drawCircle(o, 2, _p(const Color(0xFFFFE066)));
        }
        break;
      case 9: // pastelería
        _gradBg(c, s, const [Color(0xFFFFF1DC), Color(0xFFFFD3E2)]);
        const fl = [Color(0xFFFF8FB8), Color(0xFFFFD166), Color(0xFF7ED6FF), Color(0xFFB59CFF), Color(0xFF7DDFA8)];
        c.drawPath(Path()..moveTo(0, 8)..quadraticBezierTo(w / 2, 34, w, 8), _st(const Color(0xFFB07A3C), 1.6));
        for (int i = 0; i < 8; i++) {
          final x = w * (0.06 + 0.125 * i);
          final y = 8 + 26 * (1 - pow(2 * (x / w) - 1, 2).toDouble());
          c.drawPath(Path()..moveTo(x - 8, y)..lineTo(x + 8, y)..lineTo(x, y + 16)..close(), _p(fl[i % 5]));
        }
        for (int i = 0; i < 3; i++) {
          final o = Offset(w * (0.2 + 0.3 * i), h * (0.34 + 0.12 * (i % 2)) + 6 * sin((t + i * .3) * 2 * pi));
          c.drawCircle(o, 24, _p(const Color(0xFFD9A066)));
          c.drawCircle(o, 21, _p(fl[(i * 2) % 5]));
          for (int k = 0; k < 8; k++) {
            c.drawLine(o + Offset(13 * cos(k * 0.785), 13 * sin(k * 0.785)), o + Offset(17 * cos(k * 0.785 + .3), 17 * sin(k * 0.785 + .3)), _st(Colors.white, 2));
          }
          c.drawCircle(o, 6, _p(const Color(0xFFFFF1DC)));
          _kface(c, o.translate(0, 26), 12);
        }
        for (int i = 0; i < 2; i++) {
          final o = Offset(w * (0.35 + 0.35 * i), h * (0.66 + 0.04 * i));
          c.drawPath(Path()..moveTo(o.dx - 14, o.dy)..lineTo(o.dx + 14, o.dy)..lineTo(o.dx + 10, o.dy + 20)..lineTo(o.dx - 10, o.dy + 20)..close(), _p(fl[(i + 2) % 5]));
          _blob(c, o.translate(0, -8), 12, const Color(0xFFFFFFFF));
          c.drawCircle(o.translate(0, -26), 4, _p(const Color(0xFFE8445A)));
          _kface(c, o.translate(0, -6), 14);
        }
        for (int i = 0; i < 24; i++) {
          final y = ((_r(i, 8) + t) % 1.0) * h;
          c.drawLine(Offset(w * _r(i, 9), y), Offset(w * _r(i, 9) + 5, y + 3), _st(fl[i % 5], 3));
        }
        _hill(c, s, const Color(0xFFFFE4C2), 0.93, 5, 0);
        break;
      case 11: // selva tropical
        _gradBg(c, s, const [Color(0xFFBDF2D0), Color(0xFF7ED9A0), Color(0xFF2FA866)]);
        c.drawCircle(Offset(w * .8, h * .1), 38, _p(const Color(0x44FFF29C)));
        c.drawCircle(Offset(w * .8, h * .1), 22, _p(const Color(0x99FFF29C)));
        for (int i = 0; i < 7; i++) {
          _leaf(c, Offset(w * (i / 6.0), h * .66), 150 + 40 * _r(i, 1),
              -pi / 2 + (i - 3) * .32 + .07 * sin((t * 5 + _r(i, 2)) * 2 * pi),
              i.isEven ? const Color(0xFF3DBB74) : const Color(0xFF58CF87));
        }
        for (int i = 0; i < 5; i++) {
          final x = w * (0.1 + 0.2 * i);
          final len = h * (0.16 + 0.12 * _r(i, 3));
          final sw = 9 * sin((t * 6 + i * .17) * 2 * pi);
          final end = Offset(x + sw, len);
          c.drawPath(Path()..moveTo(x, 0)..quadraticBezierTo(x + sw * .2, len * .5, end.dx, end.dy), _st(const Color(0xFF1F8A4D), 3.2));
          _leaf(c, end, 22, 0.9 + sw * .02, const Color(0xFF2FA866));
          _leaf(c, end, 22, 2.2 + sw * .02, const Color(0xFF58CF87));
        }
        final ang = 0.5 * sin(t * 6 * 2 * pi);
        final anc = Offset(w * .5, 0);
        final mk = anc + Offset(h * .3 * sin(ang), h * .3 * cos(ang));
        c.drawLine(anc, mk, _st(const Color(0xFF1F8A4D), 3.2));
        c.drawCircle(mk.translate(0, 20), 15, _p(const Color(0xFF9B6A3F)));
        c.drawCircle(mk.translate(-15, -2), 7, _p(const Color(0xFF9B6A3F)));
        c.drawCircle(mk.translate(15, -2), 7, _p(const Color(0xFF9B6A3F)));
        c.drawCircle(mk.translate(-15, -2), 4, _p(const Color(0xFFFFD0A6)));
        c.drawCircle(mk.translate(15, -2), 4, _p(const Color(0xFFFFD0A6)));
        c.drawCircle(mk, 15, _p(const Color(0xFFB67C4C)));
        c.drawOval(Rect.fromCenter(center: mk.translate(0, 5), width: 20, height: 14), _p(const Color(0xFFFFD0A6)));
        _kface(c, mk.translate(0, -1), 15);
        const pc = [Color(0xFFFF5D6C), Color(0xFF4FA3FF), Color(0xFFFFC93C)];
        for (int i = 0; i < 3; i++) {
          final px = ((_r(i, 11) + t * 2) % 1.0) * (w + 120) - 60;
          final py = h * (0.1 + 0.28 * _r(i, 12)) + 10 * sin((t * 10 + i * .3) * 2 * pi);
          final wg = sin((t * 30 + i * .2) * 2 * pi);
          c.drawOval(Rect.fromCenter(center: Offset(px, py), width: 30, height: 16), _p(pc[i]));
          c.drawCircle(Offset(px + 14, py - 4), 7, _p(pc[i]));
          c.drawPath(Path()..moveTo(px + 20, py - 5)..lineTo(px + 27, py - 2)..lineTo(px + 20, py + 1)..close(), _p(const Color(0xFFFF9F43)));
          c.drawCircle(Offset(px + 15, py - 6), 1.8, _p(const Color(0xFF3B2A3A)));
          c.drawPath(Path()..moveTo(px - 4, py - 2)..quadraticBezierTo(px - 10, py - 22 * wg, px + 8, py - 6)..close(), _p(const Color(0xCCFFFFFF)));
          c.drawPath(Path()..moveTo(px - 15, py)..lineTo(px - 28, py + 4)..lineTo(px - 14, py + 6)..close(), _p(pc[(i + 1) % 3]));
        }
        _hill(c, s, const Color(0xFF1F8A4D), 0.9, 8, 0);
        for (int i = 0; i < 5; i++) {
          final o = Offset(w * (0.1 + 0.2 * i), h * .93 + 3 * sin((t * 6 + i) * 2 * pi));
          for (int k = 0; k < 5; k++) {
            c.drawCircle(o + Offset(7 * cos(k * 1.2566), 7 * sin(k * 1.2566)), 5,
                _p(i.isEven ? const Color(0xFFFF6FA0) : const Color(0xFFFFB04C)));
          }
          c.drawCircle(o, 4, _p(const Color(0xFFFFF29C)));
        }
        for (int i = 0; i < 16; i++) {
          final a2 = (t * 3 + _r(i, 1)) * 2 * pi;
          c.drawCircle(Offset(w * _r(i, 2) + 10 * sin(a2), h * (0.2 + 0.6 * _r(i, 3)) + 8 * cos(a2)), 2.2,
              _p(const Color(0xFFFFF29C).withAlpha(210)));
        }
        break;
      case 12: // cascada de la selva
        _gradBg(c, s, const [Color(0xFFA6E9FF), Color(0xFFD5FFE3), Color(0xFF8EE0A8)]);
        const rbw = [Color(0xFFFF6B8B), Color(0xFFFFB04C), Color(0xFFFFE066), Color(0xFF7DDFA8), Color(0xFF7ED6FF), Color(0xFFB59CFF)];
        for (int i = 0; i < 6; i++) {
          c.drawArc(Rect.fromCenter(center: Offset(w * .5, h * .5), width: w * (1.0 - i * .07), height: h * .8 * (1 - i * .07)),
              pi, pi, false, _st(rbw[i].withAlpha(150), 7));
        }
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * .34, h * .24, w * .32, h * .66), const Radius.circular(8)), _p(const Color(0xFF8ADBFF)));
        for (int i = 0; i < 16; i++) {
          final x = w * (.36 + .28 * _r(i, 1));
          final y = h * .24 + ((_r(i, 2) + t * 5) % 1.0) * h * .6;
          c.drawLine(Offset(x, y), Offset(x, y + 26), _st(const Color(0xCCFFFFFF), 3));
        }
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-w * .15, h * .18, w * .52, h * .74), const Radius.circular(34)), _p(const Color(0xFF6DBF86)));
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * .63, h * .18, w * .52, h * .74), const Radius.circular(34)), _p(const Color(0xFF6DBF86)));
        _leaf(c, Offset(0, h * .3), 120, 0.3 + .08 * sin(t * 5 * 2 * pi), const Color(0xFF3DBB74));
        _leaf(c, Offset(w, h * .3), 120, pi - 0.3 - .08 * sin(t * 5 * 2 * pi), const Color(0xFF3DBB74));
        c.drawOval(Rect.fromLTWH(w * .08, h * .83, w * .84, h * .15), _p(const Color(0xFF5CC8F5)));
        for (int k = 0; k < 3; k++) {
          final q = (t * 3 + k / 3) % 1.0;
          c.drawOval(Rect.fromCenter(center: Offset(w * .5, h * .88), width: w * .6 * q, height: h * .07 * q),
              _st(Colors.white.withAlpha((200 * (1 - q)).round()), 2));
        }
        for (final px in [0.22, 0.5, 0.78]) {
          c.drawOval(Rect.fromCenter(center: Offset(w * px, h * .91), width: 46, height: 14), _p(const Color(0xFF3FB36A)));
        }
        c.drawCircle(Offset(w * .22, h * .905), 5, _p(const Color(0xFFFF8FB8)));
        final hop = sin(t * 20 * pi).abs();
        final fg = Offset(w * .5, h * .9 - 22 * hop);
        c.drawOval(Rect.fromCenter(center: fg, width: 26, height: 20), _p(const Color(0xFF58CF5E)));
        for (final d in [-1, 1]) {
          c.drawCircle(fg.translate(d * 8.0, -10), 6, _p(const Color(0xFF58CF5E)));
          c.drawCircle(fg.translate(d * 8.0, -10), 3.4, _p(Colors.white));
          c.drawCircle(fg.translate(d * 8.0, -10), 1.6, _p(const Color(0xFF3B2A3A)));
        }
        c.drawArc(Rect.fromCenter(center: fg.translate(0, -1), width: 12, height: 8), 0.2, pi - 0.4, false, _st(const Color(0xFF2F7D4F), 1.6));
        final tby = h * .56 + 2 * sin(t * 20 * 2 * pi);
        _toucan(c, Offset(w * .84, tby));
        c.save();
        c.translate(w, 0);
        c.scale(-1, 1);
        _toucan(c, Offset(w * .84, tby));
        c.restore();
        _hill(c, s, const Color(0xFF3FA34D), 0.97, 4, 1);
        break;
      case 13: // pradera florida
        _gradBg(c, s, const [Color(0xFF8ED8FF), Color(0xFFD9F4FF), Color(0xFFD8F5B4)]);
        final sc = Offset(w * .5, h * .12);
        for (int k = 0; k < 12; k++) {
          final an = k * pi / 6 + t * 2 * pi;
          c.drawLine(sc + Offset(cos(an) * 34, sin(an) * 34), sc + Offset(cos(an) * 48, sin(an) * 48), _st(const Color(0xFFFFD84D), 4));
        }
        c.drawCircle(sc, 28, _p(const Color(0xFFFFE066)));
        _kface(c, sc, 28);
        _clouds(c, s, 3, 230);
        _hill(c, s, const Color(0xFFA9E57A), 0.68, 14, 0.5);
        _hill(c, s, const Color(0xFF8FD86A), 0.78, 12, 2.2);
        const fcl = [Color(0xFFFF6B8B), Color(0xFFFFD84D), Color(0xFFFFFFFF), Color(0xFFB59CFF), Color(0xFFFF9F5A)];
        for (int i = 0; i < 16; i++) {
          final fx = w * (0.03 + 0.065 * i) + 8 * _r(i, 3);
          final fy = h * (0.8 + 0.14 * _r(i, 4));
          final sw = 5 * sin((t * 6 + _r(i, 5)) * 2 * pi);
          final top = Offset(fx + sw, fy - 22 - 8 * _r(i, 6));
          c.drawLine(Offset(fx, fy), top, _st(const Color(0xFF3FA34D), 2.4));
          for (int k = 0; k < 5; k++) {
            c.drawCircle(top + Offset(5.2 * cos(k * 1.2566), 5.2 * sin(k * 1.2566)), 4, _p(fcl[i % 5]));
          }
          c.drawCircle(top, 3.2, _p(const Color(0xFFFFE066)));
        }
        const bc = [Color(0xFFFF8FB8), Color(0xFFB59CFF), Color(0xFFFFB04C), Color(0xFF7ED6FF)];
        for (int i = 0; i < 4; i++) {
          final bx = ((_r(i, 21) + t * (1 + i % 2)) % 1.0) * (w + 80) - 40;
          final by = h * (0.3 + 0.35 * _r(i, 22)) + 18 * sin((t * 8 + i) * 2 * pi);
          final wg = 0.4 + 0.6 * sin((t * 60 + i * .3) * 2 * pi).abs();
          c.drawOval(Rect.fromCenter(center: Offset(bx - 6 * wg, by - 3), width: 12 * wg, height: 12), _p(bc[i]));
          c.drawOval(Rect.fromCenter(center: Offset(bx + 6 * wg, by - 3), width: 12 * wg, height: 12), _p(bc[i]));
          c.drawOval(Rect.fromCenter(center: Offset(bx - 4 * wg, by + 4), width: 8 * wg, height: 8), _p(bc[i].withAlpha(200)));
          c.drawOval(Rect.fromCenter(center: Offset(bx + 4 * wg, by + 4), width: 8 * wg, height: 8), _p(bc[i].withAlpha(200)));
          c.drawLine(Offset(bx, by - 6), Offset(bx, by + 7), _st(const Color(0xFF4A3B5C), 2));
        }
        final hp = sin(t * 15 * 2 * pi).abs();
        final bn = Offset(((t * 2) % 1.0) * (w + 80) - 40, h * .84 - 22 * hp);
        c.drawOval(Rect.fromCenter(center: bn.translate(-8, 6), width: 26, height: 18), _p(Colors.white));
        c.drawCircle(bn.translate(-20, 7), 4, _p(Colors.white));
        c.drawCircle(bn.translate(8, -2), 10, _p(Colors.white));
        for (final d in [4.0, 11.0]) {
          c.drawOval(Rect.fromCenter(center: bn.translate(d, -16), width: 5, height: 16), _p(Colors.white));
          c.drawOval(Rect.fromCenter(center: bn.translate(d, -16), width: 2.4, height: 11), _p(const Color(0xFFFFB6D5)));
        }
        _kface(c, bn.translate(8, -1), 10);
        break;
      case 14: // pradera de globos
        _gradBg(c, s, const [Color(0xFFFFC6E0), Color(0xFFFFE3C2), Color(0xFFFFF6D6)]);
        _sparkles(c, s, Colors.white, 10);
        const bl = [Color(0xFFFF7EB6), Color(0xFF7ED6FF), Color(0xFFFFD166), Color(0xFFB59CFF)];
        for (int i = 0; i < 4; i++) {
          final x = w * (0.15 + 0.23 * i) + 14 * sin((t * 4 + i * .25) * 2 * pi);
          final y = h * (0.14 + 0.2 * _r(i, 31)) + 12 * sin((t * 5 + i * .4) * 2 * pi);
          final r = 22 + 6 * _r(i, 32);
          c.drawLine(Offset(x - r * .6, y + r * 1.1), Offset(x - 7, y + r * 1.9), _st(const Color(0xFF8B5A3C), 1.2));
          c.drawLine(Offset(x + r * .6, y + r * 1.1), Offset(x + 7, y + r * 1.9), _st(const Color(0xFF8B5A3C), 1.2));
          c.drawRect(Rect.fromLTWH(x - 7, y + r * 1.9, 14, 10), _p(const Color(0xFFC98B4E)));
          c.drawPath(Path()..moveTo(x - r * .6, y + r * 1.1)..lineTo(x + r * .6, y + r * 1.1)..lineTo(x, y + r * .4)..close(), _p(bl[i]));
          c.drawCircle(Offset(x, y), r, _p(bl[i]));
          c.drawOval(Rect.fromCenter(center: Offset(x, y), width: r * 1.0, height: r * 2), _p(const Color(0x78FFFFFF)));
          _kface(c, Offset(x, y + r * .15), r * .9);
        }
        _hill(c, s, const Color(0xFFBDEB8A), 0.74, 12, 1.0);
        _hill(c, s, const Color(0xFF9EDC72), 0.84, 10, 3.0);
        for (int i = 0; i < 14; i++) {
          final fx = w * (0.03 + 0.07 * i);
          final fy = h * (0.84 + 0.12 * _r(i, 4));
          final sw = 4 * sin((t * 6 + _r(i, 5)) * 2 * pi);
          final top = Offset(fx + sw, fy - 16);
          c.drawLine(Offset(fx, fy), top, _st(const Color(0xFF3FA34D), 2));
          for (int k = 0; k < 8; k++) {
            c.drawCircle(top + Offset(4.6 * cos(k * .785), 4.6 * sin(k * .785)), 2.6, _p(Colors.white));
          }
          c.drawCircle(top, 3, _p(const Color(0xFFFFD84D)));
        }
        for (int i = 0; i < 3; i++) {
          final a3 = (t * 5 + i / 3) * 2 * pi;
          final o = Offset(w * (0.2 + 0.3 * i) + 40 * sin(a3), h * .62 + 18 * sin(a3 * 2));
          c.drawOval(Rect.fromCenter(center: o, width: 14, height: 10), _p(const Color(0xFFFFD84D)));
          c.drawLine(o.translate(-2, -4), o.translate(-2, 4), _st(const Color(0xFF4A3B5C), 2));
          c.drawLine(o.translate(2, -4), o.translate(2, 4), _st(const Color(0xFF4A3B5C), 2));
          final wf = sin(t * 2 * pi * 60).abs();
          c.drawOval(Rect.fromCenter(center: o.translate(-1, -8), width: 8, height: 6 + 4 * wf), _p(const Color(0xCCFFFFFF)));
        }
        final lx = w * .5 + w * .3 * sin(t * 4 * 2 * pi);
        c.drawCircle(Offset(lx, h * .96), 6, _p(const Color(0xFFE8445A)));
        c.drawCircle(Offset(lx, h * .96 - 5), 3, _p(const Color(0xFF2B2B3A)));
        c.drawLine(Offset(lx, h * .96 - 6), Offset(lx, h * .96 + 6), _st(const Color(0xFF2B2B3A), 1));
        break;
      case 15: // granja feliz
        {
          _gradBg(c, s, const [Color(0xFF9FDCFF), Color(0xFFD8F3FF), Color(0xFFCDEFA0)]);
          final sn = Offset(w * .14, h * .12);
          for (int k = 0; k < 12; k++) {
            final an = k * pi / 6 + t * 2 * pi;
            c.drawLine(sn + Offset(cos(an) * 30, sin(an) * 30), sn + Offset(cos(an) * 42, sin(an) * 42), _st(const Color(0xFFFFD84D), 4));
          }
          c.drawCircle(sn, 25, _p(const Color(0xFFFFE066)));
          _kface(c, sn, 25);
          _clouds(c, s, 3, 230);
          _hill(c, s, const Color(0xFFB6E27A), 0.62, 12, 0.8);
          final mx = w * .8, my = h * .46;
          c.drawPath(Path()..moveTo(mx - 11, my + 70)..lineTo(mx - 5, my)..lineTo(mx + 5, my)..lineTo(mx + 11, my + 70)..close(), _p(const Color(0xFFE9D3B0)));
          for (int k = 0; k < 4; k++) {
            final an = k * pi / 2 + t * 2 * pi * 3;
            c.drawLine(Offset(mx, my), Offset(mx + cos(an) * 46, my + sin(an) * 46), _st(Colors.white, 8));
          }
          c.drawCircle(Offset(mx, my), 6, _p(const Color(0xFF8B5A3C)));
          final bx = w * .06, by = h * .56;
          c.drawRect(Rect.fromLTWH(bx, by, 92, 64), _p(const Color(0xFFE8445A)));
          c.drawPath(Path()..moveTo(bx - 8, by)..lineTo(bx + 46, by - 38)..lineTo(bx + 100, by)..close(), _p(const Color(0xFFB82E44)));
          c.drawRect(Rect.fromLTWH(bx + 31, by + 22, 30, 42), _p(Colors.white));
          c.drawLine(Offset(bx + 31, by + 22), Offset(bx + 61, by + 64), _st(const Color(0xFFE8445A), 3));
          c.drawLine(Offset(bx + 61, by + 22), Offset(bx + 31, by + 64), _st(const Color(0xFFE8445A), 3));
          _hill(c, s, const Color(0xFF8FD86A), 0.8, 10, 2.0);
          for (int i = 0; i < 12; i++) {
            c.drawRect(Rect.fromLTWH(w * i / 11 - 3, h * .87, 6, 24), _p(Colors.white));
          }
          c.drawRect(Rect.fromLTWH(0, h * .89, w, 4), _p(Colors.white));
          c.drawRect(Rect.fromLTWH(0, h * .94, w, 4), _p(Colors.white));
          final ph = t * 2 * pi * 30;
          _cow(c, Offset((t % 1.0) * (w + 160) - 80, h * .8), ph);
          _pig(c, Offset(((t + .35) % 1.0) * (w + 160) - 80, h * .84), ph);
          _chick(c, Offset(((t * 2 + .7) % 1.0) * (w + 100) - 50, h * .9), ph * 1.3);
        }
        break;
      case 16: // universo
        {
          _gradBg(c, s, const [Color(0xFF0B0B2E), Color(0xFF2A1250), Color(0xFF5B2A86)]);
          c.drawCircle(Offset(w * .3, h * .3), 120, _p(const Color(0x33FF5CC8)));
          c.drawCircle(Offset(w * .75, h * .62), 130, _p(const Color(0x3355C8FF)));
          for (int i = 0; i < 60; i++) {
            final tw = 0.6 + 0.4 * sin((t * 8 + _r(i, 4)) * 2 * pi);
            c.drawCircle(Offset(w * _r(i, 1), h * _r(i, 2)), (0.8 + 1.6 * _r(i, 3)) * tw, _p(Colors.white));
          }
          final pr = Offset(w * .8, h * .2);
          c.drawCircle(pr, 34, _p(const Color(0xFFFF9F5A)));
          c.save();
          c.translate(pr.dx, pr.dy);
          c.rotate(-0.4);
          c.drawOval(Rect.fromCenter(center: Offset.zero, width: 110, height: 26), _st(const Color(0xCCFFE3A8), 5));
          c.restore();
          _kface(c, pr, 34);
          c.drawCircle(Offset(pr.dx + 62 * cos(t * 6 * pi), pr.dy + 20 * sin(t * 6 * pi)), 6, _p(const Color(0xFFC8D0DC)));
          final bp = Offset(w * .12, h * .68);
          c.drawCircle(bp, 24, _p(const Color(0xFF4FA3FF)));
          c.drawCircle(bp.translate(-8, 10), 5, _p(const Color(0x4400205A)));
          _kface(c, bp, 24);
          final sp = (t * 4) % 1.0;
          if (sp < .4) {
            final q = sp / .4;
            final p0 = Offset(w * (1.1 - q * 1.2), h * (0.05 + q * .4));
            c.drawLine(p0, p0 + const Offset(50, -20), _st(const Color(0xB4FFFFFF), 2));
            c.drawCircle(p0, 2.6, _p(Colors.white));
          }
          final ao = Offset(w * .2, h * .28 + 8 * sin(t * 6 * 2 * pi));
          c.drawOval(Rect.fromCenter(center: ao.translate(0, 24), width: 24, height: 28), _p(Colors.white));
          c.drawLine(ao.translate(-10, 20), ao.translate(-20, 30), _st(Colors.white, 6));
          c.drawLine(ao.translate(10, 20), ao.translate(20, 30), _st(Colors.white, 6));
          c.drawCircle(ao, 15, _p(Colors.white));
          c.drawOval(Rect.fromCenter(center: ao.translate(0, 1), width: 22, height: 18), _p(const Color(0xFF2B2B6A)));
          c.drawCircle(ao.translate(-4, -2), 2.5, _p(const Color(0x88FFFFFF)));
          final pg = (t * 2) % 1.0;
          c.save();
          c.translate(pg * (w + 160) - 80, h * .75 - pg * h * .45);
          c.rotate(-0.7);
          c.drawPath(Path()..moveTo(-8, 26)..lineTo(0, 40 + 6 * sin(t * 2 * pi * 80))..lineTo(8, 26)..close(), _p(const Color(0xFFFF9F43)));
          c.drawPath(Path()..moveTo(-13, 14)..lineTo(-22, 30)..lineTo(-10, 26)..close(), _p(const Color(0xFFE8445A)));
          c.drawPath(Path()..moveTo(13, 14)..lineTo(22, 30)..lineTo(10, 26)..close(), _p(const Color(0xFFE8445A)));
          c.drawOval(Rect.fromCenter(center: Offset.zero, width: 26, height: 56), _p(Colors.white));
          c.drawPath(Path()..moveTo(-13, -6)..quadraticBezierTo(0, -42, 13, -6)..close(), _p(const Color(0xFFE8445A)));
          c.drawCircle(const Offset(0, 4), 6, _p(const Color(0xFF4FA3FF)));
          c.drawCircle(const Offset(-2, 2), 2, _p(const Color(0xAAFFFFFF)));
          c.restore();
        }
        break;
      case 17: // desierto
        {
          _gradBg(c, s, const [Color(0xFFFFB27A), Color(0xFFFFD9A0), Color(0xFFFFF1C9)]);
          final ds = Offset(w * .5, h * .3);
          for (int k = 0; k < 16; k++) {
            final an = k * pi / 8 + t * 2 * pi;
            c.drawLine(ds + Offset(cos(an) * 56, sin(an) * 56), ds + Offset(cos(an) * 72, sin(an) * 72), _st(const Color(0x88FFE066), 5));
          }
          c.drawCircle(ds, 46, _p(const Color(0xFFFFE066)));
          _kface(c, ds, 46);
          _hill(c, s, const Color(0xFFFFD58A), 0.6, 10, 0.5);
          for (final px in [0.2, 0.32]) {
            c.drawPath(Path()..moveTo(w * px - 38, h * .64)..lineTo(w * px, h * .5)..lineTo(w * px + 38, h * .64)..close(), _p(const Color(0xFFE9B96E)));
          }
          for (int i = 0; i < 3; i++) {
            final yy = h * .62 + i * 9;
            final wp = Path()..moveTo(0, yy);
            for (double x = 0; x <= w; x += 12) {
              wp.lineTo(x, yy + 2.5 * sin((x / 30 + t * 8) * 2 * pi / 2));
            }
            c.drawPath(wp, _st(const Color(0x33FFFFFF), 1.5));
          }
          _hill(c, s, const Color(0xFFF5C26B), 0.74, 12, 1.5);
          _hill(c, s, const Color(0xFFE9A84E), 0.88, 10, 3.0);
          for (int i = 0; i < 3; i++) {
            final cx = w * (0.18 + 0.32 * i);
            c.save();
            c.translate(cx, h * .92);
            c.rotate(0.03 * sin((t * 6 + i) * 2 * pi));
            final cg = _p(const Color(0xFF4FB06A));
            c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-9, -78, 18, 78), const Radius.circular(9)), cg);
            c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-26, -56, 12, 30), const Radius.circular(6)), cg);
            c.drawRect(const Rect.fromLTWH(-26, -34, 22, 9), cg);
            c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(14, -66, 12, 34), const Radius.circular(6)), cg);
            c.drawRect(const Rect.fromLTWH(4, -40, 22, 9), cg);
            c.drawCircle(const Offset(0, -80), 7, _p(const Color(0xFFFF6FA0)));
            _kface(c, const Offset(0, -44), 15);
            c.restore();
          }
          final tx = ((t * 3) % 1.0) * (w + 80) - 40;
          c.save();
          c.translate(tx, h * .95);
          c.rotate(t * 2 * pi * 30);
          c.drawCircle(Offset.zero, 13, _st(const Color(0xFF8B5A3C), 2));
          c.drawLine(const Offset(-13, 0), const Offset(13, 0), _st(const Color(0xFF8B5A3C), 2));
          c.drawLine(const Offset(0, -13), const Offset(0, 13), _st(const Color(0xFF8B5A3C), 2));
          c.restore();
        }
        break;
      case 18: // bosque de otoño
        {
          _gradBg(c, s, const [Color(0xFFFFD9A8), Color(0xFFFFE6C2), Color(0xFFF4B66E)]);
          _clouds(c, s, 2, 200);
          const fo = [Color(0xFFE8553A), Color(0xFFF2994A), Color(0xFFF2C94C)];
          for (int i = 0; i < 4; i++) {
            final x = w * (0.12 + 0.26 * i);
            final sw = 4 * sin((t * 5 + i) * 2 * pi);
            c.drawRect(Rect.fromLTWH(x - 9, h * .5, 18, h * .42), _p(const Color(0xFF8B5A3C)));
            for (int k = 0; k < 3; k++) {
              c.drawCircle(Offset(x + sw + (k - 1) * 26, h * .46 - (k == 1 ? 28 : 0)), 38, _p(fo[(i + k) % 3]));
            }
          }
          _hill(c, s, const Color(0xFFD9893A), 0.84, 9, 1.4);
          for (int i = 0; i < 22; i++) {
            final lx = w * _r(i, 1) + 30 * sin((t * 4 + _r(i, 2)) * 2 * pi);
            final ly = ((_r(i, 3) + t * 3) % 1.0) * (h + 40) - 20;
            c.save();
            c.translate(lx, ly);
            c.rotate((t * 8 + _r(i, 4)) * 2 * pi);
            c.drawOval(Rect.fromCenter(center: Offset.zero, width: 13, height: 7), _p(fo[i % 3]));
            c.drawLine(const Offset(-6, 0), const Offset(6, 0), _st(const Color(0x66000000), 1));
            c.restore();
          }
          final hx = (t % 1.0) * (w + 100) - 50;
          final hy = h * .93;
          for (int k = 0; k < 9; k++) {
            final an = pi + k * pi / 8;
            c.drawLine(Offset(hx, hy), Offset(hx + cos(an) * 24, hy + sin(an) * 24), _st(const Color(0xFF5A3A2A), 3));
          }
          c.drawCircle(Offset(hx, hy), 17, _p(const Color(0xFF7A5238)));
          c.drawOval(Rect.fromCenter(center: Offset(hx + 12, hy + 2), width: 20, height: 16), _p(const Color(0xFFFFD0A6)));
          _kface(c, Offset(hx + 11, hy), 12);
        }
        break;
      case 19: // ciudad de noche
        {
          _gradBg(c, s, const [Color(0xFF14123A), Color(0xFF2B1F63), Color(0xFF5A3A8F)]);
          _sparkles(c, s, Colors.white, 14);
          final mo = Offset(w * .5, h * .13);
          c.drawCircle(mo, 30, _p(const Color(0x33FFF3B0)));
          c.drawCircle(mo, 24, _p(const Color(0xFFFFF3B0)));
          _kface(c, mo, 24);
          const fw = [Color(0xFFFF6B8B), Color(0xFFFFE066), Color(0xFF7ED6FF)];
          for (int k = 0; k < 3; k++) {
            final ph = (t * 6 + k / 3) % 1.0;
            final ce = Offset(w * (0.2 + 0.3 * k), h * (0.18 + 0.1 * k));
            final rr = 8 + 46 * ph;
            for (int j = 0; j < 12; j++) {
              final an = j * pi / 6;
              c.drawLine(ce + Offset(cos(an), sin(an)) * (rr * .6), ce + Offset(cos(an), sin(an)) * rr,
                  _st(fw[k].withAlpha((255 * (1 - ph)).round()), 2.4));
            }
          }
          for (int i = 0; i < 9; i++) {
            final bw = w / 8;
            final bh = h * (0.22 + 0.22 * _r(i, 5));
            final bx = i * bw - 4;
            c.drawRect(Rect.fromLTWH(bx, h * .9 - bh, bw - 2, bh), _p(Color.lerp(const Color(0xFF1C1A44), const Color(0xFF2E2A6A), _r(i, 6))!));
            for (int r = 0; r < bh ~/ 16; r++) {
              for (int cc = 0; cc < 3; cc++) {
                final lit = _r(i * 17 + r * 5 + cc, 9) > .45;
                final fl = 0.7 + 0.3 * sin((t * 10 + _r(i * 7 + r, cc)) * 2 * pi);
                c.drawRect(Rect.fromLTWH(bx + 6 + cc * (bw / 3.4), h * .9 - bh + 8 + r * 16, 6, 8),
                    _p(lit ? Color.fromARGB((255 * fl).round(), 255, 224, 120) : const Color(0xFF14123A)));
              }
            }
          }
          c.drawRect(Rect.fromLTWH(0, h * .9, w, h * .1), _p(const Color(0xFF0E0C2B)));
          for (int k = 0; k < 2; k++) {
            final cx = ((t * (2 + k) + k * .5) % 1.0) * (w + 80) - 40;
            c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx - 18, h * .93, 36, 12), const Radius.circular(5)), _p(k == 0 ? const Color(0xFFFF6B8B) : const Color(0xFF7ED6FF)));
            c.drawCircle(Offset(cx + 18, h * .93 + 6), 9, _p(const Color(0x55FFF3B0)));
            c.drawCircle(Offset(cx + 18, h * .93 + 6), 3, _p(const Color(0xFFFFF3B0)));
          }
        }
        break;
      case 20: // lago sereno
        {
          _gradBg(c, s, const [Color(0xFFA8DCFF), Color(0xFFE8F7FF), Color(0xFFBFEAD8)]);
          _clouds(c, s, 3, 220);
          c.drawPath(Path()..moveTo(-w * .1, h * .5)..lineTo(w * .17, h * .27)..lineTo(w * .44, h * .5)..close(), _p(const Color(0xFF8FA9D9)));
          c.drawPath(Path()..moveTo(w * .56, h * .5)..lineTo(w * .83, h * .27)..lineTo(w * 1.1, h * .5)..close(), _p(const Color(0xFF8FA9D9)));
          c.drawPath(Path()..moveTo(w * .2, h * .5)..lineTo(w * .5, h * .15)..lineTo(w * .8, h * .5)..close(), _p(const Color(0xFF7691C8)));
          c.drawPath(Path()..moveTo(w * .5 - 26, h * .15 + 42)..lineTo(w * .5, h * .15)..lineTo(w * .5 + 26, h * .15 + 42)..lineTo(w * .5 + 9, h * .15 + 33)..lineTo(w * .5, h * .15 + 44)..lineTo(w * .5 - 9, h * .15 + 33)..close(), _p(Colors.white));
          for (final px in [0.04, 0.11, 0.89, 0.96]) {
            c.drawPath(Path()..moveTo(w * px - 16, h * .5)..lineTo(w * px, h * .34)..lineTo(w * px + 16, h * .5)..close(), _p(const Color(0xFF3FA36A)));
          }
          c.drawRect(Rect.fromLTWH(0, h * .5, w, h * .5), _p(const Color(0xFF6EC6F5)));
          c.drawRect(Rect.fromLTWH(0, h * .72, w, h * .28), _p(const Color(0x553A9BE0)));
          for (int i = 0; i < 7; i++) {
            final yy = h * (0.53 + 0.06 * i);
            final wp = Path()..moveTo(0, yy);
            for (double x = 0; x <= w; x += 14) {
              wp.lineTo(x, yy + 2.5 * sin((x / 45 + t * 8 + i) * 2 * pi / 2));
            }
            c.drawPath(wp, _st(const Color(0x77FFFFFF), 1.6));
          }
          for (int i = 0; i < 12; i++) {
            final tw = sin((t * 10 + _r(i, 4)) * 2 * pi).abs();
            c.drawCircle(Offset(w * _r(i, 1), h * (0.55 + 0.4 * _r(i, 2))), 1 + 2 * tw, _p(Colors.white));
          }
          for (final lp in [[0.2, 0.84], [0.72, 0.92]]) {
            final lo = Offset(w * lp[0], h * lp[1] + 2 * sin((t * 6 + lp[0]) * 2 * pi));
            c.drawOval(Rect.fromCenter(center: lo, width: 52, height: 16), _p(const Color(0xFF3FB36A)));
            c.drawCircle(lo.translate(4, -4), 6, _p(const Color(0xFFFF8FB8)));
            c.drawCircle(lo.translate(4, -4), 2.4, _p(const Color(0xFFFFE066)));
          }
          final sx = w * .5 + w * .25 * sin(t * 2 * pi);
          final sph = t * 2 * pi * 30;
          _swan(c, Offset(sx, h * .68), sph);
          _duck(c, Offset(sx - 60, h * .72), sph);
          _duck(c, Offset(sx - 88, h * .73), sph + 1);
          for (int i = 0; i < 5; i++) {
            final cx = w * (0.03 + 0.03 * i);
            final sw = 4 * sin((t * 6 + i) * 2 * pi);
            c.drawLine(Offset(cx, h * .98), Offset(cx + sw, h * .8 - 8 * (i % 2)), _st(const Color(0xFF3FA36A), 2.4));
            c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(cx + sw - 3, h * .76 - 8 * (i % 2), 6, 16), const Radius.circular(3)), _p(const Color(0xFF8B5A3C)));
          }
          final dx = w * .8 + 30 * sin(t * 4 * pi);
          final dy = h * .55 + 14 * sin(t * 6 * pi);
          final df = sin(t * 2 * pi * 60).abs();
          c.drawLine(Offset(dx - 8, dy), Offset(dx + 8, dy), _st(const Color(0xFF3FA3C8), 2));
          for (final sgn in [-1.0, 1.0]) {
            c.drawOval(Rect.fromCenter(center: Offset(dx + sgn * 6, dy - 3), width: 12, height: 3 + 4 * df), _p(const Color(0x88FFFFFF)));
          }
        }
        break;
      case 21: // lago al atardecer
        {
          _gradBg(c, s, const [Color(0xFFFF9AA2), Color(0xFFFFC6A5), Color(0xFFFFE8B8)]);
          c.drawCircle(Offset(w * .5, h * .5), 70, _p(const Color(0x33FFE066)));
          c.drawCircle(Offset(w * .5, h * .5), 48, _p(const Color(0xFFFFB347)));
          c.drawPath(Path()..moveTo(0, h * .5)..lineTo(w * .25, h * .26)..lineTo(w * .5, h * .5)..close(), _p(const Color(0xFF9B6BA8)));
          c.drawPath(Path()..moveTo(w * .4, h * .5)..lineTo(w * .75, h * .2)..lineTo(w, h * .5)..close(), _p(const Color(0xFF7C5195)));
          c.drawRect(Rect.fromLTWH(0, h * .5, w, h * .5), _p(const Color(0xFFFFA882)));
          c.drawRect(Rect.fromLTWH(0, h * .7, w, h * .3), _p(const Color(0x66C66B9E)));
          for (int i = 0; i < 14; i++) {
            final yy = h * (0.52 + 0.03 * i);
            final wd = (48.0 - i * 2.4) * (1 + .3 * sin((t * 10 + i) * 2 * pi));
            c.drawLine(Offset(w * .5 - wd, yy), Offset(w * .5 + wd, yy), _st(const Color(0xAAFFE066), 3));
          }
          for (final px in [0.03, 0.1, 0.9, 0.97]) {
            c.drawPath(Path()..moveTo(w * px - 18, h * .52)..lineTo(w * px, h * .32)..lineTo(w * px + 18, h * .52)..close(), _p(const Color(0xFF5B3A78)));
          }
          final bx = w * .5 + w * .3 * sin(t * 2 * pi);
          final by = h * .72 + 2 * sin(t * 40 * pi);
          c.drawPath(Path()..moveTo(bx - 26, by)..lineTo(bx + 26, by)..lineTo(bx + 16, by + 12)..lineTo(bx - 16, by + 12)..close(), _p(const Color(0xFF8B5A3C)));
          c.drawLine(Offset(bx, by), Offset(bx, by - 52), _st(const Color(0xFF5A3A2A), 2.4));
          c.drawPath(Path()..moveTo(bx + 2, by - 50)..lineTo(bx + 24, by - 4)..lineTo(bx + 2, by - 4)..close(), _p(Colors.white));
          c.drawPath(Path()..moveTo(bx - 2, by - 40)..lineTo(bx - 20, by - 4)..lineTo(bx - 2, by - 4)..close(), _p(const Color(0xFFFFC2DC)));
          c.drawPath(Path()..moveTo(bx, by - 52)..lineTo(bx + 4 * sin(t * 60 * pi), by - 58)..lineTo(bx + 10, by - 52)..close(), _p(const Color(0xFFE8445A)));
          for (int i = 0; i < 4; i++) {
            final px = ((t * 2 + i * .15) % 1.0) * (w + 80) - 40;
            final py = h * .2 + 10 * sin((t * 10 + i) * 2 * pi) + i * 12;
            final wf = sin((t * 60 + i) * 2 * pi);
            c.drawPath(Path()..moveTo(px - 8, py)..quadraticBezierTo(px - 4, py - 6 * wf, px, py)..quadraticBezierTo(px + 4, py - 6 * wf, px + 8, py), _st(const Color(0xFF5B3A78), 1.8));
          }
        }
        break;
      case 22: // playa soleada
        {
          _gradBg(c, s, const [Color(0xFF7ED6FF), Color(0xFFBDEBFF), Color(0xFFFFF3C9)]);
          final sn = Offset(w * .5, h * .12);
          for (int k = 0; k < 12; k++) {
            final an = k * pi / 6 + t * 2 * pi;
            c.drawLine(sn + Offset(cos(an) * 30, sin(an) * 30), sn + Offset(cos(an) * 42, sin(an) * 42), _st(const Color(0xFFFFD84D), 4));
          }
          c.drawCircle(sn, 25, _p(const Color(0xFFFFE066)));
          _kface(c, sn, 25);
          _clouds(c, s, 3, 230);
          const sea = [Color(0xFF4FC3F7), Color(0xFF3AAFE8), Color(0xFF2D9CDB)];
          for (int i = 0; i < 3; i++) {
            c.drawRect(Rect.fromLTWH(0, h * (0.38 + 0.1 * i), w, h * .12 + 1), _p(sea[i]));
          }
          for (int i = 0; i < 3; i++) {
            final yy = h * (0.5 + 0.07 * i) + 6 * sin((t * 5 + i) * 2 * pi);
            final wp = Path()..moveTo(0, yy);
            for (double x = 0; x <= w; x += 14) {
              wp.lineTo(x, yy + 4 * sin((x / 50 + t * 10 + i) * 2 * pi / 2));
            }
            c.drawPath(wp, _st(const Color(0xAAFFFFFF), 4));
          }
          final bo = Offset(w * .3, h * .42 + 2 * sin(t * 20 * pi));
          c.drawPath(Path()..moveTo(bo.dx - 14, bo.dy)..lineTo(bo.dx + 14, bo.dy)..lineTo(bo.dx + 9, bo.dy + 7)..lineTo(bo.dx - 9, bo.dy + 7)..close(), _p(const Color(0xFFE8445A)));
          c.drawPath(Path()..moveTo(bo.dx, bo.dy - 2)..lineTo(bo.dx, bo.dy - 26)..lineTo(bo.dx + 14, bo.dy - 2)..close(), _p(Colors.white));
          _hill(c, s, const Color(0xFFFFE0A3), 0.7, 6, 1.0);
          c.drawRect(Rect.fromLTWH(0, h * .84, w, h * .16), _p(const Color(0xFFFFD58A)));
          _palm(c, Offset(w * .12, h * .9), 150, 10 * sin(t * 6 * 2 * pi), const Color(0xFF9B6A3F), const Color(0xFF3FB36A));
          _palm(c, Offset(w * .92, h * .92), 120, 8 * sin((t * 6 + .3) * 2 * pi), const Color(0xFF9B6A3F), const Color(0xFF58CF87));
          final um = Offset(w * .62, h * .76);
          c.drawLine(um, um.translate(0, 54), _st(const Color(0xFF8B5A3C), 4));
          for (int k = 0; k < 6; k++) {
            c.drawArc(Rect.fromCenter(center: um, width: 96, height: 76), pi + k * pi / 6, pi / 6, true, _p(k.isEven ? const Color(0xFFE8445A) : Colors.white));
          }
          final bb = Offset(w * .3, h * .86 - 40 * sin(t * 10 * pi).abs());
          c.drawCircle(bb, 13, _p(Colors.white));
          for (int k = 0; k < 4; k++) {
            c.drawArc(Rect.fromCircle(center: bb, radius: 13), k * pi / 2 + t * 4 * pi, pi / 4, true, _p(k.isEven ? const Color(0xFFFF6B8B) : const Color(0xFF4FA3FF)));
          }
          _crab(c, Offset(w * .5 + w * .2 * sin(t * 4 * 2 * pi), h * .94), t * 2 * pi * 40);
          for (int i = 0; i < 2; i++) {
            final px = ((t * 2 + i * .4) % 1.0) * (w + 80) - 40;
            final py = h * .18 + i * 24 + 8 * sin((t * 10 + i) * 2 * pi);
            final wf = sin((t * 60 + i) * 2 * pi);
            c.drawPath(Path()..moveTo(px - 10, py)..quadraticBezierTo(px - 5, py - 7 * wf, px, py)..quadraticBezierTo(px + 5, py - 7 * wf, px + 10, py), _st(Colors.white, 2.4));
          }
          c.drawPath(_star5(Offset(w * .82, h * .96), 9), _p(const Color(0xFFFF9F5A)));
        }
        break;
      case 23: // playa al atardecer
        {
          _gradBg(c, s, const [Color(0xFFFF7E6B), Color(0xFFFFB07C), Color(0xFFFFE3A8)]);
          c.drawCircle(Offset(w * .5, h * .46), 84, _p(const Color(0x33FFE066)));
          c.drawCircle(Offset(w * .5, h * .46), 56, _p(const Color(0xFFFFC14D)));
          const sea = [Color(0xFFD9779A), Color(0xFFB86FA6), Color(0xFF8E5BB0)];
          for (int i = 0; i < 3; i++) {
            c.drawRect(Rect.fromLTWH(0, h * (0.46 + 0.1 * i), w, h * .12 + 1), _p(sea[i]));
          }
          for (int i = 0; i < 10; i++) {
            final yy = h * (0.48 + 0.035 * i);
            final wd = (50.0 - i * 3) * (1 + .3 * sin((t * 10 + i) * 2 * pi));
            c.drawLine(Offset(w * .5 - wd, yy), Offset(w * .5 + wd, yy), _st(const Color(0x99FFE066), 3));
          }
          for (int i = 0; i < 3; i++) {
            final yy = h * (0.58 + 0.06 * i) + 5 * sin((t * 5 + i) * 2 * pi);
            final wp = Path()..moveTo(0, yy);
            for (double x = 0; x <= w; x += 14) {
              wp.lineTo(x, yy + 4 * sin((x / 50 + t * 10 + i) * 2 * pi / 2));
            }
            c.drawPath(wp, _st(const Color(0x88FFFFFF), 3.5));
          }
          final u = (t * 3) % 1.0;
          if (u < .5) {
            final q = u / .5;
            _dolphin(c, Offset(w * (0.2 + 0.6 * q), h * .6 - sin(q * pi) * h * .2), -cos(q * pi) * .9);
          }
          c.drawRect(Rect.fromLTWH(0, h * .84, w, h * .16), _p(const Color(0xFFE8A86B)));
          _hill(c, s, const Color(0xFFEFB878), 0.78, 6, 2.0);
          _palm(c, Offset(w * .1, h * .92), 150, 10 * sin(t * 6 * 2 * pi), const Color(0xFF3B2A4A), const Color(0xFF3B2A4A));
          _palm(c, Offset(w * .93, h * .94), 125, 8 * sin((t * 6 + .4) * 2 * pi), const Color(0xFF3B2A4A), const Color(0xFF3B2A4A));
          final cx = w * .28, cy = h * .86;
          c.drawRect(Rect.fromLTWH(cx - 30, cy, 60, 24), _p(const Color(0xFFD9954F)));
          for (final dx in [-30.0, -8.0, 14.0]) {
            c.drawRect(Rect.fromLTWH(cx + dx, cy - 12, 16, 14), _p(const Color(0xFFD9954F)));
            c.drawPath(Path()..moveTo(cx + dx, cy - 12)..lineTo(cx + dx + 8, cy - 24)..lineTo(cx + dx + 16, cy - 12)..close(), _p(const Color(0xFFC98440)));
          }
          c.drawLine(Offset(cx + 6, cy - 24), Offset(cx + 6, cy - 44), _st(const Color(0xFF5A3A2A), 2));
          c.drawPath(Path()..moveTo(cx + 6, cy - 44)..lineTo(cx + 22 + 3 * sin(t * 40 * pi), cy - 39)..lineTo(cx + 6, cy - 34)..close(), _p(const Color(0xFFE8445A)));
          _crab(c, Offset(w * .6 + w * .2 * sin(t * 2 * 2 * pi), h * .94), t * 2 * pi * 40);
          for (int i = 0; i < 3; i++) {
            final px = ((t * 2 + i * .2) % 1.0) * (w + 80) - 40;
            final py = h * .2 + i * 16 + 8 * sin((t * 10 + i) * 2 * pi);
            final wf = sin((t * 60 + i) * 2 * pi);
            c.drawPath(Path()..moveTo(px - 9, py)..quadraticBezierTo(px - 4, py - 6 * wf, px, py)..quadraticBezierTo(px + 4, py - 6 * wf, px + 9, py), _st(const Color(0xFF3B2A4A), 2));
          }
        }
        break;
      case 24: // paraíso tropical
        {
          _gradBg(c, s, const [Color(0xFF7EE8FA), Color(0xFFC9F7F0), Color(0xFFFFE8F0)]);
          const rbp = [Color(0xFFFF6B8B), Color(0xFFFFB04C), Color(0xFFFFE066), Color(0xFF7DDFA8), Color(0xFF7ED6FF), Color(0xFFB59CFF)];
          for (int i = 0; i < 6; i++) {
            c.drawArc(Rect.fromCenter(center: Offset(w * .5, h * .56), width: w * (1.0 - i * .06), height: h * .9 * (1 - i * .06)), pi, pi, false, _st(rbp[i].withAlpha(110), 6));
          }
          _clouds(c, s, 3, 230);
          c.drawRect(Rect.fromLTWH(0, h * .56, w, h * .44), _p(const Color(0xFF3FD0D4)));
          c.drawRect(Rect.fromLTWH(0, h * .75, w, h * .25), _p(const Color(0x552BB5C8)));
          for (int i = 0; i < 14; i++) {
            final tw = sin((t * 10 + _r(i, 4)) * 2 * pi).abs();
            c.drawCircle(Offset(w * _r(i, 1), h * (0.58 + 0.38 * _r(i, 2))), 1 + 2.2 * tw, _p(Colors.white));
          }
          c.drawOval(Rect.fromCenter(center: Offset(w * .5, h * .64), width: 240, height: 76), _p(const Color(0xFFFFE0A3)));
          c.drawOval(Rect.fromCenter(center: Offset(w * .5, h * .61), width: 170, height: 56), _p(const Color(0xFF58CF87)));
          _palm(c, Offset(w * .5 - 50, h * .62), 130, 8 * sin(t * 6 * 2 * pi), const Color(0xFF9B6A3F), const Color(0xFF2FA866));
          _palm(c, Offset(w * .5 + 30, h * .63), 105, 8 * sin((t * 6 + .3) * 2 * pi), const Color(0xFF9B6A3F), const Color(0xFF3FB36A));
          _palm(c, Offset(w * .5 + 62, h * .64), 80, 6 * sin((t * 6 + .6) * 2 * pi), const Color(0xFF9B6A3F), const Color(0xFF58CF87));
          final fph = t * 2 * pi * 6;
          _flamingo(c, Offset(w * .16, h * .86), fph, 1);
          _flamingo(c, Offset(w * .86, h * .9), fph + 1.5, -1);
          for (int i = 0; i < 6; i++) {
            final o = Offset(w * (0.08 + 0.16 * i), h * .975 + 3 * sin((t * 6 + i) * 2 * pi));
            for (int k = 0; k < 5; k++) {
              c.drawCircle(o + Offset(7 * cos(k * 1.2566), 7 * sin(k * 1.2566)), 5, _p(i.isEven ? const Color(0xFFFF6FA0) : const Color(0xFFFFB04C)));
            }
            c.drawCircle(o, 3.6, _p(const Color(0xFFFFF29C)));
          }
          const bcl = [Color(0xFFFF8FB8), Color(0xFFB59CFF)];
          for (int i = 0; i < 2; i++) {
            final bx = ((_r(i, 21) + t * (1 + i)) % 1.0) * (w + 80) - 40;
            final by = h * (0.3 + 0.2 * i) + 16 * sin((t * 8 + i) * 2 * pi);
            final wg = 0.4 + 0.6 * sin((t * 60 + i * .3) * 2 * pi).abs();
            c.drawOval(Rect.fromCenter(center: Offset(bx - 6 * wg, by), width: 12 * wg, height: 12), _p(bcl[i]));
            c.drawOval(Rect.fromCenter(center: Offset(bx + 6 * wg, by), width: 12 * wg, height: 12), _p(bcl[i]));
            c.drawLine(Offset(bx, by - 6), Offset(bx, by + 7), _st(const Color(0xFF4A3B5C), 2));
          }
        }
        break;
      case 25: // laguna cristalina
        {
          _gradBg(c, s, const [Color(0xFF6FE7F5), Color(0xFF3FC3E8), Color(0xFF2A8FCB)]);
          for (int i = 0; i < 5; i++) {
            final x0 = w * (0.1 + 0.2 * i) + 20 * sin((t * 3 + i) * 2 * pi);
            c.drawPath(Path()..moveTo(x0, 0)..lineTo(x0 + 40, 0)..lineTo(x0 + 90, h)..lineTo(x0 + 10, h)..close(), _p(const Color(0x1CFFFFFF)));
          }
          for (int i = 0; i < 16; i++) {
            final bx = w * _r(i, 1) + 8 * sin((t * 6 + _r(i, 5)) * 2 * pi);
            final by = h - ((_r(i, 2) + t * 4) % 1.0) * h;
            c.drawCircle(Offset(bx, by), 3 + 5 * _r(i, 3), _st(const Color(0x96FFFFFF), 1.4));
          }
          const fcl = [Color(0xFFFFB04C), Color(0xFFFF6B8B), Color(0xFFFFE066)];
          for (int g = 0; g < 3; g++) {
            for (int k = 0; k < 5; k++) {
              final fx = ((t * (2 + g) + g * .3 + k * .04) % 1.0) * (w + 100) - 50;
              final fy = h * (0.22 + 0.17 * g) + 10 * sin((t * 10 + k) * 2 * pi) + k * 6;
              _fish(c, Offset(fx, fy), fcl[g], t * 2 * pi * 40 + k);
            }
          }
          _turtle(c, Offset((t % 1.0) * (w + 160) - 80, h * .6 + 10 * sin(t * 4 * 2 * pi)), t * 2 * pi * 20);
          _hill(c, s, const Color(0xFFFFE3B0), 0.88, 8, 1.2);
          const cc = [Color(0xFFFF6B8B), Color(0xFFFFB04C), Color(0xFFB59CFF)];
          for (int i = 0; i < 6; i++) {
            final cx = w * (0.08 + 0.17 * i);
            final sw = 3 * sin((t * 5 + i) * 2 * pi);
            for (int k = -1; k <= 1; k++) {
              c.drawLine(Offset(cx, h * .96), Offset(cx + k * 12 + sw, h * .96 - 34 - (k == 0 ? 10 : 0)), _st(cc[i % 3], 5));
              c.drawCircle(Offset(cx + k * 12 + sw, h * .96 - 34 - (k == 0 ? 10 : 0)), 4.5, _p(cc[i % 3]));
            }
          }
          for (int i = 0; i < 8; i++) {
            final sx = w * (0.04 + 0.13 * i);
            final sw = 7 * sin((t * 5 + i) * 2 * pi);
            c.drawPath(Path()..moveTo(sx, h)..quadraticBezierTo(sx + sw, h * .93, sx - sw * .5, h * .86), _st(const Color(0xFF2FA866), 4));
          }
          c.drawPath(_star5(Offset(w * .5, h * .975), 9), _p(const Color(0xFFFF9F5A)));
        }
        break;
      default: // 10 invierno kawaii
        _gradBg(c, s, const [Color(0xFFCDE8FF), Color(0xFFEAF5FF), Color(0xFFF8FCFF)]);
        for (int i = 0; i < 3; i++) {
          final x = w * (0.18 + 0.32 * i);
          final y = h * 0.78;
          c.drawPath(Path()..moveTo(x, y - 62)..lineTo(x - 24, y)..lineTo(x + 24, y)..close(), _p(const Color(0xFF5DBB8A)));
          c.drawPath(Path()..moveTo(x, y - 62)..lineTo(x - 11, y - 38)..lineTo(x + 11, y - 38)..close(), _p(Colors.white));
          c.drawRect(Rect.fromLTWH(x - 3, y, 6, 8), _p(const Color(0xFF8B5A3C)));
        }
        final sm = Offset(w * .68, h * .84);
        c.drawCircle(sm, 24, _p(Colors.white));
        c.drawCircle(sm.translate(0, -30), 17, _p(Colors.white));
        c.drawPath(Path()..moveTo(sm.dx + 2, sm.dy - 30)..lineTo(sm.dx + 16, sm.dy - 27)..lineTo(sm.dx + 2, sm.dy - 24)..close(), _p(const Color(0xFFFF8A3D)));
        _kface(c, sm.translate(-2, -32), 17);
        c.drawLine(sm.translate(-22, -8), sm.translate(-38, -18), _st(const Color(0xFF8B5A3C), 2.4));
        c.drawLine(sm.translate(22, -8), sm.translate(38, -18), _st(const Color(0xFF8B5A3C), 2.4));
        c.drawRect(Rect.fromLTWH(sm.dx - 19, sm.dy - 15, 38, 5), _p(const Color(0xFFE8445A)));
        for (int i = 0; i < 40; i++) {
          final y = ((_r(i, 8) + t * (1 + i % 2)) % 1.0) * h;
          final x = (w * _r(i, 9) + 10 * sin(t * 2 * pi + i)) % w;
          c.drawCircle(Offset(x, y), 1.6 + 1.8 * _r(i, 4), _p(Colors.white));
        }
        _hill(c, s, const Color(0xFFFFFFFF), 0.88, 8, 0);
        _hill(c, s, const Color(0xFFE4F1FF), 0.95, 5, 2);
        break;
    }
  }

  // ---------- Atardecer / noche ----------
  void _tint(Canvas c, Size s) {
    final r = Offset.zero & s;
    if (scene == 1) {
      c.drawRect(
          r,
          Paint()
            ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66FF7EB3), Color(0xAAFF9A3D)]).createShader(r));
    } else if (scene == 3) {
      c.drawRect(
          r,
          Paint()
            ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66FFD166), Color(0x88FF8FB8)]).createShader(r));
    } else if (scene == 2) {
      c.drawRect(r, Paint()..color = const Color(0xB00B1040));
      for (int i = 0; i < 26; i++) {
        final tw = 0.5 + 0.5 * sin((t * 2 + _r(i, 1)) * 2 * pi);
        c.drawCircle(Offset(s.width * _r(i, 2), s.height * 0.8 * _r(i, 3)), 1 + 1.6 * _r(i, 4),
            Paint()..color = Colors.white.withAlpha((90 + 165 * tw).round()));
      }
      final now = DateTime.now();
      final hf = now.hour + now.minute / 60;
      final u = ((hf >= 20 ? hf - 20 : hf + 4) / 12).clamp(0.0, 1.0).toDouble();
      final m = Offset(s.width * (0.12 + 0.76 * u), s.height * (0.2 - 0.1 * sin(pi * u)));
      c.drawCircle(m, 44, Paint()..color = const Color(0x22FFF3B0));
      c.drawCircle(m, 30, Paint()..color = const Color(0x33FFF3B0));
      c.drawCircle(m, 22, Paint()..color = const Color(0xFFFFF3B0));
      c.drawCircle(m.translate(8, -3), 19, Paint()..color = const Color(0xFF1A1F5C));
    }
  }

  @override
  bool shouldRepaint(_BgPainter o) => o.t != t || o.animal != animal || o.scene != scene;
}

/// Miniatura estática de un fondo (para la tienda)
class ScenePreview extends StatelessWidget {
  final Animal animal;
  final int scene;
  const ScenePreview({super.key, required this.animal, required this.scene});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 72,
          height: 54,
          child: CustomPaint(painter: _BgPainter(animal, 0.12, scene, useNight: false)),
        ),
      );
}
