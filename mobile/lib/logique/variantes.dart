/* Variantes d'un exercice, comme le site (web/lib/logic/variantes.ts) : les exercices du même schéma
   moteur, d'abord ceux que permet le matériel déclaré (dispoDeclare). Logique pure. */
import 'materiel.dart' show accDeclares, lieuDe;
import 'modele.dart';

const _eq = ['Machine', 'Barre', 'Haltères', 'Poids du corps'];
const _acc = {'kb': 'Kettlebell', 'el': 'Élastique', 'trx': 'TRX'};

/// Matériel d'un exercice, en clair.
String materielDe(String id, Map<String, Exercice> cat) {
  final e = cat[id];
  if (e == null) return '';
  final eq = e.eq >= 0 && e.eq < _eq.length ? _eq[e.eq] : '';
  return e.acc != null ? (_acc[e.acc] ?? eq) : eq;
}

/// L'exercice se fait-il avec le matériel déclaré (lieu, accessoires, TRX) ?
bool dispoDeclare(Map<String, dynamic> a, String o, Map<String, Exercice> cat) {
  final e = cat[o];
  if (e == null) return false;
  final acc = [...accDeclares(a), if (a['trx'] == true) 'trx'];
  if (e.acc != null) return acc.contains(e.acc);
  return e.eq >= lieuDe(a) || (e.ou != null && acc.contains(e.ou));
}

/// Les variantes d'un exercice (8 au plus) : même schéma principal d'abord, puis faisables avec le matériel.
List<({String id, bool dispo, String materiel})> variantesDe(Map<String, dynamic> a, String id, Map<String, Exercice> cat, [int max = 8]) {
  final e = cat[id];
  if (e == null) return const [];
  final proches = [
    for (final o in cat.entries)
      if (o.key != id && (o.value.pat == e.pat || o.value.pat2 == e.pat || (e.pat2 != null && o.value.pat == e.pat2))) o.key,
  ];
  int rang(String o) => (cat[o]!.pat == e.pat ? 0 : 2) + (dispoDeclare(a, o, cat) ? 0 : 1);
  final i = {for (var k = 0; k < proches.length; k++) proches[k]: k};
  proches.sort((x, y) => rang(x) != rang(y) ? rang(x) - rang(y) : i[x]! - i[y]!);
  return [for (final o in proches.take(max)) (id: o, dispo: dispoDeclare(a, o, cat), materiel: materielDe(o, cat))];
}
