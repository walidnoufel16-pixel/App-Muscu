/* Oxa Run : préparation course à pied (10 km, semi-marathon, marathon) et Hyrox. Logique pure, reprise de
   web/lib/logic/course.ts (et poserPlan de web/lib/logic/agenda.ts) avec les mêmes cas de test
   (web/tests/course.test.ts, course-audit.test.ts) et la même référence calculée par le site
   (test/course_site.json, écrite par web/tests/course-mobile.test.ts).
   - Allures : méthode VDOT de Jack Daniels, à partir d'un chrono récent.
   - Plan : fondation → développement → spécifique → affûtage, 80 % en endurance facile, sortie longue +10 %
     au plus par semaine, une semaine allégée sur quatre.
   - Séances numérotées dans la semaine, pas datées ; l'agenda reçoit les sorties aux jours choisis (jsem).
   - Adaptation : une sortie « trop dure » ou une douleur allège la semaine suivante ; une pause allège la reprise.
   - Hyrox : 8 × (1 km de course + 1 atelier).
   Le plan (COURSE) et les sorties (SORTIES) sont rangés dans le compte comme le site. Les nombres suivent ceux
   du site : arrondi de JavaScript (jr) et nombres écrits comme String() (js). */
import 'dart:math' as math;

import 'agenda.dart' show programmer;
import 'cardio.dart' show Phase, TypePhase, dureeTotale;
import 'mode.dart' show dateDe, decaler, jourDe;
import 'progres.dart' show lundiDe;

/* ---------------- nombres comme le site ---------------- */

/// Math.round de JavaScript (la moitié va vers +∞).
int jr(num x) => x >= 0 ? x.round() : (x + 0.5).floor();

/// Un nombre écrit comme String() de JavaScript : « 12 », « 12.5 ».
String js(num x) => x is int ? '$x' : (x.isFinite && x == x.truncateToDouble() ? '${x.toInt()}' : '$x');

String _deux(int n) => n.toString().padLeft(2, '0');

int _ms(String a, String b) => dateDe(a).difference(dateDe(b)).inMilliseconds;
const _jour = 864e5, _semaine = 7 * 864e5;

/// Un tri qui garde l'ordre des égaux (comme Array.sort du site).
List<T> _trier<T>(Iterable<T> l, int Function(T a, T b) cmp) {
  final x = [for (final (i, v) in l.indexed) (i, v)];
  x.sort((a, b) {
    final c = cmp(a.$2, b.$2);
    return c != 0 ? c : a.$1 - b.$1;
  });
  return [for (final v in x) v.$2];
}

/* ---------------- le plan et les sorties, tels que rangés dans le compte ---------------- */

typedef Chrono = ({num km, num sec});

class PauseCourse {
  String de;
  String? a;
  PauseCourse(this.de, [this.a]);
  Map<String, dynamic> versJson() => {'de': de, 'a': ?a};
}

class PlanCourse {
  String obj; // 10k, semi, marathon, hyrox
  String date; // jour de la course
  String debut; // lundi de la première semaine du plan
  int jours; // sorties par semaine (3 à 5)
  int renfo; // séances de renforcement par semaine (0 à 2)
  Chrono? ref; // chrono de référence (null : je débute)
  List<PauseCourse> pauses;
  Map<int, num> ajust; // semaine → coefficient de volume (adaptation)
  String cree;
  String? cat; // Hyrox : h ou f
  bool? salle; // Hyrox : accès aux machines
  bool? marche; // course-marche les premières semaines
  List<int>? jsem; // jours des sorties (0 = lundi … 6 = dimanche)
  PlanCourse({
    required this.obj,
    required this.date,
    required this.debut,
    required this.jours,
    required this.renfo,
    required this.ref,
    List<PauseCourse>? pauses,
    Map<int, num>? ajust,
    required this.cree,
    this.cat,
    this.salle,
    this.marche,
    this.jsem,
  })  : pauses = pauses ?? [],
        ajust = ajust ?? {};

  static PlanCourse? depuis(Object? j) {
    if (j is! Map) return null;
    final obj = j['obj'], date = j['date'], debut = j['debut'];
    if (obj is! String || !distances.containsKey(obj) || date is! String || debut is! String) return null;
    final r = j['ref'];
    return PlanCourse(
      obj: obj,
      date: date,
      debut: debut,
      jours: (j['jours'] as num?)?.toInt() ?? 4,
      renfo: (j['renfo'] as num?)?.toInt() ?? 0,
      ref: r is Map && r['km'] is num && r['sec'] is num ? (km: r['km'] as num, sec: r['sec'] as num) : null,
      pauses: [
        for (final p in (j['pauses'] as List?) ?? const [])
          if (p is Map && p['de'] is String) PauseCourse(p['de'] as String, p['a'] as String?),
      ],
      ajust: {
        for (final e in ((j['ajust'] as Map?) ?? const {}).entries)
          if (int.tryParse('${e.key}') != null && e.value is num) int.parse('${e.key}'): e.value as num,
      },
      cree: j['cree']?.toString() ?? '',
      cat: j['cat'] == 'f' || j['cat'] == 'h' ? j['cat'] as String : null,
      salle: j['salle'] is bool ? j['salle'] as bool : null,
      marche: j['marche'] is bool ? j['marche'] as bool : null,
      jsem: j['jsem'] is List ? [for (final x in j['jsem'] as List) if (x is num) x.toInt()] : null,
    );
  }

  Map<String, dynamic> versJson() => {
        'obj': obj,
        'date': date,
        'debut': debut,
        'jours': jours,
        'renfo': renfo,
        'ref': ref == null ? null : {'km': ref!.km, 'sec': ref!.sec},
        'pauses': [for (final p in pauses) p.versJson()],
        'ajust': {for (final e in ajust.entries) '${e.key}': e.value},
        'cree': cree,
        'cat': ?cat,
        'salle': ?salle,
        'marche': ?marche,
        'jsem': ?jsem,
      };

  PlanCourse copie() => PlanCourse.depuis(versJson())!;
}

/// Une sortie faite : `s` = « semaine|séance » si elle correspond à une séance du plan.
class Sortie {
  final String d;
  final num km, sec, rpe;
  final bool douleur, course;
  final String? s;
  const Sortie(this.d, this.km, this.sec, this.rpe, {this.douleur = false, this.course = false, this.s});

  static Sortie? depuis(Object? j) => j is Map && j['d'] is String
      ? Sortie(j['d'] as String, (j['km'] as num?) ?? 0, (j['sec'] as num?) ?? 0, (j['rpe'] as num?) ?? 0,
          douleur: j['douleur'] == true, course: j['course'] == true, s: j['s'] as String?)
      : null;

  Map<String, dynamic> versJson() => {'d': d, 'km': km, 'sec': sec, 'rpe': rpe, if (douleur) 'douleur': true, 's': ?s, if (course) 'course': true};
}

List<Sortie> sortiesDe(Iterable<Object?> l) => [for (final x in l) ?Sortie.depuis(x)];

const distances = <String, ({String nom, num km, String court})>{
  '10k': (nom: '10 km', km: 10, court: '10 km'),
  'semi': (nom: 'Semi-marathon', km: 21.0975, court: 'semi'),
  'marathon': (nom: 'Marathon', km: 42.195, court: 'marathon'),
  'hyrox': (nom: 'Hyrox', km: 8, court: 'Hyrox'),
};
const objectifs = ['10k', 'semi', 'marathon', 'hyrox'];

/* ---------------- allures (Daniels) ---------------- */
double _vo2(num v) => -4.6 + 0.182258 * v + 0.000104 * v * v; // v en m/min
double _fracMax(num t) => 0.8 + 0.1894393 * math.exp(-0.012778 * t) + 0.2989558 * math.exp(-0.1932605 * t); // t en min

