import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'care.dart';
import 'care_core.dart';
import 'pets.dart';
import 'focus_animal.dart';

const kInk = Color(0xFF4A3B5C);
const emojiOf = {
  Animal.cerdo: '🐷',
  Animal.unicornio: '🦄',
  Animal.tigre: '🦁',
  Animal.cocodrilo: '🐲',
};

// Oscuridad nocturna 0..1: 0 de 8:00 a 18:00; sube hasta 21:00; máxima hasta las 5:00; baja hasta las 8:00
double nightLevel() {
  final n = DateTime.now();
  final h = n.hour + n.minute / 60;
  if (h >= 21 || h < 5) return 1.0;
  if (h >= 18) return (h - 18) / 3;
  if (h < 8) return 1 - (h - 5) / 3;
  return 0.0;
}

Color inkFor(Animal a, int scene) {
  final secret = isMystery(a); // el huevo misterioso no revela el animal por el color del texto
  return ((!secret && (a == Animal.cocodrilo || scene == 2 || scene == 6 || scene == 16 || scene == 19)) ||
          nightLevel() >= 0.5)
      ? Colors.white
      : kInk;
}

class Item {
  final String id, name, emoji, kind, slot; // kind: food | acc | scene ; slot: head | eyes | neck
  final int price, hunger, xp;
  final Animal? animal;
  final Uint8List? img; // dibujo propio (PNG)
  const Item(this.id, this.name, this.emoji, this.price, this.kind,
      {this.hunger = 0, this.xp = 0, this.animal, this.slot = '', this.img});
  // precio real en monedas (x2,5, redondeado a múltiplos de 5)
  bool get exclusive => CareCfg.exclusiveIds.contains(id);
  int get cost =>
      ((price / 2).round() * 5 * CareCfg.shopPriceFactor * (exclusive ? CareCfg.exclusiveFactor : 1.0)).round();
}

