/* Onglet Repas, logique pure (reprise de web/lib/logic/repas.ts et nutrition.ts, mêmes règles ; la
   référence calculée par le site est dans test/repas_site.json). Besoins du jour, portions,
   recettes compatibles, « avec ce que j'ai », semaine de repas et liste de courses.
   Démarche : un besoin estimé une fois (Mifflin-St Jeor × activité réelle, ajusté à l'objectif),
   les recettes mises à la portion de chacun d'après les protéines visées pour ce repas.
   Les données (aliments, recettes, prix) viennent de assets/repas.json (outils/exporter-repas.mjs). */
import 'dart:math' as math;

import 'bilan_semaine.dart' show objectifProteines;
import 'modele.dart';
import 'poids.dart' show dernierPoids;

/* ---------------- arrondis et petits outils, comme en JavaScript ---------------- */

/// Math.round de JavaScript (la moitié va vers le haut, même en négatif).
int rond(num x) => (x + 0.5).floor();

/// Un nombre à la française, sans « ,0 » : 1.5 → « 1,5 », 2.0 → « 2 ».
String nombre(num x) => (x == x.roundToDouble() ? x.toInt().toString() : x.toString()).replaceAll('.', ',');

/// Tri stable (comme Array.prototype.sort) : à égalité, l'ordre de départ est gardé.
List<T> trierStable<T>(Iterable<T> l, int Function(T a, T b) cmp) {
  final ix = l.toList().asMap().entries.toList();
  ix.sort((a, b) {
    final c = cmp(a.value, b.value);
    return c != 0 ? c : a.key - b.key;
  });
  return [for (final e in ix) e.value];
}

int _signe(num x) => x > 0 ? 1 : x < 0 ? -1 : 0;

const _accents = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', 'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y',
};

/// Sans accents ni majuscules (comme normalize("NFD") puis retrait des accents, en minuscules).
String sansAccents(String s) => s.toLowerCase().split('').map((c) => _accents[c] ?? c).join();

/// Pour ranger des noms à la française (comme localeCompare) : sans accents, « œ » rangé comme « oe »,
/// puis tel quel.
int comparerNoms(String a, String b) {
  String cle(String s) => sansAccents(s).replaceAll('œ', 'oe').replaceAll('æ', 'ae');
  final c = cle(a).compareTo(cle(b));
  return c != 0 ? c : a.compareTo(b);
}

/* ---------------- données ---------------- */

class Aliment {
  final String id, n, ray, m, e;
  final num kcal, p, g, l;
  /// Ce qui se compte : nom de l'unité et grammes (œuf, 50).
  final (String, num)? u;
  const Aliment(this.id, this.n, this.ray, this.kcal, this.p, this.g, this.l, this.m, this.e, [this.u]);

  factory Aliment.depuis(Map<String, dynamic> j) {
    final u = j['u'];
    return Aliment(j['id'] as String, j['n'] as String, j['ray'] as String, j['kcal'] as num, j['p'] as num, j['g'] as num, j['l'] as num,
        j['m'] as String? ?? '', j['e'] as String? ?? '🛒', u is List && u.length == 2 ? (u[0] as String, u[1] as num) : null);
  }
}

class Recette {
  final String id, n, m, note;
  final int min;
  final List<String> t, mat, e;
  final List<(String, num)> ing;
  /// Photo Unsplash (identifiant et photographe), quand elle existe.
  final ({String img, String auteur})? photo;
  const Recette(this.id, this.n, this.m, this.min, this.t, this.mat, this.ing, this.e, this.note, [this.photo]);

  factory Recette.depuis(Map<String, dynamic> j) {
    final ph = j['photo'];
    return Recette(
      j['id'] as String,
      j['n'] as String,
      j['m'] as String,
      (j['min'] as num).toInt(),
      [for (final x in j['t'] as List) x as String],
      [for (final x in j['mat'] as List) x as String],
      [for (final x in j['ing'] as List) ((x as List)[0] as String, x[1] as num)],
      [for (final x in j['e'] as List) x as String],
      j['note'] as String? ?? '',
      ph is Map ? (img: ph['img'] as String, auteur: ph['auteur'] as String) : null,
    );
  }

  bool a(String etiquette) => t.contains(etiquette);
}

class DonneesRepas {
  final Map<String, Aliment> alim;
  final List<({String k, String n})> rayons;
  final List<Recette> recettes;
  final Map<String, Recette> parId;
  /// Prix au kilo (ou au litre) et emballage courant en grammes.
  final Map<String, (num, num)> prix;
  final (num, num) fourchette;
  DonneesRepas(this.alim, this.rayons, this.recettes, this.prix, this.fourchette) : parId = {for (final r in recettes) r.id: r};

  factory DonneesRepas.depuis(Map<String, dynamic> j) => DonneesRepas(
        {for (final a in j['aliments'] as List) (a as Map)['id'] as String: Aliment.depuis(Map<String, dynamic>.from(a))},
        [for (final r in j['rayons'] as List) (k: (r as Map)['k'] as String, n: r['n'] as String)],
        [for (final r in j['recettes'] as List) Recette.depuis(Map<String, dynamic>.from(r as Map))],
        {for (final e in (j['prix'] as Map).entries) e.key as String: ((e.value as List)[0] as num, (e.value as List)[1] as num)},
        ((j['fourchette'] as List)[0] as num, (j['fourchette'] as List)[1] as num),
      );
}

DonneesRepas? _d;

/// Les données de l'onglet Repas (assets/repas.json), une fois chargées.
DonneesRepas get donneesRepas => _d ?? (throw StateError('assets/repas.json pas encore chargé'));
bool get donneesRepasPretes => _d != null;
void chargerDonneesRepas(Map<String, dynamic> j) => _d = DonneesRepas.depuis(j);

Map<String, Aliment> get alim => donneesRepas.alim;
List<Recette> get recettes => donneesRepas.recettes;
Map<String, Recette> get recetteParId => donneesRepas.parId;

