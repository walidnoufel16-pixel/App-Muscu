/* La séance du jour proposée par Oxa (mode Guidé), comme le site : recommander, recoDuJour, musclesRecommandes
   et les zones écartées (A.recoSans) de web/lib/logic/recommandation.ts, recoPour de web/lib/logic/agenda.ts.
   Mêmes cas de test que le site. La récupération vient de recuperation.dart. Logique pure.
   - Séances possibles selon le profil (ACSM 2009) : débutant, ou 2 séances par semaine et moins, full body ;
     3 séances : full body, haut du corps, bas du corps ; 4 : haut et bas ; 5 et plus : les splits.
   - On écarte celles qui touchent un muscle qui récupère ou que la personne a écarté ; puis on préfère
     les muscles les moins travaillés de la semaine et ceux laissés de côté depuis le plus longtemps.
   - Repos imposé par le rythme : séances de la semaine faites ; à 3 par semaine et moins, jamais deux
     jours d'affilée ; à 4, jamais trois.
   - Les séances programmées sur le site (AGENDA) comptent comme faites pour la suite.
   - La veille d'une sortie dure du plan de course (courseDureLe) ou d'une autre activité qui les sollicite,
     les jambes sont écartées. */
import 'agenda.dart';
import 'course.dart' show PlanCourse, genererPlan;
import 'mode.dart';
import 'modele.dart';
import 'progres.dart' show lundiDe, objectifHebdo, pat2musc;
import 'recuperation.dart';

/// Ce qu'on peut écarter des propositions : des zones, plus parlantes que les muscles.
/// « jambes » : ancienne zone (quadriceps, ischios et mollets ensemble), encore lue dans les comptes.
const zonesEcartables = ['pec', 'dos', 'epa', 'bras', 'abd', 'qua', 'isc', 'mol'];
const _groupesZone = {
  'pec': ['pec'],
  'dos': ['dos'],
  'epa': ['epa'],
  'bras': ['bic', 'tri'],
  'abd': ['abd'],
  'qua': ['qua'],
  'isc': ['isc'],
  'mol': ['mol'],
  'jambes': ['qua', 'isc', 'mol'],
};
const _nomsZone = {
  'pec': 'Pectoraux',
  'dos': 'Dos',
  'epa': 'Épaules',
  'bras': 'Bras',
  'abd': 'Abdos',
  'qua': 'Quadriceps',
  'isc': 'Ischios et fessiers',
  'mol': 'Mollets',
  'jambes': 'Jambes',
};
String nomZone(String z) => _nomsZone[z] ?? z;

/// Les zones écartées, l'ancienne « jambes » dépliée en quadriceps, ischios-fessiers et mollets.
List<String> ecartesDe([Object? l]) {
  final out = <String>[];
  for (final z in l is List ? l : const []) {
    for (final x in z == 'jambes' ? const ['qua', 'isc', 'mol'] : [z]) {
      if (x is String && !out.contains(x)) out.add(x);
    }
  }
  return out;
}

/// Écarter une zone, ou la remettre.
List<String> basculerZone(Object? l, String z) {
  final e = ecartesDe(l);
  return e.contains(z) ? e.where((x) => x != z).toList() : [...e, z];
}

/// Range A.recoSans dans le document du compte (seul ce champ change).
Map<String, dynamic> basculerEcarte(Map<String, dynamic> doc, String z) {
  final a = Map<String, dynamic>.from((doc['A'] as Map?) ?? const {});
  a['recoSans'] = basculerZone(a['recoSans'], z);
  return {...doc, 'A': a};
}

/// Accord du verbe : « Dos récupère », mais « Pecs récupèrent ». 1 (singulier) ou 2 (pluriel).
int nombre(List<String> g) => g.length == 1 && g[0] == 'dos' ? 1 : 2;

String _tp(int n, String un, String plusieurs, [Map<String, String> v = const {}]) {
  var t = n == 1 ? un : plusieurs;
  t = t.replaceAll('{n}', '$n');
  v.forEach((k, x) => t = t.replaceAll('{$k}', x));
  return t;
}

/// « a, b et c »
String lister(List<String> l) => l.length <= 1 ? l.join() : '${l.sublist(0, l.length - 1).join(', ')} et ${l.last}';