const catalog = <Item>[
  // Complementos
  Item('a_flower', 'Flor', '🌸', 20, 'acc', slot: 'head'),
  Item('a_bow', 'Lazo', '🎀', 30, 'acc', slot: 'head'),
  Item('a_headphones', 'Auriculares', '🎧', 45, 'acc', slot: 'head'),
  Item('a_hat', 'Sombrero', '🎩', 50, 'acc', slot: 'head'),
  Item('a_crown', '✨ Corona', '👑', 80, 'acc', slot: 'head'),
  Item('a_scarf', 'Bufanda', '🧣', 25, 'acc', slot: 'neck'),
  Item('a_bowtie', 'Pajarita', '👔', 35, 'acc', slot: 'neck'),
  Item('a_wizard', 'Sombrero de mago', '🧙', 70, 'acc', slot: 'head'),
  Item('a_chef', 'Gorro de chef', '👨‍🍳', 45, 'acc', slot: 'head'),
  Item('a_antlers', 'Astas de reno', '🦌', 55, 'acc', slot: 'head'),
  Item('a_halo', '✨ Aureola', '😇', 60, 'acc', slot: 'head'),
  Item('a_pirate', 'Parche pirata', '🏴‍☠️', 40, 'acc', slot: 'eyes'),
  Item('a_mustache', 'Bigote', '🥸', 30, 'acc', slot: 'face'),
  Item('a_cape', '✨ Capa de superhéroe', '🦸', 90, 'acc', slot: 'back'),
  Item('a_wings', '✨ Alas de ángel', '👼', 100, 'acc', slot: 'back'),
  Item('a_balloon', 'Globo', '🎈', 35, 'acc', slot: 'hand'),
  // Gorros
  Item('a_beanie', 'Gorro de lana', '🧶', 35, 'acc', slot: 'head'),
  Item('a_cap', 'Gorra', '🧢', 40, 'acc', slot: 'head'),
  Item('a_santa', 'Gorro navideño', '🎅', 45, 'acc', slot: 'head'),
  // gafas (etapas adolescente y adulta)
  Item('g_heart', 'Gafas de corazón', '😍', 45, 'acc', slot: 'glasses'),
  Item('g_star', 'Gafas de estrella', '🤩', 45, 'acc', slot: 'glasses'),
  Item('g_sun', 'Gafas de sol', '🕶️', 40, 'acc', slot: 'glasses'),
  Item('g_square', 'Gafas cuadradas', '👓', 35, 'acc', slot: 'glasses'),
  // objetos exclusivos (según las imágenes del proyecto)
  Item('a_skates', '✨ Patines', '🛼', 120, 'acc', slot: 'ride'),
  Item('a_scooter', '✨ Patinete', '🛴', 160, 'acc', slot: 'ride'),
  Item('a_surf', '✨ Tabla de surf', '🏄', 180, 'acc', slot: 'ride'),
  Item('a_car', '✨ Coche descapotable', '🏎️', 320, 'acc', slot: 'ride'),
  // ropa y objetos de la etapa bebé
  Item('b_muslin', 'Muselina', '☁️', 14, 'acc', slot: 'back'),
  Item('b_suit', 'Trajecito y gorro', '🌈', 18, 'acc', slot: 'back'),
  Item('b_bonnet', 'Gorrito de bebé', '👶', 12, 'acc', slot: 'head'),
  Item('b_bib', 'Babero', '💧', 10, 'acc', slot: 'neck'),
  Item('b_diaper', 'Pañal', '🩲', 8, 'acc', slot: 'diaper'),
  Item('b_pacifier', 'Chupete', '🍼', 6, 'acc', slot: 'face'),
  Item('b_bottle', 'Biberón', '🍼', 8, 'acc', slot: 'hand'),
  Item('b_rattle', 'Sonajero', '🔔', 9, 'acc', slot: 'hand'),
  Item('b_teddy', 'Osito de peluche', '🧸', 16, 'acc', slot: 'hand'),
  Item('a_cowboy', 'Sombrero vaquero', '🤠', 55, 'acc', slot: 'head'),
  Item('a_sunhat', 'Pamela', '👒', 40, 'acc', slot: 'head'),
  Item('a_bunny', 'Orejas de conejo', '🐰', 35, 'acc', slot: 'head'),
  Item('a_graduate', 'Birrete', '🎓', 60, 'acc', slot: 'head'),
  // Botas y zapatos
  // Ropa
  // Diademas y tiaras
  Item('a_hb_star', 'Diadema de estrellas', '⭐', 40, 'acc', slot: 'head'),
  Item('a_hb_heart', 'Diadema de corazones', '💗', 40, 'acc', slot: 'head'),
  Item('a_hb_flower', 'Diadema de flores', '🌼', 45, 'acc', slot: 'head'),
  Item('a_hb_cat', 'Diadema de gatito', '🐱', 45, 'acc', slot: 'head'),
  Item('a_hb_rainbow', 'Diadema arcoíris', '🌈', 50, 'acc', slot: 'head'),
  Item('a_tiara', '✨ Tiara', '💎', 75, 'acc', slot: 'head'),
  // Gorras y gorros nuevos
  Item('a_cap_pink', 'Gorra rosa', '🧢', 40, 'acc', slot: 'head'),
  Item('a_cap_blue', 'Gorra azul', '🧢', 40, 'acc', slot: 'head'),
  Item('a_cap_rainbow', 'Gorra arcoíris', '🧢', 50, 'acc', slot: 'head'),
  Item('a_pompom', 'Gorro con pompón', '🧶', 45, 'acc', slot: 'head'),
  Item('a_beret', 'Boina', '🎨', 40, 'acc', slot: 'head'),
  Item('a_bucket', 'Gorro de pescador', '🎣', 40, 'acc', slot: 'head'),
  // Camisetas nuevas
  // Vestidos nuevos
  // Más complementos
  Item('a_necklace', 'Collar de perlas', '📿', 45, 'acc', slot: 'neck'),
  Item('a_neck_heart', 'Collar de corazón', '💖', 40, 'acc', slot: 'neck'),
  Item('a_neck_bell', 'Cascabel', '🔔', 30, 'acc', slot: 'neck'),
  Item('a_wand', 'Varita mágica', '🪄', 60, 'acc', slot: 'hand'),
  Item('a_lolli', 'Piruleta gigante', '🍭', 35, 'acc', slot: 'hand'),
  Item('a_butterfly', '✨ Alas de mariposa', '🦋', 95, 'acc', slot: 'back'),
  Item('a_backpack', 'Mochila', '🎒', 55, 'acc', slot: 'back'),
  Item('a_stickers', 'Pegatinas de estrella', '✨', 25, 'acc', slot: 'face'),
  Item('a_freckles', 'Pecas', '🟤', 20, 'acc', slot: 'face'),
  // Fondos kawaii
  Item('s_candy', 'Mundo de caramelo', '🍭', 60, 'scene'),
  Item('s_cloud', 'Nubes de algodón', '☁️', 60, 'scene'),
  Item('s_galaxy', '✨ Galaxia kawaii', '🪐', 90, 'scene'),
  Item('s_sea', 'Fondo del mar', '🐠', 70, 'scene'),
  Item('s_mush', 'Bosque de setas', '🍄', 70, 'scene'),
  Item('s_bakery', 'Pastelería', '🧁', 80, 'scene'),
  Item('s_winter', 'Invierno kawaii', '⛄', 70, 'scene'),
  Item('s_jungle', 'Selva tropical', '🦜', 80, 'scene'),
  Item('s_falls', 'Cascada de la selva', '🐸', 85, 'scene'),
  Item('s_meadow', 'Pradera florida', '🌼', 75, 'scene'),
  Item('s_balloons', 'Pradera de globos', '🎈', 80, 'scene'),
  Item('s_farm', 'Granja feliz', '🐮', 75, 'scene'),
  Item('s_space', '✨ Universo', '🚀', 95, 'scene'),
  Item('s_desert', 'Desierto', '🌵', 70, 'scene'),
  Item('s_autumn', 'Bosque de otoño', '🍂', 75, 'scene'),
  Item('s_city', 'Ciudad de noche', '🌃', 90, 'scene'),
  Item('s_lake', 'Lago sereno', '🦢', 80, 'scene'),
  Item('s_lakesun', 'Lago al atardecer', '🌅', 85, 'scene'),
  Item('s_beach', 'Playa soleada', '🏖️', 80, 'scene'),
  Item('s_beachsun', 'Playa al atardecer', '🌇', 85, 'scene'),
  Item('s_paradise', '✨ Paraíso tropical', '🦩', 90, 'scene'),
  Item('s_lagoon', '✨ Laguna cristalina', '🐢', 90, 'scene'),
];