/* aliments ajoutés par l'utilisateur : noms, rayons et emojis, tenus à jour à chaque lecture des préférences */
final Map<String, AlimentPerso> _perso = {};
bool estPerso(String id) => id.startsWith('perso:');
String nomAliment(String id) => alim[id]?.n ?? _perso[id]?.n ?? id;
String emojiDe(String id) => alim[id]?.e ?? _perso[id]?.e ?? '🛒';
/// « 🥦 Brocoli »
String avecEmoji(String id) => '${emojiDe(id)} ${nomAliment(id)}';

/* ---------------- préférences ---------------- */

class AlimentPerso {
  final String id, n, ray, e;
  const AlimentPerso(this.id, this.n, this.ray, this.e);
  static AlimentPerso? depuis(Object? j) =>
      j is Map && j['id'] is String ? AlimentPerso(j['id'] as String, '${j['n'] ?? j['id']}', '${j['ray'] ?? 'autre'}', '${j['e'] ?? '🛒'}') : null;
  Map<String, dynamic> versJson() => {'id': id, 'n': n, 'ray': ray, 'e': e};
}

/// Préférences repas (A.repas). Régime : 0 omnivore · 1 pescétarien · 2 végétarien · 3 vegan. Culte : 0 aucun ·
/// 1 halal · 2 casher. Temps : 0 ≤ 15 min · 1 ≤ 30 min · 2 sans limite.
class PrefsRepas {
  final bool fait;
  final int regime, culte, temps, pers;
  final List<String> allergies, exclus, mat, stock;
  final bool kcal, conso;
  final List<AlimentPerso> perso;
  final num? budget;
  final Map<String, num> prix;
  /// Le reste de A.repas, gardé tel quel à l'écriture.
  final Map<String, dynamic> brut;
  const PrefsRepas({
    this.fait = false,
    this.regime = 0,
    this.culte = 0,
    this.temps = 2,
    this.pers = 1,
    this.allergies = const [],
    this.exclus = const [],
    this.mat = const ['plaques', 'four', 'micro', 'mixeur'],
    this.stock = const [],
    this.kcal = false,
    this.conso = false,
    this.perso = const [],
    this.budget,
    this.prix = const {},
    this.brut = const {},
  });

  PrefsRepas copie({
    bool? fait,
    int? regime,
    int? culte,
    int? temps,
    int? pers,
    List<String>? allergies,
    List<String>? exclus,
    List<String>? mat,
    List<String>? stock,
    bool? kcal,
    bool? conso,
    List<AlimentPerso>? perso,
    num? Function()? budget,
    Map<String, num>? prix,
  }) =>
      PrefsRepas(
        fait: fait ?? this.fait,
        regime: regime ?? this.regime,
        culte: culte ?? this.culte,
        temps: temps ?? this.temps,
        pers: pers ?? this.pers,
        allergies: allergies ?? this.allergies,
        exclus: exclus ?? this.exclus,
        mat: mat ?? this.mat,
        stock: stock ?? this.stock,
        kcal: kcal ?? this.kcal,
        conso: conso ?? this.conso,
        perso: perso ?? this.perso,
        budget: budget != null ? budget() : this.budget,
        prix: prix ?? this.prix,
        brut: brut,
      );

  Map<String, dynamic> versJson() {
    final j = Map<String, dynamic>.from(brut)
      ..addAll({
        'fait': fait,
        'regime': regime,
        'culte': culte,
        'allergies': allergies,
        'exclus': exclus,
        'temps': temps,
        'mat': mat,
        'kcal': kcal,
        'stock': stock,
        'pers': pers,
        'perso': [for (final a in perso) a.versJson()],
        'prix': prix,
        'conso': conso,
      });
    if (budget == null) {
      j.remove('budget');
    } else {
      j['budget'] = budget;
    }
    if (!fait) j.remove('fait');
    return j;
  }
}

List<String> _chaines(Object? l, List<String> defaut) => l is List ? [for (final x in l) if (x is String) x] : defaut;
int _entier(Object? x, int defaut) => x is num ? x.toInt() : defaut;

PrefsRepas prefsDe(Map<String, dynamic>? a) {
  final r = a?['repas'];
  final j = r is Map ? Map<String, dynamic>.from(r) : <String, dynamic>{};
  final p = PrefsRepas(
    fait: j['fait'] == true,
    regime: _entier(j['regime'], 0),
    culte: _entier(j['culte'], 0),
    temps: _entier(j['temps'], 2),
    pers: _entier(j['pers'], 1),
    allergies: _chaines(j['allergies'], const []),
    exclus: _chaines(j['exclus'], const []),
    mat: _chaines(j['mat'], const ['plaques', 'four', 'micro', 'mixeur']),
    stock: _chaines(j['stock'], const []),
    kcal: j['kcal'] == true,
    conso: j['conso'] == true,
    perso: [for (final x in (j['perso'] is List ? j['perso'] as List : const [])) ?AlimentPerso.depuis(x)],
    budget: j['budget'] is num && (j['budget'] as num) > 0 ? j['budget'] as num : null,
    prix: {for (final e in (j['prix'] is Map ? (j['prix'] as Map).entries : const <MapEntry>[])) if (e.value is num) '${e.key}': e.value as num},
    brut: j,
  );
  for (final x in p.perso) {
    _perso[x.id] = x;
  }
  return p;
}

const regimes = ['Omnivore', 'Pescétarien', 'Végétarien', 'Vegan'];
const cultes = ['Aucun', 'Halal', 'Casher'];
const allergiesRepas = [
  ('l', 'Lactose'), ('g', 'Gluten'), ('o', 'Œufs'), ('c', 'Fruits à coque'), ('r', 'Arachide'), ('p', 'Poisson et fruits de mer'),
  ('s', 'Soja'), ('e', 'Sésame'), ('u', 'Moutarde'), ('y', 'Céleri'),
];
const tempsRepas = ['15 min max', '30 min max', 'Pas de limite'];
const materielsRepas = [('plaques', 'Plaques'), ('four', 'Four'), ('micro', 'Micro-ondes'), ('mixeur', 'Mixeur')];
const _tempsMax = [15, 30, 1 << 30];

