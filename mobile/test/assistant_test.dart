// La séance construite par Oxa (lib/logique/assistant.dart), les rôles, l'échauffement et les variantes :
// mêmes cas de test que web/tests/seances.test.ts, coach-audit.test.ts, roles.test.ts, echauffement.test.ts
// et recommandation.test.ts (lombaires), et le même hasard que le site.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/assistant.dart';
import 'package:oxa/logique/echauffement.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/progres.dart' show pat2musc;
import 'package:oxa/logique/roles.dart';
import 'package:oxa/logique/variantes.dart';

import 'catalogue.dart';

const salle = ['m0', 'm1', 'm2', 'm3', 'bt'], halt = ['m2', 'm3'], pdc = ['m3'];
const full = ['pec', 'dos', 'qua', 'isc', 'epa', 'abd'];

List<ExGen> construire(List<String> m, int duree, int obj, List<String> sel, String cle, [int? niveau]) =>
    construireCases(m, duree, obj, sel, cat, rnd: hasardDe(cle), niveau: niveau, dense: duree == 30);

void main() {
  test('le même hasard et les mêmes séances que le site', () {
    /* test/seances_site.json : hasardDe("abc") et construireCases du site, pour les réglages ci-dessous */
    final ref = jsonDecode(File('test/seances_site.json').readAsStringSync()) as Map<String, dynamic>;
    final r = hasardDe('abc');
    expect([r(), r(), r()], ref['h']);
    final s = [
      construire(full, 45, 0, salle, 'x1', 2),
      construire(['pec', 'dos', 'bic', 'tri'], 60, 2, salle, 'x2', 2),
      construire(['qua', 'isc', 'mol'], 60, 1, salle, 'x3', 3),
      construire(full, 30, 2, halt, 'x4', 1),
      construireCases([...full, 'bic', 'tri', 'mol'], 60, 3, ['m3', 'bt', 'kb', 'el'], cat, rnd: hasardDe('x5'), prio: ['bic']),
    ];
    for (var i = 0; i < s.length; i++) {
      expect([for (final e in s[i]) {...e.versJson(), 'k': e.k}], ref['S'][i], reason: 'séance $i');
    }
  });

  final profils = <(String, List<String>, int, int, List<String>, int)>[
    ('débutante 30 min haltères full body', full, 30, 2, halt, 1),
    ('débutant 45 min salle full body', full, 45, 0, salle, 1),
    ('régulier 45 min bas du corps', ['qua', 'isc', 'mol', 'abd'], 45, 0, salle, 2),
    ('confirmé 60 min force jambes', ['qua', 'isc', 'mol'], 60, 1, salle, 3),
    ('confirmé 60 min poussée', ['pec', 'tri', 'epa'], 60, 0, salle, 3),
  ];
  final sauts = RegExp(r'saut|bond|plyo|genoux-poitrine', caseSensitive: false);
  for (final p in profils) {
    group(p.$1, () {
      final s = [for (var k = 0; k < 20; k++) construire(p.$2, p.$3, p.$4, p.$5, '${p.$1}$k', p.$6)];
      test('durée réelle à 5 min près de la durée choisie, 24 séries au plus', () {
        for (final ex in s) {
          expect((dureeEstimee(ex, cat) - p.$3).abs(), lessThanOrEqualTo(5), reason: '$ex');
          expect(ex.fold<int>(0, (a, e) => a + e.s), lessThanOrEqualTo(24));
        }
      });
      test('ni pliométrie, ni balistique, ni soin, ni élévations frontales, ni doublon', () {
        for (final ex in s) {
          final ids = ex.map((e) => e.id).toList();
          expect(ids.toSet().length, ids.length);
          for (final id in ids) {
            expect(cat[id]!.soin, isFalse, reason: id);
            expect(cat[id]!.horsIA, isFalse, reason: id);
            expect(sauts.hasMatch(cat[id]!.n), isFalse, reason: id);
            expect(['pp', 'elf', 'elfp', 'abd'], isNot(contains(id)));
          }
          expect(ids.where((id) => id.startsWith('lext')).length, lessThanOrEqualTo(1));
        }
      });
      test('un polyarticulaire en tête pour chaque grand muscle', () {
        for (final ex in s) {
          if (p.$2.contains('qua')) expect(ex.any((e) => cat[e.id]!.pat == 'eg' && cat[e.id]!.pat2 != null), isTrue);
          if (p.$2.contains('isc')) {
            expect(ex.any((e) => cat[e.id]!.pat == 'fh' && ['rm', 'rmh', 'ht', 'trap', 'sdt', 'gm', 'sdts', 'kbsdt1', 'pth', 'pont'].contains(e.id)), isTrue);
          }
        }
      });
    });
  }

  group('règles du coach', () {
    test("épaules : des élévations latérales dès qu'il y a la place", () {
      for (var k = 0; k < 20; k++) {
        expect(construire(['pec', 'tri', 'epa'], 60, 0, salle, 'e$k', 3).any((e) => ['el', 'elp', 'eli', 'elel'].contains(e.id)), isTrue);
      }
    });
    test('débutant : un exercice par grand muscle, 3 séries au plus, 10 répétitions et plus', () {
      for (var k = 0; k < 20; k++) {
        final ex = construire(full, 45, 0, salle, 'd$k', 1);
        for (final e in ex) {
          expect(e.s, lessThanOrEqualTo(3));
          if (cat[e.id]!.ch == 'kg') expect(e.r, greaterThanOrEqualTo(10));
        }
        for (final pat in ['ph', 'eg']) {
          expect(ex.where((e) => cat[e.id]!.pat == pat).length, lessThanOrEqualTo(1));
        }
      }
    });
    test('force : mouvement principal lourd (4 à 6 répétitions, 3 min de repos)', () {
      final ex = construire(['qua', 'isc', 'mol'], 60, 1, salle, 'f', 3);
      expect(ex[0].r, lessThanOrEqualTo(6));
      expect(ex[0].p, '3 min');
    });
    test('street workout : les exercices au poids du corps restent possibles', () {
      expect(construire(['pec', 'dos', 'qua'], 45, 0, ['m3', 'bt'], 's', 2).length, greaterThanOrEqualTo(3));
    });
    test('full body 45 min, régulier en salle : le développé garde au moins 3 séries', () {
      for (var k = 0; k < 20; k++) {
        final ex = construire(full, 45, 0, salle, 'coach$k', 2);
        expect(ex.where((e) => cat[e.id]!.pat == 'ph').fold<int>(0, (a, e) => a + e.s), greaterThanOrEqualTo(3), reason: '$ex');
      }
    });
    test('régulier et confirmé en salle : le principal des quadriceps se charge vraiment', () {
      for (final n in [2, 3]) {
        for (var k = 0; k < 20; k++) {
          expect(['sq', 'sqf', 'pr', 'hack', 'smith'], contains(construire(['qua', 'isc', 'mol'], 60, 0, salle, 'q$n$k', n)[0].id));
        }
      }
    });
    test('débutant au poids du corps : ni pompes larges ni pompes pike, pas plus de 10 répétitions', () {
      for (var k = 0; k < 20; k++) {
        final ex = construire(full, 45, 0, pdc, 'p$k', 1);
        expect(ex.any((e) => ['pompl', 'pompk'].contains(e.id)), isFalse);
        for (final e in ex) {
          if (cat[e.id]!.ch == 'aucune') expect(e.r, lessThanOrEqualTo(10), reason: e.id);
        }
      }
    });
    test('pas de pompes en appui vertical pour un débutant ni un régulier', () {
      for (final n in [1, 2]) {
        for (var k = 0; k < 40; k++) {
          expect(construire(['epa', 'pec'], 45, 0, pdc, 'p$k', n).map((e) => e.id), isNot(contains('pv3')));
        }
      }
    });
    test('débutant : pas de soulevé de terre à la barre', () {
      for (var k = 0; k < 20; k++) {
        final ex = construire(['isc', 'dos'], 60, 0, salle, 's$k', 1);
        expect(ex.any((e) => cat[e.id]!.eq == 1 && chargeLombaires(e.id, cat)), isFalse);
      }
    });
    test('lombaires qui récupèrent : une séance ischios évite les soulevés de terre', () {
      for (final o in ['sdt', 'rm', 'gm', 'tbar', 'rkp']) {
        expect(chargeLombaires(o, cat), isTrue, reason: o);
      }
      for (final o in ['lc', 'sq', 'lom', 'hip']) {
        expect(chargeLombaires(o, cat), isFalse, reason: o);
      }
      final ex = construireCases(['isc'], 60, 0, salle, cat, rnd: () => 0.5, eviteZones: (o) => chargeLombaires(o, cat));
      expect(ex, isNotEmpty);
      expect(ex.any((e) => chargeLombaires(e.id, cat)), isFalse);
    });
  });

  group('supersets (M\'affiner)', () {
    const ant = {'pec': 'dos', 'dos': 'pec', 'bic': 'tri', 'tri': 'bic', 'qua': 'isc', 'isc': 'qua'};
    test('deux exercices de muscles opposés et de même rôle, côte à côte, repos court sur le premier', () {
      var vus = 0;
      for (var k = 0; k < 20; k++) {
        final ex = construire(['pec', 'dos', 'bic', 'tri'], 60, 2, salle, 'ss$k', 2);
        for (var i = 0; i < ex.length; i++) {
          final e = ex[i];
          if (!e.sup) continue;
          vus++;
          final b = ex[i + 1];
          expect(ant[pat2musc[cat[e.id]!.pat]], pat2musc[cat[b.id]!.pat]);
          expect(e.ro, b.ro);
          expect(['c', 'i'], contains(e.ro));
          expect(e.p, '15 s');
          expect(b.sup, isFalse);
        }
      }
      expect(vus, greaterThan(0));
    });
    test('pas de superset pour les autres objectifs ni pour un débutant', () {
      for (var k = 0; k < 10; k++) {
        for (final (obj, niv) in [(0, 2), (1, 3), (3, 2), (2, 1)]) {
          expect(construire(['pec', 'dos', 'bic', 'tri'], 60, obj, salle, 'ns$k', niv).any((e) => e.sup), isFalse);
        }
      }
    });
  });

  group('rôles', () {
    test('les corrections du coach et les classiques', () {
      for (final id in ['sdts', 'sql', 'rkp', 'sq', 'dc', 'tr']) {
        expect(roleDe(id, cat), 'b', reason: id);
      }
      for (final id in ['rwm', 'tbarp', 'fe', 'dci']) {
        expect(roleDe(id, cat), 'c', reason: id);
      }
      for (final id in ['scap', 'elf', 'scappu', 'trxy', 'trxt', 'curlpc', 'lext', 'curlh']) {
        expect(roleDe(id, cat), 'i', reason: id);
      }
      expect(roleDe('gai', cat), 'g');
      for (final id in ['ram', 'jsq', 'pompp', 'kbsw', 'pp', 'ferm', 'trpush', 'kbtgu']) {
        expect(roleDe(id, cat), isNull, reason: id);
      }
    });
    test('correspondance des cases et rang', () {
      expect(convientA('b', 'fe', cat), isTrue);
      expect(convientA('c', 'dc', cat), isTrue);
      expect(convientA('i', 'dc', cat), isFalse);
      expect(convientA('i', 'lext', cat), isTrue);
      final ids = ['curlb', 'ferm', 'gai', 'sq', 'fe', 'jsq', 'dc'];
      final i = {for (var k = 0; k < ids.length; k++) ids[k]: k};
      ids.sort((a, b) => rang(a, cat) != rang(b, cat) ? rang(a, cat) - rang(b, cat) : i[a]! - i[b]!);
      expect(ids, ['jsq', 'sq', 'dc', 'fe', 'curlb', 'gai', 'ferm']);
    });
  });

  group('échauffement adapté à la séance', () {
    List<String?> ids(({int min, List<Etape> l}) e) => [for (final x in e.l) x.ex];
    final push = echauffementDe(['dc', 'dmh', 'tri'], cat), jambes = echauffementDe(['sq', 'pr', 'rm'], cat), dos = echauffementDe(['tr', 'rw', 'cuban'], cat);
    test('chaque séance a ses propres étapes', () {
      expect(ids(push), contains('pompi'));
      expect(ids(jambes), containsAll(['sqpc', 'pont']));
      expect(ids(dos), contains('fp'));
    });
    test("séries d'approche sur le premier exercice chargé", () {
      expect(push.l.last.ex, 'dc');
      expect(push.l.last.texte, contains(cat['dc']!.n));
    });
    test('les exercices illustrés existent, la durée est la somme des étapes', () {
      for (final e in [push, jambes, dos]) {
        for (final x in e.l) {
          if (x.ex != null) expect(cat[x.ex], isNotNull, reason: x.ex);
        }
        expect(e.min, inInclusiveRange(8, 16));
      }
    });
    test('aucun nombre de répétitions', () {
      for (final e in [push, jambes, dos, echauffementDe(['pomp', 'tr', 'gai'], cat)]) {
        for (final x in e.l) {
          expect('${x.nom} ${x.duree} ${x.texte}', isNot(matches(RegExp(r'\d+\s*(rép|pompes|squats|reps)|\bRPE\b', caseSensitive: false))));
        }
      }
    });
    test('séance de soin seule : une mise en route courte', () {
      final s = echauffementDe(['tho', 'hip'], cat);
      expect(s.l.length, 1);
      expect(s.min, lessThanOrEqualTo(3));
    });
  });

  group('séance pour un profil', () {
    test('zones à ménager : les genoux écartent squats et fentes quand il y a autre chose', () {
      expect(zonesDe('dm', [0], cat), [0]);
      expect(zonesDe('el', [0], cat), isEmpty);
      expect(zonesDe('sq', [2], cat), [2]);
      final e = Etat.depuis({
        'A': {'blessure': [2], 'regularite': 2, 'duree': 45},
      });
      for (var k = 0; k < 10; k++) {
        final ex = seancePour(e, ['qua'], '2026-11-0$k', cat);
        expect(zonesDe(ex.first.id, [2], cat), isEmpty, reason: '$ex');
      }
    });
    test('la même séance le même jour, enregistrée avec son rôle', () {
      final e = Etat.depuis({'A': {'regularite': 2}});
      final a = seancePour(e, full, '2026-11-04', cat), b = seancePour(e, full, '2026-11-04', cat);
      expect(a.map((x) => '$x'), b.map((x) => '$x'));
      expect(a.first.versJson().keys, containsAll(['id', 's', 'r', 'p', 'ro']));
      expect(a.first.versJson().containsKey('k'), isFalse);
    });
    test('les muscles prioritaires du Profil', () {
      expect(prioDuProfil({'sexe': 0, 'prio': [3, 5]}), ['bic', 'tri', 'isc']);
    });
  });

  test('variantes : même schéma d\'abord, celles du matériel déclaré avant les autres', () {
    final v = variantesDe({'materiel': 2}, 'dc', cat);
    expect(v, isNotEmpty);
    expect(v.length, lessThanOrEqualTo(8));
    expect(v.first.dispo, isTrue);
    expect(cat[v.first.id]!.pat, 'ph');
    expect(materielDe('kbsw', cat), 'Kettlebell');
  });
}
