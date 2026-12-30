import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'animal_background.dart';
import 'care.dart';
import 'care_core.dart';
import 'data.dart';
import 'focus_animal.dart';

enum MgState { playing, paused, over }

String mgClock(double s) {
  final t = s.ceil();
  return '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
}

/// Compra de tiempo de juego con monedas (como el minijuego de correr). Devuelve los segundos comprados.
Future<int?> buyPlayTime(BuildContext context) {
  return showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
            title: const Text('Tiempo de juego ⏱️'),
            content: Text('Tienes 🪙 ${store.coins} · cada moneda = ${CareCfg.secondsPerCoin.round()} s de juego'),
            actions: [
              for (final m in CareCfg.playMinutes)
                TextButton(
                    onPressed: store.coins >= (m * 60 / CareCfg.secondsPerCoin).round()
                        ? () {
                            store.coins = store.coins - (m * 60 / CareCfg.secondsPerCoin).round();
                            Navigator.pop(ctx, m * 60);
                          }
                        : null,
                    child: Text('$m min · 🪙 ${(m * 60 / CareCfg.secondsPerCoin).round()}')),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ],
          ));
}

Widget _mgCard(String title, int score, List<Widget> buttons) => Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Puntuación: $score  ·  +${CareCfg.reward(score, 0).xp} ⭐'),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: buttons),
          ]),
        ),
      ),
    );

// ======================= ENCAJAR PIEZAS =======================
class _Piece {
  final int kind;
  int rot = 0, x, y;
  _Piece(this.kind, this.x, this.y);
}

// línea, cuadrado, triángulo, L, J, S, Z
const List<List<List<int>>> _shapes = [
  [[-1, 0], [0, 0], [1, 0], [2, 0]],
  [[0, 0], [1, 0], [0, 1], [1, 1]],
  [[-1, 0], [0, 0], [1, 0], [0, 1]],
  [[-1, 0], [0, 0], [1, 0], [-1, 1]],
  [[-1, 0], [0, 0], [1, 0], [1, 1]],
  [[0, 0], [1, 0], [-1, 1], [0, 1]],
  [[-1, 0], [0, 0], [0, 1], [1, 1]],
];
const List<int> _pieceColors = [
  0xFF7ED6F5, 0xFFFFE27A, 0xFFC9A6F0, 0xFFFFB27A, 0xFF8EA6F0, 0xFFA9E3CA, 0xFFF6A9C8, 0xFFB0B0C0,
];

List<Point<int>> _cellsOf(int kind, int rot, int px, int py) {
  final out = <Point<int>>[];
  for (final c in _shapes[kind]) {
    var x = c[0], y = c[1];
    if (kind != 1) {
      for (int i = 0; i < rot % 4; i++) {
        final nx = -y, ny = x;
        x = nx;
        y = ny;
      }
    }
    out.add(Point<int>(px + x, py + y));
  }
  return out;
}

void _drawCell(Canvas c, double cell, int x, int y, Color col) {
  final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(x * cell + 1, y * cell + 1, cell - 2, cell - 2), Radius.circular(cell * 0.22));
  c.drawRRect(r, Paint()..color = col);
  c.drawRRect(r.deflate(cell * 0.18), Paint()..color = const Color(0x55FFFFFF));
}

class _TetPainter extends CustomPainter {
  final List<List<int>> grid;
  final List<Point<int>> piece, ghost;
  final int kind;
  final double cell;
  _TetPainter(this.grid, this.piece, this.ghost, this.kind, this.cell);

