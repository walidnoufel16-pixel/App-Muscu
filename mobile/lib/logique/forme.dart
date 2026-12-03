/* Forme du jour et effort conseillé, en mode Guidé seulement (comme le site), reprise de web/lib/logic/forme.ts
   et web/components/repere/tableau-series.tsx avec les mêmes cas de test (web/tests/forme.test.ts) :
   - « Comment tu te sens ? » : trois réponses (sommeil, énergie, courbatures) et les douleurs du jour, rangées
     dans A.forme pour la journée ; elles donnent un niveau de −2 à +1 qui ajuste la charge proposée et l'explique ;
     « Passer » la masque pour la journée (A.formePassee) ;
   - l'effort visé (RPE 8) et, à la fin de chaque exercice, « C'était comment pour un RPE 8 ? » (facile, juste,
     trop dur), rangé avec l'exercice : la fois suivante, la charge proposée en tient compte (charge.dart).
   Logique pure. */
import 'assistant.dart' show zonesDe;
import 'charge.dart' show pasExercice;
import 'mode.dart' show nb;
import 'modele.dart';

/// Les zones de douleur proposées (BLESN du site).
const zonesDouleur = ['Épaules', 'Bas du dos', 'Genoux', 'Coudes ou poignets'];

/// Les trois questions : 0 = mauvais, 1 = moyen, 2 = bon (courbatures : 0 = fortes, 2 = aucune).
const questionsForme = [
  (k: 'sommeil', q: 'Sommeil', o: ['Mauvais', 'Moyen', 'Bon']),
  (k: 'energie', q: 'Énergie', o: ['À plat', 'Correcte', 'En forme']),
  (k: 'courbatures', q: 'Courbatures', o: ['Fortes', 'Légères', 'Aucune']),
];

const nomsNiveau = {-2: 'basse', -1: 'un peu basse', 0: 'normale', 1: 'excellente'};

/// L'effort visé en séance libre, et ce qu'il veut dire.
const rpeVise = 8;
String rirTxt(int r) {
  final n = 10 - r;
  return n == 0 ? 'aucune répétition en réserve' : n == 1 ? 'il te reste 1 répétition' : 'il te reste $n répétitions';
}

/// Pas d'effort à noter pour le temps, la distance, la mobilité et le soin.
bool sansRpe(Exercice? x) => x == null || x.ch == 'temps' || x.ch == 'dist' || x.pat == 'mo' || x.pat == 'soin';

const ressentis = ['Facile', 'Juste', 'Trop dur'];
const conseils = [
  ('Trop facile pour l\'effort visé.', 'La fois suivante, Oxa monte la charge d\'un cran : c\'est la règle de surcharge.'),
  ('Exactement la cible.', 'Oxa garde la progression prévue.'),
  ('Au-dessus de la cible.', 'La fois suivante, Oxa redescend d\'un cran.'),
];

class Forme {
  final String d;
  final int sommeil, energie, courbatures;
  final List<int> douleur;
  const Forme(this.d, this.sommeil, this.energie, this.courbatures, [this.douleur = const []]);

  Map<String, dynamic> versJson() => {'d': d, 'sommeil': sommeil, 'energie': energie, 'courbatures': courbatures, 'douleur': douleur};

  int operator [](String k) => switch (k) { 'sommeil' => sommeil, 'energie' => energie, _ => courbatures };
}

/// La forme saisie aujourd'hui, ou null.
Forme? formeDuJour(Map<String, dynamic> a, String auj) {
  final f = a['forme'];
  if (f is! Map || f['d'] != auj) return null;
  int v(Object? x) => x is num ? x.toInt().clamp(0, 2) : 1;
  return Forme(auj, v(f['sommeil']), v(f['energie']), v(f['courbatures']), [for (final i in (f['douleur'] as List?) ?? const []) if (i is num) i.toInt()]);
}

/// Niveau de forme : −2 (très fatigué) à +1 (grande forme).
int niveau(Forme f) {
  double v(int x) => x == 0 ? -1 : x == 1 ? 0 : 0.5;
  final s = v(f.sommeil) + v(f.energie) + (f.courbatures == 0 ? -1 : f.courbatures == 1 ? -0.25 : 0);
  return s <= -2 ? -2 : s <= -0.75 ? -1 : s >= 1 ? 1 : 0;
}

/// Range la forme du jour (A.forme).
Map<String, dynamic> noterForme(Map<String, dynamic> doc, Forme f) =>
    {...doc, 'A': {...Map<String, dynamic>.from((doc['A'] as Map?) ?? const {}), 'forme': f.versJson()}};

/// « Passer » : la question ne revient pas de la journée (A.formePassee).
Map<String, dynamic> passerForme(Map<String, dynamic> doc, String auj) =>
    {...doc, 'A': {...Map<String, dynamic>.from((doc['A'] as Map?) ?? const {}), 'formePassee': auj}};

num _r1(num v) => (v * 10).round() / 10;

/// Ajuste la charge de départ selon la forme et la douleur du jour. Renvoie la base et l'explication à ajouter.
({num v, num reps, String? texte}) ajuster(Exercice x, num v, num reps, num pas, Forme? f, bool douleurIci) {
  final charge = x.ch == 'kg' || x.ch == 'lest';
  if (f == null && !douleurIci) return (v: v, reps: reps, texte: null);
  final n = f != null ? niveau(f) : 0;
  var moins = n <= -2 ? 2 : n == -1 ? 1 : 0;
  if (douleurIci && moins < 1) moins = 1;
  if (moins > 0 && charge && v > 0) {
    final nv = _r1(v - moins * pas) < 0 ? 0 : _r1(v - moins * pas);
    final pourquoi = douleurIci && !(n < 0) ? 'zone douloureuse aujourd\'hui' : 'forme du jour ${nomsNiveau[n]}';
    return (v: nv, reps: reps, texte: '${pourquoi[0].toUpperCase()}${pourquoi.substring(1)} : −${nb(moins * pas)} kg sur la charge prévue.');
  }
  if (moins > 0 && !charge && x.ch == 'aucune' && v > 2) {
    return (v: v - moins, reps: reps, texte: 'Forme du jour ${nomsNiveau[n]} : $moins répétition${moins > 1 ? 's' : ''} de moins.');
  }
  if (n == 1 && charge) return (v: v, reps: reps, texte: 'Grande forme : si la première série sort facile, ajoute ${nb(pas)} kg.');
  if (n < 0) return (v: v, reps: reps, texte: 'Forme du jour ${nomsNiveau[n]} : garde 2 ou 3 répétitions en réserve.');
  return (v: v, reps: reps, texte: null);
}

/// La charge proposée pour un exercice, ajustée à la forme du jour (selonForme du site).
({num v, num reps, String? why}) selonForme(Map<String, dynamic> a, String auj, String id, Exercice x, num v, num reps, String? why,
    Map<String, Exercice> cat) {
  final f = formeDuJour(a, auj);
  final aj = ajuster(x, v, reps, pasExercice(x), f, f != null && zonesDe(id, f.douleur, cat).isNotEmpty);
  final t = [?why, ?aj.texte].join(' ');
  return (v: aj.v, reps: aj.reps, why: t.isEmpty ? null : t);
}
