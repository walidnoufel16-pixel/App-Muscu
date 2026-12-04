/* Oxa Street, comme le site (web/lib/data/street.ts et web/lib/logic/street.ts) : poids du corps et barre
   de traction. Les familles d'exercices (de la variante la plus accessible à la plus dure), les programmes
   par niveau, le test d'entrée qui conseille un niveau et revient toutes les 6 semaines, et les séances d'un
   programme ajoutées à Mes séances (groupe Street workout). Données dans assets/entrainements.json
   (outils/exporter-entrainements.mjs). Mêmes résultats que le site : test/entrainements_site.json. */
import 'dart:convert';

import 'modele.dart';

class FamilleStreet {
  final String k;
  final String n;
  final List<String> ex;
  const FamilleStreet(this.k, this.n, this.ex);
}

class SeanceStreet {
  final String k;
  final String nom;
  final List<ExLibre> ex;
  const SeanceStreet(this.k, this.nom, this.ex);
}

class ProgrammeStreet {
  /// debutant, intermediaire ou avance.
  final String niv;
  final String nom;
  final String but;
  /// À qui il s'adresse (résultat du test), ce qu'on vise en fin de cycle, la fourchette de répétitions.
  final String pour;
  final String objectif;
  final String fourchette;
  final List<SeanceStreet> seances;
  const ProgrammeStreet({required this.niv, required this.nom, required this.but, required this.pour, required this.objectif,
      required this.fourchette, required this.seances});

  factory ProgrammeStreet.depuis(Map<String, dynamic> j) => ProgrammeStreet(
        niv: j['niv'] as String,
        nom: j['nom'] as String,
        but: j['but'] as String,
        pour: j['pour'] as String,
        objectif: j['objectif'] as String,
        fourchette: j['fourchette'] as String,
        seances: [
          for (final s in j['seances'] as List)
            SeanceStreet((s as Map)['k'] as String, s['nom'] as String,
                [for (final e in s['ex'] as List) ExLibre.depuis(Map<String, dynamic>.from(e as Map))]),
        ],
      );
}

class DonneesStreet {
  final List<FamilleStreet> familles;
  final List<ProgrammeStreet> programmes;
  const DonneesStreet(this.familles, this.programmes);
}

DonneesStreet? _d;

/// Charge Oxa Street depuis assets/entrainements.json (la partie « street »).
void chargerStreet(Map<String, dynamic> j) {
  final s = Map<String, dynamic>.from(j['street'] as Map);
  _d = DonneesStreet(
    [for (final f in s['familles'] as List) FamilleStreet((f as Map)['k'] as String, f['n'] as String, List<String>.from(f['ex'] as List))],
    [for (final p in s['programmes'] as List) ProgrammeStreet.depuis(Map<String, dynamic>.from(p as Map))],
  );
}

bool get streetPret => _d != null;

DonneesStreet get donneesStreet => _d ?? (throw StateError('assets/entrainements.json pas encore chargé'));

/// La variante avant et après un exercice dans sa famille (ex. pompes inclinées → pompes) ; null hors familles.
({String? avant, String? apres})? etapesDe(String id) {
  for (final f in donneesStreet.familles) {
    if (f.k == 'figures') continue;
    final i = f.ex.indexOf(id);
    if (i < 0) continue;
    return (avant: i > 0 ? f.ex[i - 1] : null, apres: i + 1 < f.ex.length ? f.ex[i + 1] : null);
  }
  return null;
}

/// « Une séance street sur mesure » (MATERIEL_STREET et OUTILS_STREET du site) : le matériel coché au départ
/// (poids du corps et barre de traction) et les seuls types qu'on peut cocher.
const materielStreet = ['m3', 'bt'];
const outilsStreet = ['m3', 'bt', 'el', 'trx'];

/// Un test d'entrée : quatre maxima, une fois.
class TestStreet {
  final String d;
  final int tr;
  final int po;
  final int di;
  final int sq;
  const TestStreet({required this.d, required this.tr, required this.po, required this.di, required this.sq});