  @override
  void paint(Canvas c, Size s) {
    c.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(10)),
        Paint()..color = const Color(0x99FFFFFF));
    final gl = Paint()
      ..color = const Color(0x22000000)
      ..strokeWidth = 0.6;
    for (int x = 1; x < grid[0].length; x++) {
      c.drawLine(Offset(x * cell, 0), Offset(x * cell, s.height), gl);
    }
    for (int y = 1; y < grid.length; y++) {
      c.drawLine(Offset(0, y * cell), Offset(s.width, y * cell), gl);
    }
    for (int y = 0; y < grid.length; y++) {
      for (int x = 0; x < grid[y].length; x++) {
        if (grid[y][x] != 0) _drawCell(c, cell, x, y, Color(_pieceColors[grid[y][x] - 1]));
      }
    }
    for (final g in ghost) {
      if (g.y < 0) continue;
      c.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(g.x * cell + 2, g.y * cell + 2, cell - 4, cell - 4), Radius.circular(cell * 0.2)),
          Paint()
            ..color = Color(_pieceColors[kind]).withAlpha(140)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6);
    }
    for (final p in piece) {
      if (p.y >= 0) _drawCell(c, cell, p.x, p.y, Color(_pieceColors[kind]));
    }
  }

  @override
  bool shouldRepaint(_TetPainter o) => true;
}

class _MiniPainter extends CustomPainter {
  final int kind;
  _MiniPainter(this.kind);
  @override
  void paint(Canvas c, Size s) {
    for (final p in _cellsOf(kind, 0, 1, 0)) {
      _drawCell(c, 12, p.x, p.y, Color(_pieceColors[kind]));
    }
  }

  @override
  bool shouldRepaint(_MiniPainter o) => o.kind != kind;
}

class TetrisGameScreen extends StatefulWidget {
  final Animal animal;
  final int seconds;
  const TetrisGameScreen({super.key, required this.animal, this.seconds = 60});
  @override
  State<TetrisGameScreen> createState() => _TetrisState();
}

class _TetrisState extends State<TetrisGameScreen> with SingleTickerProviderStateMixin {
  Animal get a => widget.animal;
  static const cols = CareCfg.tetCols, rows = CareCfg.tetRows;
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  final _r = Random();
  List<List<int>> grid = [];
  late _Piece cur;
  int next = 0, score = 0, lines = 0, bank = 0;
  double timeLeft = 0;
  bool timeUp = false;
  double _fall = 0, _sinceClear = 0, _sinceRise = 0, _surv = 0, _dragX = 0, _dragY = 0, _cell = 20;
  int _last = DateTime.now().millisecondsSinceEpoch;
  MgState gs = MgState.playing;

  @override
  void initState() {
    super.initState();
    timeLeft = widget.seconds.toDouble();
    _newGame();
    _ctrl.addListener(_frame);
  }

  @override
  void dispose() {
    _release();
    _ctrl.removeListener(_frame);
    _ctrl.dispose();
    super.dispose();
  }

  void _restart() {
    bank += score;
    _newGame();
  }

  void _newGame() {
    grid = [for (int i = 0; i < rows; i++) List<int>.filled(cols, 0)];
    score = 0;
    lines = 0;
    _fall = 0;
    _sinceClear = 0;
    _sinceRise = 0;
    _surv = 0;
    next = _r.nextInt(_shapes.length);
    gs = MgState.playing;
    _last = DateTime.now().millisecondsSinceEpoch;
    _spawn();
  }

  List<Point<int>> get _curCells => _cellsOf(cur.kind, cur.rot, cur.x, cur.y);

  bool _fits(List<Point<int>> cs) {
    for (final c in cs) {
      if (c.x < 0 || c.x >= cols || c.y >= rows) return false;
      if (c.y >= 0 && grid[c.y][c.x] != 0) return false;
    }
    return true;
  }

  void _spawn() {
    cur = _Piece(next, cols ~/ 2 - 1, 0);
    next = _r.nextInt(_shapes.length);
    if (!_fits(_curCells)) gs = MgState.over; // llegó al techo
  }

  void _lock() {
    for (final c in _curCells) {
      if (c.y < 0) {
        gs = MgState.over;
        return;
      }
      grid[c.y][c.x] = cur.kind + 1;
    }
    score += CareCfg.tetPiecePoints;
    var n = 0;
    for (int y = rows - 1; y >= 0; y--) {
      if (grid[y].every((v) => v != 0)) {
        grid.removeAt(y);
        grid.insert(0, List<int>.filled(cols, 0));
        n++;
        y++;
      }
    }
    if (n > 0) {
      lines += n;
      score += CareCfg.tetLinePoints[min(n, 4)];
      _sinceClear = 0;
      _sinceRise = 0;
    }
    _spawn();
  }

