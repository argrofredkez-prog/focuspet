import 'package:flutter/material.dart';
import 'animal_background.dart';
import 'data.dart';
import 'draw.dart';
import 'focus_animal.dart';
import 'widgets.dart';

class ShopScreen extends StatefulWidget {
  final Animal animal;
  const ShopScreen({super.key, required this.animal});
  @override
  State<ShopScreen> createState() => _ShopState();
}

class _ShopState extends State<ShopScreen> {
  Animal get a => widget.animal;
  void _msg(String t) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  void _buy(Item it) {
    if (store.coins < it.cost) {
      _msg('Te faltan monedas 🪙');
      return;
    }
    store.coins = store.coins - it.cost;
    store.setInv(it.id, store.inv(it.id) + 1);
    setState(() {});
  }

  Widget _tile(Item it, String sub, List<Widget> actions) => ListTile(
        leading: it.kind == 'scene'
            ? ScenePreview(animal: a, scene: sceneIdx[it.id] ?? 4)
            : SizedBox(width: 40, child: Center(child: itemIcon(it))),
        title: Text(it.name),
        subtitle: Text(sub),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: actions),
      );

  Widget _buyBtn(Item it) =>
      FilledButton.tonal(onPressed: () => _buy(it), child: Text('🪙 ${it.cost}'));

  // color y estampado del atuendo del adulto
  Widget _outfit() {
    final col = store.p.getInt('ocol_${a.name}');
    final pat = store.p.getInt('opat_${a.name}') ?? 0;
    return ListView(padding: const EdgeInsets.all(14), children: [
      Text(stageNow(a) == 3 ? 'Atuendo de tu animal adulto' : 'Se verá cuando tu animal sea adulto',
          style: const TextStyle(color: Colors.grey)),
      const SizedBox(height: 10),
      const Text('Color', style: TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Wrap(spacing: 10, runSpacing: 10, children: [
        GestureDetector(
            onTap: () => setState(() => store.p.remove('ocol_${a.name}')),
            child: CircleAvatar(
                radius: 18,
                backgroundColor: Colors.white,
                child: Text(col == null ? '✓' : '↺', style: const TextStyle(color: Colors.black87)))),
        for (final o in outfitColors)
          GestureDetector(
              onTap: () => setState(() => store.p.setInt('ocol_${a.name}', o[1] as int)),
              child: CircleAvatar(
                  radius: 18,
                  backgroundColor: Color(o[1] as int),
                  child: col == (o[1] as int) ? const Text('✓', style: TextStyle(color: Colors.grey)) : null)),
      ]),
      const SizedBox(height: 16),
      const Text('Estampado', style: TextStyle(fontWeight: FontWeight.w800)),
      Wrap(spacing: 8, children: [
        for (int i = 0; i < outfitPatterns.length; i++)
          ChoiceChip(
              label: Text(outfitPatterns[i]),
              selected: pat == i,
              onSelected: (_) => setState(() => store.p.setInt('opat_${a.name}', i))),
      ]),
    ]);
  }

  Widget _accs({bool baby = false}) {
    final worn = store.accIds(a);
    final order = baby
        ? ['head', 'neck', 'back', 'diaper', 'face', 'hand']
        : ['head', 'neck', 'glasses', 'eyes', 'face', 'back', 'hand', 'ride'];
    final all = allItems().where((i) => i.kind == 'acc' && i.id.startsWith('b_') == baby &&
        (a == Animal.unicornio || (i.id != 'b_muslin' && i.id != 'b_suit'))).toList();
    final rows = <Widget>[];
    if (baby) {
      rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Text(
              stageNow(a) == 1
                  ? 'Ropa y objetos para la etapa bebé 🍼'
                  : 'Solo se ven mientras tu animal es bebé 🍼',
              style: const TextStyle(color: Colors.grey))));
    }
    for (final sl in order) {
      final l = all.where((i) => i.slot == sl).toList();
      if (l.isEmpty) continue;
      rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
          child: Text((slotNames[sl] ?? sl).toUpperCase(),
              style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.grey))));
      for (final it in l) {
        rows.add(_tile(it, worn.contains(it.id) ? 'Puesto' : 'Tienda', [
          if (store.inv(it.id) < 1)
            _buyBtn(it)
          else if (worn.contains(it.id))
            OutlinedButton(
                onPressed: () {
                  store.unequip(a, it.id);
                  setState(() {});
                },
                child: const Text('Quitar'))
          else
            FilledButton(
                onPressed: () {
                  store.equip(a, it);
                  setState(() {});
                },
                child: const Text('Poner')),
        ]));
      }
    }
    return ListView(children: rows);
  }

  Widget _scenes() {
    final cur = store.scene(a);
    return ListView(children: [
      ListTile(
        leading: const Text('🏡', style: TextStyle(fontSize: 30)),
        title: const Text('Predeterminado'),
        subtitle: const Text('El paisaje de tu animal'),
        trailing: (cur < 4)
            ? const Text('En uso')
            : FilledButton(
                onPressed: () {
                  store.setScene(a, 0);
                  setState(() {});
                },
                child: const Text('Usar')),
      ),
      for (final it in catalog.where((i) => i.kind == 'scene'))
        _tile(it, 'Fondo', [
          if (store.inv(it.id) < 1)
            _buyBtn(it)
          else if (cur == sceneIdx[it.id])
            const Text('En uso')
          else
            FilledButton(
                onPressed: () {
                  store.setScene(a, sceneIdx[it.id]!);
                  setState(() {});
                },
                child: const Text('Usar')),
        ]),
    ]);
  }

  Widget _create() => ListView(children: [
        ListTile(
          leading: const Text('✏️', style: TextStyle(fontSize: 30)),
          title: const Text('Crear un artículo con un dibujo'),
          subtitle: const Text('Dibújalo y/o descríbelo (ej. «gorra azul con una A gigante»)'),
          onTap: () async {
            await Navigator.push(
                context, MaterialPageRoute(builder: (_) => const DrawScreen()));
            if (mounted) setState(() {});
          },
        ),
        for (final it in store.customs)
          ListTile(
            leading: SizedBox(width: 40, child: Center(child: itemIcon(it))),
            title: Text(it.name),
            subtitle: Text('Complemento (${slotNames[it.slot] ?? it.slot}) · 🪙 ${it.cost}'),
            trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () {
                  store.delCustom(it.id);
                  setState(() {});
                }),
          ),
      ]);

  @override
  Widget build(BuildContext context) => isMystery(a) ? _mystery() : _shopBody(context);

  Widget _mystery() => Scaffold(
      appBar: AppBar(title: const Text('Tienda 🛒')),
      body: const Center(
          child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('🥚 Tu huevo aún no ha nacido.\nVuelve cuando eclosione.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 18)))));

  Widget _shopBody(BuildContext context) => DefaultTabController(
        length: 5,
        child: Scaffold(
          appBar: AppBar(
            title: Text('Tienda 🛒   🪙 ${store.coins}'),
            bottom: const TabBar(isScrollable: true, tabs: [
              Tab(text: 'Complementos'),
              Tab(text: 'Bebé 🍼'),
              Tab(text: 'Atuendo 👔'),
              Tab(text: 'Fondos'),
              Tab(text: 'Crear ✏️'),
            ]),
          ),
          body: Column(children: [
            SizedBox(
              height: 170,
              child: Row(children: [
                Expanded(
                  child: FittedBox(
                    child: FocusAnimal(animal: a, size: 130, acc: store.accIds(a), scale: dressScale(a), stage: dressStage(a)),
                  ),
                ),
              ]),
            ),
            Expanded(child: TabBarView(children: [_accs(), _accs(baby: true), _outfit(), _scenes(), _create()])),
          ]),
        ),
      );
}
