// Núcleo del sistema de cuidados: CONFIG + estado persistente + motor de simulación.
// No depende de Flutter ni de la interfaz: toda la lógica es determinista y está aquí.
import 'dart:convert';
import 'dart:math';

class CareItem {
  final String id, emoji, name, kind; // kind: food | potion
  final int price, xp, minLevel;
  final double hunger, happiness, health, energy;
  const CareItem(this.id, this.emoji, this.name, this.kind, this.price,
      {this.hunger = 0, this.happiness = 0, this.health = 0, this.energy = 0, this.xp = 0, this.minLevel = 1});
}

class CareHue {
  final int deg;
  final String name;
  final int minLevel, price;
  const CareHue(this.deg, this.name, this.minLevel, this.price);
}

class CareReward {
  final int coins, xp;
  final bool capped;
  const CareReward(this.coins, this.xp, this.capped);
}

/// CONFIG: todos los números de balanceo en un único sitio.
class CareCfg {
  CareCfg._();
  static const int schemaVersion = 1;

  // ---- tiempo ----
  static const double fixedDelta = 1.0; // paso fijo de simulación (s)
  static const double offlineStep = 30.0; // paso al recuperar una ausencia larga (s)
  static const double offlineThreshold = 120.0; // desde aquí se considera ausencia (s)
  static const double maxOfflineSeconds = 86400.0; // máximo procesado de golpe: 24 h
  static const double summaryMinSeconds = 600.0; // resumen de ausencia a partir de 10 min
  static const double timeScale = 0.05; // 1.0 = ritmo del diseño original; 0.05 = 20 veces más lento (app de estudio)

  // ---- ritmo por segundo (a timeScale = 1) ----
  static const double awakeEnergy = -0.05;
  static const double awakeHunger = -0.08;
  static const double awakeHygiene = -0.04;
  static const double sleepEnergy = 0.25;
  static const double sleepHunger = -0.03;
  static const double happinessDecay = -0.02;
  static const double healthLoss = -0.15;

  // ---- umbrales y límites ----
  static const double statMax = 100.0;
  static const double criticalBelow = 20.0; // hambre o higiene < 20 → pierde salud
  static const double dirtStep = 20.0; // cada 20 puntos de higiene perdidos aparece una mancha
  static const int maxDirt = 5;

  // ---- inicio ----
  static const double startHunger = 80.0, startHygiene = 80.0, startEnergy = 80.0;
  static const double startHealth = 100.0, startHappiness = 70.0;
  static const Map<String, int> starterInventory = {'cn_basic': 3, 'cn_hp': 1, 'cn_pe': 1};

  // ---- interacción directa ----
  static const int interactionCooldownMs = 3000;
  static const double petHappiness = 2.0;
  static const int petXp = 1;
  static const int petXpDailyCap = 10; // las caricias no se pueden «farmear»

  // ---- limpieza ----
  static const double scrubHygienePerPx = 0.12;
  static const double scrubPxPerStain = 120.0;
  static const int xpPerStain = 2;

  // ---- progresión (nivel = XP acumulada; etapas por nivel) ----
  static const int xpBase = 40, xpGrowth = 5; // xpNeeded(nivel) = 40 + 5 · nivel
  static const int hatchXp = 30; // el huevo eclosiona con 30 XP
  static const int juvenileLevel = 5, adultLevel = 15;

  // ---- estudio: el tiempo de estudio da monedas y XP ----
  static const double minutesPerCoin = 5.0, sleepMinutesPerCoin = 20.0;
  static const double softFactor = 0.4; // modo no estricto
  static const List<List<double>> longSession = [
    [120, 1.4],
    [60, 1.25],
    [30, 1.1],
  ]; // [más de X minutos, multiplicador]
  static const double studyXpPerMinute = 0.5, sleepXpFactor = 0.25;

