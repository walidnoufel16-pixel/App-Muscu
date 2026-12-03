/* Cardio guidé : formats, réglages par niveau, suite des phases et position dans la séance à un instant
   donné. Reprise de web/lib/logic/cardio.ts avec les mêmes cas de test (web/tests/cardio.test.ts).
   Logique pure, sans interface. Les séances enregistrées (SEANCES_CARDIO) et faites (CARDIO) sont rangées
   dans le compte comme le site : { nom, f, m, n, r } et { nom, f, m, min, effort, ts, ref? }. */

enum FormatCardio { fractionne, tabata, emom, endurance, norvegien, trente, pyramide, cote, paliers }

enum Machine { tapis, velo, ram, ellip, stair, corde, pdc }

enum TypePhase { echauf, effort, recup, pause, continu, calme }

class InfoFormat {
  final String nom, court, texte;
  const InfoFormat(this.nom, this.court, this.texte);
}

const formats = <FormatCardio, InfoFormat>{
  FormatCardio.fractionne: InfoFormat('Fractionné', 'Effort et récupération alternés',
      'Des efforts soutenus entrecoupés de récupérations actives. Le meilleur rapport temps passé / condition physique gagnée.'),
  FormatCardio.tabata: InfoFormat('Tabata', '20 s à fond, 10 s de pause',
      'Des blocs de huit tours de 20 secondes à fond et 10 secondes de pause. Court et très intense.'),
  FormatCardio.emom: InfoFormat('EMOM', 'Chaque minute, un défi',
      'Au début de chaque minute, tu fais le nombre de répétitions demandé ; le temps qui reste te sert de récupération.'),
  FormatCardio.endurance: InfoFormat('Endurance douce', "En continu, sans s'essouffler",
      'Une allure régulière où tu peux encore parler en phrases. Elle construit le fond et aide à récupérer de la musculation.'),
  FormatCardio.norvegien: InfoFormat('4×4 norvégien', '4 min forts, 3 min de récupération',
      'Quatre minutes à un effort élevé mais tenable, trois minutes de récupération active. Le format de référence pour faire progresser le cœur et le souffle.'),
  FormatCardio.trente: InfoFormat('30/30', "30 s d'effort, 30 s de repos",
      'Des efforts courts et rapides, autant de récupération. Facile à tenir, et beaucoup de temps passé à haute intensité au total.'),
  FormatCardio.pyramide: InfoFormat('Pyramide', 'On monte, puis on redescend',
      "Des efforts de plus en plus longs jusqu'au sommet, puis de plus en plus courts. Chaque palier change le rythme : la séance passe vite."),
  FormatCardio.cote: InfoFormat('Sprints en côte', 'Courts, très intenses, en montée',
      'Des sprints brefs sur une pente ou une forte résistance : beaucoup de puissance, peu de choc pour les articulations. Récupération complète en marchant.'),
  FormatCardio.paliers: InfoFormat('Endurance à paliers', 'En continu, de plus en plus vite',
      "Trois paliers d'allure qui montent doucement, sans jamais aller jusqu'à l'essoufflement. Plus vivant qu'une endurance à allure fixe."),
};

/// L'ordre fixe les codes de partage : les nouveaux formats se rangent toujours à la fin.
const ordreFormats = FormatCardio.values;

/// Présentation dans les réglages : deux familles.
const familles = <({String nom, List<FormatCardio> formats})>[
  (nom: 'Intervalles', formats: [FormatCardio.fractionne, FormatCardio.trente, FormatCardio.tabata, FormatCardio.norvegien, FormatCardio.pyramide, FormatCardio.cote, FormatCardio.emom]),
  (nom: 'Continu', formats: [FormatCardio.endurance, FormatCardio.paliers]),
];

class InfoMachine {
  final String nom, effort, recup, continu;
  /// La photo du catalogue (assets/photos) qui illustre la machine.
  final String ex;
  final String? cote;
  const InfoMachine(this.nom, this.ex, this.effort, this.recup, this.continu, [this.cote]);
}