  void _down() {
    cur.y++;
    if (!_fits(_curCells)) {
      cur.y--;
      _lock();
    }
  }

  void _move(int dx) {
    cur.x += dx;
    if (!_fits(_curCells)) cur.x -= dx;
  }

  void _rotate() {
    final old = cur.rot, ox = cur.x;
    cur.rot = (cur.rot + 1) % 4;
    for (final k in const [0, 1, -1, 2, -2]) {
      cur.x = ox + k;
      if (_fits(_curCells)) return;
    }
    cur.rot = old;
    cur.x = ox;
  }

  void _hardDrop() {
    while (true) {
      cur.y++;
      if (!_fits(_curCells)) {
        cur.y--;
        break;
      }
    }
    _lock();
  }

  // la base sube: si no haces líneas, aparece una fila nueva por debajo con un hueco
  void _rise() {
    if (grid[0].any((v) => v != 0)) {
      gs = MgState.over;
      return;
    }
    grid.removeAt(0);
    final hole = _r.nextInt(cols);
    grid.add([for (int x = 0; x < cols; x++) x == hole ? 0 : 8]);
    while (!_fits(_curCells) && cur.y > -4) {
      cur.y--;
    }
    if (!_fits(_curCells)) gs = MgState.over;
  }

  void _frame() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final dt = ((now - _last) / 1000.0).clamp(0.0, 0.05).toDouble();
    _last = now;
    if (gs != MgState.playing || !mounted) return;
    timeLeft -= dt;
    if (timeLeft <= 0) {
      timeLeft = 0;
      timeUp = true;
      gs = MgState.over;
      setState(() {});
      return;
    }
    _surv += dt;
    if (_surv >= CareCfg.tetSecondsPerPoint) {
      _surv -= CareCfg.tetSecondsPerPoint;
      score += 1;
    }
    _fall += dt;
    final interval = max(CareCfg.tetFallMin, CareCfg.tetFall0 - (lines ~/ CareCfg.tetLinesPerLevel) * CareCfg.tetFallPerLevel);
    if (_fall >= interval) {
      _fall = 0;
      _down();
    }
    _sinceClear += dt;
    if (_sinceClear > CareCfg.tetRiseAfter) {
      _sinceRise += dt;
      if (_sinceRise >= CareCfg.tetRiseEvery) {
        _sinceRise = 0;
        _rise();
      }
    }
    setState(() {});
  }

  void _pause(bool p) {
    _last = DateTime.now().millisecondsSinceEpoch;
    gs = p ? MgState.paused : MgState.playing;
    setState(() {});
  }

  void _exit() => Navigator.pop(context, (bank + score) > 0 ? bank + score : null);

  Timer? _hold;

  void _release() {
    _hold?.cancel();
    _hold = null;
  }

  // responde al tocar; con repeat, se repite mientras se mantiene pulsado
  Widget _btn(String t, VoidCallback f, {bool repeat = false}) => Expanded(
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Listener(
              onPointerDown: (_) {
                _release();
                if (gs != MgState.playing) return;
                setState(f);
                if (!repeat) return;
                _hold = Timer(const Duration(milliseconds: 160), () {
                  _hold = Timer.periodic(const Duration(milliseconds: 55), (_) {
                    if (!mounted || gs != MgState.playing) {
                      _release();
                      return;
                    }
                    setState(f);
                  });
                });
              },
              onPointerUp: (_) => _release(),
              onPointerCancel: (_) => _release(),
              child: Container(
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white70, borderRadius: BorderRadius.circular(18)),
                  child: Text(t, style: const TextStyle(fontSize: 24, color: kInk))))));

  @override
  Widget build(BuildContext context) {
    final scene = effScene(a);
    final ink = inkFor(a, scene);
    final ghostPiece = _Piece(cur.kind, cur.x, cur.y)..rot = cur.rot;
    while (true) {
      ghostPiece.y++;
      if (!_fits(_cellsOf(ghostPiece.kind, ghostPiece.rot, ghostPiece.x, ghostPiece.y))) {
        ghostPiece.y--;
        break;
      }
    }
    final riseP = (_sinceClear / CareCfg.tetRiseAfter).clamp(0.0, 1.0).toDouble();
    return Scaffold(
      body: AnimalBackground(
        animal: a,
        scene: scene,
        child: SafeArea(
          child: Stack(children: [
            Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
                child: Row(children: [
                  Text('🧩 ${bank + score}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
                  const SizedBox(width: 10),
                  Text('⏱️ ${mgClock(timeLeft)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink)),
                  const SizedBox(width: 10),
                  Text('Líneas $lines', style: TextStyle(fontSize: 13, color: ink)),
                  const Spacer(),
                  SizedBox(width: 60, height: 40, child: CustomPaint(painter: _MiniPainter(next))),
                  IconButton(
                      tooltip: 'Pausa',
                      onPressed: gs == MgState.playing ? () => _pause(true) : null,
                      icon: const Text('⏸️', style: TextStyle(fontSize: 22))),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(children: [
                  Text('⬆️ base', style: TextStyle(fontSize: 12, color: ink)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                              value: riseP,
                              minHeight: 6,
                              color: riseP >= 1 ? const Color(0xFFE53935) : const Color(0xFFFFC107),
                              backgroundColor: Colors.white38))),
                ]),
              ),
              Expanded(
                child: LayoutBuilder(builder: (ctx, cons) {
                  _cell = min((cons.maxWidth - 16) / cols, cons.maxHeight / rows);
                  return Center(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (gs == MgState.playing) setState(_rotate);
                      },
                      onPanStart: (_) {
                        _dragX = 0;
                        _dragY = 0;
                      },
                      onPanUpdate: (d) {
                        if (gs != MgState.playing) return;
                        _dragX += d.delta.dx;
                        _dragY += d.delta.dy;
                        while (_dragX > _cell * 0.65) {
                          _move(1);
                          _dragX -= _cell * 0.65;
                        }
                        while (_dragX < -_cell * 0.65) {
                          _move(-1);
                          _dragX += _cell * 0.65;
                        }
                        while (_dragY > _cell * 0.8) {
                          _down();
                          _dragY -= _cell * 0.8;
                        }
                        setState(() {});
                      },
                      onPanEnd: (d) {
                        if (gs == MgState.playing && d.velocity.pixelsPerSecond.dy > 600) setState(_hardDrop);
                      },
                      child: CustomPaint(
                        size: Size(cols * _cell, rows * _cell),
                        painter: _TetPainter(grid, _curCells,
                            _cellsOf(ghostPiece.kind, ghostPiece.rot, ghostPiece.x, ghostPiece.y), cur.kind, _cell),
                      ),
                    ),
                  );
                }),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Row(children: [
                  _btn('◀', () => _move(-1), repeat: true),
                  _btn('⟳', _rotate),
                  _btn('▼', _down, repeat: true),
                  _btn('▶', () => _move(1), repeat: true),
                  _btn('⏬', _hardDrop),
                ]),
              ),
            ]),
            if (gs == MgState.paused)
              _mgCard('Pausa ⏸️', bank + score, [
                FilledButton(onPressed: () => _pause(false), child: const Text('Continuar')),
                OutlinedButton(onPressed: () => setState(_restart), child: const Text('Reiniciar')),
                OutlinedButton(onPressed: _exit, child: const Text('Salir y cobrar')),
              ]),
            if (gs == MgState.over)
              _mgCard(timeUp ? '¡Tiempo agotado! ⏱️' : '¡Has llegado al techo! 🧱', bank + score, [
                if (!timeUp) FilledButton(onPressed: () => setState(_restart), child: const Text('Otra vez')),
                OutlinedButton(onPressed: _exit, child: const Text('Salir y cobrar')),
              ]),
          ]),
        ),
      ),
    );
  }
}