/// VDOT d'une performance (distance en km, temps en secondes).
double vdot(num km, num sec) {
  final t = sec / 60, v = (km * 1000) / t;
  return _vo2(v) / _fracMax(t);
}

double _vitesse(num o2) => (-0.182258 + math.sqrt(0.182258 * 0.182258 + 4 * 0.000104 * (o2 + 4.6))) / (2 * 0.000104);

/// Allure (s/km) à un pourcentage du VDOT.
double allurePct(num V, num pct) => 60000 / _vitesse(V * pct);

/// Temps prévu sur une distance pour un VDOT donné (recherche par dichotomie).
int tempsPrevu(num V, num km) {
  num a = km * 120, b = km * 1200;
  for (var i = 0; i < 60; i++) {
    final m = (a + b) / 2;
    if (vdot(km, m) > V) {
      a = m;
    } else {
      b = m;
    }
  }
  return jr((a + b) / 2);
}

/// Prédiction de Riegel : temps sur une autre distance.
int riegel(num km1, num sec1, num km2) => jr(sec1 * math.pow(km2 / km1, 1.06));

class Allures {
  final int facile, facileMin, facileMax, marathon, semi, dix, seuil, vma;
  const Allures(this.facile, this.facileMin, this.facileMax, this.marathon, this.semi, this.dix, this.seuil, this.vma);
  Map<String, int> versJson() =>
      {'facile': facile, 'facileMin': facileMin, 'facileMax': facileMax, 'marathon': marathon, 'semi': semi, 'dix': dix, 'seuil': seuil, 'vma': vma};
}

/// Allures d'entraînement en secondes par kilomètre.
Allures allures(num V) => Allures(
      jr(allurePct(V, 0.68)),
      jr(allurePct(V, 0.72)), // plage d'endurance : du plus vif…
      jr(allurePct(V, 0.62)), // …au plus lent
      jr(tempsPrevu(V, 42.195) / 42.195),
      jr(tempsPrevu(V, 21.0975) / 21.0975),
      jr(tempsPrevu(V, 10) / 10),
      jr(allurePct(V, 0.88)),
      jr(allurePct(V, 0.975)),
    );

const vdotDebutant = 30; // environ 30 min au 5 km
num vdotDe(Chrono? ref) => ref != null ? math.max(20, math.min(80, vdot(ref.km, ref.sec))) : vdotDebutant;
String allureTxt(num s) => '${(s / 60).floor()}:${_deux(jr(s % 60))} /km';

/// Plage d'endurance : « 5:35 – 6:10 » (sans l'unité).
String plageFacile(Allures A) => '${allureTxt(A.facileMin).replaceFirst(' /km', '')} – ${allureTxt(A.facileMax).replaceFirst(' /km', '')}';
String chronoTxt(num s) {
  final h = (s / 3600).floor(), m = ((s % 3600) / 60).floor(), x = jr(s % 60);
  return h != 0 ? '$h h ${_deux(m)}' : '$m min ${_deux(x)}';
}

/* ---------------- Hyrox ---------------- */

/// Un des 8 ateliers d'un Hyrox. `sec` : temps d'un débutant à la dose de course ; `charge` : Open hommes / Open
/// femmes ; `sans` : à faire sans la machine.
class Atelier {
  final String k, nom, unite, conseil;
  final int dose, sec;
  final (String, String)? charge;
  final String? sans;
  const Atelier(this.k, this.nom, this.dose, this.unite, this.sec, this.conseil, {this.charge, this.sans});
}

const ateliers = [
  Atelier('ski', 'SkiErg', 1000, 'm', 300, 'Tire avec tout le corps : bras, puis buste et genoux qui plient. Rythme régulier.',
      sans: "Tirage à l'élastique bras tendus, ou burpees"),
  Atelier('push', 'Poussée de traîneau', 50, 'm', 240, 'Bras tendus, buste penché, petits pas rapides : ce sont les jambes qui poussent.',
      charge: ('152 kg', '102 kg'), sans: 'Fentes marchées, ou pousser contre un mur par blocs de 30 s'),
  Atelier('pull', 'Tirage de traîneau', 50, 'm', 300, "Main sur main, dos droit, recule d'un pas quand la corde est ramenée.",
      charge: ('103 kg', '78 kg'), sans: 'Rowing haltère ou élastique, 3 × 12 de chaque côté'),
  Atelier('burpee', 'Burpees sautés', 80, 'm', 360, "Des sauts moyens mais sans t'arrêter vont plus vite que de grands sauts entrecoupés de pauses."),
  Atelier('row', 'Rameur', 1000, 'm', 300, "Jambes, puis buste, puis bras ; le retour se fait dans l'ordre inverse, sans te presser.",
      sans: 'Squats sautés et jumping jacks en alternance'),
  Atelier('farmer', "Farmer's carry", 200, 'm', 150, 'Épaules basses, gainage serré, pas rapides. Pose les charges avant de lâcher, pas après.',
      charge: ('2 × 24 kg', '2 × 16 kg')),
  Atelier('lunge', 'Fentes avec sac', 100, 'm', 300, 'Genou arrière qui frôle le sol à chaque pas, buste droit, sac sur les épaules.',
      charge: ('20 kg', '10 kg'), sans: 'Fentes marchées, avec des haltères ou un sac à dos chargé'),
  Atelier('wall', 'Wall balls', 100, 'reps', 420, "Squat complet puis lancer dans le même élan. Découpe en séries de 10 à 15 avant d'être cramé.",
      charge: ('6 kg', '4 kg'), sans: 'Thrusters avec haltères ou kettlebell, ou squats sautés'),
];

/// Allure de course d'un Hyrox : celle du 10 km, plus 30 s/km.
int allureHyrox(Allures A) => A.dix + 30;

/// Temps des 8 ateliers à la dose de course (moins 15 % pour un coureur entraîné), plus les passages.
int tempsAteliers(num V) => jr(ateliers.fold<int>(0, (s, a) => s + a.sec) * (V < 38 ? 1 : 0.85) + 8 * 45);

/// Chrono prévu sur la distance visée (pour un Hyrox : 8 km de course et les ateliers).
int chronoPrevu(String obj, num V) {
  if (obj == 'hyrox') return jr(8 * allureHyrox(allures(V)) + tempsAteliers(V));
  return tempsPrevu(V, distances[obj]!.km);
}

/// Allure du jour J selon l'objectif.
int allureCourse(String obj, Allures A) => obj == '10k'
    ? A.dix
    : obj == 'semi'
        ? A.semi
        : obj == 'hyrox'
            ? allureHyrox(A)
            : A.marathon;

String _doseTxt(Atelier a, num part) {
  final pas = a.dose >= 1000 ? 250 : 10;
  final d = a.unite == 'reps' ? jr((a.dose * part) / 5) * 5 : jr((a.dose * part) / pas) * pas;
  return a.unite == 'reps' ? '× $d' : '$d m';
}

/// Consigne d'un atelier : la dose (et la charge de sa catégorie), ou son remplaçant sans machine.
({String titre, String dose, String texte}) consigneAtelier(Atelier a, num part, {String? cat, bool? salle}) {
  final machine = a.k == 'ski' || a.k == 'push' || a.k == 'pull' || a.k == 'row';
  if (machine && salle == false && a.sans != null) {
    return (titre: a.nom, dose: '${math.max(1, jr((a.sec * part) / 60))} min', texte: 'Sans machine : ${a.sans}.');
  }
  /* traîneaux : charge réduite (70 %) tant que la dose n'est pas celle de la course */
  final ch = a.charge == null ? null : (cat == 'f' ? a.charge!.$2 : a.charge!.$1);
  final traineau = a.k == 'push' || a.k == 'pull';
  final charge = ch != null
      ? ' · ${traineau && part < 1 ? '${jr((int.parse(RegExp(r'^\d+').firstMatch(ch)!.group(0)!) * 0.7) / 5) * 5} kg' : ch}'
      : '';
  return (titre: a.nom, dose: '${_doseTxt(a, part)}$charge', texte: a.conseil);
}

