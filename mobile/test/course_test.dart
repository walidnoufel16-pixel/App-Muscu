// Oxa Run : l'appli calcule la même chose que le site (référence : test/course_site.json, produite par
// web/tests/course-mobile.test.ts) et respecte les règles des tests du site (web/tests/course.test.ts,
// course-audit.test.ts).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/cardio.dart' show Phase, TypePhase, dureeTotale;
import 'package:oxa/logique/course.dart';

import 'catalogue.dart';

final ref = jsonDecode(File('test/course_site.json').readAsStringSync()) as Map<String, dynamic>;
const auj = '2026-10-05';

PlanCourse plan({
  String obj = 'semi',
  String date = '2027-03-07',
  int jours = 4,
  int renfo = 1,
  Chrono? chrono = (km: 10, sec: 50 * 60),
  bool debutant = false,
  Map<int, num>? ajust,
  List<PauseCourse>? pauses,
  String? cat,
  bool? salle,
  bool? marche,
}) =>
    PlanCourse(
      obj: obj,
      date: date,
      debut: calendrier(obj, date, auj).debut,
      jours: jours,
      renfo: renfo,
      ref: debutant ? null : chrono,
      ajust: ajust,
      pauses: pauses,
      cree: auj,
      cat: cat,
      salle: salle,
      marche: marche,
    );

Object? json(Object? x) => jsonDecode(jsonEncode(x));

Map<String, dynamic> phaseJson(Phase p) => {
      'type': p.type.name,
      'duree': p.duree,
      'rpe': p.rpe,
      'consigne': ?p.consigne,
      'tour': ?p.tour,
      'tours': ?p.tours,
      'titre': ?p.titre,
      'libre': ?p.libre,
    };

Map<String, dynamic> seanceJson(SeanceCourse x, bool entier) => {
      'type': x.type,
      'titre': x.titre,
      'detail': x.detail,
      'min': x.min,
      'km': ?x.km,
      'allure': ?x.allure,
      if (x.phases case final P?)
        'phases': entier
            ? [for (final p in P) phaseJson(p)]
            : {'n': P.length, 'total': dureeTotale(P), 'debut': [for (final p in P.take(2)) phaseJson(p)], 'fin': phaseJson(P.last)},
      'renfo': ?x.renfo,
      if (x.tours case final t?) 'tours': [for (final y in t) {'km': y.km, 'atelier': y.atelier}],
      if (x.test) 'test': true,
    };

List<Object?> semainesJson(List<SemaineCourse> S, bool entier) => [
      for (final W in S)
        {'k': W.k, 'lundi': W.lundi, 'phase': W.phase, 'allegee': W.allegee, 'long': W.long, 'seances': [for (final x in W.seances) seanceJson(x, entier)]},
    ];

Chrono? chronoDe(Object? r) => r is Map ? (km: r['km'] as num, sec: r['sec'] as num) : null;