// ======================= SALTAR NUBES =======================
class _Cloud {
  double x, y, vx, fall = 0;
  final double w;
  final int type; // 0 estática · 1 móvil · 2 frágil
  bool broken = false;
  _Cloud(this.x, this.y, this.vx, this.w, this.type);
}

class _Spark {
  final double x, y;
  double life = 1;
  _Spark(this.x, this.y);
}

// cielo que pasa de azul claro a espacio exterior según la altura
class _SkyPainter extends CustomPainter {
  final double t, camY;
  _SkyPainter(this.t, this.camY);
  @override
  void paint(Canvas c, Size s) {
    final top = Color.lerp(const Color(0xFF7CC4F2), const Color(0xFF070B33), t)!;
    final bot = Color.lerp(const Color(0xFFDDF1FF), const Color(0xFF1B1F66), t)!;
    final r = Offset.zero & s;
    c.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bot])
              .createShader(r));
    if (t > 0.05) {
      for (int i = 0; i < 60; i++) {
        final x = ((i * 0.6180339) % 1.0) * s.width;
        final f = 0.1 + (i % 3) * 0.08;
        final y = (((i * 0.381966) % 1.0) * s.height - camY * f) % s.height;
        c.drawCircle(Offset(x, y), 0.8 + (i % 4) * 0.4, Paint()..color = Colors.white.withAlpha((t * 230).round()));
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter o) => true;
}

