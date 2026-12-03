// L'onglet Repas : la logique de l'appli calcule la même chose que le site (référence : test/repas_site.json,
// produite par web/tests/repas-mobile.test.ts) et respecte les règles des tests du site (repas, budget, assiette).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/assiette.dart';
import 'package:oxa/logique/budget.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/repas.dart';

final ref = jsonDecode(File('test/repas_site.json').readAsStringSync()) as Map<String, dynamic>;

Matcher proche(Object? v) => closeTo((v as num).toDouble(), 1e-6);

void main() {
  chargerDonneesRepas(jsonDecode(File('assets/repas.json').readAsStringSync()) as Map<String, dynamic>);
  final maintenant = DateTime.parse(ref['maintenant'] as String);
  final etats = {
    for (final e in (ref['etats'] as Map<String, dynamic>).entries) e.key: Etat.depuis(Map<String, dynamic>.from(e.value as Map)),
  };
  final b = {
    'h': besoins(etats['homme']!, true, maintenant: maintenant),
    'f': besoins(etats['femme']!, false, maintenant: maintenant),
    'a': besoins(etats['actif']!, true, maintenant: maintenant),
  };
  final defaut = prefsDe(const {});
  final prefs = {
    'defaut': defaut,
    'vege': defaut.copie(regime: 2),
    'vegan15': defaut.copie(regime: 3, temps: 0),
    'casher': defaut.copie(culte: 2, allergies: ['g']),
    'halalMicro': defaut.copie(culte: 1, mat: ['micro'], exclus: ['brocoli', 'thon']),
    'pesc30': defaut.copie(regime: 1, temps: 1, allergies: ['l']),
  };
  const sem = {
    'defaut': SemaineRepas(),
    'complete': SemaineRepas(jours: 7, creneaux: ['matin', 'dejeuner', 'diner', 'collation']),
    'choix': SemaineRepas(jours: 4, graine: 3, creneaux: ['dejeuner', 'diner'], choix: {'1|diner': 'burger-maison', '2|dejeuner': 'poulet-riz-brocoli'}),
  };
  final s7 = sem['complete']!;
  final pc = defaut.copie(pers: 2, stock: ['riz', 'oeuf', 'pates'], prix: {'poulet': 9.5, 'skyr': 3});
  final planPc = planSemaine(pc, s7);
  List<Object> cases(List<CaseSemaine> l) => [for (final k in l) [k.jour, k.c, k.r.id, k.reste]];
  List<Object> liste(List<RayonCourses> l) => [
        for (final r in l) {'k': r.k, 'n': r.n, 'l': [for (final x in r.l) [x.id, x.g, x.texte]]},
      ];
  void memeListe(List<RayonCourses> l, Object? attendu) {
    final a = attendu as List;
    expect(l.map((r) => r.k).toList(), a.map((r) => (r as Map)['k']).toList());
    for (var i = 0; i < l.length; i++) {
      final ra = (a[i] as Map)['l'] as List;
      expect([for (final x in l[i].l) x.id], [for (final x in ra) (x as List)[0]], reason: l[i].k);
      for (var j = 0; j < ra.length; j++) {
        expect(l[i].l[j].g, proche((ra[j] as List)[1]), reason: l[i].l[j].id);
        expect(l[i].l[j].texte, (ra[j] as List)[2], reason: l[i].l[j].id);
      }
    }
    expect(liste(l).length, a.length);
  }

  void memeEstimation(Estimation e, Object? attendu) {
    final a = attendu as Map<String, dynamic>;
    expect(e.total, proche(a['total']));
    expect(e.bas, proche(a['bas']));
    expect(e.haut, proche(a['haut']));
    expect(e.libres, proche(a['libres']));
    expect(e.rayons.map((r) => r.k).toList(), [for (final r in a['rayons'] as List) (r as List)[0]]);
    for (final r in e.rayons) {
      expect(r.total, proche((a['rayons'] as List).firstWhere((x) => (x as List)[0] == r.k)[1]), reason: r.k);
    }
    expect(e.lignes.keys.toSet(), (a['lignes'] as Map).keys.toSet());
    for (final x in e.lignes.entries) {
      expect(x.value, proche((a['lignes'] as Map)[x.key]), reason: x.key);
    }
  }

  group('données', () {
    test('chaque ingrédient existe, chaque recette a ses étapes, chaque aliment acheté a un prix', () {
      expect(recettes.length, greaterThanOrEqualTo(55));
      expect({for (final r in recettes) r.id}.length, recettes.length);
      for (final r in recettes) {
        for (final (id, g) in r.ing) {
          expect(alim[id], isNotNull, reason: '${r.id} : $id');
          expect(g, greaterThan(0));
        }
        expect(r.e, isNotEmpty);
      }
      for (final a in alim.values) {
        expect(donneesRepas.prix[a.id] == null, a.ray == 'base', reason: a.id);
      }
    });
  });

  group('comme le site', () {
    test('besoins du jour', () {
      for (final e in (ref['besoins'] as Map<String, dynamic>).entries) {
        final [k, s] = e.key.split('|');
        final x = besoins(etats[k]!, s == '1', maintenant: maintenant), a = e.value as Map;
        expect([x.kcal, x.p, x.g, x.l, x.eau, x.seche, x.ajustement], [a['kcal'], a['p'], a['g'], a['l'], a['eau'], a['seche'], a['ajustement']], reason: e.key);
      }
    });
    test('macros, régime, allergènes, coût et portions de chaque recette', () {
      final rs = ref['recettes'] as Map<String, dynamic>;
      expect(rs.keys.toSet(), {for (final r in recettes) r.id});
      for (final r in recettes) {
        final a = rs[r.id] as Map<String, dynamic>;
        final m = macros(r), m15 = macros(r, 1.5);
        expect([m.kcal, m.p, m.g, m.l], [a['macros']['kcal'], a['macros']['p'], a['macros']['g'], a['macros']['l']], reason: r.id);
        expect([m15.kcal, m15.p, m15.g, m15.l], [a['macros15']['kcal'], a['macros15']['p'], a['macros15']['g'], a['macros15']['l']], reason: r.id);
        expect(regimeDe(r), a['regime'], reason: r.id);
        expect(allergenesDe(r), a['allergenes'], reason: r.id);
        expect(coutRecette(r), proche(a['cout']), reason: r.id);
        expect(coutRecette(r, 2, {'poulet': 9.5}), proche(a['cout2']), reason: r.id);
        for (final p in (a['portions'] as Map<String, dynamic>).entries) {
          final [kb, c] = p.key.split('|');
          final v = p.value as List;
          expect(portion(r, b[kb]!, c), proche(v[0]), reason: '${r.id} ${p.key}');
          expect([protManquantes(r, b[kb]!, c), glucManquants(r, b[kb]!, c)], [v[1], v[2]], reason: '${r.id} ${p.key}');
        }
        expect(portion(r, b['h']!), proche((ref['portionDefaut'] as Map)[r.id]), reason: r.id);
      }
    });
    test('méthode de la main', () {
      for (final e in (ref['mains'] as Map<String, dynamic>).entries) {
        final m = mains(b['f']!, e.key), a = e.value as Map;
        expect([m.paumes, m.poings, m.pouces, m.legumes], [proche(a['paumes']), proche(a['poings']), proche(a['pouces']), proche(a['legumes'])]);
      }
    });
    test('recettes selon les préférences', () {
      for (final e in (ref['recettesPour'] as Map<String, dynamic>).entries) {
        expect([for (final r in recettesPour(prefs[e.key]!)) r.id], e.value, reason: e.key);
      }
    });
    test('quantités lisibles', () {
      for (final e in (ref['quantites'] as Map<String, dynamic>).entries) {
        final p = e.key.split('|');
        expect(quantite(p[0], num.parse(p[1]), p.length > 2), e.value, reason: e.key);
      }
    });
    test('idées du jour', () {
      for (final e in (ref['suggestions'] as Map<String, dynamic>).entries) {
        final [k, j, s] = e.key.split('|');
        final x = suggestions(prefs[k]!, j, s == '1', s == '1' ? const {'dejeuner': 1, 'collation': 3} : const {});
        expect({for (final y in x.entries) y.key: y.value.id}, e.value, reason: e.key);
      }
    });
    test('avec ce que j\'ai, recherche d\'aliments, aliment ajouté', () {
      List<Object> corr(List<Correspondance> l) => [for (final c in l) [c.r.id, c.ont, c.total, c.manque]];
      expect(corr(avecCeQueJai(prefs['defaut']!, ['poulet', 'riz', 'brocoli', 'ail'])), ref['avecCeQueJai']['a']);
      expect(corr(avecCeQueJai(prefs['vege']!, ['oeuf', 'lait', 'avoine', 'banane', 'tomate', 'pates'])), ref['avecCeQueJai']['b']);
      for (final e in (ref['chercher'] as Map<String, dynamic>).entries) {
        expect(chercherAliments(e.key), e.value, reason: e.key);
      }
      final a = nouvelAliment("Lait d'amande", 'lait', '🥛');
      expect([
        a.versJson(),
        nouvelAliment("  Crème de marrons à l'ancienne !! ", 'epi', '🫙').versJson(),
        nouvelAliment("Lait d'amande", 'lait', '🥛', [a]).versJson(),
      ], ref['nouvelAliment']);
    });
    test('semaines de repas et autre recette', () {
      for (final e in (ref['semaines'] as Map<String, dynamic>).entries) {
        final [k, s] = e.key.split('|');
        expect(cases(planSemaine(prefs[k]!, sem[s]!)), e.value, reason: e.key);
      }
      final plan = planSemaine(prefs['vege']!, s7);
      expect([for (final k in plan) autreRecette(prefs['vege']!, plan, k).id], ref['autres']);
    });
    test('listes de courses', () {
      memeListe(listeCourses(planSemaine(defaut, s7), b['h']!, 1, const []), ref['courses']['h']);
      memeListe(listeCourses(planPc, b['f']!, 2, pc.stock), ref['courses']['pc']);
      memeListe(listeCourses(planSemaine(defaut, sem['choix']!), b['a']!, 1, const ['oignon']), ref['courses']['choix']);
      expect(
        texteCourses(listeCourses(planSemaine(defaut, sem['choix']!), b['a']!, 1, const []), const ['poulet', 'art:1'],
            const [ArticleLibre('art:1', 'Papier', '', '🧻'), ArticleLibre('art:2', 'Café', '1 paquet', '☕', 4.2)]),
        ref['texteCourses'],
      );
    });
    test('budget : estimations, coût par jour, échanges, ajustement, petit budget, euros', () {
      final l7 = listeCourses(planSemaine(defaut, s7), b['h']!, 1, const []);
      memeEstimation(estimer(l7, const [], true), ref['estimations']['caisse']);
      memeEstimation(estimer(l7, const [], false), ref['estimations']['conso']);
      memeEstimation(estimer(listeCourses(planPc, b['f']!, 2, pc.stock), const [ArticleLibre('art:1', 'Papier cuisson', '', '🧻', 2.5)], true, pc.prix),
          ref['estimations']['perso']);
      memeEstimation(estimerSemaine(pc.copie(conso: true), s7, b['f']!), ref['estimations']['semaine']);
      final cj = coutsParJour(planSemaine(defaut, s7), b['h']!, 1, 7), cjPc = coutsParJour(planPc, b['f']!, 2, 7, pc.stock, pc.prix);
      expect(cj, [for (final x in ref['coutsParJour']['h'] as List) proche(x)]);
      expect(cjPc, [for (final x in ref['coutsParJour']['pc'] as List) proche(x)]);
      final ech = echanges(defaut, s7, b['h']!, 5), ae = ref['echanges'] as List;
      expect([for (final e in ech) [e.k.jour, e.k.c, e.k.r.id, e.vers.id]], [for (final x in ae) (x as List).sublist(0, 4)]);
      for (var i = 0; i < ech.length; i++) {
        expect(ech[i].gain, proche((ae[i] as List)[4]));
      }
      final budget = ref['ajuster']['budget'] as num;
      expect(ajuster(defaut.copie(budget: () => budget), s7, b['h']!).choix, ref['ajuster']['choix']);
      expect(identical(ajuster(defaut, s7, b['h']!), s7), isTrue);
      expect([for (final r in recettes) if (petitBudget(r)) r.id], ref['petitBudget']);
      expect([for (final r in recettes) if (petitBudget(r, {'skyr': 12, 'poulet': 4})) r.id], ref['petitBudgetPerso']);
      for (final e in (ref['euros'] as Map<String, dynamic>).entries) {
        expect(euros(num.parse(e.key)), e.value, reason: e.key);
      }
    });
    test('assiettes des plats', () {
      final a = ref['assiettes'] as Map<String, dynamic>;
      expect(plats().map((r) => r.id).toList(), a.keys.toList());
      for (final r in plats()) {
        final x = assietteDe(r), y = a[r.id] as Map<String, dynamic>;
        expect([x.type, x.bol, x.p, x.f, x.l, x.gras, x.garniture, x.accomp, x.sansFeculent],
            [y['type'], y['bol'], y['p'], y['f'], y['l'], y['gras'], y['garniture'], y['accomp'], y['sansFeculent']], reason: r.id);
        expect(x.partLegumes, proche(y['partLegumes']), reason: r.id);
        final p = protParAssiette(r, x);
        expect([p[Objectif.muscle], p[Objectif.seche], p[Objectif.forme]], [y['prot']['muscle'], y['prot']['seche'], y['prot']['forme']], reason: r.id);
      }
    });
    test('bilan des protéines', () {
      BilanProteines x = bilanProteines([(recetteParId['poulet-riz-brocoli']!, 'dejeuner'), (recetteParId['chili-con-carne']!, 'diner')], b['h']!);
      final a = ref['bilan'] as List;
      expect([x.apport, x.besoin, x.manque], [a[0]['apport'], a[0]['besoin'], a[0]['manque']]);
      x = bilanProteines([for (final k in planSemaine(defaut, s7)) (k.r, k.c)], b['f']!, 7);
      expect([x.apport, x.besoin, x.manque], [a[1]['apport'], a[1]['besoin'], a[1]['manque']]);
    });
  });

  group('règles du site', () {
    test('halal sans porc, casher sans fruits de mer ni viande et laitage ; de quoi faire pour chaque régime', () {
      for (final r in recettesPour(defaut.copie(culte: 1))) {
        expect(r.ing.any((x) => x.$1 == 'porc' || x.$1 == 'jambon'), isFalse, reason: r.id);
      }
      expect(recettesPour(defaut.copie(culte: 2)).any((r) => r.id == 'gratin-pates-poulet'), isFalse);
      for (final regime in [0, 1, 2, 3]) {
        final l = recettesPour(defaut.copie(regime: regime));
        for (final m in ['matin', 'repas', 'collation']) {
          expect(l.where((r) => r.m == m).length, greaterThanOrEqualTo(2), reason: 'régime $regime, $m');
        }
      }
    });
    test('semaine : restes du dîner batch au déjeuner suivant, pas deux fois le même plat', () {
      final c = planSemaine(defaut, const SemaineRepas(jours: 7));
      expect(c.length, 14);
      for (final k in c.where((x) => x.reste)) {
        expect(c.firstWhere((x) => x.jour == k.jour - 1 && x.c == 'diner').r.id, k.r.id);
        expect(k.r.a('batch'), isTrue);
      }
      final nouveaux = [for (final x in c) if (!x.reste) x.r.id];
      expect(nouveaux.toSet().length, nouveaux.length);
    });
    test('la somme des jours égale la liste « consommé »', () {
      final c = planSemaine(defaut, s7);
      final jours = coutsParJour(c, b['h']!, 2, 7, const ['riz']);
      expect(jours.fold<num>(0, (a, x) => a + x), closeTo(estimer(listeCourses(c, b['h']!, 2, const ['riz']), const [], false).total.toDouble(), 1e-6));
    });
    test('« J\'ai mangé ça » se coche et se décoche ; on garde 7 jours', () {
      var doc = <String, dynamic>{'A': <String, dynamic>{}};
      for (var j = 1; j <= 9; j++) {
        doc = basculerMange(doc, '2026-11-0$j', 'diner');
      }
      doc = basculerMange(doc, '2026-11-09', 'matin');
      expect((doc['A']['mange'] as Map).keys.toList(), ['2026-11-03', '2026-11-04', '2026-11-05', '2026-11-06', '2026-11-07', '2026-11-08', '2026-11-09']);
      expect(mangesDe(doc['A'] as Map<String, dynamic>, '2026-11-09'), ['diner', 'matin']);
      doc = basculerMange(doc, '2026-11-09', 'diner');
      expect(mangesDe(doc['A'] as Map<String, dynamic>, '2026-11-09'), ['matin']);
    });
    test('préférences et semaine : écrites sans perdre le reste du compte', () {
      var doc = <String, dynamic>{
        'A': <String, dynamic>{'mode': 'guide', 'repas': {'regime': 2, 'inconnu': 1}},
        'HIST': [],
      };
      doc = avecPrefs(doc, (p) => p.copie(fait: true, allergies: ['g'], budget: () => 50));
      final a = doc['A'] as Map<String, dynamic>;
      expect(a['mode'], 'guide');
      expect(a['repas']['inconnu'], 1);
      final p = prefsDe(a);
      expect([p.fait, p.regime, p.allergies, p.budget], [true, 2, ['g'], 50]);
      doc = avecPrefs(doc, (p) => p.copie(budget: () => null));
      expect((doc['A']['repas'] as Map).containsKey('budget'), isFalse);
      doc = avecSemaine(doc, (s) => s.copie(jours: 3, coches: ['poulet'], articles: [const ArticleLibre('art:1', 'Papier', '', '🧻')]));
      final s = semaineDe(doc['A'] as Map<String, dynamic>);
      expect([s.jours, s.coches, s.articles.single.n, s.creneaux], [3, ['poulet'], 'Papier', ['dejeuner', 'diner']]);
      expect(doc['HIST'], isEmpty);
    });
  });
}