/// Une liste de muscles dans une phrase : « Dos et biceps ».
String phrase(List<String> l) {
  final t = lister(l).toLowerCase();
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

const _fullBody = ['pec', 'dos', 'qua', 'isc', 'epa', 'abd'];
const _hautCorps = ['pec', 'dos', 'epa', 'bic', 'tri'];
const _basCorps = ['qua', 'isc', 'mol', 'abd'];
const modeles = [
  (id: 'push', nom: 'Pecs, épaules et triceps', g: ['pec', 'tri', 'epa'], large: false),
  (id: 'pull', nom: 'Dos et biceps', g: ['dos', 'bic'], large: false),
  (id: 'jambes', nom: 'Jambes et abdos', g: ['qua', 'isc', 'mol', 'abd'], large: false),
  (id: 'epaabd', nom: 'Épaules et abdos', g: ['epa', 'abd'], large: false),
  (id: 'haut', nom: 'Haut du corps', g: _hautCorps, large: true),
  (id: 'full', nom: 'Full body', g: _fullBody, large: true),
  (id: 'bas', nom: 'Bas du corps', g: _basCorps, large: true),
];

enum _Mode { full, fhb, hb, split }

_Mode _modeDe(int? niveau, int hebdo) => niveau != null && niveau <= 1
    ? _Mode.full
    : hebdo <= 2
    ? _Mode.full
    : hebdo == 3
    ? _Mode.fhb
    : hebdo == 4
    ? _Mode.hb
    : _Mode.split;
const _modelesMode = {
  _Mode.full: ['full'],
  _Mode.fhb: ['full', 'haut', 'bas'],
  _Mode.hb: ['haut', 'bas'],
  _Mode.split: ['push', 'pull', 'jambes', 'haut', 'full'],
};

/// Séries par groupe et par semaine visées selon le niveau : 8 débutant, 12 régulier, 16 confirmé, 10 sinon.
int cibleNiveau(int? niveau) => niveau == null
    ? 10
    : niveau <= 1
    ? 8
    : niveau >= 3
    ? 16
    : 12;

int _ecart(String a, String b) => (dateDe(b).difference(dateDe(a)).inHours / 24).round();

class Proposition {
  final String id, nom, raison;
  final List<String> muscles;
  const Proposition(this.id, this.nom, this.muscles, this.raison);
  Proposition avecRaison(String r) => Proposition(id, nom, muscles, r);
  @override
  String toString() => '$id $muscles « $raison »';
}

class Recommandation {
  /// Jours travaillés récemment (4 derniers jours), du plus ancien au plus récent.
  final List<({String d, List<String> groupes})> faits;

  /// seance, repos ou fait
  final String type;
  final List<Proposition> propositions;

  /// repos ou séance déjà faite : ce qui irait le mieux demain
  final Proposition? demain;

  /// repos pour le rythme : pourquoi, et la séance qui irait quand même
  final String? pause;
  final List<Proposition> autres;

  /// Oxa manque de recul (aucune séance sur 14 jours) : un full body pour démarrer
  final bool debut;
  const Recommandation(this.faits, this.type,
      {this.propositions = const [], this.demain, this.pause, this.autres = const [], this.debut = false});
}

/// Rythme déclaré (séances par semaine) et jours d'entraînement, le jour même exclu ; `futur` : le jour
/// regardé est après aujourd'hui.
class Rythme {
  final int? hebdo;
  final List<String> jours;
  final bool futur;
  const Rythme({this.hebdo, this.jours = const [], this.futur = false});
  Rythme avecJours(List<String> j) => Rythme(hebdo: hebdo, jours: j, futur: futur);
}

String? _pauseDe(String auj, Rythme o, int? niveau) {
  final debut = niveau != null && niveau <= 1;
  final hMax = debut ? 4 : 7, h = (o.hebdo ?? 3) < hMax ? (o.hebdo ?? 3) : hMax;
  final j = {for (final x in o.jours) if (x.compareTo(auj) < 0) x};
  final lundi = lundiDe(auj), n = j.where((x) => x.compareTo(lundi) >= 0).length;
  if (n >= h) {
    return o.futur
        ? _tp(h, 'Ta séance de muscu de la semaine est déjà faite ou prévue : ce jour-là, récupère.',
            'Tes {n} séances de muscu de la semaine sont déjà faites ou prévues : ce jour-là, récupère.')
        : _tp(h, 'Ta séance de muscu de la semaine est faite : récupère.', 'Tes {n} séances de muscu de la semaine sont faites : récupère.');
  }
  final hier = j.contains(decaler(auj, -1)), avant = j.contains(decaler(auj, -2));
  if (debut && hier && h > 3) {
    return o.futur
        ? 'Séance la veille : pour débuter, un jour de repos entre deux full body.'
        : 'Entraîné hier : pour débuter, un jour de repos entre deux full body.';
  }
  if (h <= 3 && hier) {
    return o.futur
        ? 'Séance la veille : à $h séances par semaine, un jour de repos entre deux séances.'
        : 'Entraîné hier : à $h séances par semaine, un jour de repos entre deux séances.';
  }
  if (h == 4 && hier && avant) return "Deux jours d'affilée : un jour de repos avant la suivante.";
  return null;
}

Set<String> _groupesEcartes(List<String> ecartes) => {for (final z in ecartes) ...?_groupesZone[z]};

/* un groupe bien travaillé il y a 2 jours ou moins est « frais » : on préfère tourner sur les autres */
bool _frais(String g, EtatGroupe e) => g != 'abd' && g != 'mol' && e.jours <= 2 && e.dernierVolume >= 4;

List<Proposition> _propositions(Map<String, EtatGroupe> e, Set<String> ecartes, _Mode mode, int cible) {
  final toutes = _candidats(e, ecartes, mode, cible);
  final tournantes = toutes.where((p) => !p.muscles.any((g) => _frais(g, e[g]!))).toList();
  return tournantes.isNotEmpty ? tournantes : toutes;
}

List<Proposition> _candidats(Map<String, EtatGroupe> e, Set<String> ecartes, _Mode mode, int cible) {
  final res = <({Proposition p, double score, int i})>[];
  /* au-delà d'une fois et demie le volume visé, un muscle n'est plus proposé (en split, plus tôt) */
  bool plein(String x) => mode == _Mode.split ? e[x]!.semaine + 8 > 1.25 * cible : e[x]!.semaine >= 1.5 * cible;
  for (final m in modeles) {
    if (!_modelesMode[mode]!.contains(m.id)) continue;
    var g = m.g.where((x) => !ecartes.contains(x)).toList();
    /* un split dont un groupe principal est écarté ne veut plus rien dire */
    if (!m.large && g.length < m.g.length && !(m.id == 'push' && g.contains('pec'))) continue;
    /* full body, haut et bas du corps : les muscles qui récupèrent (ou assez travaillés) en sont retirés */
    final retires = m.large ? g.where((x) => !e[x]!.recupere || plein(x)).toList() : <String>[];
    if (m.large) g = g.where((x) => !retires.contains(x)).toList();
    if (g.length < (m.large ? (m.id == 'bas' ? 2 : 3) : 1)) continue;
    if (m.id == 'bas' && !g.contains('qua') && !g.contains('isc')) continue;
    if (g.any((x) => !e[x]!.recupere || (mode != _Mode.split && plein(x)))) continue;
    int jrs(String x) => e[x]!.jours;
    final double score = mode == _Mode.split
        ? g.map((x) => jrs(x) < 14 ? jrs(x) : 14).reduce((a, b) => a < b ? a : b) - (m.large ? 3.0 : 0.0)
        : g.fold<double>(0, (n, x) => n + (cible - e[x]!.semaine > 0 ? cible - e[x]!.semaine : 0) / cible + (jrs(x) < 7 ? jrs(x) : 7) / 7) / g.length -
            (m.large ? 0.15 : 0) -
            (retires.length / m.g.length) * 0.6;
    final jamais = g.where((x) => e[x]!.semaine == 0).toList();
    final js = g.map(jrs).toList(), depuis = js.reduce((a, b) => a < b ? a : b), jusqua = js.reduce((a, b) => a > b ? a : b);
    final raison = jamais.length == g.length || depuis >= 99
        ? 'Pas travaillés ces 7 derniers jours.'
        : depuis >= 7
        ? 'Au repos depuis 7 jours et plus.'
        : jusqua == depuis
        ? 'Au repos depuis $depuis jours.'
        : 'Au repos depuis $depuis jours et plus.';
    final sans = retires.where((x) => !e[x]!.recupere).toList();
    res.add((
      p: Proposition(m.id, m.nom, g,
          sans.isNotEmpty ? _tp(nombre(sans), '{a} récupère : retiré de ta séance.', '{a} récupèrent : retirés de ta séance.', {'a': phrase(sans.map(nomRecup).toList())}) : raison),
      score: score,
      i: res.length,
    ));
  }
  res.sort((a, b) {
    final c = b.score.compareTo(a.score);
    return c != 0 ? c : a.i - b.i;
  });
  return [for (final x in res) x.p];
}

Map<String, Map<String, num>> _seriesParJour(List<LigneHist> h, String de, String a, Map<String, Exercice> cat) {
  final r = <String, Map<String, num>>{};
  for (final l in h) {
    if (l.d.compareTo(de) < 0 || l.d.compareTo(a) > 0) continue;
    final j = r[l.d] ??= {};
    for (final x in l.ex.entries) {
      final ex = cat[x.key];
      final num n = x.value.length > 4 ? x.value[4] : 0;
      if (ex == null || n == 0) continue;
      final p = pat2musc[ex.pat], s = ex.pat2 != null ? pat2musc[ex.pat2] : null;
      if (p != null) j[p] = (j[p] ?? 0) + n;
      if (s != null && s != p) j[s] = (j[s] ?? 0) + n / 2;
    }
  }
  return r;
}

/// La recommandation du jour, ou null sans aucune séance ni effort sur les 14 derniers jours.
Recommandation? recommander(List<LigneHist> h, String auj, Map<String, Exercice> cat,
    {List<String> ecartes = const [], int? niveau, List<Endurance> efforts = const [], Rythme o = const Rythme()}) {
  final mode = _modeDe(niveau, o.hebdo ?? 3), cible = cibleNiveau(niveau);
  final e = etatGroupes(h, auj, cat, efforts);
  if (groupes.every((g) => e[g]!.dernier == null && e[g]!.recupere)) return null;
  final parJour = _seriesParJour(h, decaler(auj, -3), auj, cat);
  final faits = [
    for (final d in parJour.keys.toList()..sort())
      if (groupes.where((g) => (parJour[d]![g] ?? 0) >= 2).toList() case final g when g.isNotEmpty) (d: d, groupes: g),
  ];
  final exclus = _groupesEcartes(ecartes);
  final recuperent = groupes.where((g) => !e[g]!.recupere && !exclus.contains(g)).toList();
  Proposition ajouterRecup(Proposition p) {
    if (recuperent.isEmpty || recuperent.any((g) => p.raison.contains(nomRecup(g)))) return p;
    final r = recuperent.take(3).toList();
    return p.avecRaison('${p.raison} ${_tp(nombre(r), '{a} récupère.', '{a} récupèrent.', {'a': phrase(r.map(nomRecup).toList())})}');
  }

  final faitAuj = faits.isNotEmpty && faits.last.d == auj;
  Proposition? demain() {
    final j = decaler(auj, 1);
    if (_pauseDe(j, o.avecJours([...o.jours, if (faitAuj) auj]), niveau) != null) return null;
    return _propositions(etatGroupes(h, j, cat, efforts), exclus, mode, cible).firstOrNull;
  }

  if (faitAuj) return Recommandation(faits, 'fait', demain: demain());
  final props = _propositions(e, exclus, mode, cible);
  final pause = _pauseDe(auj, o, niveau);
  if (pause != null) {
    return Recommandation(faits, 'repos',
        pause: pause, autres: props.isEmpty ? const [] : [ajouterRecup(props[0]), ...props.skip(1)], demain: demain());
  }
  if (props.isEmpty) return Recommandation(faits, 'repos', demain: demain());
  return Recommandation(faits, 'seance', propositions: [ajouterRecup(props[0]), ...props.skip(1)]);
}

/// La recommandation pour un jour, avec un repli quand Oxa manque de recul : un full body pour démarrer.
Recommandation recoDuJour(List<LigneHist> h, String d, Map<String, Exercice> cat,
    {List<String> ecartes = const [], int? niveau, List<Endurance> efforts = const [], Rythme o = const Rythme()}) {
  final r = recommander(h, d, cat, ecartes: ecartes, niveau: niveau, efforts: efforts, o: o);
  if (r != null) return r;
  final exclus = _groupesEcartes(ecartes), full = modeles.firstWhere((m) => m.id == 'full');
  final muscles = full.g.where((g) => !exclus.contains(g)).toList();
  final p = Proposition('full', full.nom, muscles.isNotEmpty ? muscles : full.g, 'Idéal pour démarrer.');
  final pause = _pauseDe(d, o, niveau);
  if (pause != null) {
    return Recommandation(const [], 'repos', debut: true, pause: pause, autres: [p], demain: _pauseDe(decaler(d, 1), o, niveau) != null ? null : p);
  }
  return Recommandation(const [], 'seance', debut: true, propositions: [p]);
}

/// Les muscles de la séance conseillée ce jour (sinon celle d'un jour de repos, sinon celle de demain).
List<String>? musclesRecommandes(Recommandation r) =>
    (r.propositions.firstOrNull ?? r.autres.firstOrNull ?? r.demain)?.muscles;

/* ---------------- la recommandation d'un jour, agenda compris (recoPour du site) ---------------- */

/// Un exercice représentatif de chaque muscle (pour compter une séance programmée par Oxa).
Map<String, String> _representants(Map<String, Exercice> cat) {
  final r = <String, String>{};
  for (final e in cat.entries) {
    final p = pat2musc[e.value.pat];
    if (p != null && !r.containsKey(p) && e.value.pat2 == null && e.value.ch == 'kg') r[p] = e.key;
  }
  return r;
}

/// Une autre activité qui sollicite les jambes (foot, vélo…), pas tranquille, est-elle prévue ce jour-là ?
bool activiteJambesLe(Etat e, String d) => e.activites.any((a) =>
    a['d'] == d && a['int'] is num && (a['int'] as num) > 0 && ((a['m'] as List?) ?? const []).any((g) => g == 'qua' || g == 'isc'));

const _dures = {'longue', 'seuil', 'vma', 'allure', 'hyrox', 'course'};

/// Une sortie exigeante du plan de course (Oxa Run) est-elle programmée ce jour-là dans l'agenda ?
bool courseDureLe(Etat e, String d, String auj) {
  final plan = PlanCourse.depuis(e.course);
  if (plan == null) return false;
  final p = joursAgenda(e, d, auj, 1).firstOrNull?.prevus.where((x) => x.quoi['t'] == 'course').firstOrNull;
  final cle = p?.quoi['cle'];
  if (cle is! String) return false;
  final kj = [for (final x in cle.split('|')) int.tryParse(x)];
  if (kj.length < 2 || kj[0] == null || kj[1] == null) return false;
  final S = genererPlan(plan), k = kj[0]!, j = kj[1]!;
  return k >= 0 && k < S.length && j >= 0 && j < S[k].seances.length && _dures.contains(S[k].seances[j].type);
}

/// La séance du jour d'Oxa pour le jour `d` : historique, séances programmées sur le site (elles comptent
/// comme faites), muscles écartés (A.recoSans), niveau, rythme, course, cardio et activités.
Recommandation recoPour(Etat e, String d, String auj, Map<String, Exercice> cat) {
  final debut = ([lundiDe(d), decaler(d, -2), auj]..sort()).first;
  final n = _ecart(debut, d) > 0 ? _ecart(debut, d) : 0;
  final jours = <String>[], prevus = <LigneHist>[];
  final rep = _representants(cat);
  bool soin(String? s) {
    final m = s == null ? null : RegExp(r'^L\|(\d+)$').firstMatch(s);
    if (m == null) return false;
    final i = int.parse(m[1]!);
    return i < e.seances.length && e.seances[i]?.soin != null;
  }

  bool libreSoin(Prevu p) {
    final i = p.quoi['i'];
    return p.quoi['t'] == 'libre' && i is num && i < e.seances.length && e.seances[i.toInt()]?.soin != null;
  }

  for (final j in joursAgenda(e, debut, auj, n)) {
    final futurs = j.d.compareTo(auj) >= 0 ? j.prevus : const <Prevu>[];
    if (j.fait.any((f) => f.famille == Famille.muscu && !soin(f.s)) || futurs.any((p) => p.famille == Famille.muscu && !libreSoin(p))) jours.add(j.d);
    for (final p in futurs) {
      final ex = <String, List<num>>{};
      final t = p.quoi['t'], i = p.quoi['i'];
      if (t == 'libre' && i is num && i < e.seances.length) {
        for (final x in e.seances[i.toInt()]?.ex ?? const <ExLibre>[]) {
          ex[x.id] = [0, 0, 0, x.r, x.s];
        }
      } else if (t == 'reco') {
        for (final g in (p.quoi['m'] as List?) ?? const []) {
          if (rep[g] != null) ex[rep[g]!] = [0, 0, 0, 10, 4];
        }
      }
      if (ex.isNotEmpty) prevus.add(LigneHist(d: j.d, s: 'prevu', nom: p.nom, ex: ex));
    }
  }
  final ecartes = ecartesDe(e.a['recoSans']);
  if (courseDureLe(e, decaler(d, 1), auj) || activiteJambesLe(e, decaler(d, 1))) {
    for (final z in const ['qua', 'isc', 'mol']) {
      if (!ecartes.contains(z)) ecartes.add(z);
    }
  }
  final niveau = e.a['regularite'] is num ? (e.a['regularite'] as num).toInt() : null;
  return recoDuJour([...e.hist, ...prevus], d, cat,
      ecartes: ecartes, niveau: niveau, efforts: effortsEndurance(e), o: Rythme(hebdo: objectifHebdo(e.a), jours: jours, futur: d.compareTo(auj) > 0));
}