const machines = <Machine, InfoMachine>{
  Machine.tapis: InfoMachine('Tapis de course', 'tapis', 'Course soutenue, ou marche rapide inclinée à 8-10 %.', 'Marche tranquille, inclinaison à 0.',
      'Footing léger ou marche inclinée à 5-8 %.', 'Inclinaison 10-12 %, vitesse rapide : cours, ne marche pas.'),
  Machine.velo: InfoMachine('Vélo', 'velo', 'Résistance élevée, au-dessus de 90 tours par minute.', 'Résistance basse, on tourne les jambes.',
      'Résistance moyenne, 80 à 90 tours par minute.', 'Résistance très élevée, en danseuse, le plus vite possible.'),
  Machine.ram: InfoMachine('Rameur', 'ram', 'Cadence 28 à 32, la poussée vient des jambes.', 'Cadence 18 à 20, mouvement ample et lent.',
      'Cadence 22 à 24, régulière.'),
  Machine.ellip: InfoMachine('Elliptique', 'ellip', 'Résistance haute, grandes foulées, les bras poussent.', 'Résistance basse, foulées souples.',
      'Résistance moyenne, rythme constant.'),
  Machine.stair: InfoMachine('Stairmaster', 'stair', "Rythme rapide, sans s'appuyer sur les rampes.", 'Rythme lent, ou descends et marche.',
      'Rythme modéré, buste droit.', 'Rythme maximal, une marche à la fois, sans les rampes.'),
  Machine.corde: InfoMachine('Corde à sauter', 'corde', "Sauts rapides, petits rebonds sur l'avant du pied.", 'Marche sur place, épaules relâchées.',
      "Sauts souples par séries d'une minute, marche entre deux."),
  Machine.pdc: InfoMachine('Sans matériel', 'mclimb', "Enchaîne l'exercice affiché sans t'arrêter.", 'Marche sur place, respire.',
      'Marche rapide ou montées de genoux souples.'),
};
const ordreMachines = Machine.values;

/// Exercices sans matériel, en rotation d'un effort à l'autre.
const _pdc = ['Burpees', 'Mountain climbers', 'Squats sautés', 'Jumping jacks', 'Montées de genoux', 'Fentes sautées'];

/// EMOM : ce qu'on fait chaque minute, selon le matériel.
const _emomEx = {Machine.corde: 'sauts à la corde', Machine.pdc: ''};

const niveaux = ['Débutant', 'Intermédiaire', 'Avancé'];

/// Les réglages d'une séance. Durées en secondes, sauf `duree` (endurance, paliers) en minutes.
class Reglages {
  static const cles = ['effort', 'recup', 'tours', 'blocs', 'pauseBlocs', 'reps', 'duree', 'echauf', 'calme'];
  final Map<String, int> _v;
  Reglages._(this._v);
  Reglages({int effort = 60, int recup = 90, int tours = 8, int blocs = 2, int pauseBlocs = 60, int reps = 10, int duree = 30, int echauf = 300, int calme = 180})
      : _v = {'effort': effort, 'recup': recup, 'tours': tours, 'blocs': blocs, 'pauseBlocs': pauseBlocs, 'reps': reps, 'duree': duree, 'echauf': echauf, 'calme': calme};

  int operator [](String k) => _v[k] ?? 0;
  int get effort => this['effort'];
  int get recup => this['recup'];
  int get tours => this['tours'];
  int get blocs => this['blocs'];
  int get pauseBlocs => this['pauseBlocs'];
  int get reps => this['reps'];
  int get duree => this['duree'];
  int get echauf => this['echauf'];
  int get calme => this['calme'];

  /// Une copie avec certains réglages changés.
  Reglages avec(Map<String, int> m) => Reglages._({..._v, ...m});

  Map<String, dynamic> versJson() => {for (final k in cles) k: this[k]};

