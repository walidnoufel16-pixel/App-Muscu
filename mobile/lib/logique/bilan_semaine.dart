/* Bilan de la semaine écoulée (lundi → dimanche), affiché le lundi et le mardi en tête de Progrès, comme
   web/lib/logic/bilan-semaine.ts (mêmes cas de test que web/tests/gains-rapides.test.ts) : séances faites sur
   l'objectif, séries par grand muscle comparées à la cible du niveau, records de la semaine, et un seul
   conseil (le grand muscle le moins travaillé). Les protéines (A.prot, notées sur le site) seulement si
   elles ont été notées cette semaine. Logique pure. */
import 'mode.dart' show dateDe, decaler;
import 'modele.dart';
import 'poids.dart' show dernierPoids;
import 'progres.dart' show RecordEx, lundiDe, objectifHebdo, records, seriesParMuscle;
import 'recommandation.dart' show cibleNiveau;

const grandsMuscles = ['pec', 'dos', 'epa', 'qua', 'isc', 'bic', 'tri'];

class BilanSemaine {
  final String lundi, dimanche;
  final int seances, objectif;
  final bool tenu;
  final List<({String k, num n})> parMuscle;
  final int cible;
  final List<RecordEx> records;
  final ({String k, num n})? plusTravaille, aTravailler;

  /// null : protéines pas notées cette semaine (on n'affiche rien)
  final int? protJours;
  const BilanSemaine(this.lundi, this.dimanche, this.seances, this.objectif, this.tenu, this.parMuscle, this.cible, this.records, this.plusTravaille,
      this.aTravailler, this.protJours);
}

/// g de protéines par kg selon l'objectif (0 muscle · 1 force · 2 s'affiner · 3 forme), comme nutrition.ts.
const _facteur = [2.0, 1.8, 2.2, 1.6];

/// Objectif de protéines du jour en grammes (réglé sur le site, sinon calculé ; 120 g sans poids connu).
num objectifProteines(Map<String, dynamic> a) {
  if (a['protObj'] is num) return a['protObj'] as num;
  final profil = a['profil'] is Map ? a['profil'] as Map : const {};
  final p = dernierPoids(a) ?? (profil['Poids'] is num ? profil['Poids'] as num : null);
  if (p == null || p == 0) return 120;
  final num age = profil['Âge'] is num ? profil['Âge'] as num : 30;
  final o = a['objectif'] is num ? (a['objectif'] as num).toInt() : 3;
  final f0 = o >= 0 && o < 4 ? _facteur[o] : 1.6;
  final f = age < 18 ? (f0 < 1.6 ? f0 : 1.6) : f0 + (age >= 50 ? 0.2 : 0);
  /* au-delà d'un IMC de 30, le poids « ajusté » (poids à IMC 25 + 40 % de l'excédent) */
  var ref = p;
  if (profil['Taille'] is num && profil['Taille'] != 0) {
    final m2 = (profil['Taille'] as num) / 100 * ((profil['Taille'] as num) / 100), ideal = 25 * m2;
    if (p / m2 > 30) ref = ideal + 0.4 * (p - ideal);
  }
  return ((ref * f / 5) + 0.5).floor() * 5;
}

/// Le bilan de la semaine qui précède `auj`, ou null si elle est vide.
BilanSemaine? bilanSemaine(List<LigneHist> h, Map<String, dynamic> a, String auj, Map<String, Exercice> cat, [num? objProt]) {
  final lundi = decaler(lundiDe(auj), -7), dimanche = decaler(lundi, 6);
  bool dans(String d) => d.compareTo(lundi) >= 0 && d.compareTo(dimanche) <= 0;
  final lignes = h.where((l) => dans(l.d)).toList();
  if (lignes.isEmpty) return null;
  final seances = {for (final l in lignes) '${l.d}|${l.s}'}.length;
  final objectif = objectifHebdo(a);
  final s = seriesParMuscle(h, lundi, dimanche, cat);
  final parMuscle = [for (final k in grandsMuscles) (k: k, n: ((s[k] ?? 0) * 10).round() / 10)];
  final reg = a['regularite'] is num ? (a['regularite'] as num).toInt() : null;
  final cible = cibleNiveau(reg == null ? null : (reg <= 1 ? 1 : reg));
  /* tri stable, du plus travaillé au moins travaillé */
  final tri = [for (var i = 0; i < parMuscle.length; i++) i]..sort((x, y) {
      final c = parMuscle[y].n.compareTo(parMuscle[x].n);
      return c != 0 ? c : x - y;
    });
  final fort = parMuscle[tri.first], faible = parMuscle[tri.last];
  final prot = a['prot'] is Map ? Map<String, dynamic>.from(a['prot'] as Map) : const <String, dynamic>{};
  final notes = prot.keys.where(dans).toList();
  return BilanSemaine(
    lundi,
    dimanche,
    seances,
    objectif,
    seances >= objectif,
    parMuscle,
    cible,
    records(h, cat).where((r) => dans(r.d)).toList(),
    fort.n > 0 ? fort : null,
    faible.n < cible / 2 ? faible : null,
    notes.isNotEmpty && objProt != null && objProt > 0 ? notes.where((d) => prot[d] is num && (prot[d] as num) >= objProt * 0.9).length : null,
  );
}

/// Visible le lundi et le mardi.
bool jourDuBilan(String auj) {
  final j = dateDe(auj).weekday;
  return j == DateTime.monday || j == DateTime.tuesday;
}