// estela del salto
class _TrailPainter extends CustomPainter {
  final List<_Spark> sparks;
  final double w, h, camY;
  _TrailPainter(this.sparks, this.w, this.h, this.camY);
  @override
  void paint(Canvas c, Size s) {
    for (final p in sparks) {
      final o = Offset(p.x * w, h - (p.y - camY) - 26);
      c.drawCircle(o, 3 + p.life * 7, Paint()..color = const Color(0xFFFFE27A).withAlpha((p.life * 130).round()));
      c.drawCircle(o, 1.5 + p.life * 3, Paint()..color = Colors.white.withAlpha((p.life * 190).round()));
    }
  }

  @override
  bool shouldRepaint(_TrailPainter o) => true;
}

class JumpGameScreen extends StatefulWidget {
  final Animal animal;
  final int seconds;
  const JumpGameScreen({super.key, required this.animal, this.seconds = 60});
  @override
  State<JumpGameScreen> createState() => _JumpState();
}

class _JumpState extends State<JumpGameScreen> with SingleTickerProviderStateMixin {
  Animal get a => widget.animal;
  late final AnimationController _ctrl =
      AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  final _r = Random();
  final List<_Cloud> clouds = [];
  final List<_Spark> trail = [];
  double px = 0.5, py = 0, vy = 0, camY = 0, maxY = 0, topY = 0, timeLeft = 0, _w = 300, _h = 600;
  int score = 0, bank = 0;
  bool _lastFragile = false, timeUp = false;
  int _last = DateTime.now().millisecondsSinceEpoch;
  MgState gs = MgState.playing;

  @override
  void initState() {
    super.initState();
    timeLeft = widget.seconds.toDouble();
    _reset();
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
    _reset();
  }

  void _reset() {
    clouds
      ..clear()
      ..add(_Cloud(0.5, 0, 0, 0.34, 0));
    trail.clear();
    px = 0.5;
    py = 0;
    vy = CareCfg.jumpVelocity;
    camY = -90;
    maxY = 0;
    topY = 0;
    score = 0;
    _lastFragile = false;
    gs = MgState.playing;
    _last = DateTime.now().millisecondsSinceEpoch;
    _fill();
  }