  /// Lus dans le compte, en partant de `defaut` pour les réglages absents.
  factory Reglages.depuis(Object? j, Reglages defaut) {
    final m = <String, int>{for (final k in cles) k: defaut[k]};
    if (j is Map) {
      for (final k in cles) {
        final v = j[k];
        if (v is num && v.isFinite) m[k] = v.round();
      }
    }
    return Reglages._(m);
  }

  @override
  bool operator ==(Object other) => other is Reglages && cles.every((k) => other[k] == this[k]);
  @override
  int get hashCode => Object.hashAll([for (final k in cles) this[k]]);
  @override
  String toString() => 'Reglages($_v)';
}

class Phase {
  final TypePhase type;
  /// Nom affiché à la place du type (« Palier 2 sur 3 », « Sommet »).
  final String? titre;
  final int duree;
  final String rpe;
  final int? tour, tours, bloc, blocs;
  /// Exercice ou rappel affiché sous le chrono.
  final String? consigne;
  /// Phase sans fin fixe (Oxa Run : un km, un atelier Hyrox, un test) : elle dure jusqu'au bouton qui porte ce
  /// texte ; `duree` est l'objectif.
  final String? libre;
  const Phase(this.type, this.duree, this.rpe, {this.titre, this.tour, this.tours, this.bloc, this.blocs, this.consigne, this.libre});

  /// La même phase, avec une autre durée.
  Phase avecDuree(int d) => Phase(type, d, rpe, titre: titre, tour: tour, tours: tours, bloc: bloc, blocs: blocs, consigne: consigne, libre: libre);
}

const nomPhase = {
  TypePhase.echauf: 'Échauffement',
  TypePhase.effort: 'Effort',
  TypePhase.recup: 'Récupération',
  TypePhase.pause: 'Pause',
  TypePhase.continu: 'Endurance',
  TypePhase.calme: 'Retour au calme',
};

/// Réglages de départ d'un format, selon le niveau (0 débutant, 1 intermédiaire, 2 avancé).
Reglages reglagesDe(FormatCardio f, int n) {
  final b = Reglages();
  switch (f) {
    case FormatCardio.fractionne:
      return b.avec(const [
        {'effort': 30, 'recup': 90, 'tours': 6},
        {'effort': 60, 'recup': 90, 'tours': 8},
        {'effort': 90, 'recup': 60, 'tours': 10},
      ][n]);
    case FormatCardio.tabata:
      return b.avec({'effort': 20, 'recup': 10, 'tours': 8, 'blocs': [2, 3, 4][n]});
    case FormatCardio.emom:
      return b.avec({'tours': [8, 12, 16][n], 'reps': [8, 10, 12][n]});
    case FormatCardio.norvegien:
      return b.avec({'effort': 240, 'recup': 180, 'tours': [2, 3, 4][n], 'echauf': 600});
    case FormatCardio.trente:
      return b.avec({'effort': 30, 'recup': 30, 'tours': [8, 10, 12][n], 'blocs': [1, 2, 2][n], 'pauseBlocs': 120});
    case FormatCardio.pyramide:
      /* effort : le pas ; tours : les marches jusqu'au sommet */
      return b.avec({'effort': 30, 'tours': [3, 4, 5][n], 'recup': [60, 60, 45][n]});
    case FormatCardio.cote:
      return b.avec({'effort': [20, 25, 30][n], 'recup': [90, 75, 60][n], 'tours': [6, 8, 10][n]});
    case FormatCardio.paliers:
      return b.avec({'duree': [24, 30, 36][n], 'tours': 3});
    case FormatCardio.endurance:
      return b.avec({'duree': [20, 30, 40][n]});
  }
}

/// Le niveau proposé d'office, d'après la régularité déclarée au questionnaire.
int niveauDe(Object? regularite) => regularite is! num
    ? 1
    : regularite <= 0
    ? 0
    : regularite >= 3
    ? 2
    : 1;