/* ---------------- périodisation ---------------- */
typedef _Profil = ({int nmin, int nmax, int affutage, (num, num) long, (num, num) pic});
const _profils = <String, _Profil>{
  '10k': (nmin: 6, nmax: 12, affutage: 1, long: (6, 8), pic: (12, 15)),
  'semi': (nmin: 8, nmax: 16, affutage: 2, long: (8, 10), pic: (18, 21)),
  'marathon': (nmin: 10, nmax: 20, affutage: 3, long: (11, 14), pic: (28, 32)),
  'hyrox': (nmin: 8, nmax: 12, affutage: 2, long: (6, 8), pic: (10, 12)),
};
bool estDebutant(Chrono? ref) => vdotDe(ref) < 38;

/// Lundi de départ et nombre de semaines, selon la date de course (plafonné à la durée utile).
({String debut, int semaines, bool court, int dispo}) calendrier(String obj, String date, String auj) {
  final P = _profils[obj]!, lundiCourse = lundiDe(date), lundiAuj = lundiDe(auj);
  final dispo = jr(_ms(lundiCourse, lundiAuj) / _semaine) + 1;
  final n = math.max(1, math.min(P.nmax, dispo));
  return (debut: decaler(lundiCourse, -7 * (n - 1)), semaines: n, court: dispo < P.nmin, dispo: dispo);
}

/// Une séance du plan. footing, lignes, longue, seuil, vma, allure, course, renfo, hyrox.
class SeanceCourse {
  final String type;
  String titre;
  String detail;
  int min; // durée estimée
  num? km;
  num? allure; // allure principale (s/km)
  List<Phase>? phases; // séance guidée au minuteur
  int? renfo; // laquelle des deux séances de renforcement
  List<({num km, String atelier})>? tours; // Hyrox : course puis atelier, tour par tour
  bool test; // test 5 km (ou 30 min) : le chrono recale les allures
  SeanceCourse(this.type, this.titre, this.min, this.detail, {this.km, this.allure, this.phases, this.renfo, this.tours, this.test = false});
}

const nomsPhase = {
  'fondation': 'Fondation',
  'developpement': 'Développement',
  'specifique': 'Allure spécifique',
  'affutage': 'Affûtage',
  'course': 'Semaine de course',
};

class SemaineCourse {
  final int k;
  final String lundi, phase;
  final bool allegee;
  num long;
  final List<SeanceCourse> seances;
  SemaineCourse(this.k, this.lundi, this.phase, this.allegee, this.long, this.seances);
}

int _arr5(num m) => math.max(5, jr(m / 5) * 5);
Phase _ph(TypePhase type, num duree, String rpe, [String? consigne, int? tour, int? tours, String? titre, String? libre]) =>
    Phase(type, jr(duree), rpe, consigne: consigne, tour: tour, tours: tours, titre: titre, libre: libre);

/// Séance de fractionné guidée : échauffement, répétitions, retour au calme.
List<Phase> _fractionne(int n, num effort, num recup, num allure, String nom, [num echauf = 900, num calme = 600]) {
  final P = [_ph(TypePhase.echauf, echauf, 'Footing facile', 'Footing tranquille, puis 3 accélérations progressives.')];
  for (var t = 1; t <= n; t++) {
    P.add(_ph(TypePhase.effort, effort, allureTxt(allure), '$nom : tiens ${allureTxt(allure)}, régulier du début à la fin.', t, n));
    if (t < n) P.add(_ph(TypePhase.recup, recup, 'Trot', 'Trottine ou marche, laisse le souffle revenir.', t, n));
  }
  P.add(_ph(TypePhase.calme, calme, 'Footing facile', 'Footing très lent pour finir.'));
  return P;
}

String _detailFooting(int min, Allures A) =>
    "$min min en endurance, entre ${plageFacile(A)} /km. Tu dois pouvoir parler en phrases ; un jour de fatigue, plus lent, c'est très bien.";
String _detailLongue(num long, Allures A) => '${js(long)} km très faciles (${allureTxt(A.facile)} ou plus lent). Le but est le temps passé debout, pas la vitesse.';

