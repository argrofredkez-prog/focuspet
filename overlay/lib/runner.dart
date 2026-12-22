import 'dart:math';
import 'package:flutter/material.dart';
import 'focus_animal.dart';
import 'sprites.dart';

/// Animal de perfil corriendo (minijuego), con los sprites del proyecto. `phase` avanza con la distancia recorrida.
class SideRunner extends StatelessWidget {
  final Animal animal;
  final double size, phase;
  final bool air, sad;
  const SideRunner({super.key, required this.animal, required this.size, required this.phase, this.air = false, this.sad = false});

  static const _keys = {
    Animal.cerdo: 'run_pig',
    Animal.unicornio: 'run_unicorn',
    Animal.cocodrilo: 'run_dragon',
    Animal.tigre: 'run_tiger',
  };

  @override
  Widget build(BuildContext context) {
    final bob = air ? 0.0 : sin(phase * 2).abs() * size * 0.05;
    Widget img = Image.memory(sprite(_keys[animal]!),
        fit: BoxFit.contain,
        alignment: const Alignment(0, 0.7),
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium);
    if (sad) img = ColorFiltered(colorFilter: const ColorFilter.mode(Color(0x66FF6B6B), BlendMode.srcATop), child: img);
    return SizedBox(
      width: size * 1.4,
      height: size * 1.4,
      child: Stack(children: [
        Positioned.fill(
            child: Transform.translate(
                offset: Offset(0, -bob),
                child: Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(-1, 1, 1), child: img))),
      ]),
    );
  }
}