/// Machines possibles pour un format (EMOM : seulement ce qui se compte en répétitions).
List<Machine> machinesDe(FormatCardio f) => f == FormatCardio.emom
    ? const [Machine.pdc, Machine.corde]
    : f == FormatCardio.cote
    ? const [Machine.tapis, Machine.velo, Machine.stair]
    : ordreMachines;

/// Le réglage qui fait varier la durée d'un format : clé, pas, min, max.
const _levier = <FormatCardio, (String, int, int, int)>{
  FormatCardio.fractionne: ('tours', 1, 2, 20),
  FormatCardio.tabata: ('blocs', 1, 1, 6),
  FormatCardio.emom: ('tours', 1, 4, 30),
  FormatCardio.endurance: ('duree', 5, 10, 90),
  FormatCardio.norvegien: ('tours', 1, 2, 6),
  FormatCardio.trente: ('tours', 1, 4, 20),
  FormatCardio.pyramide: ('tours', 1, 2, 6),
  FormatCardio.cote: ('tours', 1, 3, 15),
  FormatCardio.paliers: ('duree', 3, 12, 90),
};

/// Réglages d'un format au niveau donné, ajustés pour durer au plus près de `minutes` (mise en route comprise).
Reglages reglagesPour(FormatCardio f, int n, num minutes, [Reglages? depart]) {
  final r = depart ?? reglagesDe(f, n);
  final (k, pas, min, max) = _levier[f]!;
  var meilleur = r[k];
  num ecart = double.infinity;
  for (var v = min; v <= max; v += pas) {
    final d = (dureeTotale(construireSeance(f, Machine.velo, r.avec({k: v}))) - minutes * 60).abs();
    if (d < ecart) {
      ecart = d;
      meilleur = v;
    }
  }
  return r.avec({k: meilleur});
}

String _d(int s) => s < 60
    ? '$s s'
    : s % 60 != 0
    ? '${s ~/ 60} min ${(s % 60).toString().padLeft(2, '0')}'
    : '${s ~/ 60} min';

/// La séance en une phrase : « 6 × 1 min fort, 1 min 30 tranquille ».
String resumeCardio(FormatCardio f, Reglages r) => switch (f) {
  FormatCardio.fractionne || FormatCardio.norvegien => '${r.tours} × ${_d(r.effort)} fort, ${_d(r.recup)} tranquille',
  FormatCardio.tabata => '${r.blocs} blocs de 8 × 20 s à fond',
  FormatCardio.emom => '${r.tours} minutes, ${r.reps} répétitions au début de chacune',
  FormatCardio.trente => "${r.blocs} × ${r.tours} fois 30 s d'effort, 30 s de repos",
  FormatCardio.pyramide => "${r.tours} marches de ${_d(r.effort)} jusqu'au sommet, puis on redescend",
  FormatCardio.cote => '${r.tours} sprints de ${_d(r.effort)}, récupération en marchant',
  FormatCardio.paliers => '${r.tours} paliers de plus en plus rapides sur ${r.duree} min',
  FormatCardio.endurance => "${r.duree} min en continu, sans t'essouffler",
};