  // plataformas procedurales: estáticas, móviles (de lado a lado) y frágiles (se rompen al saltar)
  void _fill() {
    while (topY < camY + _h + 250) {
      final gap = min(CareCfg.jumpGapMax, CareCfg.jumpGapMin + topY / 400);
      topY += gap + _r.nextDouble() * 30;
      final w = max(CareCfg.jumpWidthMin, CareCfg.jumpWidthMax - topY * CareCfg.jumpWidthShrink);
      final movingP = min(CareCfg.jumpMovingMax, CareCfg.jumpMovingBase + topY * CareCfg.jumpMovingGrowth);
      var type = 0;
      if (_r.nextDouble() < movingP) {
        type = 1;
      } else if (!_lastFragile && _r.nextDouble() < CareCfg.jumpFragileProb) {
        type = 2;
      }
      _lastFragile = type == 2;
      if (type == 0 && _r.nextDouble() < 0.09) type = 3; // muelle: súper salto
      final sp = CareCfg.jumpCloudSpeedMin +
          _r.nextDouble() * (CareCfg.jumpCloudSpeedMax - CareCfg.jumpCloudSpeedMin) * (1 + min(1.0, topY / 4000));
      clouds.add(_Cloud(w / 2 + _r.nextDouble() * (1 - w), topY, type == 1 ? (_r.nextBool() ? sp : -sp) : 0, w, type));
    }
  }