/// Un aliment ajouté par l'utilisateur, avec un identifiant tiré de son nom.
AlimentPerso nouvelAliment(String n, String ray, String e, [List<AlimentPerso> existants = const []]) {
  var s = sansAccents(n.trim()).replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  if (s.length > 40) s = s.substring(0, 40);
  final base = 'perso:$s';
  var id = base, k = 2;
  while (existants.any((a) => a.id == id)) {
    id = '$base-${k++}';
  }
  final nom = n.trim();
  return AlimentPerso(id, nom.length > 40 ? nom.substring(0, 40) : nom, ray, e);
}

/// Emojis proposés pour un aliment ajouté, d'après le rayon.
const emojisRayon = <String, List<String>>{
  'leg': ['🥬', '🥦', '🥕', '🧅', '🫑', '🍆', '🥒', '🌽'],
  'fru': ['🍎', '🍐', '🍑', '🍓', '🍇', '🍍', '🍒', '🥝'],
  'prot': ['🍗', '🥩', '🐟', '🦐', '🥚', '🧊', '🦃', '🥓'],
  'lait': ['🥛', '🧀', '🥣', '🧈', '🍦', '🥤', '🍶', '🧋'],
  'fec': ['🍞', '🍚', '🍝', '🥔', '🌾', '🥐', '🫓', '🥯'],
  'epi': ['🫙', '🥫', '🍯', '🍫', '🥜', '🧂', '🌶️', '🫒'],
  'autre': ['🛒', '🧻', '🧽', '🧴', '🥤', '☕', '🍵', '🍪'],
};

/* ---------------- recettes ---------------- */

String _marques(Recette r) => r.ing.map((x) => alim[x.$1]?.m ?? '').join();

/// Régime d'une recette, déduit de ses ingrédients : 0 viande · 1 poisson · 2 végétarien · 3 vegan.
int regimeDe(Recette r) {
  final m = _marques(r);
  return m.contains('v') ? 0 : m.contains('p') ? 1 : m.contains('a') ? 2 : 3;
}

List<String> allergenesDe(Recette r) {
  final m = _marques(r);
  return [for (final (k, _) in allergiesRepas) if (m.contains(k)) k];
}

String nomAllergie(String k) => allergiesRepas.firstWhere((x) => x.$1 == k, orElse: () => (k, k)).$2;
String nomMateriel(String k) => materielsRepas.firstWhere((x) => x.$1 == k, orElse: () => (k, k)).$2;

/// Halal : sans porc. Casher : sans porc ni fruits de mer, et jamais viande et laitage ensemble.
bool conformeCulte(Recette r, [int culte = 0]) {
  final m = _marques(r);
  if (culte >= 1 && m.contains('h')) return false;
  if (culte == 2 && (m.contains('k') || (m.contains('v') && m.contains('l')))) return false;
  return true;
}

bool compatible(Recette r, PrefsRepas p) {
  if (regimeDe(r) < p.regime) return false;
  if (!conformeCulte(r, p.culte)) return false;
  final m = _marques(r);
  if (p.allergies.any(m.contains)) return false;
  if (r.ing.any((x) => p.exclus.contains(x.$1))) return false;
  if (r.min > _tempsMax[p.temps.clamp(0, 2).toInt()]) return false;
  return r.mat.every(p.mat.contains);
}

List<Recette> recettesPour(PrefsRepas p) => [for (final r in recettes) if (compatible(r, p)) r];

/// Ce qui écarte une recette des réglages : le temps ou le matériel seulement (régime, culte, allergies et
/// aliments exclus ne se contournent jamais). null : la recette est dans les réglages, ou pas montrable.
String? horsReglages(Recette r, PrefsRepas p) {
  if (compatible(r, p) || !compatible(r, p.copie(temps: 2, mat: [for (final m in materielsRepas) m.$1]))) return null;
  final manque = [for (final m in r.mat) if (!p.mat.contains(m)) nomMateriel(m)];
  return [if (r.min > _tempsMax[p.temps.clamp(0, 2).toInt()]) '${r.min} min', ...manque].join(' · ');
}

/// Recherche sans accents ni majuscules dans le nom et les ingrédients (« pates » trouve « Gratin de pâtes »).
bool trouveRecette(Recette r, String q) {
  final f = sansAccents(q.trim());
  return f.isEmpty || sansAccents('${r.n} ${r.ing.map((x) => nomAliment(x.$1)).join(' ')}').contains(f);
}

class Macros {
  final int kcal, p, g, l;
  const Macros(this.kcal, this.p, this.g, this.l);
}

/// Valeurs d'une recette pour `f` portions (calculées à partir des aliments).
Macros macros(Recette r, [num f = 1]) {
  num k = 0, p = 0, g = 0, l = 0;
  for (final (id, q) in r.ing) {
    final a = alim[id];
    if (a == null) continue;
    k += a.kcal * q * f / 100;
    p += a.p * q * f / 100;
    g += a.g * q * f / 100;
    l += a.l * q * f / 100;
  }
  return Macros(rond(k), rond(p), rond(g), rond(l));
}

/* ---------------- besoins ---------------- */

const creneaux = ['matin', 'dejeuner', 'diner', 'collation'];
const nomCreneau = {'matin': 'Petit-déjeuner', 'dejeuner': 'Déjeuner', 'diner': 'Dîner', 'collation': 'Collation'};

/// Part des besoins du jour par moment (un jour de séance, la collation compte plus).
const _part = {'matin': [0.25, 0.25], 'dejeuner': [0.35, 0.3], 'diner': [0.3, 0.3], 'collation': [0.1, 0.15]};
num part(String c, bool seance) => _part[c]![seance ? 1 : 0];
String creneauDe(String m) => m == 'matin' ? 'matin' : m == 'collation' ? 'collation' : 'dejeuner';