/// Suite complète des phases d'une séance.
List<Phase> construireSeance(FormatCardio f, Machine m, Reglages r) {
  final P = <Phase>[];
  final M = machines[m]!;
  String pdc(int k) => _pdc[k % _pdc.length];
  if (r.echauf > 0) P.add(Phase(TypePhase.echauf, r.echauf, 'RPE 3-4', consigne: 'Monte doucement en rythme.'));
  switch (f) {
    case FormatCardio.fractionne:
      for (var t = 1; t <= r.tours; t++) {
        P.add(Phase(TypePhase.effort, r.effort, 'RPE 8', tour: t, tours: r.tours, consigne: m == Machine.pdc ? pdc(t - 1) : M.effort));
        if (t < r.tours) P.add(Phase(TypePhase.recup, r.recup, 'RPE 3', tour: t, tours: r.tours, consigne: M.recup));
      }
    case FormatCardio.tabata:
      for (var b = 1; b <= r.blocs; b++) {
        for (var t = 1; t <= r.tours; t++) {
          P.add(Phase(TypePhase.effort, r.effort, 'RPE 9', tour: t, tours: r.tours, bloc: b, blocs: r.blocs, consigne: m == Machine.pdc ? pdc(b - 1) : M.effort));
          if (t < r.tours) P.add(Phase(TypePhase.recup, r.recup, 'Souffle', tour: t, tours: r.tours, bloc: b, blocs: r.blocs));
        }
        if (b < r.blocs) P.add(Phase(TypePhase.pause, r.pauseBlocs, 'RPE 2', bloc: b, blocs: r.blocs, consigne: 'Marche, bois une gorgée.'));
      }
    case FormatCardio.emom:
      for (var t = 1; t <= r.tours; t++) {
        final ex = m == Machine.pdc ? pdc(t - 1) : _emomEx[m] ?? 'répétitions';
        P.add(Phase(TypePhase.effort, 60, 'RPE 7-8',
            tour: t, tours: r.tours, consigne: "${r.reps * (m == Machine.corde ? 5 : 1)} ${ex.toLowerCase()}, puis récupère jusqu'à la minute suivante"));
      }
    case FormatCardio.norvegien || FormatCardio.cote:
      final cote = f == FormatCardio.cote;
      for (var t = 1; t <= r.tours; t++) {
        P.add(Phase(TypePhase.effort, r.effort, cote ? 'RPE 9-10' : 'RPE 8-9',
            tour: t, tours: r.tours, consigne: cote ? M.cote ?? M.effort : '${M.effort} Un effort que tu tiens les 4 minutes.'));
        if (t < r.tours) {
          P.add(Phase(TypePhase.recup, r.recup, 'RPE 3', tour: t, tours: r.tours, consigne: cote ? 'Marche, laisse le souffle revenir complètement.' : M.recup));
        }
      }
    case FormatCardio.trente:
      for (var b = 1; b <= r.blocs; b++) {
        for (var t = 1; t <= r.tours; t++) {
          P.add(Phase(TypePhase.effort, r.effort, 'RPE 8', tour: t, tours: r.tours, bloc: b, blocs: r.blocs, consigne: m == Machine.pdc ? pdc(t - 1) : M.effort));
          if (t < r.tours) P.add(Phase(TypePhase.recup, r.recup, 'RPE 3', tour: t, tours: r.tours, bloc: b, blocs: r.blocs, consigne: M.recup));
        }
        if (b < r.blocs) P.add(Phase(TypePhase.pause, r.pauseBlocs, 'RPE 2', bloc: b, blocs: r.blocs, consigne: 'Marche, bois une gorgée.'));
      }
    case FormatCardio.pyramide:
      final marches = [for (var k = 1; k <= r.tours; k++) k, for (var k = r.tours - 1; k >= 1; k--) k];
      for (var j = 0; j < marches.length; j++) {
        final k = marches[j], sommet = k == r.tours;
        P.add(Phase(TypePhase.effort, k * r.effort, sommet ? 'RPE 8' : 'RPE 7-8',
            titre: sommet
                ? 'Sommet'
                : j < r.tours
                ? 'Montée'
                : 'Descente',
            tour: j + 1,
            tours: marches.length,
            consigne: m == Machine.pdc ? pdc(j) : M.effort));
        if (j < marches.length - 1) P.add(Phase(TypePhase.recup, r.recup, 'RPE 3', tour: j + 1, tours: marches.length, consigne: M.recup));
      }
    case FormatCardio.paliers:
      final n = r.tours < 2 ? 2 : r.tours, d = (r.duree * 60 / n).round();
      for (var k = 1; k <= n; k++) {
        P.add(Phase(TypePhase.continu, d, 'RPE ${2 + k < 6 ? 2 + k : 6}',
            titre: 'Palier $k sur $n',
            tour: k,
            tours: n,
            consigne: k == 1 ? '${M.continu} Allure facile pour commencer.' : "Un cran plus vite qu'au palier précédent, sans t'essouffler."));
      }
    case FormatCardio.endurance:
      P.add(Phase(TypePhase.continu, r.duree * 60, 'RPE 4', consigne: '${M.continu} Tu dois pouvoir parler en phrases.'));
  }
  if (r.calme > 0) P.add(Phase(TypePhase.calme, r.calme, 'RPE 2', consigne: 'Ralentis progressivement, laisse redescendre le souffle.'));
  return P;
}

