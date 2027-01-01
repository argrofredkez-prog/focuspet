// Núcleo del sistema de cuidados: CONFIG + estado persistente + motor de simulación.
// No depende de Flutter ni de la interfaz: toda la lógica es determinista y está aquí.
import 'dart:convert';
import 'dart:math';

class CareItem {
  final String id, emoji, name, kind; // kind: food | potion
  final int basePrice, xp, minLevel;
  int get price => (basePrice * CareCfg.carePriceFactor).ceil();
  final double hunger, happiness, health, energy;
  const CareItem(this.id, this.emoji, this.name, this.kind, this.basePrice,
      {this.hunger = 0, this.happiness = 0, this.health = 0, this.energy = 0, this.xp = 0, this.minLevel = 1});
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
  static const int maxDirt = 5; // máximo de caquitas a la vez (una por posición del suelo)
  static const double toolRadius = 46.0; // radio de limpieza de la esponja (generoso, con margen)
  static const double dirtTier2Secs = 3 * 3600.0, dirtTier3Secs = 8 * 3600.0; // tiempo real sin limpiar
  static const double poopGraceSeconds = 1800.0; // tras limpiar todo, mínimo 30 min hasta la primera caquita nueva
  static const double fliesAfterSecs = 1800.0; // con caquitas más de 30 min aparece una mosca
  static const int maxFlies = 3;
  static const double deathAfterSeconds = 72 * 3600.0; // todas las barras a cero más de 72 h: muere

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
  static const int xpPerStain = 1; // limpiar pesa poco en la progresión

  // ---- progresión (nivel = XP acumulada; etapas por nivel) ----
  static const int xpBase = 50, xpGrowth = 8; // xpNeeded(nivel) = 50 + 8 · nivel
  static const int hatchXp = 30; // el huevo eclosiona con 30 XP
  static const int juvenileLevel = 7, adultLevel = 20;
  static const int juvenileXp = 1000, adultXp = 3000, oldAdultXp = 2470; // XP total por etapa
  static const int babyDays = 7, teenDays = 10; // duración mínima de cada etapa

  // ---- estudio: el tiempo de estudio da monedas y XP ----
  static const double minutesPerCoin = 3.0, sleepMinutesPerCoin = 12.0; // 20/h estudio, 5/h dormir
  static const double looseCoinFactor = 0.5; // no estricto: mitad de monedas
  static const double softFactor = 0.4; // modo no estricto
  static const int longSessionMinutes = 180; // bonus solo si dura MÁS
  static const double longSessionBonus = 1.5;
  static const double studyXpPerMinute = 0.5, sleepXpFactor = 0.25;

  // ---- precios ----
  static const double shopPriceFactor = 1.5, carePriceFactor = 1.5;
  static const double exclusiveFactor = 1.5; // recargo extra de los artículos ✨
  static const Set<String> exclusiveIds = {'a_car', 'a_surf', 'a_scooter', 'a_skates', 'a_crown', 'a_tiara', 'a_halo', 'a_wings', 'a_butterfly', 'a_cape', 's_galaxy', 's_space', 's_paradise', 's_lagoon'};

  // ---- descuento por cantidad ----
  static double bulkDiscount(int n) => n >= 10 ? 0.25 : (n >= 5 ? 0.18 : (n >= 3 ? 0.10 : 0.0));
  static int bulkPrice(int price, int n) => max(1, (price * n * (1.0 - bulkDiscount(n))).floor());

  // ---- récords ----
  static const int recordXp = 10; // XP extra al superar un récord

  // ---- minijuegos ----
  static const double pointsPerXp = 50.0;
  // los minijuegos se pagan con monedas, como el de correr: cada moneda = 15 s de juego
  static const double secondsPerCoin = 15.0;
  static const List<int> playMinutes = [1, 3, 5];
  static const double gameHappiness = 15.0, gameEnergy = -10.0;
  static const int fruitLives = 3, fruitPoints = 10;
  static const double fruitSpeed0 = 0.31, fruitSpeedGain = 0.0005, fruitSpeedMax = 0.65; // pantalla/s (+ por punto)
  static const double fruitSpawn0 = 0.9, fruitSpawnMin = 0.5, fruitSpawnGain = 0.0006;
  static const double fruitBad0 = 0.12, fruitBadMax = 0.27, fruitBadGain = 0.0004;
  static const double fruitInvulnerable = 1.0; // tras tocar una bomba no se pierde otra vida durante 1 s

  // Encajar piezas (estilo tetris con base que sube)
  static const int tetCols = 10, tetRows = 18;
  static const double tetFall0 = 0.65, tetFallMin = 0.1, tetFallPerLevel = 0.06;
  static const int tetLinesPerLevel = 5;
  static const double tetRiseAfter = 20.0, tetRiseEvery = 8.0; // sin hacer líneas: la base sube
  static const List<int> tetLinePoints = [0, 20, 50, 90, 150];
  static const int tetPiecePoints = 1;
  static const double tetSecondsPerPoint = 5.0;

