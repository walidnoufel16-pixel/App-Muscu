// La séance du jour proposée par Oxa (lib/logique/recommandation.dart) : mêmes cas de test que
// web/tests/recommandation.test.ts et rythme.test.ts.
import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/assistant.dart';
import 'package:oxa/logique/course.dart';
import 'package:oxa/logique/mode.dart' show decaler;
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/recommandation.dart';
import 'package:oxa/logique/recuperation.dart';

import 'catalogue.dart';

LigneHist seance(String d, Map<String, int> ex) => LigneHist(d: d, s: 'L|0', nom: 'test', ex: {
      for (final e in ex.entries) e.key: [50, 500, 60, 10, e.value],
    });

const lun = '2026-11-02', mar = '2026-11-03', mer = '2026-11-04';
LigneHist push(String d) => seance(d, {'dc': 4, 'dh': 3, 'tri': 3});
LigneHist pull(String d) => seance(d, {'tr': 4, 'rw': 4, 'cu': 3});
LigneHist jambes(String d) => seance(d, {'sq': 4, 'pr': 4, 'rm': 3, 'mol': 3});

Recommandation? reco(List<LigneHist> h, String d, {List<String> ecartes = const [], int? niveau, List<Endurance> efforts = const [], Rythme o = const Rythme()}) =>
    recommander(h, d, cat, ecartes: ecartes, niveau: niveau, efforts: efforts, o: o);
Recommandation duJour(List<LigneHist> h, String d, {List<String> ecartes = const [], int? niveau, List<Endurance> efforts = const [], Rythme o = const Rythme()}) =>
    recoDuJour(h, d, cat, ecartes: ecartes, niveau: niveau, efforts: efforts, o: o);

List<Endurance> declare(String d, List<String> m) => effortsDeclares({'d': d, 'm': m});

