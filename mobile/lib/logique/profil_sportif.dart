/* Le profil sportif et la mise en route du mode Guidé, logique pure. Reprise de
   web/components/repere/profil-sportif.tsx (OBJECTIFS, NIVEAUX, niveauDe, profilMinimal, resumeCalcul,
   lignesProfil, EditeurProfil) et de web/components/repere/accueil-premier.tsx (Question, Avant48, fermer),
   dans les mêmes champs du compte : A.sexe, A.profil (Âge, Taille, Poids), A.objectif, A.regularite,
   A.objHebdo, A.duree, A.blessure, A.prio, A.sport ; et A.avant, A.accueil, A.accueilPasse, A.miseEnRoute
   pour la mise en route. Oxa Plan (questionnaire, programme sur 8 semaines) n'est pas dans l'appli.
   Chaque réglage part du document relu sur le serveur et ne change que son champ. */
import 'materiel.dart' show sexes;
import 'mode.dart';
import 'poids.dart' show dernierPoids, noterPoids;

typedef Option = ({int v, String n, String c, String d});

/// Les objectifs (A.objectif) : nom, mot court du résumé, explication.
const objectifs = <Option>[
  (v: 0, n: 'Prendre du muscle', c: 'muscle', d: 'Volume et surcharge progressive'),
  (v: 1, n: 'Gagner en force', c: 'force', d: 'Charges lourdes, séries courtes'),
  (v: 2, n: "M'affiner", c: 'affiner', d: 'Garder le muscle en perdant du gras'),
  (v: 3, n: 'Rester en forme', c: 'forme', d: 'Entretien, sans forcer'),
];

/// Le niveau : trois choix rangés dans A.regularite (questionnaire du site : 0 et 1 = reprise, 2 = régulier, 3 = confirmé).
const niveaux = <Option>[
  (v: 1, n: 'Je débute ou je reprends', c: 'débutant', d: 'Moins de 6 mois de pratique, ou une pause de plus de 3 mois'),
  (v: 2, n: 'Régulier', c: 'régulier', d: 'Au moins 6 mois, 1 à 3 séances par semaine'),
  (v: 3, n: 'Confirmé', c: 'confirmé', d: "Plus d'un an, 3 séances ou plus par semaine"),
];

/// Durée habituelle d'une séance (A.duree), 45 min sans réponse.
const durees = [30, 45, 60];

/// Les zones à ménager (BLESN du site, les quatre premières).
const zonesGene = ['Épaules', 'Bas du dos', 'Genoux', 'Coudes ou poignets'];

/// Les autres sports (SPORTS du site, l'indice 0 étant « aucun »).
const sports = [
  'Non, aucun',
  'Course à pied ou trail',
  'Vélo ou spinning',
  'Natation',
  'Sports collectifs',
  'Sports de raquette',
  'Sports de combat',
  'Escalade',
  'Danse ou fitness collectif',
  'Crossfit ou training fonctionnel',
  'Yoga, pilates ou stretching',
];

/// Les groupes musculaires des muscles prioritaires (GROUPES du site), dans l'ordre du sexe : A.prio en garde les indices.
const _groupes = {
  'h': ['Pectoraux', 'Dos', 'Épaules', 'Bras', 'Quadriceps', 'Fessiers et ischio-jambiers', 'Abdominaux et lombaires'],
  'f': ['Fessiers et ischio-jambiers', 'Abdominaux et lombaires', 'Quadriceps', 'Dos', 'Épaules', 'Bras', 'Pectoraux'],
  'n': ['Dos', 'Pectoraux', 'Fessiers et ischio-jambiers', 'Quadriceps', 'Épaules', 'Bras', 'Abdominaux et lombaires'],
};
List<String> groupesDe(Map<String, dynamic> a) => _groupes[switch (a['sexe']) {
  0 => 'h',
  1 => 'f',
  _ => 'n',
}]!;