  void _frame() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final dt = ((now - _last) / 1000.0).clamp(0.0, 0.05).toDouble();
    _last = now;
    if (gs != MgState.playing || !mounted) return;
    timeLeft -= dt;
    if (timeLeft <= 0) {
      timeLeft = 0;
      timeUp = true;
      gs = MgState.over;
      setState(() {});
      return;
    }
    for (final c in clouds) {
      if (c.broken) {
        c.fall += dt;
      } else if (c.vx != 0) {
        c.x += c.vx * dt;
        if (c.x < c.w / 2) {
          c.x = c.w / 2;
          c.vx = -c.vx;
        } else if (c.x > 1 - c.w / 2) {
          c.x = 1 - c.w / 2;
          c.vx = -c.vx;
        }
      }
    }
    final prevY = py;
    vy -= CareCfg.jumpGravity * dt;
    py += vy * dt;
    if (vy < 0) {
      for (final c in clouds) {
        if (!c.broken && prevY >= c.y && py <= c.y && (px - c.x).abs() < c.w / 2 + 0.04) {
          vy = CareCfg.jumpVelocity * (c.type == 3 ? 1.6 : 1.0);
          py = c.y;
          if (c.type == 2) c.broken = true; // frágil: se rompe tras un solo salto
          break;
        }
      }
    }
    if (px < 0) px += 1;
    if (px > 1) px -= 1;
    if (py > maxY) {
      maxY = py;
      score = (maxY * CareCfg.jumpPointsPerPx).round();
    }
    // la cámara solo sube siguiendo el punto más alto alcanzado
    if (py > camY + _h * 0.55) camY = py - _h * 0.55;
    trail.add(_Spark(px, py));
    for (final p in trail) {
      p.life -= dt / 0.35;
    }
    trail.removeWhere((p) => p.life <= 0);
    _fill();
    clouds.removeWhere((c) => c.y < camY - 80 || (c.broken && c.fall > 0.7));
    if (py < camY - 30) gs = MgState.over;
    setState(() {});
  }

  void _pause(bool p) {
    _last = DateTime.now().millisecondsSinceEpoch;
    gs = p ? MgState.paused : MgState.playing;
    setState(() {});
  }

  void _exit() => Navigator.pop(context, (bank + score) > 0 ? bank + score : null);

  double _sy(double wy) => _h - (wy - camY);

  Widget _puff(double d, Color col) =>
      Container(width: d, height: d, decoration: BoxDecoration(color: col, shape: BoxShape.circle));

  Widget _cloud(_Cloud c, double w) {
    final col = c.type == 1
        ? const Color(0xFFD6E8FF)
        : (c.type == 2 ? const Color(0xFFEADBCB) : const Color(0xFFFFFFFF));
    final op = c.broken ? (1 - c.fall / 0.7).clamp(0.0, 1.0).toDouble() : 1.0;
    return Transform.translate(
      offset: Offset(0, c.broken ? c.fall * 260 : 0),
      child: Opacity(
        opacity: op,
        child: SizedBox(
          width: w,
          height: 28,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 18,
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: col,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [BoxShadow(color: Color(0x44B39DDB), blurRadius: 6)]))),
            Positioned(left: w * 0.16, bottom: 8, child: _puff(min(18, w * 0.3), col)),
            Positioned(left: w * 0.42, bottom: 8, child: _puff(min(24, w * 0.4), col)),
            Positioned(left: w * 0.7, bottom: 8, child: _puff(min(16, w * 0.26), col)),
            if (c.type == 1) ...[
              Positioned(
                  left: 5,
                  bottom: 1,
                  child: Text('‹',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w900, color: Color(c.vx < 0 ? 0xFF6F8FD8 : 0x446F8FD8)))),
              Positioned(
                  right: 5,
                  bottom: 1,
                  child: Text('›',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w900, color: Color(c.vx > 0 ? 0xFF6F8FD8 : 0x446F8FD8)))),
            ],
            if (c.type == 2)
              Positioned(
                  left: w * 0.5,
                  bottom: 2,
                  child: Transform.rotate(
                      angle: 0.5, child: Container(width: 2, height: 15, color: const Color(0x88A08C7A)))),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = (camY / CareCfg.jumpSpaceHeight).clamp(0.0, 1.0).toDouble();
    final ink = t > 0.45 ? Colors.white : const Color(0xFF2B3A67);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(builder: (ctx, cons) {
          _w = cons.maxWidth;
          _h = cons.maxHeight;
          const s = 56.0;
          return Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _SkyPainter(t, camY))),
            Positioned.fill(
                child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (d) {
                      if (gs == MgState.playing) px += d.delta.dx / _w * 1.5;
                    },
                    child: const SizedBox.expand())),
            for (final c in clouds)
              Positioned(
                  left: (c.x - c.w / 2) * _w,
                  top: _sy(c.y) - 12,
                  child: IgnorePointer(child: _cloud(c, c.w * _w))),
              for (final c in clouds)
                if (c.type == 3)
                  Positioned(
                      left: c.x * _w - 11,
                      top: _sy(c.y) - 24,
                      child: const IgnorePointer(child: Text('🌀', style: TextStyle(fontSize: 20)))),
            Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: _TrailPainter(trail, _w, _h, camY)))),
            Positioned(
                left: px * _w - s * 0.7,
                top: _sy(py) - 1.15 * s,
                child: IgnorePointer(
                    child: tinted(
                        a,
                        FocusAnimal(
                            animal: a,
                            size: s,
                            aura: false,
                            acc: store.accIds(a),
                            scale: dressScale(a),
                            stage: dressStage(a))))),
            Positioned(
                top: 4,
                left: 12,
                right: 8,
                child: Row(children: [
                  Text('▲ ${bank + score} m', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
                  const Spacer(),
                  Text('⏱️ ${mgClock(timeLeft)}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink)),
                  IconButton(
                      tooltip: 'Pausa',
                      onPressed: gs == MgState.playing ? () => _pause(true) : null,
                      icon: const Text('⏸️', style: TextStyle(fontSize: 22))),
                ])),
            if (gs == MgState.paused)
              _mgCard('Pausa ⏸️', bank + score, [
                FilledButton(onPressed: () => _pause(false), child: const Text('Continuar')),
                OutlinedButton(onPressed: () => setState(_restart), child: const Text('Reiniciar')),
                OutlinedButton(onPressed: _exit, child: const Text('Salir y cobrar')),
              ]),
            if (gs == MgState.over)
              _mgCard(timeUp ? '¡Tiempo agotado! ⏱️' : '¡Te has caído! ☁️', bank + score, [
                if (!timeUp) FilledButton(onPressed: () => setState(_restart), child: const Text('Otra vez')),
                OutlinedButton(onPressed: _exit, child: const Text('Salir y cobrar')),
              ]),
          ]);
        }),
      ),
    );
  }
}
