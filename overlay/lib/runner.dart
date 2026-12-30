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
    Animal.cerdo: 'fr_pig',
    Animal.unicornio: 'fr_unicorn',
    Animal.cocodrilo: 'fr_dragon',
    Animal.tigre: 'fr_tiger',
  };

  @override
  Widget build(BuildContext context) {
    // 12 fotogramas por zancada; en el aire, el de suspensión
    final frame = air ? (animal == Animal.unicornio ? 4 : 5) : (phase * 0.9).floor() % 12;
    Widget img = Image.memory(sprite('${_keys[animal]!}$frame'),
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium);
    if (sad) img = ColorFiltered(colorFilter: const ColorFilter.mode(Color(0x66FF6B6B), BlendMode.srcATop), child: img);
    return SizedBox(
      width: size * 1.4,
      height: size * 1.4,
      // el lienzo es algo mayor que la caja para que el animal se vea grande; patas a ras de suelo
      child: OverflowBox(
          maxWidth: size * 1.9,
          maxHeight: size * 2.2,
          alignment: Alignment.bottomCenter,
          child: Padding(
              padding: EdgeInsets.only(bottom: size * 0.22),
              child: SizedBox(width: size * 1.8, height: size * 2.0, child: img))),
    );
  }
}