int? _int(Object? x) => x is num ? x.toInt() : null;
List<int> _ints(Object? l) => [for (final x in (l is List ? l : const [])) if (x is num) x.toInt()];
Map<String, dynamic> _profil(Map<String, dynamic> a) => a['profil'] is Map ? Map<String, dynamic>.from(a['profil'] as Map) : {};

/// Le niveau affiché (1 débutant, 2 régulier, 3 confirmé), ou null sans réponse.
int? niveauDe(Map<String, dynamic> a) {
  final r = _int(a['regularite']);
  return r == null ? null : (r <= 1 ? 1 : r);
}

/// Le profil sportif est-il assez rempli pour des séances sur mesure ?
bool profilMinimal(Map<String, dynamic> a) => a['objectif'] != null && a['regularite'] != null && a['objHebdo'] != null;

String _majuscule(String t) => t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
String _nb(num v) => nb(v);

/// « régulier · muscle · 45 min »
String resumeCalcul(Map<String, dynamic> a, {int? duree}) {
  final n = niveauDe(a), o = _int(a['objectif']);
  return [
    if (n != null) niveaux.firstWhere((x) => x.v == n, orElse: () => niveaux.first).c,
    if (o != null && o >= 0 && o < objectifs.length) objectifs[o].c,
    '${duree ?? _int(a['duree']) ?? 45} min',
  ].join(' · ');
}

/// Les lignes du profil sportif (Profil et mise en route), dans l'ordre du site.
enum Ligne { sexe, age, corps, objectif, niveau, rythme, gene, prio, sport }

/// Une ligne de Profil › Profil sportif : son nom et sa valeur (null : à compléter).
typedef LigneProfil = ({Ligne k, String n, String? v});

/// Les 8 lignes du profil sportif, avec leur valeur (null : à compléter).
List<LigneProfil> lignesProfil(Map<String, dynamic> a) {
  final p = _profil(a), kg = dernierPoids(a);
  final g = groupesDe(a), prio = _ints(a['prio']).where((i) => i >= 0 && i < g.length).toList();
  final sp = _ints(a['sport']).where((i) => i > 0 && i < sports.length).toList();
  final sexe = _int(a['sexe']), o = _int(a['objectif']), n = niveauDe(a);
  return [
    (k: Ligne.sexe, n: 'Sexe', v: sexe != null && sexe >= 0 && sexe < sexes.length ? sexes[sexe] : null),
    (k: Ligne.age, n: 'Âge', v: p['Âge'] is num ? '${_nb(p['Âge'] as num)} ans' : null),
    (k: Ligne.corps, n: 'Taille et poids', v: p['Taille'] is num && kg != null ? '${_nb(p['Taille'] as num)} cm · ${_nb(kg)} kg' : null),
    (k: Ligne.objectif, n: 'Objectif', v: o != null && o >= 0 && o < objectifs.length ? objectifs[o].n : null),
    (k: Ligne.niveau, n: 'Niveau', v: n == null ? null : _majuscule(niveaux.firstWhere((x) => x.v == n, orElse: () => niveaux.first).c)),
    (k: Ligne.rythme, n: 'Séances par semaine', v: a['objHebdo'] is num ? '${_nb(a['objHebdo'] as num)} · ${_int(a['duree']) ?? 45} min' : null),
    (k: Ligne.prio, n: 'Muscles prioritaires', v: a['prio'] is List ? (prio.isEmpty ? 'Aucun' : prio.map((i) => g[i]).join(', ')) : null),
    (k: Ligne.sport, n: 'Autres sports', v: a['sport'] is List ? (sp.isEmpty ? 'Aucun' : sp.map((i) => sports[i]).join(', ')) : null),
  ];
}

/// La valeur de la ligne « Profil sportif » du Profil : l'objectif, sinon le sexe, sinon null (à compléter).
String? resumeSportif(Map<String, dynamic> a) {
  final l = lignesProfil(a);
  return l[3].v ?? l[0].v;
}