  // ---- minijuegos ----
  static const double pointsPerCoin = 20.0, pointsPerXp = 50.0;
  static const int minigameDailyCoinCap = 15; // el estudio sigue siendo la fuente principal de monedas
  static const double gameHappiness = 15.0, gameEnergy = -10.0;
  static const int fruitLives = 3, fruitPoints = 10;
  static const double fruitSpeed0 = 0.30, fruitSpeedGain = 0.002; // fracción de pantalla por segundo (+ por punto)
  static const double fruitSpawn0 = 0.9, fruitSpawnMin = 0.35, fruitSpawnGain = 0.0025;
  static const double fruitBad0 = 0.15, fruitBadMax = 0.35, fruitBadGain = 0.0017;

  // ---- objetos de la tienda (comida y pociones) ----
  static const List<CareItem> items = [
    CareItem('cn_water', '💧', 'Agua', 'food', 3, hunger: 10, health: 3, xp: 2),
    CareItem('cn_basic', '🍎', 'Manzana', 'food', 8, hunger: 25, xp: 5),
    CareItem('cn_sweet', '🍬', 'Caramelo', 'food', 6, hunger: 8, happiness: 20, xp: 2),
    CareItem('cn_soup', '🍲', 'Sopa', 'food', 14, hunger: 20, health: 15, xp: 5, minLevel: 2),
    CareItem('cn_prem', '🍰', 'Tarta', 'food', 20, hunger: 50, happiness: 5, xp: 8, minLevel: 3),
    CareItem('cn_hp', '💊', 'Poción de salud', 'potion', 30, health: 50, xp: 3),
    CareItem('cn_pe', '⚡', 'Poción de energía', 'potion', 24, energy: 40, xp: 3),
  ];

  // ---- colores del cuerpo (cosméticos) ----
  static const List<CareHue> hues = [
    CareHue(0, 'Original', 1, 0),
    CareHue(50, 'Dorado', 2, 60),
    CareHue(120, 'Verde', 4, 60),
    CareHue(200, 'Azul', 7, 60),
    CareHue(280, 'Violeta', 10, 60),
  ];

  static CareItem item(String id) => items.firstWhere((i) => i.id == id);

  // ---- fórmulas ----
  static int xpNeeded(int level) => xpBase + xpGrowth * level;

  static int levelOf(int xp) {
    var l = 1, left = max(0, xp);
    while (left >= xpNeeded(l)) {
      left -= xpNeeded(l);
      l++;
    }
    return l;
  }

  static int xpIntoLevel(int xp) {
    var l = 1, left = max(0, xp);
    while (left >= xpNeeded(l)) {
      left -= xpNeeded(l);
      l++;
    }
    return left;
  }

  /// 0 huevo · 1 pequeño · 2 mediano · 3 grande
  static int stageOfXp(int xp) {
    if (xp < hatchXp) return 0;
    final l = levelOf(xp);
    return l >= adultLevel ? 3 : (l >= juvenileLevel ? 2 : 1);
  }

  static int studyCoins(int minutes, {required bool sleep, required bool strict}) {
    var mult = 1.0;
    for (final r in longSession) {
      if (minutes > r[0]) {
        mult = r[1];
        break;
      }
    }
    final base = sleep ? minutes / sleepMinutesPerCoin : minutes / minutesPerCoin * mult;
    return max(1, (base * (strict ? 1.0 : softFactor)).round());
  }

  static int studyXp(int minutes, {required bool sleep, required bool strict}) =>
      max(1, (minutes * studyXpPerMinute * (sleep ? sleepXpFactor : 1.0) * (strict ? 1.0 : softFactor)).round());

  static CareReward reward(int score, int coinsToday) {
    final raw = (score / pointsPerCoin).floor();
    final room = max(0, minigameDailyCoinCap - coinsToday);
    final coins = min(raw, room);
    return CareReward(coins, (score / pointsPerXp).floor(), raw > room);
  }
}

// ======================= ESTADO =======================
class CareState {
  double hunger, hygiene, energy, health, happiness;
  bool lightOn;
  int dirtLevel;
  int lastUpdatedAt;
  int lastInteractionAt = 0;
  double scrubAcc = 0;
  double _acc = 0;
  Map<String, double> absence = {};
  double absenceSeconds = 0;

