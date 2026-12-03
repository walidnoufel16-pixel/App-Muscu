/* Budget des courses, logique pure (reprise de web/lib/logic/budget.ts) : prix des aliments (référence
   ou prix de l'utilisateur), coût d'une recette, estimation de la liste de courses en fourchette,
   échanges de recettes moins chères et ajustement de la semaine au budget.
   Deux façons de compter la liste : ce qu'on paie en caisse (emballages entiers, par défaut) ou ce
   que la semaine consomme. */
import 'dart:math' as math;

import 'repas.dart';

typedef Perso = Map<String, num>?;

/// Prix au kilo d'un aliment : celui de l'utilisateur s'il l'a corrigé, sinon la référence.
num? prixKg(String id, [Perso perso]) => perso?[id] ?? donneesRepas.prix[id]?.$1;

/// Emballage courant, en grammes (500 pour un paquet de pâtes).
num? emballage(String id) => donneesRepas.prix[id]?.$2;

/// Coût de `g` grammes d'un aliment : la quantité consommée, ou en emballages entiers.
num coutAliment(String id, num g, [bool caisse = false, Perso perso]) {
  final k = prixKg(id, perso);
  if (k == null || g <= 0) return 0;
  final pack = emballage(id) ?? g;
  /* 505 g pour un paquet de 500 g : un seul paquet */
  final q = caisse ? math.max(1, (g / pack - 0.05).ceil()) * pack : g;
  return k * q / 1000;
}

/// Coût de `f` portions d'une recette (ce qu'elle consomme ; sel, huile et épices non comptés).
num coutRecette(Recette r, [num f = 1, Perso perso]) {
  num t = 0;
  for (final (id, g) in r.ing) {
    final a = alim[id];
    if (a != null && a.ray != 'base') t += coutAliment(id, g * f, false, perso);
  }
  return t;
}

String _groupes(int n) {
  final s = n.abs().toString(), b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('\u202f');
    b.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}$b';
}

/// « 1,80 € » ; au-delà de 20 €, sans centimes (« 42 € »).
String euros(num x) {
  /* arrondi sur l'écriture décimale (1,005 € → 1,01 €), comme Intl.NumberFormat */
  int arrondi(num v) => rond(double.parse(v.toStringAsPrecision(12)));
  if (x >= 20) return '${_groupes(arrondi(x))}\u00a0€';
  final c = arrondi(x * 100);
  final e = c ~/ 100, r = (c % 100).abs();
  return '${c < 0 && e == 0 ? '-' : ''}${_groupes(e)},${r.toString().padLeft(2, '0')}\u00a0€';
}

class Estimation {
  final num total, bas, haut, libres;
  final List<({String k, String n, num total})> rayons;
  /// Coût de chaque ligne de la liste.
  final Map<String, num> lignes;
  const Estimation(this.total, this.bas, this.haut, this.rayons, this.lignes, this.libres);
}

/// Estimation de la liste : total, fourchette selon le magasin, détail par rayon et par ligne. La
/// fourchette ne porte que sur les prix de référence : ceux de l'utilisateur et des articles sont exacts.
Estimation estimer(List<RayonCourses> liste, [List<ArticleLibre> articles = const [], bool caisse = true, Perso perso]) {
  final lignes = <String, num>{};
  num ref = 0, exact = 0;
  final rayons = [
    for (final r in liste)
      (
        k: r.k,
        n: r.n,
        total: r.l.fold<num>(0, (t, x) {
          final c = coutAliment(x.id, x.g, caisse, perso);
          lignes[x.id] = c;
          if (perso?[x.id] != null) {
            exact += c;
          } else {
            ref += c;
          }
          return t + c;
        }),
      ),
  ];
  final libres = articles.fold<num>(0, (s, a) => s + (a.prix ?? 0));
  exact += libres;
  final (b, h) = donneesRepas.fourchette;
  return Estimation(ref + exact, ref * b + exact, ref * h + exact, rayons, lignes, libres);
}