/// Plan complet, semaine par semaine.
List<SemaineCourse> genererPlan(PlanCourse p, [num? vdotPlan]) {
  final V = vdotPlan ?? vdotDe(p.ref);
  final P = _profils[p.obj]!, deb = estDebutant(p.ref), A = allures(V);
  final N = math.max(1, jr(_ms(lundiDe(p.date), p.debut) / _semaine) + 1);
  final T = math.min(N - 1, p.obj == 'marathon' && N < 14 ? 2 : P.affutage); // semaines d'affûtage, semaine de course comprise
  final B = math.max(1, N - T); // semaines de construction
  /* sortie longue plafonnée en temps (2 h 30 pour un débutant, 3 h sinon) */
  final capKm = (((deb ? 150 : 180) * 60) / A.facile).floor();
  final num debut = math.min(deb ? P.long.$1 : P.long.$2, capKm), pic = math.min(deb ? P.pic.$1 : P.pic.$2, capKm);
  final raceAllure = allureCourse(p.obj, A);
  final hyrox = p.obj == 'hyrox';

  /* sortie longue : rampe vers le pic, +10 % au plus, une semaine allégée sur quatre (sur trois pour un débutant) */
  final longs = <num>[];
  num prec = debut;
  final cycle = deb ? 3 : 4;
  for (var k = 0; k < B; k++) {
    final allegee = k > 0 && k % cycle == cycle - 1 && k < B - 1;
    if (allegee) {
      longs.add(jr(prec * 0.75));
      continue;
    }
    final cible = B == 1 ? pic : debut + ((pic - debut) * k) / (B - 1);
    final l = k == 0 ? debut : math.min(cible, math.max(prec, prec * 1.1));
    prec = jr(l * 2) / 2;
    longs.add(prec);
  }

  /* le test 5 km : la première semaine allégée, après au moins 3 semaines, sur un plan d'au moins 8 semaines */
  var finFondation = -1;
  if (N >= 8) {
    for (var k = 2; k < B - 1 && finFondation < 0; k++) {
      if (k % cycle == cycle - 1) finFondation = k;
    }
  }

  final S = <SemaineCourse>[];
  for (var k = 0; k < N; k++) {
    final lundi = decaler(p.debut, 7 * k), aff = k >= B, derniere = k == N - 1;
    final phase = derniere
        ? 'course'
        : aff
            ? 'affutage'
            : k < B * 0.4
                ? 'fondation'
                : k < B * 0.75
                    ? 'developpement'
                    : 'specifique';
    final allegee = !aff && k > 0 && k % cycle == cycle - 1 && k < B - 1;
    final coef = math.min<num>(1, p.ajust[k] ?? 1);
    final pic2 = B - 1 < longs.length ? longs[B - 1] : pic;
    /* affûtage : la sortie longue baisse franchement (10 km et semi : 60 % du pic dès la 1re semaine) */
    final paliers = p.obj == 'semi' || p.obj == '10k' ? [0.6, 0.5, 0.5] : [0.75, 0.6, 0.5];
    num long = aff ? pic2 * (derniere ? 0 : (k - B < paliers.length ? paliers[k - B] : 0.5)) : longs[k];
    long = jr(long * coef * 2) / 2;
    /* en affûtage, les footings suivent le pic (×0,8) et non la sortie longue raccourcie */
    final footMin = _arr5(math.min<num>(deb ? 45 : 60, math.max<num>(25, ((aff ? pic2 * 0.8 : long) * 0.45 * A.facile) / 60)) * (aff ? 0.8 : 1) * coef);
    /* course-marche : 1 min de course / 1 min de marche, puis la part de course monte ; course continue dès la 7e semaine */
    const ratio = [60, 90, 120, 180, 240, 360];
    final marche = p.marche == true && k < ratio.length;
    SeanceCourse courseMarche(num minutes, String titre) {
      final run = ratio[k], walk = 60, n = math.max(4, jr((minutes * 60) / (run + walk)));
      final Q = [_ph(TypePhase.echauf, 300, 'Marche rapide', '5 min de marche rapide pour te mettre en route.')];
      for (var t = 1; t <= n; t++) {
        Q.add(_ph(TypePhase.effort, run, 'Course très facile', 'Cours tout doucement : tu dois pouvoir parler.', t, n, 'Course'));
        if (t < n) Q.add(_ph(TypePhase.recup, walk, 'Marche', "Marche d'un bon pas, le souffle revient.", t, n));
      }
      Q.add(_ph(TypePhase.calme, 300, 'Marche', '5 min de marche pour finir.'));
      final min = jr(dureeTotale(Q) / 60);
      final a = run >= 60 ? '${js(run / 60).replaceFirst('.', ',')} min' : '$run s';
      return SeanceCourse('footing', titre, min,
          '$n × $a de course très facile, 1 min de marche entre chaque. La part de course monte chaque semaine : course continue dès la 7e semaine.',
          allure: A.facile, phases: Q);
    }

    SeanceCourse footing([int n = 1]) {
      if (marche) return courseMarche(math.min(30, footMin), n > 1 ? 'Course-marche de récupération' : 'Course-marche');
      final m = n > 1 ? _arr5(footMin * 0.8) : footMin;
      return SeanceCourse('footing', n > 1 ? 'Footing de récupération' : 'Footing', m, _detailFooting(m, A),
          allure: A.facile, phases: [_ph(TypePhase.continu, m * 60, allureTxt(A.facile), 'Allure facile : tu peux parler en phrases.')]);
    }

    /* Hyrox : course puis atelier, tour après tour ; le nombre de tours et la dose montent avec les phases */
    SeanceCourse seanceAteliers() {
      final fort = coef < 1 || allegee;
      final dev = (k - B * 0.4) / (B * 0.35), nDev = fort || dev < 0.34 ? 4 : (dev < 0.67 ? 5 : 6);
      final (int, num, num) reglage = phase == 'fondation'
          ? (4, 0.5, 0.5)
          : phase == 'developpement'
              ? (nDev, 1, 0.75)
              : phase == 'specifique'
                  ? (fort ? 6 : 8, 1, 1)
                  : (4, 1, 0.5);
      final (n, km, part) = reglage;
      final choix = n == 8
          ? ateliers
          : [
              for (final (i, a) in ateliers.indexed)
                if (n == 5 ? (((i - k) % 8) + 8) % 8 < 5 : (n == 6 ? i != k % 4 && i != 4 + (k % 4) : i % 2 == k % 2)) a,
            ];
      final tours = [
        for (final (t, a) in choix.indexed)
          if ((phase == 'specifique' && n == 8 && t < 4 ? 0.5 : part) case final dose)
            (a: a, km: km, c: consigneAtelier(a, dose, cat: p.cat, salle: p.salle), dose: dose),
      ];
      final distance = km < 1 ? '500 m' : '1 km';
      final Q = [_ph(TypePhase.echauf, 600, 'Footing facile', 'Footing tranquille, puis 3 accélérations progressives.')];
      for (final (i, t) in tours.indexed) {
        final cible = jr(km * raceAllure);
        Q.add(_ph(TypePhase.effort, cible, allureTxt(raceAllure), "Cours $distance à ${allureTxt(raceAllure)}. Touche « Km fini » à l'arrivée.", i + 1,
            tours.length, 'Course · $distance', 'Km fini'));
        Q.add(_ph(TypePhase.effort, jr(t.a.sec * t.dose * (deb ? 1 : 0.8)), t.c.dose, t.c.texte, i + 1, tours.length, t.c.titre, 'Atelier fini'));
      }
      Q.add(_ph(TypePhase.calme, 300, 'Marche', 'Marche puis trottine très lentement.'));
      final min = jr(dureeTotale(Q) / 60);
      return SeanceCourse(
        'hyrox',
        'Course + ateliers',
        min,
        n == 8
            ? "Simulation : 8 tours de 1 km à ${allureTxt(raceAllure)} suivis d'un atelier, les 4 premiers ateliers à mi-dose. Garde de la marge sur les premiers kilomètres."
            : "$n tours : $distance à ${allureTxt(raceAllure)}, puis un atelier. Enchaîne sans t'arrêter ; c'est l'enchaînement course-atelier qui s'entraîne ici.",
        allure: raceAllure,
        phases: Q,
        tours: [for (final t in tours) (km: t.km, atelier: '${t.c.titre} ${t.c.dose}')],
      );
    }

    SeanceCourse q(bool deuxieme) {
      final num prog = B > 1 ? math.min(1, k / (B - 1)) : 1;
      final fort = coef < 1 || allegee;
      /* course-marche : pas encore de séance de qualité, d'abord tenir 30 min */
      if (marche && phase != 'course') return footing();
      if (hyrox && !deuxieme && phase != 'course') return seanceAteliers();
      if (phase == 'course') {
        return SeanceCourse('allure', "Rappel d'allure", 26,
            'Footing de 15 min, puis 3 × 1 min à ton allure de course (${allureTxt(raceAllure)}). Rien de plus : tu gardes tes forces.',
            allure: raceAllure, phases: _fractionne(3, 60, 120, raceAllure, "Rappel d'allure", 900, 300));
      }
      /* première semaine allégée : un test qui recale les allures (vdotActuel) */
      if (!deuxieme && !hyrox && k == finFondation && deb) {
        /* débutant : pas de 5 km à fond, mais 30 min à allure régulière */
        return SeanceCourse('allure', 'Test 30 min', 45,
            "10 min d'échauffement, puis 30 min à allure régulière et soutenue. Note ensuite la distance et le temps du test seul : Oxa recale tes allures sur ta forme du moment.",
            allure: A.facile,
            test: true,
            phases: [
              _ph(TypePhase.echauf, 600, 'Footing facile', 'Footing tranquille pour te mettre en route.'),
              _ph(TypePhase.effort, 1800, 'Régulier, soutenu', "30 min à une allure que tu peux tenir jusqu'au bout, sans finir épuisé.", 1, 1, 'Test 30 min', 'Arrivée'),
              _ph(TypePhase.calme, 300, 'Marche', 'Marche puis trottine très lentement.'),
            ]);
      }
      if (!deuxieme && !hyrox && k == finFondation) {
        final prevu = tempsPrevu(V, 5);
        return SeanceCourse('allure', 'Test 5 km', jr((1500 + prevu) / 60),
            "15 min d'échauffement, puis 5 km à fond et réguliers (vise environ ${chronoTxt(prevu)}). Note ensuite la distance et le temps du test seul : Oxa recale tes allures sur ta forme du moment.",
            allure: jr(prevu / 5),
            test: true,
            phases: [
              _ph(TypePhase.echauf, 900, 'Footing facile', 'Footing tranquille, puis 3 accélérations progressives.'),
              _ph(TypePhase.effort, prevu, 'À fond, régulier', '5 km le plus vite possible, en partant prudemment : le 1er km ne doit pas être le plus rapide.', 1, 1,
                  'Test 5 km', 'Arrivée'),
              _ph(TypePhase.calme, 600, 'Footing facile', 'Footing très lent pour finir.'),
            ]);
      }
      if (phase == 'fondation' && !deuxieme && k % 2 == 1 && !hyrox) {
        /* côtes courtes : la force du coureur, sans le stress des intervalles sur le plat */
        final n = deb ? 8 : 10;
        final avant = math.max(15, footMin - 10);
        final Q = [_ph(TypePhase.continu, avant * 60, allureTxt(A.facile), "Footing facile jusqu'au pied d'une côte.")];
        for (var t = 1; t <= n; t++) {
          Q.add(_ph(TypePhase.effort, 30, 'Montée dynamique', 'Monte vite mais relâché : buste droit, petits pas, bras actifs.', t, n, 'Côte'));
          if (t < n) Q.add(_ph(TypePhase.recup, 90, 'Redescente', 'Redescends en trottinant ou en marchant.', t, n));
        }
        return SeanceCourse('lignes', 'Footing + côtes', avant + jr((n * 120 - 90) / 60),
            '$avant min faciles, puis $n montées de 30 s dans une côte (6 à 8 %), retour en trottinant. Elles construisent la force et la foulée.',
            allure: A.facile, phases: Q);
      }
      if (phase == 'fondation' || (deuxieme && phase != 'specifique')) {
        const n = 6;
        final Q = [_ph(TypePhase.continu, footMin * 60, allureTxt(A.facile), 'Footing facile.')];
        for (var t = 1; t <= n; t++) {
          Q.add(_ph(TypePhase.effort, 20, 'Vite et relâché', 'Accélération progressive, foulée souple, sans sprinter.', t, n, 'Ligne droite'));
          if (t < n) Q.add(_ph(TypePhase.recup, 60, 'Marche', 'Marche ou trottine.', t, n));
        }
        return SeanceCourse('lignes', 'Footing + lignes droites', footMin + 8,
            '$footMin min faciles, puis 6 accélérations de 20 s (récupération 1 min). Elles apprennent à courir vite sans se fatiguer.',
            allure: A.facile, phases: Q);
      }
      if (phase == 'affutage') {
        final n = p.obj == '10k' ? 4 : 2, eff = p.obj == '10k' ? 180 : (p.obj == 'semi' ? 480 : 600);
        return SeanceCourse('allure', 'Affûtage à allure course', jr((900 + 600 + n * eff + (n - 1) * 120) / 60),
            "$n × ${jr(eff / 60)} min à ton allure de course (${allureTxt(raceAllure)}), récupération 2 min. Le volume baisse, l'intensité reste.",
            allure: raceAllure, phases: _fractionne(n, eff, 120, raceAllure, 'Allure course'));
      }
      if (phase == 'specifique' && !deuxieme) {
        if (p.obj == 'marathon') {
          const n = 2;
          final eff = jr((12 + 8 * prog) * (fort ? 0.8 : 1)) * 60;
          return SeanceCourse('seuil', 'Seuil long', jr((1500 + n * eff + 180) / 60),
              '2 × ${js(eff / 60)} min au seuil (${allureTxt(A.seuil)}), récupération 3 min. « Confortablement difficile » : tu peux dire quelques mots.',
              allure: A.seuil, phases: _fractionne(n, eff, 180, A.seuil, 'Seuil'));
        }
        final n = p.obj == '10k' ? jr(4 + 2 * prog) : 3, eff = p.obj == '10k' ? 240 : jr((10 + 5 * prog) * (fort ? 0.8 : 1)) * 60;
        return SeanceCourse('allure', 'Allure spécifique', jr((1500 + n * eff + (n - 1) * 120) / 60),
            '$n × ${jr(eff / 60)} min à ton allure de course (${allureTxt(raceAllure)}), récupération 2 min.',
            allure: raceAllure, phases: _fractionne(n, eff, 120, raceAllure, 'Allure course'));
      }
      /* développement (et 2e séance en spécifique) : seuil et VMA en alternance */
      if ((k % 2 == 0) != deuxieme) {
        const n = 2;
        final eff = jr((8 + 6 * prog) * (fort ? 0.8 : 1)) * 60;
        return SeanceCourse('seuil', 'Seuil', jr((1500 + n * eff + 120) / 60),
            '2 × ${js(eff / 60)} min au seuil (${allureTxt(A.seuil)}), récupération 2 min. « Confortablement difficile » : tu peux dire quelques mots.',
            allure: A.seuil, phases: _fractionne(n, eff, 120, A.seuil, 'Seuil'));
      }
      final n = jr((4 + 2 * prog) * (fort ? 0.8 : 1));
      return SeanceCourse('vma', 'Fractionné', jr((1500 + n * 180 + (n - 1) * 120) / 60),
          '$n × 3 min à ${allureTxt(A.vma)}, récupération 2 min en trottinant. Dur, mais régulier : la dernière doit ressembler à la première.',
          allure: A.vma, phases: _fractionne(n, 180, 120, A.vma, 'Fractionné'));
    }

    SeanceCourse longue() {
      if (marche) return courseMarche(math.min(40, jr((long * A.facile) / 60)), 'Sortie longue en course-marche');
      final avecAllure = p.obj == 'marathon' && phase == 'specifique' && !allegee;
      final kmAllure = avecAllure ? jr(long * 0.3) : 0;
      final min = jr((long * A.facile) / 60);
      /* 10 km et semi : finir à l'allure du semi apprend à tenir l'allure fatigué */
      if ((p.obj == 'semi' || p.obj == '10k') && phase == 'specifique' && !allegee && coef >= 1) {
        final kmF = math.min(p.obj == 'semi' ? 5 : 3, math.max(2, jr(long * 0.25))), debutK = long - kmF;
        final sec = debutK * A.facile + kmF * A.semi;
        return SeanceCourse('longue', 'Sortie longue, fin rapide', jr(sec / 60),
            '${js(long)} km : les ${js(debutK)} premiers très faciles (${allureTxt(A.facile)}), puis les $kmF derniers à allure semi (${allureTxt(A.semi)}). Finis fort mais en contrôle.',
            km: long,
            allure: A.facile,
            phases: [
              _ph(TypePhase.continu, jr(debutK * A.facile), allureTxt(A.facile), 'Très facile. Bois régulièrement.'),
              _ph(TypePhase.effort, jr(kmF * A.semi), allureTxt(A.semi), 'Les $kmF derniers km à allure semi : régulier, en contrôle.', 1, 1, 'Fin rapide'),
            ]);
      }
      return SeanceCourse(
        'longue',
        'Sortie longue',
        min,
        avecAllure
            ? '${js(long)} km, dont les $kmAllure derniers à allure marathon (${allureTxt(A.marathon)}). Le reste très facile. Bois et teste ton ravitaillement.'
            : _detailLongue(long, A),
        km: long,
        allure: A.facile,
        phases: [_ph(TypePhase.continu, min * 60, allureTxt(A.facile), 'Très facile. Bois régulièrement.')],
      );
    }

    final seances = <SeanceCourse>[];
    if (derniere) {
      seances.addAll([footing(), q(false)]);
      if (p.jours >= 4) {
        final v = footing(2);
        seances.add(SeanceCourse(v.type, 'Footing de veille', 20, "20 min très faciles la veille ou l'avant-veille, avec 3 lignes droites.",
            km: v.km, allure: v.allure, renfo: v.renfo, tours: v.tours, test: v.test,
            phases: [_ph(TypePhase.continu, 1200, allureTxt(A.facile), 'Très facile.')]));
      }
      final prevu = chronoPrevu(p.obj, V);
      seances.add(SeanceCourse(
        'course',
        'Jour J : ${distances[p.obj]!.nom}',
        jr(prevu / 60),
        hyrox
            ? "Pars à ${allureTxt(raceAllure + 10)} sur les premiers kilomètres : les ateliers coûtent plus qu'on ne croit. Découpe les wall balls en séries courtes. Chrono visé : ${chronoTxt(prevu)}."
            : 'Pars à ${allureTxt(raceAllure + 5)} sur les premiers kilomètres, puis cale-toi sur ${allureTxt(raceAllure)}. Chrono visé : ${chronoTxt(prevu)}.',
        km: distances[p.obj]!.km,
        allure: raceAllure,
      ));
    } else {
      /* deux séances de qualité dans la semaine : à 5 sorties, et pas pour un débutant */
      final deuxQ = p.jours >= 5 && !deb && (phase == 'developpement' || phase == 'specifique') && !allegee && coef >= 1;
      final corps = [q(false), footing()];
      if (deuxQ) corps.add(q(true));
      while (corps.length < p.jours - 1) {
        corps.add(footing(2));
      }
      if (!aff || k < N - 1) corps.add(longue());
      seances.addAll(corps.take(math.max(2, p.jours)));
    }
    /* renforcement du coureur, loin des séances dures ; pas en semaine de course */
    if (!derniere) {
      for (var r = 0; r < math.min(2, p.renfo); r++) {
        seances.add(hyrox
            ? SeanceCourse(
                'renfo',
                r == 0 ? 'Renfo Hyrox A' : 'Renfo Hyrox B',
                35,
                r == 0
                    ? 'Fentes, port de charges, thrusters, burpees sautés et gainage : la force qui sert dans les ateliers. Un jour sans séance dure.'
                    : 'Squat, soulevé de terre roumain, rowing et traîneau : les jambes et le dos qui poussent et tirent. Pas la veille de « Course + ateliers ».',
                renfo: r)
            : SeanceCourse(
                'renfo',
                'Renfo du coureur',
                25,
                r == 0
                    ? "Mollets, fessiers, ischios et gainage : 25 min qui protègent tendons et genoux. À placer un jour facile, pas la veille d'une séance dure."
                    : 'Force des jambes : charges modérées, mouvements lents et contrôlés. Un jour facile, pas la veille de la sortie longue.',
                renfo: r));
      }
    }
    S.add(SemaineCourse(k, lundi, phase, allegee || coef < 1, long, seances));
  }
  _lisserVolume(S, A);
  return S;
}