/// Les muscles prioritaires et les sports choisis, pour les pastilles.
List<int> prioDe(Map<String, dynamic> a) => _ints(a['prio']).where((i) => i >= 0 && i < groupesDe(a).length).toList();
List<int> sportsDe(Map<String, dynamic> a) => _ints(a['sport']).where((i) => i > 0 && i < sports.length).toList();
List<int> geneDe(Map<String, dynamic> a) => _ints(a['blessure']);

/// « Aucun » sport est coché quand la question a une réponse sans sport.
bool aucunSport(Map<String, dynamic> a) => a['sport'] is List && sportsDe(a).isEmpty;

/// « Rien » à ménager : la question a une réponse vide.
bool rienAMenager(Map<String, dynamic> a) => a['blessure'] is List && geneDe(a).isEmpty;

/* ---- écrire dans le document du compte : seul le champ réglé change ---- */

Map<String, dynamic> _avecA(Map<String, dynamic> doc, void Function(Map<String, dynamic> a) changer) {
  final a = Map<String, dynamic>.from((doc['A'] as Map?) ?? const {});
  changer(a);
  return {...doc, 'A': a};
}

num _borne(num x, num min, num max) {
  final r = (x * 10).round() / 10;
  final v = r < min ? min : (r > max ? max : r);
  return v == v.roundToDouble() ? v.toInt() : v;
}

Map<String, dynamic> choisirObjectif(Map<String, dynamic> doc, int v) => _avecA(doc, (a) => a['objectif'] = v);
Map<String, dynamic> choisirNiveau(Map<String, dynamic> doc, int v) => _avecA(doc, (a) => a['regularite'] = v);
Map<String, dynamic> choisirSeancesSemaine(Map<String, dynamic> doc, int v) => _avecA(doc, (a) => a['objHebdo'] = v);
Map<String, dynamic> choisirDuree(Map<String, dynamic> doc, int v) => _avecA(doc, (a) => a['duree'] = v);

/// Bornes et valeurs de départ des compteurs (comme le site).
const bornesAge = (min: 12, max: 99, pas: 1);
const bornesTaille = (min: 120, max: 230, pas: 1);
const bornesPoids = (min: 30, max: 250, pas: 0.5);
num ageDe(Map<String, dynamic> a) => (_profil(a)['Âge'] as num?) ?? 30;
num tailleDe(Map<String, dynamic> a) => (_profil(a)['Taille'] as num?) ?? (a['sexe'] == 1 ? 165 : 177);
num poidsDe(Map<String, dynamic> a) => dernierPoids(a) ?? 70;

Map<String, dynamic> reglerAge(Map<String, dynamic> doc, num v) =>
    _avecA(doc, (a) => a['profil'] = {..._profil(a), 'Âge': _borne(v, bornesAge.min, bornesAge.max)});
Map<String, dynamic> reglerTaille(Map<String, dynamic> doc, num v) =>
    _avecA(doc, (a) => a['profil'] = {..._profil(a), 'Taille': _borne(v, bornesTaille.min, bornesTaille.max)});

/// Le poids du profil s'ajoute aussi à la courbe de Progrès (pesée du jour), comme sur le site.
Map<String, dynamic> reglerPoids(Map<String, dynamic> doc, String jour, num v) {
  final kg = _borne(v, bornesPoids.min, bornesPoids.max);
  final d = noterPoids(doc, jour, kg);
  return _avecA(d, (a) => a['profil'] = {..._profil(a), 'Poids': kg});
}

/// Une zone à ménager (indice de zonesGene), ou « Rien » (-1).
Map<String, dynamic> basculerGene(Map<String, dynamic> doc, int v) => _avecA(doc, (a) {
      if (v == -1) {
        a['blessure'] = <int>[];
        return;
      }
      final l = geneDe(a).where((i) => i < 4).toList();
      a['blessure'] = l.contains(v) ? l.where((i) => i != v).toList() : ([...l, v]..sort());
    });