class Besoins {
  final int kcal, p, g, l;
  final bool seance;
  final String? ajustement;
  final int? eau;
  final bool seche;
  const Besoins({required this.kcal, required this.p, required this.g, required this.l, required this.seance, this.ajustement, this.eau, this.seche = false});
}

String _isoUtc(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String().substring(0, 10);
String _isoLocal(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String z(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${z(d.month)}-${z(d.day)}';
}

num _n(Object? x, [num defaut = 0]) => x is num ? x : defaut;

/// Jours d'activité des 7 derniers jours (musculation, cardio, course).
int joursActifs(Etat e, int maintenant) {
  final jours = <String>{};
  final depuis = _isoUtc(maintenant - 6 * 86400000);
  for (final l in e.hist) {
    if (l.d.compareTo(depuis) >= 0) jours.add(l.d);
  }
  for (final c in e.cardio) {
    if (c['ts'] is num) {
      final d = _isoUtc((c['ts'] as num).toInt());
      if (d.compareTo(depuis) >= 0) jours.add(d);
    }
  }
  for (final s in e.sorties) {
    if (s['d'] is String && (s['d'] as String).compareTo(depuis) >= 0) jours.add(s['d'] as String);
  }
  return jours.length;
}

/// Dépense des séances d'un jour : MET nets (au-dessus du repos) × poids × durée : musculation 4,
/// cardio 6, course (≈ 1 kcal/kg/km). `endurance` : minutes de cardio et de course.
({num kcal, num endurance}) depenseSeances(Etat e, num kg, String jour) {
  num kcal = 0, endurance = 0;
  for (final l in e.hist) {
    if (l.d == jour) kcal += 4 * kg * ((l.min == null || l.min == 0 ? 45 : l.min!) / 60);
  }
  for (final c in e.cardio) {
    if (c['ts'] is num && _isoLocal((c['ts'] as num).toInt()) == jour) {
      final m = _n(c['min']);
      kcal += 6 * kg * (m / 60);
      endurance += m;
    }
  }
  for (final s in e.sorties) {
    if (s['d'] == jour) {
      kcal += kg * _n(s['km']);
      endurance += _n(s['sec']) / 60;
    }
  }
  return (kcal: kcal, endurance: endurance);
}

int? _msDe(String d) => DateTime.tryParse('${d}T00:00:00Z')?.millisecondsSinceEpoch;

/// Ajustement au poids : tendance sur les 21 derniers jours, par régression linéaire sur au moins
/// 4 pesées étalées sur 10 jours ou plus. En sèche on vise −0,5 à −1 % du poids par semaine, en
/// prise de muscle +0,1 à +0,5 %.
({int kcal, String? texte}) ajustementPoids(Map<String, dynamic> a, int maintenant) {
  final brut = a['poids'] is List ? a['poids'] as List : const [];
  final P = <(int, num)>[
    for (final x in brut)
      if (x is List && x.length >= 2 && x[0] is String && x[1] is num && (x[1] as num) > 0)
        if (_msDe(x[0] as String) case final t? when t >= maintenant - 21 * 86400000) (t, x[1] as num),
  ];
  if (P.length < 4) return (kcal: 0, texte: null);
  final t0 = P[0].$1;
  final xs = [for (final p in P) (p.$1 - t0) / 86400000], ys = [for (final p in P) p.$2];
  if (xs.last < 10) return (kcal: 0, texte: null);
  final mx = xs.reduce((a, b) => a + b) / xs.length, my = ys.reduce((a, b) => a + b) / ys.length;
  num vx = 0, cov = 0;
  for (var i = 0; i < xs.length; i++) {
    vx += (xs[i] - mx) * (xs[i] - mx);
    cov += (xs[i] - mx) * (ys[i] - my);
  }
  if (vx == 0) return (kcal: 0, texte: null);
  final pente = cov / vx;
  final parSemaine = pente * 7 / my * 100;
  final f = '${parSemaine > 0 ? '+' : ''}${parSemaine.toStringAsFixed(1).replaceAll('.', ',')}';
  final o = a['objectif'];
  if (o == 2) {
    if (parSemaine > -0.25) return (kcal: -150, texte: 'Ton poids bouge peu ($f % par semaine) : −150 kcal pour avancer.');
    if (parSemaine < -1) return (kcal: 150, texte: 'Tu perds vite ($f % par semaine) : +150 kcal pour garder ton muscle.');
  }
  if (o == 0) {
    if (parSemaine < 0.1) return (kcal: 150, texte: 'Ton poids ne monte pas ($f % par semaine) : +150 kcal pour construire.');
    if (parSemaine > 0.5) return (kcal: -100, texte: 'Tu prends vite ($f % par semaine) : −100 kcal pour limiter le gras.');
  }
  return (kcal: 0, texte: null);
}

/// Poids de référence : au-delà d'un IMC de 30, le poids « ajusté » (poids à IMC 25 + 40 % de l'excédent).
num poidsReference(Map<String, dynamic> a, num p) {
  final profil = a['profil'] is Map ? a['profil'] as Map : const {};
  final cm = profil['Taille'];
  if (cm is! num || cm == 0) return p;
  final m2 = (cm / 100) * (cm / 100), ideal = 25 * m2;
  return p / m2 > 30 ? ideal + 0.4 * (p - ideal) : p;
}

const _texteSansDeficit =
    'Pas de déficit proposé ici : avant 18 ans ou avec un poids déjà bas, perdre du poids se décide avec un médecin ou un diététicien. Les repas visent ton maintien.';

/// Besoins du jour : métabolisme de base (Mifflin-St Jeor) × activité habituelle, plus la dépense des
/// séances du jour (faites, sinon une séance de ta durée habituelle) ; ajustés à l'objectif et à la
/// tendance de ton poids ; jamais sous la disponibilité énergétique minimale (30 kcal/kg de masse maigre).
/// Protéines : objectif de l'app. Glucides selon l'entraînement, lipides ≥ 0,8 g/kg (0,6 s'il faut de la place).
Besoins besoins(Etat e, bool seance, {DateTime? maintenant}) {
  final now = (maintenant ?? DateTime.now()).millisecondsSinceEpoch;
  final a = e.a;
  final profil = a['profil'] is Map ? a['profil'] as Map : const {};
  final num kg = dernierPoids(a) ?? 70;
  final sexe = a['sexe'] is num ? (a['sexe'] as num).toInt() : 2;
  final num cm = profil['Taille'] is num ? profil['Taille'] as num : (sexe == 1 ? 165 : 177);
  final num age = profil['Âge'] is num ? profil['Âge'] as num : 30;
  final base = 10 * kg + 6.25 * cm - 5 * age + (sexe == 0 ? 5 : sexe == 1 ? -161 : -78);
  /* activité hors séances : selon le rythme de la semaine (séances notées ou objectif déclaré) */
  final rythme = math.min(6, math.max(joursActifs(e, now), _n(a['objHebdo'])));
  final napRepos = math.min(1.55, 1.3 + 0.03 * rythme);
  final fait = depenseSeances(e, kg, _isoLocal(now));
  final num duree = a['duree'] is num ? a['duree'] as num : 45;
  final seanceKcal = seance ? math.max(fait.kcal, 4 * kg * (duree / 60)) : fait.kcal;
  /* garde-fous : pas de déficit avant 18 ans ni sous un IMC de 18,5 */
  final imc = kg / ((cm / 100) * (cm / 100)), prudence = age < 18 || imc < 18.5;
  final obj = a['objectif'] is num ? (a['objectif'] as num).toInt() : 3, sansDeficit = prudence && obj == 2;
  const facteurs = [1.1, 1.05, 0.85, 1.0];
  final num objectif = sansDeficit ? 1 : (obj >= 0 && obj < 4 ? facteurs[obj] : 1);
  final brut = ajustementPoids(a, now);
  final adj = prudence
      ? (kcal: math.max(0, brut.kcal), texte: sansDeficit ? _texteSansDeficit : (brut.kcal > 0 ? brut.texte : null))
      : brut;
  /* masse grasse estimée par l'IMC (Deurenberg, 1991), bornée */
  final h = sexe == 0 ? 1 : sexe == 1 ? 0 : 0.5;
  final gras = math.min(0.5, math.max(0.08, (1.2 * imc + 0.23 * math.max(age, 18) - 10.8 * h - 5.4) / 100));
  final masseMaigre = kg * (1 - gras);
  final kcal = [base * 1.1, 30 * masseMaigre + seanceKcal, (base * napRepos + seanceKcal) * objectif + adj.kcal].reduce(math.max);
  final hEnd = fait.endurance / 60;
  final num gkg = hEnd >= 1 ? math.min(10, 5 + 2 * (hEnd - 1)) : (seance || hEnd > 0 ? math.max(3, 2 + 3 * hEnd) : 2);
  final p = objectifProteines(a), gMin = gkg * kg;
  final lMin = math.max(0.6 * kg, 0.2 * kcal / 9);
  num l = math.max(0.8 * kg, 0.27 * kcal / 9), g = (kcal - p * 4 - l * 9) / 4;
  if (g < gMin) {
    l = math.max(lMin, (kcal - p * 4 - gMin * 4) / 9);
    g = math.max(gMin, (kcal - p * 4 - l * 9) / 4);
  }
  int r5(num x) => rond(x / 5) * 5;
  final total = math.max(kcal, p * 4 + r5(l) * 9 + r5(g) * 4);
  final minutes = (seance ? math.max(duree, 0) : 0) + fait.endurance;
  final eau = rond((35 * poidsReference(a, kg) + minutes / 60 * 500) / 100) * 100;
  return Besoins(
    kcal: rond(total / 10) * 10,
    p: p.round(),
    g: r5(g),
    l: r5(l),
    seance: seance,
    eau: eau,
    seche: objectif < 1,
    ajustement: adj.texte,
  );
}

/// Méthode de la main pour un repas : paumes de protéines (~25 g), poings de féculents (~30 g de
/// glucides), pouces de matières grasses (~8 g), poings de légumes.
({num paumes, num poings, num pouces, num legumes}) mains(Besoins b, String c) {
  final s = part(c, b.seance);
  num demi(num x) => math.max(0.5, rond(x * 2) / 2);
  return (
    paumes: demi(b.p * s / 25),
    poings: demi(b.g * s / 30),
    pouces: demi(b.l * s / 8),
    legumes: c == 'dejeuner' || c == 'diner' ? 2 : c == 'matin' ? 0.5 : 0,
  );
}

/// Portions d'une recette pour une personne : de quoi couvrir l'énergie visée à ce repas, en montant
/// s'il le faut vers les protéines visées (entre ½ et 2 fois la recette de base, par quarts ; les
/// desserts restent à une portion).
num portion(Recette r, Besoins b, [String? creneau]) {
  if (r.a('dessert')) return 1;
  final c = creneau ?? creneauDe(r.m);
  final s = part(c, b.seance), m = macros(r);
  final fKcal = b.kcal * s / (m.kcal == 0 ? 1 : m.kcal), fProt = b.p * s / (m.p == 0 ? 1 : m.p);
  final f = fKcal * m.p >= 0.9 * b.p * s ? fKcal : math.min(fProt * 0.9, fKcal * (b.seche ? 1.1 : 1.25));
  final (mn, mx) = r.m == 'collation' ? (0.5, 1.5) : (0.5, 2.0);
  final v = math.min(mx, math.max(mn, rond(f * 4) / 4));
  return v == v.roundToDouble() ? v.toInt() : v;
}

/// Ce qui manque en protéines à un repas, une fois la portion choisie (0 si la cible est tenue).
int protManquantes(Recette r, Besoins b, [String? creneau]) {
  if (r.a('dessert')) return 0;
  final c = creneau ?? creneauDe(r.m);
  final manque = b.p * part(c, b.seance) - macros(r, portion(r, b, c)).p;
  return manque >= 8 ? rond(manque / 5) * 5 : 0;
}

/// Ce qui manque en glucides à un repas (jours d'endurance surtout).
int glucManquants(Recette r, Besoins b, [String? creneau]) {
  if (r.a('dessert')) return 0;
  final c = creneau ?? creneauDe(r.m);
  final manque = b.g * part(c, b.seance) - macros(r, portion(r, b, c)).g;
  return manque >= 25 ? rond(manque / 5) * 5 : 0;
}

/// Féculents pesés secs : la fiche le précise (80 g de riz sec ≈ 240 g cuit).
const sec = {'riz', 'riz_complet', 'pates', 'pates_comp', 'quinoa', 'semoule', 'lentilles', 'lentilles_corail', 'nouilles_riz', 'avoine'};

/* ---------------- quantités affichées ---------------- */

const _liquides = {'lait', 'lait_soja', 'lait_coco'};
const _cuilleres = {'huile', 'moutarde', 'vinaigre', 'sauce_soja', 'miel', 'sirop_erable'};

String _pluriel(String n) =>
    n.split(' ').map((w) => w.length < 3 || RegExp(r'[sxz]$').hasMatch(w) ? w : w + (w.endsWith('au') ? 'x' : 's')).join(' ');

/// « 2 œufs », « 150 g », « 250 ml », « 1 c. à soupe »… `entier` : pour la liste de courses (unités entières).
String quantite(String id, num g, [bool entier = false]) {
  final a = alim[id];
  if (a == null) return '${rond(g)} g';
  if (id == 'sel_poivre') return 'à ton goût';
  if (_cuilleres.contains(id)) {
    if (g < 7) return '1 c. à café';
    return '${math.max(1, rond(g / 10))} c. à soupe';
  }
  if (a.ray == 'base' && g <= 5) return '1 c. à café';
  if (a.u != null) {
    final (nom, gu) = a.u!;
    final n = g / gu;
    if (n >= 0.75 || id == 'oeuf' || id == 'ail') {
      final num k = entier ? math.max(1, (n - 0.1).ceil()) : math.max(id == 'oeuf' || id == 'ail' ? 1 : 0.5, rond(n * 2) / 2);
      return '${nombre(k)} ${k > 1 ? _pluriel(nom) : nom}';
    }
  }
  final ml = _liquides.contains(id);
  if (g >= 1000) return '${nombre(rond(g / 100) / 10)} ${ml ? 'l' : 'kg'}';
  return '${g >= 20 ? rond(g / 5) * 5 : rond(g)} ${ml ? 'ml' : 'g'}';
}

/* ---------------- suggestions du jour ---------------- */

/// Hachage stable (FNV-1a sur 32 bits, comme le site) : la même suggestion pour un jour donné.
int hache(String s) {
  var h = 2166136261;
  for (final r in s.runes) {
    final c = r > 0xFFFF ? ((r - 0x10000) >> 10) + 0xD800 : r;
    h = (((h ^ c) & 0xFFFFFFFF) * 16777619) & 0xFFFFFFFF;
  }
  return h;
}

List<Recette> melanger(Iterable<Recette> l, String graine) {
  final cles = {for (final r in l) r.id: hache(graine + r.id)};
  return trierStable(l, (a, b) => cles[a.id]!.compareTo(cles[b.id]!));
}

/// Une recette par créneau (petit-déjeuner, déjeuner, dîner, collation) ; `decal` fait tourner un créneau.
Map<String, Recette> suggestions(PrefsRepas p, String jour, bool seance, [Map<String, int> decal = const {}]) {
  final ok = recettesPour(p), r = <String, Recette>{};
  void pour(String c, List<Recette> l) {
    if (l.isNotEmpty) r[c] = l[(decal[c] ?? 0) % l.length];
  }

  pour('matin', melanger(ok.where((x) => x.m == 'matin'), '${jour}m'));
  pour('dejeuner', melanger(ok.where((x) => x.m == 'repas'), '${jour}d'));
  /* dîner : un autre plat que le déjeuner */
  final plats = melanger(ok.where((x) => x.m == 'repas'), '${jour}s');
  final autres = plats.where((x) => x.id != r['dejeuner']?.id).toList();
  pour('diner', autres.isNotEmpty ? autres : plats);
  /* collation : avant / après la séance un jour d'entraînement, sinon plutôt légère */
  final col = ok.where((x) => x.m == 'collation' && !x.a('dessert')).toList();
  final prio = seance ? col.where((x) => x.a('post') || x.a('pre')).toList() : col;
  pour('collation', melanger(prio.isNotEmpty ? prio : col, '${jour}c'));
  return r;
}

/* ---------------- « avec ce que j'ai » ---------------- */

class Correspondance {
  final Recette r;
  final int ont, total;
  final List<String> manque;
  const Correspondance(this.r, this.ont, this.total, this.manque);
}

/// Recettes classées par part d'ingrédients déjà là (les produits de base ne comptent pas).
List<Correspondance> avecCeQueJai(PrefsRepas p, List<String> stock) {
  final s = stock.toSet();
  final l = <Correspondance>[];
  for (final r in recettesPour(p)) {
    final utiles = [for (final (id, _) in r.ing) if (alim[id]?.ray != 'base') id];
    final manque = [for (final id in utiles) if (!s.contains(id)) id];
    final c = Correspondance(r, utiles.length - manque.length, utiles.length, manque);
    if (c.ont > 0) l.add(c);
  }
  return trierStable(l, (a, b) {
    final x = _signe(b.ont / b.total - a.ont / a.total);
    if (x != 0) return x;
    final y = a.manque.length - b.manque.length;
    return y != 0 ? y : a.r.min - b.r.min;
  });
}

/// Aliments proposés dans les choix (frigo, ce que tu n'aimes pas), par rayon (sans les produits de base).
List<({String k, String n, List<String> l})> alimentsParRayon([List<AlimentPerso> perso = const []]) => [
      for (final x in donneesRepas.rayons)
        if (x.k != 'base')
          if ([for (final a in alim.values) if (a.ray == x.k) a.id, for (final a in perso) if (a.ray == x.k) a.id] case final l when l.isNotEmpty)
            (k: x.k, n: x.n, l: l),
    ];

/// Aliments dont un mot commence par la recherche (sans accents).
List<String> chercherAliments(String q, [List<AlimentPerso> perso = const []]) {
  final f = sansAccents(q.trim());
  if (f.isEmpty) return [];
  final ids = [for (final a in alim.values) if (a.ray != 'base') a.id, for (final a in perso) a.id];
  return [
    for (final id in ids)
      if (sansAccents(nomAliment(id)).split(RegExp(r'[^a-z0-9]+')).any((m) => m.startsWith(f))) id,
  ];
}

/* ---------------- semaine de repas ---------------- */

class ArticleLibre {
  final String id, n, q, e;
  final num? prix;
  const ArticleLibre(this.id, this.n, this.q, this.e, [this.prix]);
  static ArticleLibre? depuis(Object? j) => j is Map && j['id'] is String
      ? ArticleLibre(j['id'] as String, '${j['n'] ?? ''}', '${j['q'] ?? ''}', '${j['e'] ?? '🛒'}', j['prix'] is num ? j['prix'] as num : null)
      : null;
  Map<String, dynamic> versJson() => {'id': id, 'n': n, 'q': q, 'e': e, if (prix != null) 'prix': prix};
}

/// La semaine de repas (A.semaine) : jours, repas à prévoir, graine du tirage, recettes choisies à la
/// main (« jour|créneau »), cases cochées de la liste de courses et articles ajoutés.
class SemaineRepas {
  final int jours, graine;
  final List<String> creneaux, coches;
  final Map<String, String> choix;
  final List<ArticleLibre> articles;
  const SemaineRepas({
    this.jours = 5,
    this.creneaux = const ['dejeuner', 'diner'],
    this.graine = 1,
    this.choix = const {},
    this.coches = const [],
    this.articles = const [],
  });

  SemaineRepas copie({int? jours, int? graine, List<String>? creneaux, List<String>? coches, Map<String, String>? choix, List<ArticleLibre>? articles}) =>
      SemaineRepas(
        jours: jours ?? this.jours,
        graine: graine ?? this.graine,
        creneaux: creneaux ?? this.creneaux,
        coches: coches ?? this.coches,
        choix: choix ?? this.choix,
        articles: articles ?? this.articles,
      );

  Map<String, dynamic> versJson() => {
        'jours': jours,
        'creneaux': creneaux,
        'graine': graine,
        'choix': choix,
        'coches': coches,
        'articles': [for (final a in articles) a.versJson()],
      };
}

SemaineRepas semaineDe(Map<String, dynamic>? a) {
  final s = a?['semaine'];
  if (s is! Map) return const SemaineRepas();
  return SemaineRepas(
    jours: _entier(s['jours'], 5).clamp(1, 7).toInt(),
    graine: _entier(s['graine'], 1),
    creneaux: _chaines(s['creneaux'], const ['dejeuner', 'diner']),
    coches: _chaines(s['coches'], const []),
    choix: {for (final e in (s['choix'] is Map ? (s['choix'] as Map).entries : const <MapEntry>[])) if (e.value is String) '${e.key}': e.value as String},
    articles: [for (final x in (s['articles'] is List ? s['articles'] as List : const [])) ?ArticleLibre.depuis(x)],
  );
}

class CaseSemaine {
  final int jour;
  final String c;
  final Recette r;
  final bool reste;
  const CaseSemaine(this.jour, this.c, this.r, this.reste);
}

bool Function(Recette) memeType(String c) =>
    (x) => c == 'matin' ? x.m == 'matin' : c == 'collation' ? x.m == 'collation' && !x.a('dessert') : x.m == 'repas';

/// Compose la semaine : pas deux fois le même plat tant qu'il en reste ; un plat « batch » du dîner
/// revient en restes au déjeuner du lendemain ; les choix faits à la main sont gardés.
List<CaseSemaine> planSemaine(PrefsRepas p, SemaineRepas s) {
  final ok = recettesPour(p), pris = <String>{}, cases = <CaseSemaine>[];
  final pools = {for (final c in creneaux) c: melanger(ok.where(memeType(c)), 's${s.graine}$c')};
  Recette? restes;
  for (var j = 0; j < s.jours; j++) {
    for (final c in creneaux) {
      if (!s.creneaux.contains(c)) continue;
      final choisi = s.choix['$j|$c'];
      Recette? r;
      var reste = false;
      if (choisi != null && recetteParId[choisi] != null) {
        r = recetteParId[choisi];
      } else if (c == 'dejeuner' && restes != null) {
        r = restes;
        reste = true;
      } else {
        final l = pools[c]!;
        r = l.where((x) => !pris.contains(x.id)).firstOrNull ?? (l.isEmpty ? null : l[(j * 7 + creneaux.indexOf(c)) % l.length]);
      }
      if (c == 'dejeuner') restes = null;
      if (r == null) continue;
      if (!reste) pris.add(r.id);
      if (c == 'diner' && !reste && r.a('batch') && s.creneaux.contains('dejeuner') && j + 1 < s.jours) restes = r;
      cases.add(CaseSemaine(j, c, r, reste));
    }
  }
  return cases;
}

/// Une autre recette pour une case (la suivante du même type qui n'est pas déjà dans la semaine).
Recette autreRecette(PrefsRepas p, List<CaseSemaine> cases, CaseSemaine k) {
  final deja = {for (final x in cases) x.r.id};
  final l = recettesPour(p).where((x) => k.c == 'matin' ? x.m == 'matin' : k.c == 'collation' ? x.m == 'collation' : x.m == 'repas').toList();
  if (l.isEmpty) return k.r;
  final i = l.indexWhere((x) => x.id == k.r.id);
  for (var d = 1; d <= l.length; d++) {
    final x = l[(i + d) % l.length];
    if (!deja.contains(x.id)) return x;
  }
  return l[(i + 1) % l.length];
}

/* ---------------- liste de courses ---------------- */

class LigneCourses {
  final String id;
  final num g;
  final String texte;
  const LigneCourses(this.id, this.g, this.texte);
}

typedef RayonCourses = ({String k, String n, List<LigneCourses> l});

/// Quantités additionnées (ta portion + une portion de base par autre personne), rangées par rayon,
/// sans les produits de base ni ce qui est déjà en stock. Les restes ne s'achètent pas deux fois : la
/// recette du dîner est comptée pour deux repas.
List<RayonCourses> listeCourses(List<CaseSemaine> cases, Besoins b, int pers, List<String> stock) {
  final tot = <String, num>{}, s = stock.toSet();
  for (final k in cases) {
    if (k.reste) continue;
    final fois = cases.any((x) => x.reste && x.r.id == k.r.id && x.jour == k.jour + 1) ? 2 : 1;
    final f = (portion(k.r, b, k.c) + math.max(0, pers - 1)) * fois;
    for (final (id, g) in k.r.ing) {
      final a = alim[id];
      if (a != null && a.ray != 'base' && !s.contains(id)) tot[id] = (tot[id] ?? 0) + g * f;
    }
  }
  return [
    for (final x in donneesRepas.rayons)
      if (x.k != 'base')
        if (trierStable(tot.keys.where((id) => alim[id]!.ray == x.k), (a, c) => comparerNoms(nomAliment(a), nomAliment(c))) case final ids
            when ids.isNotEmpty)
          (k: x.k, n: x.n, l: [for (final id in ids) LigneCourses(id, tot[id]!, quantite(id, (tot[id]! / 5).ceil() * 5, true))]),
  ];
}

/// Liste en texte, pour la feuille de partage du téléphone.
String texteCourses(List<RayonCourses> l, List<String> coches, [List<ArticleLibre> articles = const []]) {
  final libres = [for (final a in articles) if (!coches.contains(a.id)) '• ${a.e} ${a.n}${a.q.isNotEmpty ? ' — ${a.q}' : ''}'];
  final rayons = [
    for (final r in l) '${r.n}\n${[for (final x in r.l) if (!coches.contains(x.id)) '• ${avecEmoji(x.id)} — ${x.texte}'].join('\n')}',
  ];
  return [if (libres.isNotEmpty) 'Mes articles\n${libres.join('\n')}', ...rayons].join('\n\n');
}

/* ---------------- bilan des protéines ---------------- */

class BilanProteines {
  final int apport, besoin, manque;
  const BilanProteines(this.apport, this.besoin, this.manque);
}

/// Ce que les repas apportent en protéines (à la portion de chacun) face au besoin de ces repas-là ;
/// `jours` : nombre de jours couverts (moyenne par jour pour la semaine). Un manque de moins de 8 g ne compte pas.
BilanProteines bilanProteines(List<(Recette, String)> repas, Besoins b, [int jours = 1]) {
  final apport = repas.fold<num>(0, (s, x) => s + macros(x.$1, portion(x.$1, b, x.$2)).p) / math.max(1, jours);
  final cr = {for (final x in repas) x.$2};
  final besoin = b.p * cr.fold<num>(0, (s, c) => s + part(c, b.seance));
  final m = besoin - apport;
  return BilanProteines(rond(apport), rond(besoin), m >= 8 ? rond(m / 5) * 5 : 0);
}

/// Le repas de récupération d'un jour de séance : le déjeuner si la séance a eu lieu le matin
/// (avant 11 h), sinon le dîner.
String repasRecuperation([int? heureSeance]) => heureSeance != null && heureSeance < 11 ? 'dejeuner' : 'diner';

/* ---------------- écrire dans le compte ---------------- */

Map<String, dynamic> _avecA(Map<String, dynamic> doc, void Function(Map<String, dynamic> a) f) {
  final a = Map<String, dynamic>.from((doc['A'] as Map?) ?? const {});
  f(a);
  return {...doc, 'A': a};
}

/// Range les préférences repas (A.repas).
Map<String, dynamic> avecPrefs(Map<String, dynamic> doc, PrefsRepas Function(PrefsRepas actuel) changer) =>
    _avecA(doc, (a) => a['repas'] = changer(prefsDe(a)).versJson());

/// Range la semaine de repas (A.semaine).
Map<String, dynamic> avecSemaine(Map<String, dynamic> doc, SemaineRepas Function(SemaineRepas actuelle) changer) =>
    _avecA(doc, (a) => a['semaine'] = changer(semaineDe(a)).versJson());

/// Les repas marqués « mangé » un jour (A.mange).
List<String> mangesDe(Map<String, dynamic>? a, String jour) {
  final m = a?['mange'];
  return m is Map ? _chaines(m[jour], const []) : const [];
}

/// « J'ai mangé ça » : marque ou démarque un repas du jour ; on ne garde que les 7 derniers jours.
Map<String, dynamic> basculerMange(Map<String, dynamic> doc, String jour, String c) => _avecA(doc, (a) {
      final m = <String, dynamic>{for (final e in (a['mange'] is Map ? (a['mange'] as Map).entries : const <MapEntry>[])) '${e.key}': e.value};
      final l = _chaines(m[jour], const []);
      m[jour] = l.contains(c) ? l.where((x) => x != c).toList() : [...l, c];
      final cles = m.keys.toList()..sort();
      a['mange'] = {for (final k in cles.skip(math.max(0, cles.length - 7))) k: m[k]};
    });