/// Minutes de course d'une semaine (sans le renforcement).
int minutesSemaine(SemaineCourse W) => W.seances.fold(0, (t, x) => t + (x.type == 'renfo' ? 0 : x.min));

/* Pas plus de +10 % d'une vraie semaine à la suivante : on raccourcit les footings, jamais la qualité ni la
   sortie longue (sauf en Hyrox, où la sortie longue cède le reste). */
void _lisserVolume(List<SemaineCourse> S, Allures A) {
  num ref = 0;
  for (final W in S) {
    if (W.allegee || W.phase == 'affutage' || W.phase == 'course') continue;
    final vol = minutesSemaine(W);
    if (ref > 0 && vol > ref * 1.1) {
      num trop = vol - ref * 1.1;
      final foots = _trier(W.seances.where((x) => x.type == 'footing'), (a, b) => b.min - a.min);
      for (final x in foots) {
        if (trop <= 0) break;
        final nouveau = math.max(20, _arr5(x.min - trop));
        if (nouveau >= x.min) continue;
        trop -= x.min - nouveau;
        x.min = nouveau;
        x.detail = _detailFooting(nouveau, A);
        x.phases = [_ph(TypePhase.continu, nouveau * 60, allureTxt(A.facile), 'Allure facile : tu peux parler en phrases.')];
      }
      /* puis la partie footing des séances « lignes droites » et « côtes » (15 min au moins) */
      for (final x in W.seances.where((y) => y.type == 'lignes' && (y.phases?.isNotEmpty ?? false) && y.phases![0].type == TypePhase.continu)) {
        if (trop <= 0) break;
        final avant = jr(x.phases![0].duree / 60), nouveau = math.max(15, _arr5(avant - trop));
        if (nouveau >= avant) continue;
        trop -= avant - nouveau;
        x.min -= avant - nouveau;
        x.phases![0] = x.phases![0].avecDuree(nouveau * 60);
        x.detail = x.detail.replaceFirst('$avant', '$nouveau');
      }
      /* Hyrox : la simulation passe avant la sortie longue, qui cède le reste (jusqu'à -25 %) */
      final longue = W.seances.where((y) => y.type == 'longue').firstOrNull;
      if (trop > 0 && longue != null && (longue.km ?? 0) != 0 && W.seances.any((y) => y.type == 'hyrox')) {
        final num km = math.max(longue.km! * 0.75, jr(((longue.min - trop) * 60 / A.facile) * 2) / 2);
        if (km < longue.km!) {
          final min = jr((km * A.facile) / 60);
          trop -= longue.min - min;
          longue
            ..km = km
            ..min = min
            ..detail = _detailLongue(km, A)
            ..phases = [_ph(TypePhase.continu, min * 60, allureTxt(A.facile), 'Très facile. Bois régulièrement.')];
          W.long = km;
        }
      }
    }
    ref = minutesSemaine(W);
  }
}