  // Saltar nubes
  static const double jumpGravity = 1400.0, jumpVelocity = 780.0, jumpPointsPerPx = 0.1;
  static const double jumpGapMin = 85.0, jumpGapMax = 150.0;
  static const double jumpCloudSpeedMin = 0.1, jumpCloudSpeedMax = 0.3;
  static const double jumpWidthMax = 0.28, jumpWidthMin = 0.13, jumpWidthShrink = 0.00004; // las plataformas encogen con la altura
  static const double jumpMovingBase = 0.15, jumpMovingMax = 0.8, jumpMovingGrowth = 0.0002; // más móviles con la altura
  static const double jumpFragileProb = 0.18;
  static const double jumpSpaceHeight = 3500.0; // altura a la que el cielo ya es espacio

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
    return xp >= adultXp ? 3 : (xp >= juvenileXp ? 2 : 1);
  }

  static int studyCoins(int minutes, {required bool sleep, required bool strict}) {
    if (sleep) return max(1, (minutes / sleepMinutesPerCoin).round()); // dormir: sin modos ni bonus
    final mult = minutes > longSessionMinutes ? longSessionBonus : 1.0;
    final base = minutes / minutesPerCoin * mult;
    return max(1, (base * (strict ? 1.0 : looseCoinFactor)).round());
  }

  static int studyXp(int minutes, {required bool sleep, required bool strict}) =>
      max(1, (minutes * studyXpPerMinute * (sleep ? sleepXpFactor : 1.0) * (strict ? 1.0 : softFactor)).round());

  /// Los minijuegos ya no dan monedas (se pagan con ellas): solo XP, felicidad y cansancio.
  static CareReward reward(int score, int coinsToday) => CareReward(0, (score / pointsPerXp).floor(), false);
}

// ======================= ESTADO =======================
class CareState {
  double hunger, hygiene, energy, health, happiness;
  bool lightOn;
  List<int> poops = []; // posiciones del suelo con caquita (0..4)
  int dirtySince = 0; // desde cuándo hay suciedad (ms; 0 = limpio)
  int lastCleanAt = 0; // cuándo se limpió la última caquita (ms)
  double zeroSeconds = 0; // tiempo con todas las barras a cero
  bool wasSim = false; // el animal tenía necesidades en la última actualización
  int alerted = 0; // barras a cero ya avisadas (bits) para no repetir el aviso
  List<String> newZeros = []; // barras que acaban de llegar a 0 (pendientes de avisar)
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
        lightOn = true;

  bool get critical => health <= 0;
  int get dirtLevel => poops.length;
  bool get isAllZero => hunger <= 0.001 && hygiene <= 0.001 && energy <= 0.001 && health <= 0.001 && happiness <= 0.001;
  bool get dead => zeroSeconds >= CareCfg.deathAfterSeconds;

