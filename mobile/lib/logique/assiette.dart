/* L'assiette d'un plat selon l'objectif, logique pure (reprise de web/lib/logic/assiette.ts, décisions du
   16 novembre 2026 vérifiées par le coach nutrition) : chaque plat (déjeuner, dîner) est rangé en
   protéines, féculents et légumes d'après ses ingrédients, et servi en fractions de l'assiette.
   - Prise de muscle : ⅓ protéines · ⅓ féculents · ⅓ légumes, grande assiette (≈ 28 cm).
   - Sèche : ⅓ protéines · ¼ féculents · le reste en légumes, assiette normale (≈ 24 cm).
   - Garder la forme : ¼ · ¼ · ½, assiette normale.
   Trois types de plat : « separe » (servis à part), « mijote » (chili, curry… avec riz ou pain à
   côté), « complet » (tout est mélangé : le plat et un accompagnement de légumes s'il en manque). */
import 'repas.dart';

enum Objectif { muscle, seche, forme }

const nomObjectif = {Objectif.muscle: 'Prise de muscle', Objectif.seche: 'Sèche', Objectif.forme: 'Garder la forme'};

/// Fractions de l'assiette (protéines, féculents, légumes) et taille, par objectif.
const fractions = <Objectif, ({double p, double f, double l, bool grande})>{
  Objectif.muscle: (p: 1 / 3, f: 1 / 3, l: 1 / 3, grande: true),
  Objectif.seche: (p: 1 / 3, f: 1 / 4, l: 5 / 12, grande: false),
  Objectif.forme: (p: 1 / 4, f: 1 / 4, l: 1 / 2, grande: false),
};

/// Plat complet : la part du plat (le reste en accompagnement de légumes).
const partPlat = {Objectif.muscle: 3 / 4, Objectif.seche: 2 / 3, Objectif.forme: 2 / 3};

const _legumineuses = {'haricots_rouges', 'lentilles_corail', 'lentilles', 'pois_chiches', 'edamame'};
const _laitagesProt = {'skyr', 'cottage', 'fromage_blanc'};
const _fromagesPortion = {'feta', 'mozza'};
const _gras = {'avocat', 'pesto', 'houmous', 'lait_coco', 'creme', 'yaourt', 'beurre'};
const _garniture = {'parmesan', 'emmental'};
const _pasLegume = {'ail', 'gingembre', 'herbes'};

/// Le rôle d'un ingrédient dans l'assiette : p, f, l, gras, garniture (null : assaisonnement, fruit…).
String? roleDe(String id, num g) {
  final a = alim[id];
  if (a == null) return null;
  if (_gras.contains(id)) return 'gras';
  if (_garniture.contains(id)) return 'garniture';
  if (_legumineuses.contains(id) || _laitagesProt.contains(id)) return 'p';
  if (_fromagesPortion.contains(id)) return g >= 40 ? 'p' : 'garniture';
  if (id == 'mais') return 'f';
  if (id == 'passata') return 'l';
  if (a.ray == 'prot') return 'p';
  if (a.ray == 'fec') return 'f';
  if (a.ray == 'leg') return _pasLegume.contains(id) ? null : 'l';
  return null;
}

/* le type de chaque plat : relu plat par plat avec le coach nutrition (le reste est « séparé ») */
const _mijotes = ['chili-con-carne', 'curry-pois-chiches', 'dahl-lentilles', 'soupe-lentilles', 'dinde-curry-coco', 'chili-vegan', 'oeufs-cocotte', 'chili-tempeh-express'];
const _complets = [
  'bolognaise-lentilles', 'wok-boeuf', 'salade-thon', 'gratin-pates-poulet', 'risotto-champignons', 'omelette-pdt', 'pizza-tortilla', 'salade-quinoa-feta',
  'gnocchis-poulet-pesto', 'butternut-lentilles', 'riz-saute-oeuf', 'nouilles-tofu-wok', 'salade-pois-chiches-haricots', 'dal-tofu-micro', 'pates-thon-micro', 'tofu-legumes-four',
];

/// Plats servis en bol (pas de fractions d'assiette).
const enBol = {'soupe-lentilles'};

String typeDe(Recette r) => _mijotes.contains(r.id) ? 'mijote' : _complets.contains(r.id) ? 'complet' : 'separe';