/// Semaine en cours (0 avant le début, N-1 après la course).
int semaineDe(PlanCourse p, String auj, int N) {
  final k = (_ms(auj, p.debut) / _semaine).floor();
  return math.max(0, math.min(N - 1, k));
}

int joursAvantCourse(PlanCourse p, String auj) => jr(_ms(p.date, auj) / _jour);
bool enPause(PlanCourse p) => p.pauses.isNotEmpty && p.pauses.last.a == null;

/* ---------------- adaptation ---------------- */

/// Après une sortie : trop dure ou douleur → la semaine suivante est allégée. Renvoie le message à afficher.
String? adapter(PlanCourse p, int k, {required num rpe, bool douleur = false}) {
  if (douleur) {
    p.ajust[k + 1] = math.min(p.ajust[k + 1] ?? 1, 0.8);
    return 'Douleur notée : la semaine prochaine est allégée de 20 %. Si elle persiste, fais une pause et consulte.';
  }
  if (rpe >= 9) {
    p.ajust[k + 1] = math.min(p.ajust[k + 1] ?? 1, 0.9);
    return 'Séance très dure : la semaine prochaine est allégée de 10 % pour bien récupérer.';
  }
  return null;
}

/// Reprise après une pause : volume réduit selon la durée de l'arrêt. Renvoie le message à afficher.
String reprendre(PlanCourse p, String auj, int N) {
  final der = p.pauses.lastOrNull;
  if (der == null || der.a != null) return '';
  der.a = auj;
  final jours = jr(_ms(auj, der.de) / _jour), k = semaineDe(p, auj, N);
  if (jours < 4) return 'Reprise : le plan continue normalement.';
  final c1 = jours >= 14 ? 0.6 : (jours >= 7 ? 0.7 : 0.85), c2 = jours >= 14 ? 0.8 : 0.9;
  p.ajust[k] = math.min(p.ajust[k] ?? 1, c1);
  p.ajust[k + 1] = math.min(p.ajust[k + 1] ?? 1, c2);
  final reste = N - 1 - k;
  return 'Reprise après $jours jours : cette semaine est réduite à ${jr(c1 * 100)} %, la suivante à ${jr(c2 * 100)} %.'
      '${jours >= 21 && reste < 6 ? ' Avec si peu de temps avant la course, vise plutôt de finir que le chrono.' : ''}';
}

/// Le plan proposé est-il raisonnable ? Message d'alerte sinon.
String? avertissement(String obj, Chrono? ref, int semainesDispo) {
  final P = _profils[obj]!, deb = ref == null || vdotDe(ref) < 38;
  if (semainesDispo < 2) {
    return 'La course est dans moins de deux semaines : il est trop tard pour une préparation, fais des footings faciles et garde de la fraîcheur.';
  }
  if (obj == 'marathon' && deb && semainesDispo < 16) {
    return 'Un premier marathon demande au moins 16 semaines quand on débute. Le plan sera prudent ; un semi-marathon serait plus sûr à cette échéance.';
  }
  if (semainesDispo < P.nmin) {
    return 'Préparation courte ($semainesDispo semaines au lieu de ${P.nmin} au moins) : le plan reste prudent, vise de finir plutôt qu\'un chrono.';
  }
  return null;
}

/* ---------------- modification d'un plan en cours ---------------- */