  void reset(int nowMs) {
    hunger = CareCfg.startHunger;
    hygiene = CareCfg.startHygiene;
    energy = CareCfg.startEnergy;
    health = CareCfg.startHealth;
    happiness = CareCfg.startHappiness;
    lightOn = true;
    poops = [];
    dirtySince = 0;
    lastCleanAt = 0;
    zeroSeconds = 0;
    alerted = 0;
    newZeros = [];
    lastUpdatedAt = nowMs;
    absence = {};
    absenceSeconds = 0;
  }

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
      if (m['poops'] is List) {
        for (final v in m['poops'] as List) {
          if (v is int && v >= 0 && v < CareCfg.maxDirt && !s.poops.contains(v)) s.poops.add(v);
        }
      } else {
        final n = _n(m['dirtLevel'], 0, CareCfg.maxDirt.toDouble(), 0).round();
        s.poops = [for (int i = 0; i < n; i++) i];
      }
      s.dirtySince = m['dirtySince'] is num ? (m['dirtySince'] as num).toInt() : 0;
      if (s.poops.isNotEmpty && s.dirtySince <= 0) s.dirtySince = nowMs;
      s.lastCleanAt = m['lastCleanAt'] is num ? (m['lastCleanAt'] as num).toInt() : 0;
      s.zeroSeconds = _n(m['zeroSeconds'], 0, 1e9, 0);
      s.alerted = m['alerted'] is int ? m['alerted'] as int : 0;
      s.wasSim = m['wasSim'] == true;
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
            'poops': s.poops,
            'dirtySince': s.dirtySince,
            'lastCleanAt': s.lastCleanAt,
            'zeroSeconds': s.zeroSeconds,
            'alerted': s.alerted,
            'wasSim': s.wasSim,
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
    final raw = dt;
    dt = min(dt, CareCfg.maxOfflineSeconds);
    final before = s.snapshot();
    final step = offline ? CareCfg.offlineStep : CareCfg.fixedDelta;
    s._acc += dt;
    while (s._acc >= step) {
      tick(s, step);
      s._acc -= step;
    }
    if (raw > dt && s.isAllZero) s.zeroSeconds += raw - dt;
    checkZeros(s); // la ausencia más larga que el límite también cuenta
    if (dt >= CareCfg.summaryMinSeconds) {
      final after = s.snapshot();
      after.forEach((k, v) => s.absence[k] = (s.absence[k] ?? 0) + (v - before[k]!));
      s.absenceSeconds += dt;
    }
  }

  static void tick(CareState s, double step) {
    final k = CareCfg.timeScale * step;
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
    // caquitas según la higiene actual (no por cruce de umbral) y con tiempo de gracia tras limpiar
    final desired = min(CareCfg.maxDirt, ((CareCfg.statMax - s.hygiene) / CareCfg.dirtStep).floor());
    if (s.poops.length < desired && s.lastUpdatedAt - s.lastCleanAt >= CareCfg.poopGraceSeconds * 1000) {
      spawnPoop(s);
    }
    s.zeroSeconds = s.isAllZero ? s.zeroSeconds + step : 0;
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

  static const statKeys = ['hunger', 'hygiene', 'energy', 'health', 'happiness'];

  /// Marca las barras que acaban de llegar a 0 (solo se avisa una vez por caída a 0).
  static void checkZeros(CareState s) {
    final v = [s.hunger, s.hygiene, s.energy, s.health, s.happiness];
    for (int i = 0; i < 5; i++) {
      final bit = 1 << i;
      if (v[i] <= 0.001) {
        if (s.alerted & bit == 0) {
          s.alerted |= bit;
          s.newZeros.add(statKeys[i]);
        }
      } else if (s.alerted & bit != 0) {
        s.alerted &= ~bit;
      }
    }
  }

  /// Segundos reales que faltan para que cada barra llegue a 0 con el estado actual (solo las que bajan).
  static Map<String, double> zeroEta(CareState s) {
    final k = CareCfg.timeScale;
    final m = <String, double>{};
    final hr = (s.lightOn ? -CareCfg.awakeHunger : -CareCfg.sleepHunger) * k;
    if (s.hunger > 0) m['hunger'] = s.hunger / hr;
    if (s.lightOn) {
      if (s.hygiene > 0) m['hygiene'] = s.hygiene / (-CareCfg.awakeHygiene * k);
      if (s.energy > 0) m['energy'] = s.energy / (-CareCfg.awakeEnergy * k);
    }
    if (s.happiness > 0) m['happiness'] = s.happiness / (-CareCfg.happinessDecay * k);
    if (s.health > 0) {
      final tH = s.hunger < CareCfg.criticalBelow ? 0.0 : (s.hunger - CareCfg.criticalBelow) / hr;
      final tG = s.hygiene < CareCfg.criticalBelow
          ? 0.0
          : (s.lightOn ? (s.hygiene - CareCfg.criticalBelow) / (-CareCfg.awakeHygiene * k) : 1e12);
      m['health'] = min(tH, tG) + s.health / (-CareCfg.healthLoss * k);
    }
    return m;
  }

  static final Random _rnd = Random();

  /// Aparece una caquita en una posición libre del suelo.
  static void spawnPoop(CareState s) {
    final free = [for (int i = 0; i < CareCfg.maxDirt; i++) if (!s.poops.contains(i)) i];
    if (free.isEmpty) return;
    s.poops.add(free[_rnd.nextInt(free.length)]);
    if (s.dirtySince <= 0) s.dirtySince = s.lastUpdatedAt;
  }

  /// Limpia una caquita (idempotente: si ya no está no hace nada). Devuelve el XP ganado.
  static int cleanPoop(CareState s, int slot) {
    if (!s.poops.remove(slot)) return 0;
    if (s.poops.isEmpty) {
      s.dirtySince = 0;
      s.lastCleanAt = DateTime.now().millisecondsSinceEpoch;
    }
    return CareCfg.xpPerStain;
  }

  /// Frotar al animal con la esponja sube la higiene.
  static void rub(CareState s, double dist) => s.hygiene = _cl(s.hygiene + dist * CareCfg.scrubHygienePerPx);

  /// La higiene nunca queda por debajo de lo que indican las caquitas que faltan por limpiar.
  static void syncHygiene(CareState s) => s.hygiene = _cl(max(s.hygiene, CareCfg.statMax - s.poops.length * CareCfg.dirtStep));

  /// Nivel de suciedad 0..3 según caquitas y tiempo real sin limpiar.
  static int dirtTier(CareState s, int nowMs) {
    if (s.poops.isEmpty) return 0;
    final secs = (nowMs - s.dirtySince) / 1000.0;
    var t = s.poops.length >= 4 ? 3 : (s.poops.length >= 2 ? 2 : 1);
    if (secs >= CareCfg.dirtTier3Secs) {
      t = 3;
    } else if (secs >= CareCfg.dirtTier2Secs) {
      t = max(t, 2);
    }
    return t;
  }

  /// Moscas activas (tope en CONFIG).
  static int flies(CareState s, int nowMs) {
    if (s.poops.isEmpty) return 0;
    final t = dirtTier(s, nowMs);
    final secs = (nowMs - s.dirtySince) / 1000.0;
    final n = t >= 3 ? 3 : (t == 2 ? 2 : (secs >= CareCfg.fliesAfterSecs ? 1 : 0));
    return min(n, CareCfg.maxFlies);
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