int dureeTotale(List<Phase> P) => P.fold(0, (s, p) => s + p.duree);

/// Où en est-on, `ecoule` secondes après le départ ?
class Position {
  final int i;
  final Phase? phase, suivante;
  final num reste, depuis, debutPhase, progression;
  final bool fini;
  const Position(this.i, this.phase, this.reste, this.depuis, this.suivante, this.debutPhase, this.progression, this.fini);
}

Position ou(List<Phase> P, num ecoule) {
  final total = dureeTotale(P);
  var debut = 0;
  for (var i = 0; i < P.length; i++) {
    final fin = debut + P[i].duree;
    if (ecoule < fin) return Position(i, P[i], fin - ecoule, ecoule - debut, i + 1 < P.length ? P[i + 1] : null, debut, ecoule / total, false);
    debut = fin;
  }
  return Position(P.length, null, 0, 0, null, total, 1, true);
}

/// Instants (en secondes depuis le départ) de chaque changement de phase.
List<int> changements(List<Phase> P) {
  final t = <int>[];
  var s = 0;
  for (final p in P) {
    s += p.duree;
    t.add(s);
  }
  return t;
}

/// Bilan : minutes réelles, temps à l'effort, tours d'effort terminés.
({int minutes, int effort, int tours}) bilanCardio(List<Phase> P, num ecoule) {
  num s = 0, effort = 0;
  var tours = 0;
  for (final p in P) {
    final fait = (ecoule - s).clamp(0, p.duree);
    if (p.type == TypePhase.effort || p.type == TypePhase.continu) {
      effort += fait;
      if (fait >= p.duree) tours++;
    }
    s += p.duree;
  }
  final m = ((ecoule < s ? ecoule : s) / 60).round();
  return (minutes: m < 1 ? 1 : m, effort: effort.round(), tours: tours);
}

String nomSeanceCardio(FormatCardio f, Machine m) => '${formats[f]!.nom} · ${machines[m]!.nom}';

/// Les minutes affichées « 2:30 ».
String mmss(num s) => '${s ~/ 60}:${(s % 60).round().toString().padLeft(2, '0')}';

/* ---------- une séance cardio : enregistrée (SEANCES_CARDIO) ou bloc d'une séance combinée ---------- */

FormatCardio? formatDe(Object? s) => FormatCardio.values.where((f) => f.name == s).firstOrNull;
Machine? machineDe(Object? s) => Machine.values.where((m) => m.name == s).firstOrNull;

class SeanceCardio {
  final String nom;
  final FormatCardio f;
  final Machine m;
  final int n;
  final Reglages r;
  final String? code;
  const SeanceCardio(this.nom, this.f, this.m, this.n, this.r, {this.code});

  Map<String, dynamic> versJson() => {'nom': nom, 'f': f.name, 'm': m.name, 'n': n, 'r': r.versJson(), 'code': ?code};

  /// Lue dans le compte ; null si le format ou la machine sont inconnus.
  static SeanceCardio? depuis(Object? j) {
    if (j is! Map) return null;
    final f = formatDe(j['f']), m = machineDe(j['m']);
    if (f == null || m == null) return null;
    final n = j['n'] is num ? (j['n'] as num).toInt().clamp(0, 2) : 1;
    return SeanceCardio(j['nom']?.toString() ?? nomSeanceCardio(f, m), f, m, n, Reglages.depuis(j['r'], reglagesDe(f, n)), code: j['code'] as String?);
  }