const sceneIdx = {'s_candy': 4, 's_cloud': 5, 's_galaxy': 6, 's_sea': 7, 's_mush': 8, 's_bakery': 9, 's_winter': 10, 's_jungle': 11, 's_falls': 12, 's_meadow': 13, 's_balloons': 14, 's_farm': 15, 's_space': 16, 's_desert': 17, 's_autumn': 18, 's_city': 19, 's_lake': 20, 's_lakesun': 21, 's_beach': 22, 's_beachsun': 23, 's_paradise': 24, 's_lagoon': 25};
const slotNames = {
  'head': 'cabeza',
  'eyes': 'ojos',
  'neck': 'cuello',
  'face': 'cara',
  'back': 'espalda',
  'hand': 'mano',
  'body': 'cuerpo',
  'feet': 'pies',
  'diaper': 'pañal',
  'ride': 'vehículo',
  'glasses': 'gafas',
};

// Atuendo del adulto: colores y estampados personalizables
const outfitColors = <List<Object>>[
  ['Negro', 0xFF2E2B35],
  ['Azul', 0xFF2F4F8F],
  ['Gris', 0xFF6B6F7B],
  ['Blanco', 0xFFF2F2F7],
  ['Morado', 0xFF6A5BB0],
  ['Verde', 0xFF3E8E6B],
  ['Rojo', 0xFFB5384B],
  ['Amarillo', 0xFFE8B23A],
  ['Rosa', 0xFFF28FB5],
];
const outfitPatterns = ['Lisa', 'Estrellas', 'Llamas', 'Rayas', 'Corazones', 'Lunares', 'Lunas'];
const modeNames = ['Estudiar', 'Estudiar', 'Dormir'];
const modeEmoji = ['📚', '📚', '😴'];
// Evolución: 0 huevo, 1 pequeño, 2 mediano, 3 grande. XP = minutos de concentración acumulados
const stageNames = ['Huevo 🥚', 'Pequeño', 'Mediano', 'Grande'];
const stageScale = [1.0, 0.7, 0.84, 1.0];
int stageOf(int xp) => CareCfg.stageOfXp(xp); // etapas por nivel (CONFIG en care_core.dart)
int stageNow(Animal a) {
  final s = stageOf(store.xp(a));
  final bk = 'born_${a.name}', tk = 'teen_${a.name}';
  if (s == 0) {
    if (store.p.containsKey(bk)) store.p.remove(bk);
    if (store.p.containsKey(tk)) store.p.remove(tk);
    return 0;
  }
  // quien ya era adulto con el umbral anterior (o ya está marcado) no retrocede
  final mark = store.p.getInt(bk);
  if (mark == 0 || (mark == null && store.xp(a) >= CareCfg.oldAdultXp)) {
    if (mark == null) store.p.setInt(bk, 0);
    return 3;
  }
  // además de XP, bebé y adolescente duran unos días (los adultos que ya existían no retroceden)
  final now = DateTime.now().millisecondsSinceEpoch;
  const day = 86400000;
  var born = store.p.getInt(bk);
  if (born == null) {
    born = now;
    store.p.setInt(bk, born);
  }
  if (s == 1 || now - born < CareCfg.babyDays * day) return 1;
  var teen = store.p.getInt(tk);
  if (teen == null) {
    teen = now;
    store.p.setInt(tk, teen);
  }
  return (s == 2 || now - teen < CareCfg.teenDays * day) ? 2 : 3;
}