/// Nouveaux réglages d'un plan en cours (`r` : obj, date, debut, jours, renfo, ref, et cat, salle, marche, jsem
/// s'ils sont donnés) : pauses, allègements et date de création sont gardés. `decalage` : semaines à ajouter aux
/// numéros de semaine (sorties, allègements) quand le début bouge.
({PlanCourse plan, int decalage}) modifierPlan(PlanCourse a, Map<String, dynamic> r) {
  final decalage = jr(_ms(a.debut, r['debut'] as String) / _semaine);
  final ajust = <String, num>{
    for (final e in a.ajust.entries)
      if (e.key + decalage >= 0) '${e.key + decalage}': e.value,
  };
  final m = {...a.versJson(), ...r, 'ajust': ajust, 'pauses': [for (final p in a.pauses) p.versJson()], 'cree': a.cree};
  if (r['obj'] != 'hyrox') {
    m.remove('cat');
    m.remove('salle');
  }
  if (m['marche'] != true) m.remove('marche');
  return (plan: PlanCourse.depuis(m)!, decalage: decalage);
}

/// Clé « semaine|séance » d'une sortie après décalage du plan (null : la semaine n'existe plus).
String? decalerCle(String? cle, int decalage) {
  if (cle == null || cle.isEmpty || decalage == 0) return cle;
  final p = cle.split('|').map(int.parse).toList();
  return p[0] + decalage >= 0 ? '${p[0] + decalage}|${p[1]}' : null;
}

/// Séance du plan déjà faite ?
bool faite(List<Sortie> S, int k, int j) => S.any((x) => x.s == '$k|$j');

/// Allure d'une sortie, en s/km.
num allureDe(Sortie s) => s.km > 0 ? s.sec / s.km : 0;

/* ---------------- renforcement du coureur ---------------- */

/// Noms des deux séances de renfo dans chaque langue : une séance créée sur le site en anglais est retrouvée.
const nomsRenfoCoureur = [
  ['Renfo coureur A', 'Runner strength A'],
  ['Renfo coureur B', 'Runner strength B'],
];
const nomsRenfoHyrox = [
  ['Renfo Hyrox A', 'Hyrox strength A'],
  ['Renfo Hyrox B', 'Hyrox strength B'],
];
List<String> nomsRenfo(String? obj, int r) => (obj == 'hyrox' ? nomsRenfoHyrox : nomsRenfoCoureur)[r];

typedef ExRenfo = ({String id, int s, int r, String p});

/// Renfo Hyrox : A (ateliers) et B (force), chacun adapté au matériel déclaré.
List<({String nom, List<ExRenfo> ex})> seancesRenfoHyrox(bool Function(String id) dispo) {
  String un(List<String> ids) => ids.firstWhere(dispo, orElse: () => ids.last);
  final A = <ExRenfo>[
    (id: un(['fe', 'fepc']), s: 3, r: 12, p: '90 s'),
    (id: un(['ferm', 'fepc']), s: 3, r: 40, p: '90 s'),
    (id: un(['kbthr', 'gob', 'jsq']), s: 3, r: 12, p: '90 s'),
    (id: 'burpsl', s: 3, r: 8, p: '90 s'),
    (id: 'gai', s: 3, r: 45, p: '45 s'),
  ];
  final B = <ExRenfo>[
    (id: un(['sq', 'gob', 'sqpc']), s: 4, r: 8, p: '2 min'),
    (id: un(['rm', 'rmh', 'pont']), s: 3, r: 10, p: '90 s'),
    (id: un(['rw', 'rw2', 'ra']), s: 3, r: 10, p: '90 s'),
    (id: un(['trpush', 'fsaut']), s: 4, r: 20, p: '2 min'),
  ];
  return [(nom: nomsRenfoHyrox[0][0], ex: A), (nom: nomsRenfoHyrox[1][0], ex: B)];
}

/// Renfo du coureur : A sans matériel, B avec haltères si on en a.
List<({String nom, List<ExRenfo> ex})> seancesRenfo(bool Function(String id) dispo) {
  const A = <ExRenfo>[
    (id: 'mol1', s: 3, r: 12, p: '60 s'),
    (id: 'pont1', s: 3, r: 10, p: '60 s'),
    (id: 'fepc', s: 3, r: 10, p: '60 s'),
    (id: 'nord', s: 3, r: 5, p: '90 s'),
    (id: 'plat', s: 3, r: 30, p: '45 s'),
  ];
  const avecHalteres = <ExRenfo>[
    (id: 'rmh', s: 3, r: 8, p: '90 s'),
    (id: 'bul', s: 3, r: 8, p: '90 s'),
    (id: 'molh', s: 3, r: 15, p: '60 s'),
    (id: 'gai', s: 3, r: 40, p: '45 s'),
  ];
  const sansMateriel = <ExRenfo>[
    (id: 'sqpc', s: 3, r: 15, p: '60 s'),
    (id: 'pont', s: 3, r: 15, p: '60 s'),
    (id: 'mol1', s: 3, r: 15, p: '60 s'),
    (id: 'gai', s: 3, r: 40, p: '45 s'),
  ];
  final B = avecHalteres.every((e) => dispo(e.id)) ? avecHalteres : sansMateriel;
  return [(nom: nomsRenfoCoureur[0][0], ex: A), (nom: nomsRenfoCoureur[1][0], ex: B)];
}

/* ---------------- forme du moment ---------------- */

/// Forme du moment : le VDOT de référence, relevé par les sorties soutenues des 8 dernières semaines (au moins
/// 5 km, ressenti « juste » ou plus). Jamais plus de +3, jamais de baisse.
double vdotActuel(PlanCourse p, List<Sortie> S, String auj) {
  final v0 = vdotDe(p.ref), depuis = decaler(auj, -56);
  num V = v0;
  for (final s in S) {
    if (s.d.compareTo(depuis) < 0 || s.d.compareTo(auj) > 0 || s.km < 5 || s.rpe < 7 || s.sec <= 0) continue;
    V = math.max(V, math.min(v0 + 3, vdot(s.km, s.sec)));
  }
  return jr(V * 10) / 10;
}

/// Gain de forme raisonnable sur une préparation : environ +1 VDOT par 6 semaines de construction, plafonné à +2,5
/// (+4 en débutant).
num gainVdot(String obj, Chrono? ref, int semaines) {
  final construction = math.max(0, semaines - _profils[obj]!.affutage);
  return math.min(estDebutant(ref) ? 4 : 2.5, jr((construction / 6) * 10) / 10);
}

/// Chrono visé en fin de plan.
int objectifChrono(String obj, Chrono? ref, int semaines, [num? V]) =>
    chronoPrevu(obj, math.max(V ?? vdotDe(ref), vdotDe(ref) + gainVdot(obj, ref, semaines)));

/// Chrono estimé sur la distance visée : le plan, amélioré par les sorties soutenues récentes (Riegel).
({int sec, Sortie? depuis}) estimation(PlanCourse p, List<Sortie> S, String auj) {
  final km = distances[p.obj]!.km, v0 = vdotDe(p.ref);
  var best = (sec: chronoPrevu(p.obj, v0), depuis: null as Sortie?);
  final depuis = decaler(auj, -56);
  for (final s in S) {
    if (s.d.compareTo(depuis) < 0 || s.km < 5 || s.rpe < 7 || s.sec <= 0) continue;
    /* Hyrox : la sortie donne l'allure 10 km ; les ateliers restent ceux du niveau de départ */
    final t = p.obj == 'hyrox' ? jr(8 * (riegel(s.km, s.sec, 10) / 10 + 20) + tempsAteliers(v0)) : riegel(s.km, s.sec, km);
    if (t < best.sec) best = (sec: t, depuis: s);
  }
  return best;
}

/* ---------------- course et musculation sur un seul calendrier ---------------- */

/// Jours proposés pour n sorties : la sortie longue le dimanche, jamais deux jours durs collés.
List<int> joursParDefaut(int n) => n <= 3 ? [1, 3, 6] : (n == 4 ? [1, 3, 5, 6] : [0, 1, 3, 4, 6]);