  @override
  bool operator ==(Object other) => other is SeanceCardio && other.nom == nom && other.f == f && other.m == m && other.n == n && other.r == r;
  @override
  int get hashCode => Object.hash(nom, f, m, n, r);
}

/* ---------- partage : une séance cardio voyage dans le même format qu'une séance de musculation ----------
   Une liste d'objets { id, s, r, p } : un premier élément « cardio » porte le format, la machine et le
   niveau, les suivants les réglages. */
List<Map<String, dynamic>> encoderCardio(SeanceCardio s) => [
  {'id': 'cardio', 's': ordreFormats.indexOf(s.f) + 1, 'r': ordreMachines.indexOf(s.m), 'p': '${s.n}'},
  for (final k in Reglages.cles) {'id': k, 's': 1, 'r': s.r[k].clamp(0, 1000)},
];

SeanceCardio? decoderCardio(String nom, Object? ex) {
  if (ex is! List || ex.isEmpty || ex[0] is! Map || (ex[0] as Map)['id'] != 'cardio') return null;
  num lire(Object? x) => x is num ? x : num.tryParse('$x') ?? double.nan;
  final e0 = ex[0] as Map;
  final kf = lire(e0['s']), km = lire(e0['r']);
  final fi = kf.isFinite ? kf.toInt() - 1 : -1, mi = km.isFinite ? km.toInt() : -1;
  if (fi < 0 || fi >= ordreFormats.length || mi < 0 || mi >= ordreMachines.length) return null;
  final f = ordreFormats[fi], m = ordreMachines[mi];
  final np = lire(e0['p']);
  final n = np.isFinite ? np.toInt().clamp(0, 2) : 0;
  final v = <String, int>{};
  for (final e in ex.skip(1)) {
    if (e is! Map || !Reglages.cles.contains(e['id'])) continue;
    final x = lire(e['r']);
    if (x.isFinite) v[e['id'] as String] = x.round().clamp(0, 1000);
  }
  return SeanceCardio(nom, f, m, n, reglagesDe(f, n).avec(v));
}

/* ---------- écrire dans le compte (on part du document relu sur le serveur) ---------- */

/// Ajoute une séance cardio à SEANCES_CARDIO ; renvoie le document et son index.
({Map<String, dynamic> doc, int i}) creerSeanceCardio(Map<String, dynamic> doc, SeanceCardio s) {
  final l = [...((doc['SEANCES_CARDIO'] as List?) ?? const [])];
  l.add(s.versJson());
  return (doc: {...doc, 'SEANCES_CARDIO': l}, i: l.length - 1);
}

/// Remplace les réglages (et le nom) de la séance cardio `i`, si elle a toujours le même nom.
Object modifierSeanceCardio(Map<String, dynamic> doc, int i, String nomAvant, SeanceCardio s) {
  final l = [...((doc['SEANCES_CARDIO'] as List?) ?? const [])];
  if (i >= l.length || l[i] is! Map || (l[i] as Map)['nom'] != nomAvant) return 'Cette séance a été modifiée sur le site entre-temps.';
  l[i] = {...Map<String, dynamic>.from(l[i] as Map), ...s.versJson()};
  return {...doc, 'SEANCES_CARDIO': l};
}

/// Note une séance cardio faite dans l'historique (CARDIO), comme finCardio du site. `ref` : le bloc d'une
/// séance combinée. L'historique garde les 300 dernières.
Map<String, dynamic> noterCardio(Map<String, dynamic> doc, {required String nom, required FormatCardio f, required Machine m,
    required int min, required int effort, required int ts, String? ref}) {
  final l = [
    ...((doc['CARDIO'] as List?) ?? const []),
    {'nom': nom, 'f': f.name, 'm': m.name, 'min': min, 'effort': effort, 'ts': ts, 'ref': ?ref},
  ];
  return {...doc, 'CARDIO': l.length > 300 ? l.sublist(l.length - 300) : l, 'ts': ts};
}