  static TestStreet? depuis(Object? j) {
    if (j is! Map || j['d'] is! String) return null;
    int n(Object? x) => x is num ? x.toInt() : 0;
    return TestStreet(d: j['d'] as String, tr: n(j['tr']), po: n(j['po']), di: n(j['di']), sq: n(j['sq']));
  }

  Map<String, dynamic> versJson() => {'d': d, 'tr': tr, 'po': po, 'di': di, 'sq': sq};

  /// Le maximum d'un des quatre exercices (tr, po, di, sq).
  int valeur(String k) => switch (k) { 'tr' => tr, 'po' => po, 'di' => di, _ => sq };
}

/// Les tests rangés dans le compte (A.testsStreet), du plus ancien au plus récent.
List<TestStreet> testsDe(Map<String, dynamic> a) => [for (final t in (a['testsStreet'] as List?) ?? const []) ?TestStreet.depuis(t)];

/// Le niveau conseillé par un test (tractions et dips décident ; les pompes et squats affinent l'avis).
String niveauConseille({required int tr, required int di}) {
  if (tr >= 12 && di >= 15) return 'avance';
  if (tr >= 5 && di >= 8) return 'intermediaire';
  return 'debutant';
}

/// Le test est à refaire toutes les 6 semaines.
bool testARefaire(TestStreet? t, String auj) {
  if (t == null) return true;
  /* en UTC, comme Date.parse du site : un changement d'heure ne décale pas le compte des jours */
  final a = DateTime.tryParse('${auj}T00:00:00Z'), d = DateTime.tryParse('${t.d}T00:00:00Z');
  return a != null && d != null && a.difference(d).inHours / 24 >= 42;
}

ProgrammeStreet programmeDe(String niv) => donneesStreet.programmes.firstWhere((p) => p.niv == niv);

/// La clé d'une séance de programme dans Mes séances (champ street du site) : « debutant-A ».
String cleStreet(ProgrammeStreet p, SeanceStreet s) => '${p.niv}-${s.k}';

/// L'index dans Mes séances de la séance d'un programme, ou -1.
int indexStreet(Etat e, String cle) => e.seances.indexWhere((s) => s?.street == cle);

/// Ajoute les séances d'un niveau qui manquent, sans doublon. Renvoie le document (copié), le nombre ajouté
/// et l'index de la séance A.
({Map<String, dynamic> doc, int ajoutees, int i}) ajouterProgramme(Map<String, dynamic> brut, ProgrammeStreet p) {
  final doc = jsonDecode(jsonEncode(brut)) as Map<String, dynamic>;
  final l = [...(doc['SEANCES'] is List ? doc['SEANCES'] as List : const [])];
  bool a(String cle) => l.any((x) => x is Map && x['street'] == cle);
  var ajoutees = 0;
  for (final s in p.seances) {
    final cle = cleStreet(p, s);
    if (a(cle)) continue;
    l.add({'nom': '${s.k} · ${s.nom}', 'ex': [for (final e in s.ex) {'id': e.id, 's': e.s, 'r': e.r, 'p': e.p}], 'street': cle});
    ajoutees++;
  }
  doc['SEANCES'] = l;
  return (doc: doc, ajoutees: ajoutees, i: l.indexWhere((x) => x is Map && x['street'] == '${p.niv}-A'));
}

/// Range un test d'entrée (les 12 derniers sont gardés).
Map<String, dynamic> noterTest(Map<String, dynamic> brut, TestStreet t) {
  final doc = jsonDecode(jsonEncode(brut)) as Map<String, dynamic>;
  final a = doc['A'] is Map ? Map<String, dynamic>.from(doc['A'] as Map) : <String, dynamic>{};
  final l = [...((a['testsStreet'] as List?) ?? const []), t.versJson()];
  a['testsStreet'] = l.length > 12 ? l.sublist(l.length - 12) : l;
  doc['A'] = a;
  return doc;
}