/// Les dates des sorties du plan : la sortie longue le dernier jour choisi, les autres dans l'ordre du plan sur
/// les jours d'avant ; le jour J à sa date. Le renforcement n'est pas posé.
List<({String d, String cle, String nom})> datesDuPlan(PlanCourse p, [List<SemaineCourse>? plan]) {
  final S = plan ?? genererPlan(p);
  final jsem = p.jsem ?? const <int>[];
  final choisis = <int>{...(jsem.isNotEmpty ? jsem : joursParDefaut(p.jours))}.toList()..sort();
  final out = <({String d, String cle, String nom})>[];
  for (final W in S) {
    final runs = [for (final (j, x) in W.seances.indexed) if (x.type != 'renfo') (x: x, j: j)];
    final longue = runs.where((r) => r.x.type == 'longue').firstOrNull;
    final autres = [for (final r in runs) if (r != longue && r.x.type != 'course') r];
    final jours = [...choisis];
    if (longue != null) out.add((d: decaler(W.lundi, jours.removeLast()), cle: '${W.k}|${longue.j}', nom: longue.x.titre));
    for (final (i, r) in autres.indexed) {
      if (i < jours.length) out.add((d: decaler(W.lundi, jours[i]), cle: '${W.k}|${r.j}', nom: r.x.titre));
    }
    for (final r in runs) {
      if (r.x.type == 'course') out.add((d: p.date, cle: '${W.k}|${r.j}', nom: r.x.titre));
    }
  }
  return _trier(out, (a, b) => a.d.compareTo(b.d));
}

/// Pose les sorties du plan dans l'agenda (poserPlan du site) : celles qu'il y avait posées à partir
/// d'aujourd'hui sont retirées, puis chaque sortie à venir et pas encore faite est programmée.
void poserPlan(List<Map<String, dynamic>> A, PlanCourse? plan, List<Sortie> sorties, String auj) {
  A.removeWhere((x) => x['plan'] == true && (x['d']?.toString() ?? '').compareTo(auj) >= 0);
  if (plan == null) return;
  final places = {
    for (final x in A)
      if (x['quoi'] is Map && (x['quoi'] as Map)['t'] == 'course') (x['quoi'] as Map)['cle'],
  };
  for (final x in datesDuPlan(plan)) {
    if (x.d.compareTo(auj) < 0 || places.contains(x.cle)) continue;
    final kj = x.cle.split('|').map(int.parse).toList();
    if (faite(sorties, kj[0], kj[1])) continue;
    programmer(A, {'d': x.d, 'nom': x.nom, 'quoi': {'t': 'course', 'cle': x.cle}, 'plan': true});
  }
}

/* ---------------- écrire dans le compte ---------------- */

Map<String, dynamic> _copieDoc(Map<String, dynamic> d) => Map<String, dynamic>.from(_profond(d) as Map);
Object? _profond(Object? x) => x is Map
    ? {for (final e in x.entries) '${e.key}': _profond(e.value)}
    : x is List
        ? [for (final y in x) _profond(y)]
        : x;

List<Map<String, dynamic>> _liste(Object? l) => [for (final x in (l as List?) ?? const []) if (x is Map) Map<String, dynamic>.from(x)];

/// Les séances de renfo manquantes rejoignent Mes séances ; rien n'en est retiré.
void _ajouterRenfos(Map<String, dynamic> doc, PlanCourse p, bool Function(String id) dispo) {
  final l = [...((doc['SEANCES'] as List?) ?? const [])];
  final s = (p.obj == 'hyrox' ? seancesRenfoHyrox : seancesRenfo)(dispo);
  for (var i = 0; i < math.min(p.renfo, s.length); i++) {
    final noms = nomsRenfo(p.obj, i);
    if (l.any((x) => x is Map && noms.contains(x['nom']))) continue;
    l.add({'nom': s[i].nom, 'ex': [for (final e in s[i].ex) {'id': e.id, 's': e.s, 'r': e.r, 'p': e.p}]});
  }
  doc['SEANCES'] = l;
}

/// Crée le plan (il remplace celui en cours) : agenda, séances de renfo. `dispo` : matériel déclaré.
Map<String, dynamic> creerPlanDoc(Map<String, dynamic> brut, PlanCourse plan, String auj, bool Function(String id) dispo) {
  final doc = _copieDoc(brut);
  doc['COURSE'] = plan.versJson();
  final A = _liste(doc['AGENDA']);
  poserPlan(A, plan, sortiesDe((doc['SORTIES'] as List?) ?? const []), auj);
  doc['AGENDA'] = A;
  _ajouterRenfos(doc, plan, dispo);
  return doc;
}

/// Change les réglages du plan en cours : les sorties du plan suivent leur semaine du calendrier.
Object modifierPlanDoc(Map<String, dynamic> brut, Map<String, dynamic> reglages, String auj, bool Function(String id) dispo) {
  final doc = _copieDoc(brut);
  final a = PlanCourse.depuis(doc['COURSE']);
  if (a == null) return "Ta préparation n'existe plus.";
  final m = modifierPlan(a, reglages);
  doc['COURSE'] = m.plan.versJson();
  if (m.decalage != 0) {
    doc['SORTIES'] = [
      for (final o in _liste(doc['SORTIES']))
        if (o['s'] is String)
          (switch (decalerCle(o['s'] as String, m.decalage)) { final c? => {...o, 's': c}, null => {...o}..remove('s') })
        else
          o,
    ];
  }
  _ajouterRenfos(doc, m.plan, dispo);
  final A = _liste(doc['AGENDA']);
  poserPlan(A, m.plan, sortiesDe((doc['SORTIES'] as List?) ?? const []), auj);
  doc['AGENDA'] = A;
  return doc;
}

/// Supprime la préparation : ses sorties à venir quittent l'agenda, les sorties notées restent.
Map<String, dynamic> supprimerPlanDoc(Map<String, dynamic> brut, String auj) {
  final doc = _copieDoc(brut);
  doc['COURSE'] = null;
  final A = _liste(doc['AGENDA']);
  poserPlan(A, null, const [], auj);
  doc['AGENDA'] = A;
  return doc;
}

/// Met le plan en pause, ou le reprend (le volume de reprise baisse). Renvoie le document et le message.
({Map<String, dynamic> doc, String msg})? basculerPauseDoc(Map<String, dynamic> brut, String auj) {
  final doc = _copieDoc(brut);
  final p = PlanCourse.depuis(doc['COURSE']);
  if (p == null) return null;
  var msg = '';
  if (enPause(p)) {
    msg = reprendre(p, auj, genererPlan(p, vdotActuel(p, sortiesDe((doc['SORTIES'] as List?) ?? const []), auj)).length);
  } else {
    p.pauses.add(PauseCourse(auj));
  }
  doc['COURSE'] = p.versJson();
  return (doc: doc, msg: msg);
}

/// Note une sortie (libre, ou la séance `cle` du plan) : une sortie trop dure ou une douleur allège la semaine
/// suivante ; un test se court à fond, « très dur » n'allège donc rien (la douleur, si). Renvoie le document et le
/// message d'adaptation.
({Map<String, dynamic> doc, String? msg}) noterSortie(Map<String, dynamic> brut, Sortie s, {SeanceCourse? seance}) {
  final doc = _copieDoc(brut);
  doc['SORTIES'] = [...((doc['SORTIES'] as List?) ?? const []), s.versJson()];
  String? msg;
  final p = PlanCourse.depuis(doc['COURSE']);
  if (p != null && s.s != null) {
    msg = adapter(p, int.parse(s.s!.split('|')[0]), rpe: seance?.test == true ? math.min(s.rpe, 8) : s.rpe, douleur: s.douleur);
    doc['COURSE'] = p.versJson();
  }
  return (doc: doc, msg: msg);
}

/// Aujourd'hui, « AAAA-MM-JJ ».
String aujourdhui() => jourDe(DateTime.now());