void main() {
  group('recommander', () {
    test('pecs/triceps lundi + dos/biceps mardi → mercredi jambes ou épaules/abdos, jamais pecs ni dos', () {
      final r = reco([push(lun), pull(mar)], mer, o: const Rythme(hebdo: 5))!;
      expect(r.type, 'seance');
      expect(['jambes', 'epaabd'], contains(r.propositions[0].id));
      for (final p in r.propositions) {
        expect(p.muscles, isNot(contains('pec')));
        expect(p.muscles, isNot(contains('dos')));
      }
      expect(r.faits.map((f) => f.d), [lun, mar]);
      expect(r.faits[0].groupes, containsAll(['pec', 'tri']));
    });

    test('des jambes travaillées la veille sont écartées', () {
      final r = reco([jambes(mar)], mer, o: const Rythme(hebdo: 5))!;
      for (final p in r.propositions) {
        for (final g in ['qua', 'isc', 'mol']) {
          expect(p.muscles, isNot(contains(g)));
        }
      }
    });

    test('des abdos travaillés la veille sont de nouveau proposés', () {
      final h = [seance(mar, {'crp': 4, 'plat': 3})];
      expect(etatGroupes(h, mer, cat)['abd']!.recupere, isTrue);
      expect(reco(h, mer)!.propositions.any((p) => p.muscles.contains('abd')), isTrue);
    });

    test('sans historique récent, pas de recommandation', () {
      expect(reco([], mer), isNull);
      expect(reco([push('2026-10-01')], mer), isNull);
    });

    test('tout récent → repos', () {
      final h = [jambes(lun), seance(mar, {'dc': 4, 'tr': 4, 'dm': 4, 'cu': 3, 'tri': 3, 'crp': 3}), seance(mer, {'crp': 3})];
      final r = reco(h, mer)!;
      expect(r.type == 'repos' || r.type == 'fait', isTrue);
      expect(r.propositions, isEmpty);
    });

    test("une séance déjà faite aujourd'hui → « fait », avec une idée pour demain", () {
      final r = reco([push(mer)], mer, o: const Rythme(hebdo: 5))!;
      expect(r.type, 'fait');
      expect(r.demain, isNotNull);
      expect(r.demain!.muscles, isNot(contains('pec')));
    });

    test('écarter les jambes retire toute séance de jambes', () {
      final r = reco([push(lun), pull(mar)], mer, ecartes: ecartesDe(['jambes']))!;
      expect(r.propositions, isNotEmpty);
      for (final p in r.propositions) {
        expect(p.id, isNot('jambes'));
        for (final g in ['qua', 'isc', 'mol']) {
          expect(p.muscles, isNot(contains(g)));
        }
      }
    });

    test("les muscles proposés existent dans l'assistant", () {
      final r = reco([push(lun), pull(mar)], mer)!;
      for (final p in r.propositions) {
        for (final g in p.muscles) {
          expect(musc.any((x) => x.k == g), isTrue);
        }
      }
    });

    test('trapèzes, lombaires, avant-bras et adducteurs ne changent pas les séances proposées', () {
      final r = reco([seance(mar, {'shr': 4, 'lom': 3, 'poi': 3, 'add': 3})], mer)!;
      expect(r.propositions, isNotEmpty);
      for (final p in r.propositions) {
        for (final g in p.muscles) {
          expect(['tra', 'lom', 'avb', 'add'], isNot(contains(g)));
        }
      }
    });

    test('le lendemain d\'une sortie longue, pas de séance de jambes proposée', () {
      final efforts = effortsEndurance(Etat(sorties: [
        {'d': mar, 'km': 20, 'rpe': 7},
      ]));
      final r = reco([push(lun)], mer, efforts: efforts)!;
      for (final p in r.propositions) {
        for (final g in ['qua', 'isc', 'mol']) {
          expect(p.muscles, isNot(contains(g)));
        }
      }
    });
  });

  group('recoDuJour', () {
    test('sans séance récente : un full body pour démarrer', () {
      final r = duJour([], mer);
      expect(r.debut, isTrue);
      expect(r.propositions[0].id, 'full');
      expect(musclesRecommandes(r), contains('pec'));
    });
    test('jambes écartées : le full body s\'en passe', () {
      expect(duJour([], mer, ecartes: ecartesDe(['jambes'])).propositions[0].muscles, isNot(contains('qua')));
    });
    test('avec un historique : la même chose que recommander', () {
      final h = [push(lun), pull(mar)];
      expect(duJour(h, mer).propositions.map((p) => p.toString()), reco(h, mer)!.propositions.map((p) => p.toString()));
      expect(musclesRecommandes(duJour(h, mer)), isNot(contains('pec')));
    });
    test("les muscles déclarés à l'accueil récupèrent, la proposition les évite", () {
      final r = duJour([], mer, efforts: declare(mar, ['pec', 'tri', 'dos']));
      expect(r.propositions[0].muscles, isNot(contains('pec')));
      expect(r.propositions[0].muscles, isNot(contains('tri')));
    });
  });

  group('zones écartées', () {
    test("quadriceps, ischios-fessiers et mollets s'écartent un par un ; l'ancienne « jambes » se déplie", () {
      expect(ecartesDe(['jambes', 'pec']), ['qua', 'isc', 'mol', 'pec']);
      expect(basculerZone(['jambes'], 'mol'), ['qua', 'isc']);
      expect(basculerZone([], 'isc'), ['isc']);
      final r = duJour([], mer, ecartes: ['qua', 'isc']);
      expect(r.propositions[0].muscles, isNot(contains('qua')));
      expect(r.propositions[0].muscles, isNot(contains('isc')));
    });
    test('rangé dans A.recoSans, seul ce champ change', () {
      final doc = basculerEcarte({'A': {'sexe': 1}, 'HIST': []}, 'bras');
      expect(doc['A'], {'sexe': 1, 'recoSans': ['bras']});
      expect(basculerEcarte(doc, 'bras')['A']['recoSans'], isEmpty);
    });
    test('accord : « Dos récupère », « Pecs récupèrent »', () {
      expect(nombre(['dos']), 1);
      expect(nombre(['pec']), 2);
      expect(nombre(['dos', 'bic']), 2);
    });
  });

  group('rythme hebdomadaire', () {
    const sel = ['m0', 'm1', 'm2', 'm3', 'bt'];
    ({int n, List<String> modeles, num maxSemaine, List<String> fait}) simuler(int niveau, int hebdo, [int jours = 28]) {
      final h = <LigneHist>[], fait = <String>[], modeles = <String>[];
      num maxSemaine = 0;
      for (var k = 0; k < jours; k++) {
        final d = decaler(lun, k);
        final r = duJour(h, d, niveau: niveau, o: Rythme(hebdo: hebdo, jours: [...fait]));
        if (r.type != 'seance') continue;
        final p = r.propositions[0];
        final ex = construireCases(p.muscles, 45, 0, sel, cat, rnd: hasardDe(d), niveau: niveau);
        h.add(LigneHist(d: d, s: 'L|0', nom: p.nom, ex: {for (final e in ex) e.id: [20, 0, 0, e.r, e.s]}));
        fait.add(d);
        modeles.add(p.id);
        final e = etatGroupes(h, d, cat);
        for (final g in groupes) {
          if (e[g]!.semaine > maxSemaine) maxSemaine = e[g]!.semaine;
        }
      }
      return (n: fait.length, modeles: modeles, maxSemaine: maxSemaine, fait: fait);
    }

    test('débutant à 3 séances par semaine : jamais deux jours de suite, full body', () {
      final s = simuler(1, 3);
      expect(s.n, inInclusiveRange(10, 12));
      expect(s.modeles.toSet(), {'full'});
      for (var i = 1; i < s.fait.length; i++) {
        expect(s.fait[i], isNot(decaler(s.fait[i - 1], 1)));
      }
      expect(s.maxSemaine, lessThanOrEqualTo(2 * cibleNiveau(1)));
    });
    test('régulier à 3 séances : full body, haut et bas du corps', () {
      final s = simuler(2, 3);
      expect(s.n, lessThanOrEqualTo(12));
      expect(s.modeles.every(['full', 'haut', 'bas'].contains), isTrue);
    });
    test("confirmé à 5 séances : des splits, aucun muscle au-delà d'1,5 fois son volume", () {
      final s = simuler(3, 5);
      expect(s.n, lessThanOrEqualTo(20));
      expect(s.modeles.any(['push', 'pull', 'jambes'].contains), isTrue);
      expect(s.maxSemaine, lessThanOrEqualTo(1.5 * cibleNiveau(3) + 4));
    });
    test('quota atteint : repos, avec une séance « quand même »', () {
      final r = duJour([], '2026-11-06', niveau: 2, o: const Rythme(hebdo: 3, jours: ['2026-11-02', '2026-11-03', '2026-11-04']));
      expect(r.type, 'repos');
      expect(r.pause, contains('3 séances'));
      expect(r.autres, isNotEmpty);
    });
    test('après « Hier : pecs, triceps », un débutant reçoit un full body sans pecs', () {
      final r = duJour([], '2026-11-10', niveau: 1, efforts: declare('2026-11-09', ['pec', 'tri']), o: const Rythme(hebdo: 3));
      expect(r.propositions[0].id, 'full');
      expect(r.propositions[0].muscles, isNot(contains('pec')));
      expect(r.propositions[0].raison, 'Pecs récupèrent : retirés de ta séance.');
    });
    test('pas de « demain » quand demain est aussi un repos pour le rythme', () {
      final r = duJour([], '2026-11-07', niveau: 1, o: const Rythme(hebdo: 3, jours: ['2026-11-02', '2026-11-04', '2026-11-06']));
      expect(r.type, 'repos');
      expect(r.demain, isNull);
    });
  });

  group('recoPour (agenda compris)', () {
    test('le cardio doux et la course ne comptent pas pour le rythme de la muscu', () {
      final e = Etat.depuis({
        'A': {'regularite': 1, 'objHebdo': 3},
        'HIST': [],
        'SEANCES': [],
        'CARDIO': [
          {'ts': DateTime.parse('2026-11-09T18:00').millisecondsSinceEpoch, 'f': 'doux', 'm': 'velo', 'min': 20},
        ],
        'SORTIES': [
          {'d': '2026-11-09', 'km': 6, 'rpe': 4},
        ],
      });
      expect(recoPour(e, '2026-11-10', '2026-11-10', cat).type, 'seance');
    });
    test('les muscles écartés du Profil (A.recoSans) ne sont pas proposés', () {
      final e = Etat.depuis({
        'A': {'recoSans': ['pec', 'jambes']},
      });
      final r = recoPour(e, mer, mer, cat);
      for (final g in ['pec', 'qua', 'isc', 'mol']) {
        expect(r.propositions[0].muscles, isNot(contains(g)));
      }
    });
    test('une séance programmée hier sur le site compte comme faite pour le rythme et la récupération', () {
      final e = Etat.depuis({
        'A': {'regularite': 2, 'objHebdo': 3},
        'SEANCES': [
          {'nom': 'Haut', 'ex': [{'id': 'dc', 's': 4, 'r': 8, 'p': '2 min'}]},
        ],
        'AGENDA': [
          {'id': 'a', 'd': mar, 'nom': 'Haut', 'quoi': {'t': 'libre', 'i': 0}},
        ],
      });
      /* aujourd'hui = mardi : la séance de mardi est prévue, mercredi est donc un repos (3 séances, pas deux jours de suite) */
      final r = recoPour(e, mer, mar, cat);
      expect(r.type, 'repos');
    });
    test('la veille d\'un match de foot, pas de jambes', () {
      final e = Etat.depuis({
        'A': {'regularite': 2, 'objHebdo': 3},
        'ACTIVITES': [
          {'d': decaler(mer, 1), 'int': 2, 'min': 90, 'm': ['qua', 'isc', 'mol']},
        ],
      });
      for (final p in recoPour(e, mer, mer, cat).propositions) {
        expect(p.muscles, isNot(contains('qua')));
      }
    });
    test("la veille d'une sortie longue du plan de course, pas de jambes (course-audit.test.ts)", () {
      final p = PlanCourse(obj: 'semi', date: '2027-03-07', debut: calendrier('semi', '2027-03-07', lun).debut, jours: 4, renfo: 1,
          ref: (km: 10, sec: 50 * 60), cree: lun);
      final S = genererPlan(p);
      const k = 2;
      final j = S[k].seances.indexWhere((s) => s.type == 'longue');
      const auj = '2026-11-12';
      final e = Etat.depuis({
        'A': {'regularite': 2, 'objHebdo': 3},
        'COURSE': p.versJson(),
        'AGENDA': [
          {'id': 'x', 'd': decaler(auj, 1), 'nom': 'Sortie longue', 'quoi': {'t': 'course', 'cle': '$k|$j'}},
        ],
      });
      expect(courseDureLe(e, decaler(auj, 1), auj), isTrue);
      for (final q in recoPour(e, auj, auj, cat).propositions) {
        expect(q.muscles.any((m) => ['qua', 'isc', 'mol'].contains(m)), isFalse, reason: q.nom);
      }
    });
  });
}