/// Huevo aún sin eclosionar del animal que está creciendo: no se revela cuál es (ni por color, fondo, tienda ni mascota).
bool isMystery(Animal a) => a == store.growing && stageNow(a) == 0;
String animalTitle(Animal a) => isMystery(a) ? 'Huevo misterioso 🥚' : animalLabels[a]!;

String? evolutionMessage(Animal a, int before, int after) {
  if (after <= before) return null;
  var m = before == 0
      ? '🐣 ¡Ha nacido tu ${animalLabels[a]}!'
      : '✨ ¡Tu ${animalLabels[a]} ha evolucionado: ${stageNames[after]}!';
  if (after == 3) {
    final next = store.growing;
    m += (next != null && next != a)
        ? '\n🥚 ¡Ha aparecido un nuevo huevo misterioso!'
        : '\n🏆 ¡Ya tienes los 4 animales adultos!';
  }
  return m;
}
double animalScale(Animal a) => stageScale[stageNow(a)];
int dressStage(Animal a) => stageNow(a) < 1 ? 1 : stageNow(a);
double dressScale(Animal a) => stageScale[stageNow(a) < 1 ? 1 : stageNow(a)]; // la tienda enseña el animal vestido, aunque sea huevo
double eggProg(Animal a) => (store.xp(a) / CareCfg.hatchXp).clamp(0.0, 1.0).toDouble();

List<Item> allItems() => [...catalog, ...store.customs.where((i) => i.slot != 'body' && i.slot != 'feet')];
Item itemById(String id) =>
    allItems().firstWhere((i) => i.id == id, orElse: () => catalog.first);

// Escena efectiva: los fondos kawaii comprados (4+); si no, el paisaje propio del animal
int effScene(Animal a) {
  final s = store.scene(a);
  return s >= 4 ? s : 0;
}

late Store store;
double dimLevel = 0.25; // atenuación de los fondos (0 = nada)
final ValueNotifier<bool> darkMode = ValueNotifier<bool>(true);

class Store {
  final SharedPreferences p;
  Store(this.p);

  int get coins => p.getInt('coins') ?? 0;
  set coins(int v) {
    p.setInt('coins', v < 0 ? 0 : v); // nunca negativas
  }

  bool get strict => p.getBool('strict') ?? true;
  // apps permitidas en modo no estricto, por estado (0 estudiar)
  // Apps permitidas (máx. 3): lista única y estable, igual en todas las versiones (se migra de claves antiguas)
  List<String> allowedFor(int mode) =>
      p.getStringList('allowed_apps') ?? p.getStringList('allowed_$mode') ?? p.getStringList('allowed') ?? <String>[];
  void setAllowed(int mode, List<String> l) {
    p.setStringList('allowed_apps', l);
    p.setStringList('allowed_$mode', l);
  }

  double get bright => p.getDouble('bright') ?? 0.6;
  bool get blockNotifs => p.getBool('dnd') ?? true;

  // Avisos diarios (minutos del día; -1 = desactivado). 1 dormir, 3 estudiar, 4 repasar;
  // 5 y 7 son el 2.º aviso de dormir y estudiar
  int rem(int id) => p.getInt('r$id') ?? (id == 1 ? 1410 : -1);

  // Minutos por estado (0 estudiar, 2 dormir)
  String _day() {
    final n = DateTime.now();
    return '${n.year}${n.month}${n.day}';
  }