/// Coût de chaque jour de la semaine : ce que ses repas consomment (personnes comprises), sans ce qui
/// est déjà en stock. Les restes du dîner comptent le jour où on les mange, à la portion du dîner.
List<num> coutsParJour(List<CaseSemaine> cases, Besoins b, int pers, int jours, [List<String> stock = const [], Perso perso]) {
  final s = stock.toSet(), t = List<num>.filled(jours, 0);
  for (final k in cases) {
    final f = portion(k.r, b, k.reste ? 'diner' : k.c) + math.max(0, pers - 1);
    for (final (id, g) in k.r.ing) {
      final a = alim[id];
      if (a != null && a.ray != 'base' && !s.contains(id) && k.jour < jours) t[k.jour] += coutAliment(id, g * f, false, perso);
    }
  }
  return t;
}

/// Estimation de la semaine telle qu'elle est planifiée.
Estimation estimerSemaine(PrefsRepas p, SemaineRepas s, Besoins b) =>
    estimer(listeCourses(planSemaine(p, s), b, p.pers, p.stock), s.articles, !p.conso, p.prix);

SemaineRepas _avecChoix(SemaineRepas s, CaseSemaine k, Recette r) => s.copie(choix: {...s.choix, '${k.jour}|${k.c}': r.id});

class Echange {
  final CaseSemaine k;
  final Recette vers;
  final num gain;
  const Echange(this.k, this.vers, this.gain);
}

/* Pour chaque repas, les `parRepas` recettes compatibles les moins chères du même type, pas déjà dans
   la semaine, avec au moins 85 % des protéines ; le gain est mesuré sur la liste entière. */
List<Echange> _candidats(PrefsRepas p, SemaineRepas s, Besoins b, int parRepas) {
  final cases = planSemaine(p, s), deja = {for (final x in cases) x.r.id};
  final avant = estimerSemaine(p, s, b).total, ok = recettesPour(p), tous = <Echange>[];
  for (final k in cases) {
    if (k.reste) continue;
    final f = portion(k.r, b, k.c), cout = coutRecette(k.r, f, p.prix), prot = macros(k.r, f).p;
    final moinsCheres = trierStable(
      [
        for (final x in ok)
          if (memeType(k.c)(x) && !deja.contains(x.id) && macros(x, portion(x, b, k.c)).p >= 0.85 * prot)
            if (coutRecette(x, portion(x, b, k.c), p.prix) case final c when c < cout - 0.2) (x: x, c: c),
      ],
      (a, z) => a.c.compareTo(z.c),
    ).take(parRepas);
    for (final y in moinsCheres) {
      final gain = avant - estimerSemaine(p, _avecChoix(s, k, y.x), b).total;
      if (gain >= 0.5) tous.add(Echange(k, y.x, gain));
    }
  }
  return trierStable(tous, (a, z) => z.gain.compareTo(a.gain));
}

/// Échanges proposés pour alléger la liste : meilleurs gains d'abord, jamais deux fois la même recette
/// proposée ni deux fois le même repas.
List<Echange> echanges(PrefsRepas p, SemaineRepas s, Besoins b, [int n = 3]) {
  final out = <Echange>[], vers = <String>{}, repas = <String>{};
  for (final e in _candidats(p, s, b, 3)) {
    final cle = '${e.k.jour}|${e.k.c}';
    if (vers.contains(e.vers.id) || repas.contains(cle)) continue;
    vers.add(e.vers.id);
    repas.add(cle);
    out.add(e);
    if (out.length == n) break;
  }
  return out;
}

SemaineRepas appliquer(SemaineRepas s, Echange e) => _avecChoix(s, e.k, e.vers);

/// « Ajuster ma semaine au budget » : tant que la liste dépasse le budget, remplace le repas dont la
/// recette la moins chère fait gagner le plus. Rend la semaine ajustée (peut rester au-dessus).
SemaineRepas ajuster(PrefsRepas p, SemaineRepas s, Besoins b) {
  var x = s;
  for (var i = 0; i < 25 && p.budget != null && estimerSemaine(p, x, b).total > p.budget!; i++) {
    final e = _candidats(p, x, b, 1).firstOrNull;
    if (e == null) break;
    x = appliquer(x, e);
  }
  return x;
}

/// Recette « petit budget » : dans le tiers le moins cher de son moment (petit-déjeuner, plat, collation).
bool petitBudget(Recette r, [Perso perso]) {
  final couts = [for (final x in recettes) if (x.m == r.m) coutRecette(x, 1, perso)]..sort();
  return coutRecette(r, 1, perso) <= couts[(couts.length - 1) ~/ 3];
}