/* l'accompagnement de légumes proposé, selon le plat (coach nutrition) */
final _accomp = <(RegExp, String)>[
  (RegExp(r'chili|tacos|wrap|soupe'), 'Crudités (carotte râpée, chou) ou salade verte'),
  (RegExp(r'curry|dahl|dal-'), 'Concombre et tomate au citron, ou épinards vapeur'),
  (RegExp(r'pates|gratin|risotto|gnocchis|bolognaise|pizza'), 'Salade verte ou haricots verts'),
  (RegExp(r'riz-saute|nouilles|wok'), 'Brocoli vapeur'),
  (RegExp(r'.'), 'Salade verte, ou légumes vapeur'),
];

class Assiette {
  final String id, type;
  final bool bol;
  final List<String> p, f, l, gras, garniture;
  /// Part de légumes dans le poids cru du plat (hors assaisonnement).
  final double partLegumes;
  /// Accompagnement de légumes à ajouter (null : le plat en a assez).
  final String? accomp;
  /// Pas de féculent : « + pain ou quinoa ».
  final bool sansFeculent;
  const Assiette(this.id, this.type, this.bol, this.p, this.f, this.l, this.gras, this.garniture, this.partLegumes, this.accomp, this.sansFeculent);
}

/// Range un plat : ingrédients par rôle (du plus lourd au plus léger), type, accompagnement.
Assiette assietteDe(Recette r) {
  final par = <String, List<(String, num)>>{'p': [], 'f': [], 'l': [], 'gras': [], 'garniture': []};
  num total = 0, leg = 0;
  for (final (id, g) in r.ing) {
    final ro = roleDe(id, g);
    if (ro == null) continue;
    par[ro]!.add((id, g));
    if (ro != 'garniture') total += g;
    if (ro == 'l') leg += g;
  }
  List<String> tri(List<(String, num)> l) => [for (final x in trierStable(l, (a, b) => b.$2.compareTo(a.$2))) x.$1];
  final type = typeDe(r), partLegumes = total > 0 ? leg / total : 0.0;
  final aSalade = r.ing.any((x) => x.$1 == 'salade') || r.id.startsWith('salade-');
  final manque = type == 'mijote' || (type == 'complet' ? partLegumes < 0.4 && !aSalade : leg < 130);
  final accomp = manque ? _accomp.firstWhere((x) => x.$1.hasMatch(r.id)).$2 : null;
  return Assiette(r.id, type, enBol.contains(r.id), tri(par['p']!), tri(par['f']!), tri(par['l']!), tri(par['gras']!), tri(par['garniture']!),
      partLegumes.toDouble(), accomp, par['f']!.isEmpty);
}

/// Les plats (déjeuner, dîner) concernés par l'assiette.
List<Recette> plats() => [for (final r in recettes) if (r.m == 'repas') r];

/// Fraction lisible : ⅓, ¼, ½, ⅔, ¾, 1 ; « » sinon.
String texteFraction(num v) {
  const f = [(1 / 4, '¼'), (1 / 3, '⅓'), (1 / 2, '½'), (2 / 3, '⅔'), (3 / 4, '¾'), (1.0, '1')];
  for (final (x, t) in f) {
    if ((x - v).abs() < 0.01) return t;
  }
  return '';
}

/// La grande assiette (≈ 28 cm) a environ 36 % de surface de plus que la normale (≈ 24 cm).
const _grande = (28 / 24) * (28 / 24);

/// Protéines d'une assiette, en grammes, pour chaque objectif (une part de la recette de base sert
/// d'assiette « prise de muscle »). Arrondi à 5 g : c'est une estimation.
Map<Objectif, int> protParAssiette(Recette r, [Assiette? assiette]) {
  final a = assiette ?? assietteDe(r);
  num pDe(String id, num g) => (alim[id]?.p ?? 0) * g / 100;
  final total = r.ing.fold<num>(0, (s, x) => s + pDe(x.$1, x.$2));
  final zone = r.ing.fold<num>(0, (s, x) => s + (a.p.contains(x.$1) ? pDe(x.$1, x.$2) : 0));
  int arr(num g) {
    final v = rond(g / 5) * 5;
    return v < 5 ? 5 : v;
  }

  num taille(Objectif o) => fractions[o]!.grande ? _grande : 1;
  return {
    for (final o in Objectif.values)
      o: a.type == 'complet'
          ? arr(total * (partPlat[o]! * taille(o) / (partPlat[Objectif.muscle]! * _grande)))
          : arr(zone * (fractions[o]!.p * taille(o) / (fractions[Objectif.muscle]!.p * _grande)) + (total - zone) * (taille(o) / _grande)),
  };
}