  int minsToday(int mode) => p.getInt('d${_day()}_$mode') ?? 0;
  int minsTotal(int mode) => p.getInt('t_$mode') ?? 0;
  void addMins(int mode, int m) {
    p.setInt('d${_day()}_$mode', minsToday(mode) + m);
    p.setInt('t_$mode', minsTotal(mode) + m);
  }

  int inv(String id) => p.getInt('inv_$id') ?? 0;
  void setInv(String id, int v) {
    p.setInt('inv_$id', v);
  }

  int xp(Animal a) => p.getInt('xp_${a.name}') ?? 0;
  void addXp(Animal a, int v) {
    p.setInt('xp_${a.name}', max(0, xp(a) + v)); // la XP nunca baja de 0
  }

  // ---------- animales: solo uno crece cada vez (orden aleatorio; el primero es un huevo misterioso) ----------
  List<Animal>? _order;
  List<Animal> get order {
    final cached = _order;
    if (cached != null) return cached;
    final saved = p.getStringList('anim_order');
    if (saved != null && saved.length == Animal.values.length) {
      final l = <Animal>[];
      for (final n in saved) {
        for (final a in Animal.values) {
          if (a.name == n && !l.contains(a)) l.add(a);
        }
      }
      if (l.length == Animal.values.length) {
        _order = l;
        return l;
      }
    }
    final l = [...Animal.values]..shuffle();
    p.setStringList('anim_order', [for (final a in l) a.name]);
    for (final a in Animal.values) {
      p.setInt('xp_${a.name}', 0); // la XP antigua no cuenta en la nueva progresión
    }
    _order = l;
    return l;
  }

  /// El animal que está creciendo ahora (el único con necesidades); null si ya son adultos los 4.
  Animal? get growing {
    for (final a in order) {
      if (stageNow(a) < 3) return a;
    }
    return null;
  }

  /// Animal que recibe la XP de las sesiones.
  Animal get xpAnimal => growing ?? order.last;

  /// Solo el animal que crece tiene necesidades; con los 4 adultos (casa compartida) las tienen todos.
  bool simulated(Animal a) {
    final g = growing;
    return stageNow(a) > 0 && (g == null || g == a);
  }

  bool unlocked(Animal a) {
    final g = growing;
    return g == null || order.indexOf(a) <= order.indexOf(g);
  }

  Animal pickable(int? idx) {
    final a = (idx != null && idx >= 0 && idx < Animal.values.length) ? Animal.values[idx] : null;
    if (a != null && unlocked(a)) return a;
    return growing ?? order.last;
  }

  // Complementos puestos (uno por zona: cabeza, ojos, cuello)
  List<String> accIds(Animal a) {
    final s = p.getString('acc_${a.name}') ?? '';
    if (s.isEmpty) return <String>[];
    final ok = {for (final i in allItems()) i.id}; // los objetos retirados (cuerpo, pies...) ya no se llevan
    return s.split(',').where(ok.contains).toList();
  }

  void setAccIds(Animal a, List<String> l) {
    p.setString('acc_${a.name}', l.join(','));
  }

  void equip(Animal a, Item it) {
    final l = accIds(a)..removeWhere((id) => itemById(id).slot == it.slot);
    l.add(it.id);
    setAccIds(a, l);
  }

  void unequip(Animal a, String id) {
    setAccIds(a, accIds(a)..remove(id));
  }

  int scene(Animal a) => p.getInt('scene_${a.name}') ?? 0;
  void setScene(Animal a, int v) {
    p.setInt('scene_${a.name}', v);
  }

  // Hambre 0..100: la lleva el sistema de cuidados (care.dart)
  double hunger(Animal a) => Care.of(a).s.hunger;

  void feed(Animal a, int amount) {
    final c = Care.of(a);
    c.s.hunger = (c.s.hunger + amount).clamp(0.0, 100.0).toDouble();
    c.save();
  }

  // ---------- artículos creados con dibujos ----------
  List<Item>? _cc;

  List<Map<String, dynamic>> _rawCustoms() {
    final s = p.getString('customs');
    if (s == null) return [];
    return [for (final m in jsonDecode(s) as List<dynamic>) Map<String, dynamic>.from(m as Map)];
  }