/// Un muscle prioritaire : deux au maximum, le plus ancien part.
Map<String, dynamic> basculerPrio(Map<String, dynamic> doc, int v) => _avecA(doc, (a) {
      final l = prioDe(a);
      final n = l.contains(v) ? l.where((i) => i != v).toList() : [...l, v];
      a['prio'] = n.length > 2 ? n.sublist(n.length - 2) : n;
    });

/// Un autre sport : trois au maximum ; « Aucun » (0) les retire tous.
Map<String, dynamic> basculerSport(Map<String, dynamic> doc, int v) => _avecA(doc, (a) {
      if (v == 0) {
        a['sport'] = [0];
        return;
      }
      final l = _ints(a['sport']).where((i) => i > 0).toList();
      if (l.contains(v)) {
        a['sport'] = l.length > 1 ? l.where((i) => i != v).toList() : [0];
      } else {
        final n = [...l, v];
        a['sport'] = n.length > 3 ? n.sublist(n.length - 3) : n;
      }
    });

/* ---- la mise en route du mode Guidé (accueil-premier.tsx) ---- */

/// Les questions de la mise en route, une par écran : le profil sportif, avec le matériel.
const questions = ['sexe', 'age', 'corps', 'objectif', 'niveau', 'rythme', 'materiel', 'gene', 'prio', 'sport'];

/// Objectif, niveau et rythme règlent les séances : il faut une réponse pour passer.
bool questionRepondue(String k, Map<String, dynamic> a) => switch (k) {
      'objectif' => a['objectif'] != null,
      'niveau' => a['regularite'] != null,
      'rythme' => a['objHebdo'] != null,
      _ => true,
    };

/// « Suivant » sur le rythme : la durée affichée (45 min) vaut réponse. Rien d'autre n'est inventé.
Map<String, dynamic> validerRythme(Map<String, dynamic> doc) => _avecA(doc, (a) => a['duree'] ??= 45);

/// La mise en route s'ouvre d'elle-même pour un compte en mode Guidé qui ne l'a ni faite ni remise à plus tard.
bool miseEnRouteAOuvrir(Map<String, dynamic>? a) =>
    a != null && modeDe(a) == Mode.guide && a['accueil'] != true && a['accueilPasse'] != true;

/// Les muscles qu'on peut déclarer pour les dernières 48 h (ceux de la récupération, sans avant-bras ni adducteurs).
const musclesAvant = ['pec', 'dos', 'epa', 'bic', 'tri', 'qua', 'isc', 'mol', 'abd', 'tra', 'lom'];

/// Les fessiers ne sont pas suivis à part : ils comptent avec les ischios.
String nomAvant(String g) => g == 'isc' ? 'Ischios et fessiers' : _nomsAvant[g] ?? g;
const _nomsAvant = {
  'pec': 'Pecs', 'dos': 'Dos', 'epa': 'Épaules', 'bic': 'Biceps', 'tri': 'Triceps', 'qua': 'Quadriceps',
  'mol': 'Mollets', 'abd': 'Abdos', 'tra': 'Trapèzes', 'lom': 'Lombaires',
};

/// Fin de la mise en route : la séance des dernières 48 h (il y a [quand] jours, 0 : aucune) compte dans la
/// récupération (A.avant), sans fausse séance dans l'historique ; l'accueil est fait.
Map<String, dynamic> terminerMiseEnRoute(Map<String, dynamic> doc, String auj, int quand, List<String> muscles) => _avecA(doc, (a) {
      if (quand > 0) {
        a['avant'] = {'d': decaler(auj, -quand), 'm': [...muscles]};
      } else {
        a.remove('avant');
      }
      a['accueil'] = true;
      if (profilMinimal(a)) a['miseEnRoute'] = true;
    });

/// « Plus tard » : elle ne s'ouvre plus d'elle-même (le profil reste à compléter dans Profil).
Map<String, dynamic> passerMiseEnRoute(Map<String, dynamic> doc) => _avecA(doc, (a) {
      if (a['accueil'] != true) a['accueilPasse'] = true;
    });