void main() {
  group('référence du site', () {
    test('VDOT, allures, temps prévus, chronos', () {
      for (final x in ref['vdot'] as List) {
        expect(vdot(x[0] as num, x[1] as num), closeTo(x[2] as num, 1e-9));
      }
      for (final x in ref['allures'] as List) {
        final V = x['V'] as num, A = allures(V);
        expect(json(A.versJson()), x['A'], reason: 'V $V');
        expect([for (final km in [5, 10, 21.0975, 42.195]) tempsPrevu(V, km)], x['t']);
        expect([for (final o in objectifs) chronoPrevu(o, V)], x['chrono']);
        expect(tempsAteliers(V), x['ateliers']);
        expect([allureTxt(A.seuil), allureTxt(359.6), plageFacile(A), chronoTxt(chronoPrevu('marathon', V)), chronoTxt(tempsPrevu(V, 5))], x['textes']);
      }
      final perfs = ref['vdot'] as List;
      for (final (i, x) in (ref['riegel'] as List).indexed) {
        expect([riegel(perfs[i][0] as num, perfs[i][1] as num, 10), riegel(perfs[i][0] as num, perfs[i][1] as num, 42.195)], x);
      }
    });

    test('calendrier et avertissements', () {
      for (final x in ref['calendrier'] as List) {
        final c = calendrier(x['o'] as String, x['d'] as String, auj);
        expect({'debut': c.debut, 'semaines': c.semaines, 'court': c.court, 'dispo': c.dispo}, x['c'], reason: '${x['o']} ${x['d']}');
      }
      final a = [
        for (final o in objectifs)
          for (final r in <Chrono?>[null, (km: 5, sec: 1500), (km: 10, sec: 3600)])
            for (final n in [1, 5, 8, 12, 15, 20]) avertissement(o, r, n),
      ];
      expect(a, ref['avertissement']);
    });

    test('ateliers Hyrox : doses, charges, remplaçants', () {
      final a = [
        for (final x in ateliers)
          for (final part in [0.5, 0.75, 1])
            for (final q in <({String? cat, bool? salle})>[(cat: 'h', salle: true), (cat: 'f', salle: true), (cat: 'h', salle: false), (cat: null, salle: null)])
              if (consigneAtelier(x, part, cat: q.cat, salle: q.salle) case final c) {'titre': c.titre, 'dose': c.dose, 'texte': c.texte},
      ];
      expect(a, ref['ateliers']);
    });

    test('plans semaine par semaine, minutes, dates, objectif', () {
      final entiers = <int>{};
      for (final (i, x) in (ref['plans'] as List).indexed) {
        final p = PlanCourse.depuis(x['p'])!;
        expect(json(p.versJson()), x['p'], reason: 'plan $i relu');
        final S = genererPlan(p);
        final complet = (x['S'] as List).any((W) => (W['seances'] as List).any((s) => s['phases'] is List));
        if (complet) entiers.add(i);
        final attendu = x['S'] as List, obtenu = json(semainesJson(S, complet)) as List;
        expect(obtenu.length, attendu.length, reason: 'plan $i');
        for (var k = 0; k < attendu.length; k++) {
          expect(obtenu[k], attendu[k], reason: 'plan $i (${p.obj}), semaine $k');
        }
        expect([for (final W in S) minutesSemaine(W)], x['minutes'], reason: 'plan $i');
        expect(json([for (final d in datesDuPlan(p, S)) {'d': d.d, 'cle': d.cle, 'nom': d.nom}]), x['dates'], reason: 'plan $i');
        expect(objectifChrono(p.obj, p.ref, S.length), x['objectif']);
        expect(vdotDe(p.ref), closeTo(x['V'] as num, 1e-9));
        expect([for (final j in ['2026-09-01', auj, '2026-12-01', '2027-06-01']) semaineDe(p, j, S.length)], x['semaine']);
        expect(joursAvantCourse(p, auj), x['J']);
      }
      expect(entiers.length, 3);
      expect(json(semainesJson(genererPlan(plan(), 55.5), false)), ref['rapide']);
    });

    test('adaptation et reprise', () {
      final p = plan(), N = genererPlan(p).length;
      final msgs = [
        adapter(p, 3, rpe: 9),
        adapter(p, 3, rpe: 6, douleur: true),
        adapter(p, 5, rpe: 6),
        adapter(p, 6, rpe: 9),
        adapter(p, 6, rpe: 10),
        adapter(p, 7, rpe: 4, douleur: true),
      ];
      expect(msgs, ref['adaptations']['msgs']);
      expect(json(p.versJson()['ajust']), ref['adaptations']['ajust']);
      for (final x in ref['reprises'] as List) {
        final q = plan(), pauses = x['pauses'] as List;
        if (pauses.isNotEmpty) q.pauses.addAll([PauseCourse('2026-10-12', '2026-10-14'), PauseCourse(pauses[1]['de'] as String)]);
        expect(reprendre(q, x['auj'] as String, N), x['msg']);
        expect(json(q.versJson()['pauses']), pauses);
        expect(json(q.versJson()['ajust']), x['ajust']);
      }
    });

    test('modifier un plan en cours, décaler les sorties', () {
      final h = PlanCourse.depuis(ref['modifs']['avant'])!;
      final c2 = calendrier('hyrox', '2027-01-24', auj), c3 = calendrier('semi', '2027-02-07', auj);
      final r = [
        modifierPlan(h.copie(), {'obj': 'hyrox', 'date': h.date, 'debut': h.debut, 'jours': 3, 'renfo': 2, 'ref': {'km': 10, 'sec': 3000}, 'cat': 'f', 'salle': false}),
        modifierPlan(h.copie(), {'obj': 'hyrox', 'date': '2027-01-24', 'debut': c2.debut, 'jours': h.jours, 'renfo': h.renfo, 'ref': {'km': 10, 'sec': 3000}, 'marche': false, 'jsem': [1, 3, 6, 5]}),
        modifierPlan(h.copie(), {'obj': '10k', 'date': h.date, 'debut': h.debut, 'jours': 4, 'renfo': 1, 'ref': null, 'cat': 'h', 'salle': true, 'marche': true}),
        modifierPlan(plan(), {'obj': 'semi', 'date': '2027-02-07', 'debut': c3.debut, 'jours': 5, 'renfo': 0, 'ref': {'km': 5, 'sec': 1300}}),
      ];
      expect(json([for (final x in r) {'plan': x.plan.versJson(), 'decalage': x.decalage}]), ref['modifs']['resultats']);
      for (final x in ref['cles'] as List) {
        expect(decalerCle(x[0] as String?, x[1] as int), x[2], reason: '$x');
      }
    });

    test('forme du moment et chrono estimé', () {
      final S = [for (final l in ref['sorties'] as List) sortiesDe(l as List)];
      for (final f in ref['formes'] as List) {
        final p = PlanCourse.depuis(f['p'])!;
        for (final (i, x) in (f['r'] as List).indexed) {
          expect(vdotActuel(p, S[i], '2027-01-20'), closeTo(x['V'] as num, 1e-9), reason: '${p.obj} $i');
          final e = estimation(p, S[i], '2027-01-20');
          expect(json({'sec': e.sec, 'depuis': ?e.depuis?.versJson()}), x['est'], reason: '${p.obj} $i');
        }
      }
    });

    test("l'agenda reçoit les sorties du plan", () {
      final pp = PlanCourse.depuis(ref['agenda']['plan'])!;
      final D = datesDuPlan(pp);
      final sorties = sortiesDe(ref['agenda']['sorties'] as List);
      expect(sorties.single.s, D[3].cle);
      final A = <Map<String, dynamic>>[
        {'id': 'a', 'd': '2026-10-20', 'nom': 'Jambes', 'quoi': {'t': 'libre', 'i': 0}},
        {'id': 'b', 'd': '2026-10-01', 'nom': 'Footing', 'quoi': {'t': 'course', 'cle': '0|1'}, 'plan': true},
        {'id': 'c', 'd': '2026-11-03', 'nom': 'Footing', 'quoi': {'t': 'course', 'cle': '9|9'}, 'plan': true},
        {'id': 'd', 'd': '2026-10-22', 'nom': 'Sortie longue', 'quoi': {'t': 'course', 'cle': D[5].cle}},
      ];
      poserPlan(A, pp, sorties, '2026-10-14');
      expect(json([for (final x in A) {...x, 'id': ['a', 'b', 'c', 'd'].contains(x['id']) ? x['id'] : null}]), ref['agenda']['apres']);
      final vide = <Map<String, dynamic>>[
        {'id': 'c', 'd': '2026-11-03', 'nom': 'Footing', 'quoi': {'t': 'course', 'cle': '9|9'}, 'plan': true},
      ];
      poserPlan(vide, null, const [], '2026-10-14');
      expect(vide, ref['agenda']['vide']);
    });

    test('renforcement selon le matériel, exercices du catalogue', () {
      bool sansRien(String id) => ['fepc', 'jsq', 'burpsl', 'gai', 'sqpc', 'pont', 'ra', 'fsaut', 'mol1', 'pont1', 'nord', 'plat'].contains(id);
      Object? j(List<({String nom, List<ExRenfo> ex})> l) => json([
            for (final s in l) {'nom': s.nom, 'ex': [for (final e in s.ex) {'id': e.id, 's': e.s, 'r': e.r, 'p': e.p}]},
          ]);
      expect(j(seancesRenfo((_) => true)), ref['renfo']['tout']);
      expect(j(seancesRenfo(sansRien)), ref['renfo']['rien']);
      expect(j(seancesRenfoHyrox((_) => true)), ref['renfo']['hyroxTout']);
      expect(j(seancesRenfoHyrox(sansRien)), ref['renfo']['hyroxRien']);
      for (final l in [seancesRenfo((_) => true), seancesRenfo(sansRien), seancesRenfoHyrox((_) => true), seancesRenfoHyrox(sansRien)]) {
        for (final s in l) {
          for (final e in s.ex) {
            expect(cat[e.id], isNotNull, reason: e.id);
          }
        }
      }
    });
  });

  /* les règles des tests du site (web/tests/course.test.ts, course-audit.test.ts) */
  group('règles du site', () {
    test("allures proches des tables de Daniels (VDOT 50), Riegel", () {
      expect(vdot(5, 19 * 60 + 57), closeTo(50, 0.5));
      expect(tempsPrevu(50, 10), closeTo(41 * 60 + 21, 20));
      final A = allures(50);
      expect(A.facile, inInclusiveRange(4 * 60 + 56, 5 * 60 + 44));
      expect(A.seuil, closeTo(4 * 60 + 15, 12));
      expect(A.vma, closeTo(3 * 60 + 55, 12));
      expect(A.marathon, greaterThan(A.semi));
      expect(A.semi, greaterThan(A.dix));
      expect(riegel(10, 3000, 21.0975), closeTo(6619, 2));
    });

    test('plan : phases, affûtage, semaine de course, 4 sorties et un renfo par semaine', () {
      final P = genererPlan(plan());
      expect(P, hasLength(16));
      expect(P.first.phase, 'fondation');
      expect(P.last.phase, 'course');
      expect(P[P.length - 2].phase, 'affutage');
      expect(P.last.seances.any((s) => s.type == 'course'), isTrue);
      for (final S in P.take(P.length - 1)) {
        expect(S.seances.where((s) => s.type != 'renfo'), hasLength(4));
        expect(S.seances.where((s) => s.type == 'renfo'), hasLength(1));
      }
    });

    test('sortie longue : +10 % au plus, plafonnée en temps (2 h 30 débutant, 3 h sinon)', () {
      final P = genererPlan(plan(obj: 'marathon', date: '2027-04-11'));
      for (var k = 1; k < P.length; k++) {
        if (!P[k].allegee && !P[k - 1].allegee && P[k].phase != 'affutage') expect(P[k].long, lessThanOrEqualTo(P[k - 1].long * 1.1 + 0.5));
      }
      for (final (p, max) in [(plan(obj: 'marathon', date: '2027-04-11', debutant: true), 155), (plan(obj: 'marathon', date: '2027-04-11', chrono: (km: 10, sec: 3600)), 185)]) {
        for (final W in genererPlan(p)) {
          for (final s in W.seances.where((s) => s.type == 'longue')) {
            expect(s.min, lessThanOrEqualTo(max));
          }
        }
      }
    });

    test('« pas encore 30 min » : course-marche 6 semaines ; débutant : test de 30 min', () {
      final S = genererPlan(plan(obj: '10k', date: '2027-02-14', marche: true, debutant: true));
      for (final W in S.take(6)) {
        for (final s in W.seances.where((x) => x.type != 'renfo')) {
          expect(s.phases?.any((p) => p.type == TypePhase.recup), isTrue, reason: '${W.k} ${s.titre}');
        }
      }
      expect(S[6].seances.any((s) => s.type == 'footing' && !(s.phases?.any((p) => p.type == TypePhase.recup) ?? false)), isTrue);
      final tests = genererPlan(plan(date: '2027-03-07', debutant: true)).expand((W) => W.seances.where((s) => s.test));
      expect(tests, isNotEmpty);
      for (final t in tests) {
        expect(t.titre, contains('30 min'));
      }
    });

    test('Hyrox : une séance « Course + ateliers » par semaine, 4 tours de 500 m puis la simulation', () {
      final P = genererPlan(plan(obj: 'hyrox', date: '2027-01-10', cat: 'h', salle: true));
      final tours = [for (final W in P.take(P.length - 1)) W.seances.where((x) => x.type == 'hyrox').toList()];
      for (final t in tours) {
        expect(t, hasLength(1));
      }
      expect(tours.first.single.tours!.length, 4);
      expect(tours.first.single.tours!.first.km, 0.5);
      final sim = tours.firstWhere((t) => t.single.tours!.length == 8).single.phases!;
      expect(sim.where((x) => x.libre != null), hasLength(16));
      expect(sim.first.type, TypePhase.echauf);
      expect(sim.last.type, TypePhase.calme);
      final ski = ateliers.firstWhere((a) => a.k == 'ski'), push = ateliers.firstWhere((a) => a.k == 'push');
      expect(consigneAtelier(ski, 1, salle: false).texte, contains('Sans machine'));
      expect(consigneAtelier(push, 0.5, cat: 'h', salle: true).dose, '30 m · 105 kg');
    });

    test('écrire dans le compte : créer, noter une sortie qui allège, pause, supprimer', () {
      final p = plan(obj: '10k', date: '2027-01-31', renfo: 2);
      var doc = creerPlanDoc({'SEANCES': [{'nom': 'Renfo coureur A', 'ex': []}], 'AGENDA': []}, p, auj, (_) => true);
      expect([for (final s in doc['SEANCES'] as List) s['nom']], ['Renfo coureur A', 'Renfo coureur B']);
      expect((doc['AGENDA'] as List).every((x) => x['plan'] == true && (x['quoi'] as Map)['t'] == 'course'), isTrue);
      final n = (doc['AGENDA'] as List).length;
      final S = genererPlan(PlanCourse.depuis(doc['COURSE'])!);
      final r = noterSortie(doc, Sortie('2026-10-20', 8, 2900, 9, s: '1|0'), seance: S[1].seances[0]);
      expect(r.msg, contains('10 %'));
      expect(PlanCourse.depuis(r.doc['COURSE'])!.ajust[2], 0.9);
      expect((r.doc['SORTIES'] as List).single, {'d': '2026-10-20', 'km': 8, 'sec': 2900, 'rpe': 9, 's': '1|0'});
      /* un test se court à fond : « très dur » n'allège rien */
      final t = noterSortie(doc, Sortie('2026-10-20', 5, 1500, 10, s: '1|0'), seance: SeanceCourse('allure', 'Test 5 km', 40, '', test: true));
      expect(t.msg, isNull);
      doc = r.doc;
      final pause = basculerPauseDoc(doc, '2026-10-21')!;
      expect(enPause(PlanCourse.depuis(pause.doc['COURSE'])!), isTrue);
      final reprise = basculerPauseDoc(pause.doc, '2026-11-02')!;
      expect(reprise.msg, contains('12 jours'));
      doc = supprimerPlanDoc(reprise.doc, auj);
      expect(doc['COURSE'], isNull);
      expect(doc['SORTIES'], hasLength(1));
      expect((doc['AGENDA'] as List), isEmpty);
      expect(n, greaterThan(20));
    });

    test('modifier : la date recule de deux semaines, la sortie notée suit sa semaine', () {
      final p = plan(obj: 'hyrox', date: '2027-01-10');
      var doc = creerPlanDoc({}, p, auj, (_) => true);
      doc = noterSortie(doc, Sortie('2026-11-04', 6, 2000, 5, s: '3|1')).doc;
      doc = noterSortie(doc, Sortie('2026-10-21', 6, 2000, 5, s: '0|1')).doc;
      final c = calendrier('hyrox', '2027-01-24', auj);
      expect([p.debut, c.debut], ['2026-10-19', '2026-11-02']);
      final m = modifierPlanDoc(doc, {'obj': 'hyrox', 'date': '2027-01-24', 'debut': c.debut, 'jours': 4, 'renfo': 1, 'ref': {'km': 10, 'sec': 3000}}, auj, (_) => true)
          as Map<String, dynamic>;
      /* deux semaines de décalage : la semaine 3 devient la 1 ; la semaine 0 n'existe plus, la sortie reste sans séance */
      expect([for (final o in m['SORTIES'] as List) (o as Map)['s']], ['1|1', null]);
      expect(PlanCourse.depuis(m['COURSE'])!.date, '2027-01-24');
    });
  });
}