  CareState(this.lastUpdatedAt)
      : hunger = CareCfg.startHunger,
        hygiene = CareCfg.startHygiene,
        energy = CareCfg.startEnergy,
        health = CareCfg.startHealth,
        happiness = CareCfg.startHappiness,
        lightOn = true,
        dirtLevel = 0;

  bool get critical => health <= 0;

  Map<String, double> snapshot() => {
        'hunger': hunger,
        'hygiene': hygiene,
        'energy': energy,
        'health': health,
        'happiness': happiness,
        'dirt': dirtLevel.toDouble(),
      };
}

// ======================= PERSISTENCIA (validación + migración) =======================
abstract class CareStorage {
  String? read(String key);
  void write(String key, String value);
}

class CareStore {
  final CareStorage io;
  final String key;
  CareStore(this.io, this.key);

  static double _n(dynamic v, double lo, double hi, double def) =>
      (v is num && v.isFinite) ? v.toDouble().clamp(lo, hi).toDouble() : def;

  static Map<String, dynamic> _migrate(Map<String, dynamic> j) {
    var v = j['version'] is num ? (j['version'] as num).toInt() : 0;
    while (v < CareCfg.schemaVersion) {
      if (v == 0) {
        // formato previo sin versión: h, hi, e, s, f, l, m, t
        j = {
          'stats': {
            'hunger': j['h'],
            'hygiene': j['hi'],
            'energy': j['e'],
            'health': j['s'],
            'happiness': j['f'],
          },
          'lightOn': j['l'],
          'dirtLevel': j['m'],
          'lastUpdatedAt': j['t'],
        };
      }
      v++;
    }
    return j;
  }

  CareState load(int nowMs) {
    final s = CareState(nowMs);
    final raw = io.read(key);
    if (raw == null) return s;
    try {
      final d = jsonDecode(raw);
      if (d is! Map) return s;
      final m = _migrate(Map<String, dynamic>.from(d));
      final st = m['stats'] is Map ? Map<String, dynamic>.from(m['stats'] as Map) : <String, dynamic>{};
      s.hunger = _n(st['hunger'], 0, 100, s.hunger);
      s.hygiene = _n(st['hygiene'], 0, 100, s.hygiene);
      s.energy = _n(st['energy'], 0, 100, s.energy);
      s.health = _n(st['health'], 0, 100, s.health);
      s.happiness = _n(st['happiness'], 0, 100, s.happiness);
      s.lightOn = m['lightOn'] is bool ? m['lightOn'] as bool : true;
      s.dirtLevel = _n(m['dirtLevel'], 0, CareCfg.maxDirt.toDouble(), 0).round();
      final t = m['lastUpdatedAt'];
      s.lastUpdatedAt = (t is num && t > 0 && t <= nowMs) ? t.toInt() : nowMs;
      if (m['absence'] is Map) {
        (m['absence'] as Map).forEach((k, v) {
          if (v is num && v.isFinite) s.absence['$k'] = v.toDouble();
        });
      }
      s.absenceSeconds = _n(m['absenceSeconds'], 0, 1e9, 0);
    } catch (e) {
      return CareState(nowMs); // datos corruptos: partida nueva en lugar de fallar
    }
    return s;
  }

  void save(CareState s) {
    try {
      io.write(
          key,
          jsonEncode({
            'version': CareCfg.schemaVersion,
            'stats': {
              'hunger': s.hunger,
              'hygiene': s.hygiene,
              'energy': s.energy,
              'health': s.health,
              'happiness': s.happiness,
            },
            'lightOn': s.lightOn,
            'dirtLevel': s.dirtLevel,
            'lastUpdatedAt': s.lastUpdatedAt,
            'absence': s.absence,
            'absenceSeconds': s.absenceSeconds,
          }));
    } catch (e) {
      // sin almacenamiento: la partida sigue en memoria
    }
  }
}

// ======================= MOTOR DE SIMULACIÓN =======================
class SimulationEngine {
  SimulationEngine._();

  static double _cl(double v) => v.clamp(0.0, CareCfg.statMax).toDouble();

