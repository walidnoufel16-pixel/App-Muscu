// « Plus d'entraînements » : Soin & mobilité et Oxa Street calculent la même chose que le site (référence :
// test/entrainements_site.json, produite par web/tests/entrainements-mobile.test.ts) et respectent les règles
// des tests du site (web/tests/soin.test.ts, salle-street.test.ts).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/materiel.dart' show exoFiltre;
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/soin.dart';
import 'package:oxa/logique/street.dart';

import 'catalogue.dart';

final ref = jsonDecode(File('test/entrainements_site.json').readAsStringSync()) as Map<String, dynamic>;

List<Object?> seances(Map<String, dynamic> doc) => jsonDecode(jsonEncode(doc['SEANCES'])) as List<Object?>;

void main() {
  final donnees = jsonDecode(File('assets/entrainements.json').readAsStringSync()) as Map<String, dynamic>;
  chargerSoin(donnees);
  chargerStreet(donnees);
  final auj = ref['auj'] as String;

  group('Soin & mobilité', () {
    test('une routine par zone, des exercices du catalogue ; chaque gêne a sa routine', () {
      expect([for (final r in donneesSoin.routines) r.z]..sort(), [for (final z in donneesSoin.zones) z.k]..sort());
      for (final r in donneesSoin.routines) {
        expect(r.ex.length, greaterThanOrEqualTo(3));
        for (final e in r.ex) {
          expect(cat[e.id], isNotNull, reason: '${r.z} : ${e.id}');
        }
      }
      for (final z in donneesSoin.deBlessure) {
        expect(donneesSoin.routines.any((r) => r.z == z), isTrue);
      }
      for (final z in donneesSoin.zones) {
        expect(zonesSoinCourt[z.k], isNotNull);
        expect(donneesSoin.exercices[z.k], isNotEmpty, reason: z.k);
        for (final o in donneesSoin.exercices[z.k]!) {
          expect(cat[o]?.soin, isTrue, reason: o);
        }
      }
    });

    test('durée de chaque routine, comme le site', () {
      for (final r in donneesSoin.routines) {
        expect(minutesRoutine(r, cat), (ref['minutes'] as Map)[r.z], reason: r.z);
      }
    });

    test('zones à soigner : gênes déclarées et douleur du jour', () {
      for (final e in (ref['zones'] as Map<String, dynamic>).entries) {
        final x = e.value as Map;
        expect(zonesASoigner(Map<String, dynamic>.from(x['A'] as Map), auj), x['z'], reason: e.key);
      }
    });

    test('échauffement Soin d\'une séance : la routine de chaque zone sensible, ses trois premiers exercices', () {
      final zones = ref['zones'] as Map<String, dynamic>;
      for (final e in (ref['echauffement'] as Map<String, dynamic>).entries) {
        final a = Map<String, dynamic>.from((zones[e.key] as Map)['A'] as Map);
        final l = echauffementSoin(a, auj);
        expect([for (final z in l) {'z': z.z, 'nom': z.nom, 'ex': z.ex}], e.value, reason: e.key);
        for (final z in l) {
          expect(z.ex.length, lessThanOrEqualTo(3));
          for (final o in z.ex) {
            expect(cat[o], isNotNull, reason: o);
          }
        }
      }
      expect(echauffementSoin(const {}, auj), isEmpty);
    });

    test('lancer une routine : ajoutée au groupe Soin, puis retrouvée', () {
      var doc = <String, dynamic>{
        'SEANCES': [
          {'nom': 'Jambes', 'ex': [{'id': 'sq', 's': 3, 'r': 8, 'p': '2 min'}]},
        ],
      };
      final l = <int>[];
      for (final z in ['dos', 'epaules', 'dos']) {
        final r = lancerRoutine(doc, z);
        doc = r.doc;
        l.add(r.i);
      }
      final lancer = ref['lancer'] as Map;
      expect(l, lancer['i']);
      expect(seances(doc), lancer['seances']);
      /* une routine lancée n'est pas une séance suivie de Mes séances */
      expect(Etat.depuis(doc).seances[1]?.soin, 'dos');
    });
  });

  group('Oxa Street', () {
    test('familles et programmes ne citent que des exercices du catalogue, faisables au poids du corps et à la barre', () {
      for (final f in donneesStreet.familles) {
        expect(f.ex.toSet().length, f.ex.length, reason: f.k);
        for (final o in f.ex) {
          expect(cat[o], isNotNull, reason: '${f.k} : $o');
        }
      }
      for (final p in donneesStreet.programmes) {
        expect([for (final s in p.seances) s.k], p.niv == 'debutant' ? ['A', 'B', 'C'] : ['A', 'B', 'C', 'D']);
        for (final s in p.seances) {
          for (final e in s.ex) {
            expect(exoFiltre(e.id, ['m3', 'bt'], cat), isTrue, reason: '${p.niv}-${s.k} : ${e.id}');
          }
        }
      }
    });

    test('séance street sur mesure : le matériel du site (poids du corps et barre au départ)', () {
      expect(materielStreet, (ref['materielStreet'] as Map)['depart']);
      expect(outilsStreet, (ref['materielStreet'] as Map)['outils']);
      expect(materielStreet.every(outilsStreet.contains), isTrue);
    });

    test("l'étape d'avant et la suivante dans la famille, comme le site", () {
      for (final e in (ref['etapes'] as Map<String, dynamic>).entries) {
        final x = etapesDe(e.key);
        expect(x == null ? null : {if (x.avant != null) 'avant': x.avant, if (x.apres != null) 'apres': x.apres}, e.value, reason: e.key);
      }
    });

    test("le test d'entrée conseille un niveau et revient toutes les 6 semaines", () {
      for (final n in ref['niveaux'] as List) {
        final l = n as List;
        expect(niveauConseille(tr: l[0] as int, di: l[1] as int), l[2], reason: '$l');
      }
      for (final c in ref['aRefaire'] as List) {
        final l = c as List;
        final t = l[0] == null ? null : TestStreet(d: l[0] as String, tr: 1, po: 1, di: 1, sq: 1);
        expect(testARefaire(t, auj), l[1], reason: '$l');
      }
    });

    test('les tests rangés : les 12 derniers', () {
      var doc = <String, dynamic>{'A': {'testsStreet': <Object>[]}};
      for (var k = 0; k < 13; k++) {
        doc = noterTest(doc, TestStreet(d: '2026-01-${'${k + 1}'.padLeft(2, '0')}', tr: k, po: 2 * k, di: k, sq: 3 * k));
      }
      expect(jsonDecode(jsonEncode((doc['A'] as Map)['testsStreet'])), ref['tests']);
      expect(testsDe(doc['A'] as Map<String, dynamic>).last.tr, 12);
    });

    test('ajouter un programme à Mes séances : sans doublon, la séance A ouverte', () {
      final p = donneesStreet.programmes;
      var a = <String, dynamic>{'SEANCES': <Object>[]};
      var b = <String, dynamic>{
        'SEANCES': [
          {'nom': 'Pecs', 'ex': <Object>[]},
          {'nom': 'B · ancienne', 'ex': <Object>[], 'street': 'debutant-B'},
        ],
      };
      final res = <Object>[];
      for (final (doc, prog) in [(0, p[1]), (0, p[1]), (1, p[0]), (1, p[2])]) {
        final r = ajouterProgramme(doc == 0 ? a : b, prog);
        if (doc == 0) {
          a = r.doc;
        } else {
          b = r.doc;
        }
        res.add({'ajoutees': r.ajoutees, 'i': r.i});
      }
      final x = ref['programmes'] as Map;
      expect(res, x['resultats']);
      expect(seances(a), x['P']);
      expect(seances(b), x['Q']);
      expect(indexStreet(Etat.depuis(b), 'avance-D'), 7);
    });
  });
}