  List<Item> get customs {
    final cached = _cc;
    if (cached != null) return cached;
    final l = [
      for (final m in _rawCustoms())
        Item(m['id'] as String, m['name'] as String, '', m['kind'] == 'food' ? 12 : 25,
            m['kind'] as String,
            hunger: m['kind'] == 'food' ? 20 : 0,
            xp: m['kind'] == 'food' ? 5 : 0,
            slot: m['slot'] as String,
            img: base64Decode(m['png'] as String))
    ];
    _cc = l;
    return l;
  }

  void addCustom(String name, String kind, String slot, Uint8List png) {
    final raw = _rawCustoms();
    raw.add({
      'id': 'c_${DateTime.now().millisecondsSinceEpoch}',
      'name': name,
      'kind': kind,
      'slot': slot,
      'png': base64Encode(png),
    });
    p.setString('customs', jsonEncode(raw));
    _cc = null;
  }

  void delCustom(String id) {
    for (final a in Animal.values) {
      setAccIds(a, accIds(a)..remove(id));
    }
    final raw = _rawCustoms()..removeWhere((m) => m['id'] == id);
    p.setString('customs', jsonEncode(raw));
    _cc = null;
  }

  // ---------- repasos (curva del olvido) ----------
  List<Map<String, dynamic>> topics() {
    final s = p.getString('topics');
    if (s == null) return [];
    return [for (final m in jsonDecode(s) as List<dynamic>) Map<String, dynamic>.from(m as Map)];
  }

  void saveTopics(List<Map<String, dynamic>> l) {
    p.setString('topics', jsonEncode(l));
  }

  // 14 días tras el 1.º estudio, 30 tras el 2.º, y 30 en adelante (mensual)
  String get intervalsText {
    final s = p.getString('intervals');
    return (s == null || s == '14,30,60,120,180') ? '14,30' : s;
  }

  List<int> get intervals {
    final l = <int>[];
    for (final e in intervalsText.split(',')) {
      final v = int.tryParse(e.trim()) ?? 0;
      if (v > 0) l.add(v);
    }
    return l.isEmpty ? <int>[14] : l;
  }

  // Fecha del próximo repaso: último estudio + intervalo según nº de veces estudiado
  DateTime dueDate(Map<String, dynamic> t) {
    final iv = intervals;
    final n = t['n'] as int;
    final days = iv[min(max(n - 1, 0), iv.length - 1)];
    final last = DateTime.fromMillisecondsSinceEpoch(t['last'] as int);
    return DateTime(last.year, last.month, last.day + days);
  }

  int daysLeft(Map<String, dynamic> t) {
    final d = dueDate(t);
    final now = DateTime.now();
    return DateTime.utc(d.year, d.month, d.day)
        .difference(DateTime.utc(now.year, now.month, now.day))
        .inDays;
  }

  int get dueCount => topics().where((t) => daysLeft(t) <= 0).length;

  // ---------- estados de ánimo (clave 'aaaa-mm-dd' -> {m: 0..4, n: nota}) ----------
  Map<String, dynamic> moods() {
    final s = p.getString('moods');
    return s == null ? <String, dynamic>{} : Map<String, dynamic>.from(jsonDecode(s) as Map);
  }

  void setMood(String key, List<int> tags, String note) {
    final all = moods();
    all[key] = {'t': tags, 'n': note};
    p.setString('moods', jsonEncode(all));
  }

  void delMood(String key) {
    final all = moods()..remove(key);
    p.setString('moods', jsonEncode(all));
  }

  // ---------- ciclo: [{s: inicio (ms UTC), d: días de regla, ov: ovulación (ms) o null}] ----------
  List<Map<String, dynamic>> cycles() {
    final s = p.getString('cycles');
    if (s == null) return [];
    return [for (final m in jsonDecode(s) as List<dynamic>) Map<String, dynamic>.from(m as Map)];
  }

  void saveCycles(List<Map<String, dynamic>> l) {
    p.setString('cycles', jsonEncode(l));
  }
}

const defaultPhrases = [
  '¡Tú puedes! Ya llevas parte del camino 💪',
  'Respira. Un poco más y lo logras ✨',
  'Tu yo del futuro te dará las gracias 💖',
  'Ahora no toca el móvil, toca brillar 🌟',
];

List<String> loadPhrases() =>
    List<String>.from(store.p.getStringList('phrases') ?? defaultPhrases);

void savePhrases(List<String> l) {
  store.p.setStringList('phrases', l);
}