  /// Avanza el estado hasta `nowMs` con paso fijo. Si `simulate` es false (huevo) solo actualiza la marca de tiempo.
  static void catchUp(CareState s, int nowMs, {bool simulate = true}) {
    var dt = max(0.0, (nowMs - s.lastUpdatedAt) / 1000.0);
    s.lastUpdatedAt = nowMs;
    if (!simulate || dt <= 0) return;
    final offline = dt > CareCfg.offlineThreshold;
    dt = min(dt, CareCfg.maxOfflineSeconds);
    final before = s.snapshot();
    final step = offline ? CareCfg.offlineStep : CareCfg.fixedDelta;
    s._acc += dt;
    while (s._acc >= step) {
      tick(s, step);
      s._acc -= step;
    }
    if (dt >= CareCfg.summaryMinSeconds) {
      final after = s.snapshot();
      after.forEach((k, v) => s.absence[k] = (s.absence[k] ?? 0) + (v - before[k]!));
      s.absenceSeconds += dt;
    }
  }

  static void tick(CareState s, double step) {
    final k = CareCfg.timeScale * step;
    final h0 = (s.hygiene / CareCfg.dirtStep).floor();
    if (s.lightOn) {
      s.energy += CareCfg.awakeEnergy * k;
      s.hunger += CareCfg.awakeHunger * k;
      s.hygiene += CareCfg.awakeHygiene * k;
    } else {
      s.energy += CareCfg.sleepEnergy * k;
      s.hunger += CareCfg.sleepHunger * k;
    }
    if (s.hunger < CareCfg.criticalBelow || s.hygiene < CareCfg.criticalBelow) {
      s.health += CareCfg.healthLoss * k;
    }
    s.happiness += CareCfg.happinessDecay * k;
    s.hunger = _cl(s.hunger);
    s.hygiene = _cl(s.hygiene);
    s.energy = _cl(s.energy);
    s.health = _cl(s.health);
    s.happiness = _cl(s.happiness);
    final h1 = (s.hygiene / CareCfg.dirtStep).floor();
    if (h1 < h0) s.dirtLevel = min(CareCfg.maxDirt, s.dirtLevel + (h0 - h1));
  }

  /// Aplica un objeto (comida o poción); devuelve el XP ganado.
  static int useItem(CareState s, CareItem it) {
    s.hunger = _cl(s.hunger + it.hunger);
    s.happiness = _cl(s.happiness + it.happiness);
    s.health = _cl(s.health + it.health);
    s.energy = _cl(s.energy + it.energy);
    return it.xp;
  }

  /// Caricia con enfriamiento; devuelve el XP ganado (0 si aún no toca).
  static int pet(CareState s, int nowMs) {
    if (nowMs - s.lastInteractionAt < CareCfg.interactionCooldownMs) return 0;
    s.lastInteractionAt = nowMs;
    s.happiness = _cl(s.happiness + CareCfg.petHappiness);
    return CareCfg.petXp;
  }

  /// Frotar con la esponja; devuelve el XP ganado.
  static int scrub(CareState s, double dist, {required bool onCreature, required bool onStain}) {
    var xp = 0;
    if (onCreature) s.hygiene = _cl(s.hygiene + dist * CareCfg.scrubHygienePerPx);
    if (onStain && s.dirtLevel > 0) {
      s.scrubAcc += dist;
      if (s.scrubAcc >= CareCfg.scrubPxPerStain) {
        s.scrubAcc = 0;
        s.dirtLevel -= 1;
        xp += CareCfg.xpPerStain;
      }
    }
    return xp;
  }

  /// Motivo por el que no se puede jugar (null si se puede).
  static String? minigameBlocker(CareState s) {
    if (s.critical) return '🤒 Está crítico: dale una poción de salud';
    if (!s.lightOn) return '😴 Está durmiendo: enciende la luz';
    return null;
  }

  static void applyGameResult(CareState s) {
    s.happiness = _cl(s.happiness + CareCfg.gameHappiness);
    s.energy = _cl(s.energy + CareCfg.gameEnergy);
  }
}
