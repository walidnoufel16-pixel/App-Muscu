// « L'avis d'Oxa » (lib/logique/avis_seance.dart) et le bilan de la semaine (lib/logique/bilan_semaine.dart) :
// mêmes cas de test que web/tests/avis-seance.test.ts et le bilan de web/tests/gains-rapides.test.ts.
import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/assistant.dart';
import 'package:oxa/logique/avis_seance.dart';
import 'package:oxa/logique/bilan_semaine.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/recuperation.dart' show effortsDeclares;
import 'package:oxa/logique/roles.dart' show estPoly;

import 'catalogue.dart';

const sel = ['m0', 'm1', 'm2', 'm3', 'bt'];
const auj = '2026-11-05';
ExGen e(String id, [int s = 3, int r = 10, String p = '90 s']) => ExGen(id, s, r, p);
BrouillonAvis seance(List<ExGen> ex, {int? obj, List<String>? m, List<String> ignores = const []}) =>
    BrouillonAvis(ex, obj: obj, genM: m, avisIgnores: ignores);
List<Avis> avis(BrouillonAvis l, {List<LigneHist> h = const [], List<int> zones = const [], List<String> s = sel, int? objectif}) =>
    avisSeance(l, ContexteAvis(a: {'objectif': ?objectif}, h: h, sel: s, zones: zones, auj: auj), cat);
List<String> ids(List<Avis> l) => [for (final a in l) a.id];
Avis trouve(List<Avis> l, String id) => l.firstWhere((a) => a.id == id);
String? pat(ActionAvis? a) => a?.id == null ? null : cat[a!.id]!.pat;
LigneHist ligne(String d, Map<String, int> ex) =>
    LigneHist(d: d, s: 'L|0', nom: 't', ser: ex.values.fold(0, (a, b) => a + b), ex: {for (final x in ex.entries) x.key: [50, 1, 60, 10, x.value]});
/* une semaine équilibrée : dos et pecs déjà travaillés */
final semaine = [ligne('2026-11-02', {'rw': 5, 'tr': 4}), ligne('2026-11-01', {'dc': 5, 'dm': 4})];
final hier = [ligne('2026-11-04', {'dc': 4, 'dh': 4})];
List<ExGen> construire(List<String> m, int d, int obj, double Function() rnd) => construireCases(m, d, obj, sel, cat, rnd: rnd);

void main() {
  group('volume', () {
    test("4 exercices de biceps : retirer le dernier curl d'isolation", () {
      final l = seance([e('curlb'), e('cu'), e('pup'), e('mart'), e('tri'), e('dipt')]);
      final a = trouve(avis(l), 'trop-bic');
      expect(a.action, const ActionAvis('retirer', id: 'mart'));
      appliquerAvis(l, a.action!, cat);
      expect(l.ex.map((x) => x.id), isNot(contains('mart')));
      expect(ids(avis(l)), isNot(contains('trop-bic')));
    });
    test("un muscle prévu dont on a retiré les exercices : on propose d'en remettre un", () {
      final a = trouve(avis(seance([e('dc'), e('dh'), e('ecart')], m: ['pec', 'bic'])), 'oubli-bic');
      expect(a.action?.t, 'ajouter');
      expect(pat(a.action), 'fc');
    });
    test('séance trop longue, sans bouton', () {
      final l = seance([for (final id in ['dc', 'dh', 'rw', 'rh', 'sq', 'rm', 'dm', 'cu', 'tri']) e(id, 4)]);
      expect(trouve(avis(l, h: semaine), 'long').action, isNull);
    });
    test('séance trop légère : passer à 3 séries', () {
      final l = seance([e('dc', 1), e('rw', 1), e('sq', 2)]);
      appliquerAvis(l, trouve(avis(l), 'court').action!, cat);
      expect(l.ex.every((x) => x.s == 3), isTrue);
    });
  });

  group('équilibre', () {
    test('haut du corps sans lombaires ni gainage : ajouter une extension lombaire disponible', () {
      final l = seance([e('dc'), e('tr'), e('dm'), e('rh'), e('cu')]);
      final a = trouve(avis(l, h: semaine), 'gainage');
      expect(a.action?.t, 'ajouter');
      expect(pat(a.action), 'lo');
      appliquerAvis(l, a.action!, cat);
      expect(l.ex.last.id, a.action!.id);
      expect(ids(avis(l, h: semaine)), isNot(contains('gainage')));
    });
    test('9 séries de pecs, pas de dos de la semaine : ajouter un exercice de dos', () {
      final l = seance([e('dc'), e('dh'), e('ecart'), e('tri')]);
      expect(['th', 'tv'], contains(pat(trouve(avis(l), 'tirage').action)));
      expect(ids(avis(l, h: semaine)), isNot(contains('tirage')));
    });
    test('quadriceps sans ischios', () {
      expect(pat(trouve(avis(seance([e('sq', 4), e('pr'), e('lext')])), 'ischios').action), 'fh');
    });
    test("que de l'isolation : ajouter un polyarticulaire, placé en tête", () {
      final l = seance([e('ecart'), e('pecdk'), e('tri')]);
      appliquerAvis(l, trouve(avis(l), 'poly').action!, cat);
      expect(estPoly(l.ex.first.id, cat), isTrue);
    });
    test("sans matériel adapté, le conseil n'a pas de bouton", () {
      final l = seance([e('dc'), e('tr'), e('dm'), e('rh'), e('cu')]);
      expect(trouve(avis(l, h: semaine, s: const []), 'gainage').action, isNull);
    });
  });

  group('ordre', () {
    test('écarté avant développé couché : mettre le développé en premier', () {
      final l = seance([e('ecart'), e('dc'), e('rw'), e('tri')]);
      appliquerAvis(l, trouve(avis(l, h: semaine), 'ordre-dc').action!, cat);
      expect(l.ex.map((x) => x.id), ['dc', 'ecart', 'rw', 'tri']);
    });
    test('gainage avant le squat : à la fin', () {
      final l = seance([e('crp'), e('sq'), e('rm'), e('pr')]);
      appliquerAvis(l, trouve(avis(l), 'gainage-fin').action!, cat);
      expect(l.ex.last.id, 'crp');
    });
  });

  group('réglages et corps', () {
    test('objectif force : développé couché à 5 répétitions et 3 min', () {
      final l = seance([e('dc'), e('rw'), e('sq', 3, 5, '3 min')], obj: 1);
      appliquerAvis(l, trouve(avis(l), 'reglages').action!, cat);
      expect([l.ex[0].r, l.ex[0].p], [5, '3 min']);
    });
    test('6 séries sur un exercice : garder 4', () {
      final l = seance([e('dc', 6), e('rw'), e('tri')]);
      appliquerAvis(l, trouve(avis(l), 'series').action!, cat);
      expect(l.ex[0].s, 4);
    });
    test('pecs travaillés hier : ils récupèrent encore', () {
      expect(avis(seance([e('dc'), e('dh'), e('rw')]), h: hier).first.id, 'recup');
    });
    test("moins de 3 exercices de musculation : pas d'avis", () {
      expect(avis(seance([e('cu'), e('mart')])), isEmpty);
    });
  });

  group('cohérence avec les séances proposées par Oxa', () {
    test('une séance générée ne déclenche ni volume ni ordre ni réglages', () {
      const combos = [
        ['pec', 'tri'], ['dos', 'bic'], ['qua', 'isc', 'mol'], ['epa', 'abd'], ['bic', 'tri'], ['pec', 'dos', 'epa', 'qua', 'isc', 'abd'],
      ];
      for (final m in combos) {
        for (final d in [30, 45, 60]) {
          for (var obj = 0; obj < 4; obj++) {
            for (var k = 0; k < 8; k++) {
              var x = 0.37 * (k + 1);
              double rnd() => x = ((x * 9301 + 49297) % 233280) / 233280;
              final l = seance(construire(m, d, obj, rnd), obj: obj, m: m);
              expect(ids(avis(l, h: semaine).where((a) => a.f != 'equilibre').toList()), isEmpty, reason: '$m $d min, objectif $obj');
            }
          }
        }
      }
    });
    test('candidat : disponible avec le matériel et pas déjà pris', () {
      final id = candidat(['th'], ['m2'], {'rh'}, cat)!;
      expect(cat[id]!.pat, 'th');
      expect(id, isNot('rh'));
    });
  });

  group('suggestion au choix des muscles', () {
    test('pecs + dos sans lombaires ni abdos → + lombaires', () {
      final s = avisMuscles(['pec', 'dos', 'epa', 'bic', 'tri'], auj: auj, cat: cat);
      expect([s[0].id, s[0].ajouter], ['gainage', ['lom']]);
      expect(avisMuscles(['pec', 'dos', 'abd'], auj: auj, cat: cat).any((x) => x.id == 'gainage'), isFalse);
    });
    test('quadriceps seuls → + fessiers et ischios ; ischios seuls → + quadriceps', () {
      expect(avisMuscles(['qua'], auj: auj, cat: cat)[0].ajouter, ['isc']);
      expect(avisMuscles(['isc'], auj: auj, cat: cat)[0].ajouter, ['qua']);
      expect(avisMuscles(['qua', 'isc', 'mol'], auj: auj, cat: cat), isEmpty);
    });
    test('poussée sans dos : suggérée sans dos dans la semaine, pas avec', () {
      expect(avisMuscles(['pec', 'tri'], auj: auj, cat: cat).any((x) => x.id == 'tirage'), isTrue);
      expect(avisMuscles(['pec', 'tri'], h: semaine, auj: auj, cat: cat).any((x) => x.id == 'tirage'), isFalse);
    });
    test("pecs travaillés hier : avertissement de récupération, sans bouton d'ajout", () {
      final s = avisMuscles(['pec', 'tri'], h: hier, auj: auj, cat: cat)[0];
      expect([s.id, s.alerte, s.ajouter], ['recup', true, null]);
    });
    test('« Non merci » au choix des muscles : la séance ne repropose pas le gainage', () {
      final ex = construire(['pec', 'dos', 'epa', 'bic', 'tri'], 60, 0, () => 0.3);
      expect(ids(avis(seance(ex, obj: 0), h: semaine)), contains('gainage'));
      expect(ids(avis(seance(ex, obj: 0, ignores: ['gainage']), h: semaine)), isNot(contains('gainage')));
    });
  });

  test("pecs travaillés hier (déclarés) : pas de « + Pectoraux », alerte si on les coche", () {
    final efforts = effortsDeclares({'d': '2026-11-04', 'm': ['pec', 'tri']});
    expect(avisMuscles(['dos', 'bic'], auj: auj, efforts: efforts, cat: cat).any((x) => x.id == 'poussee'), isFalse);
    expect(avisMuscles(['dos', 'bic'], auj: auj, cat: cat).any((x) => x.id == 'poussee'), isTrue);
    final s = avisMuscles(['pec'], auj: auj, efforts: efforts, cat: cat)[0];
    expect([s.id, s.alerte], ['recup', true]);
  });

  test("pas de conseil d'équilibre (ajouter un autre muscle) sur une séance qu'Oxa vient de construire", () {
    for (final m in [
      ['pec', 'tri', 'epa'], ['dos', 'bic'], ['qua', 'isc', 'mol'], ['pec', 'dos', 'epa', 'qua', 'isc', 'abd'],
    ]) {
      for (var k = 0; k < 10; k++) {
        final l = seance(construireCases(m, 45, 0, sel, cat, rnd: hasardDe('o$k')), obj: 0, m: m);
        expect(ids(avis(l, h: semaine).where((a) => a.f == 'equilibre').toList()), isEmpty, reason: m.join());
      }
    }
  });

  group('bilan de la semaine', () {
    LigneHist l(String d, Map<String, int> ex) =>
        LigneHist(d: d, s: 'L|0', nom: 'Test', ex: {for (final x in ex.entries) x.key: [60, 600, 60, 10, x.value]});
    final h = [l('2026-10-27', {'dc': 9}), l('2026-10-30', {'tr': 6, 'sq': 4}), l('2026-11-03', {'dc': 3})];
    test('la semaine précédente seulement, séances, objectif, muscles', () {
      final b = bilanSemaine(h, {'objHebdo': 2, 'regularite': 2}, '2026-11-03', cat)!;
      expect([b.lundi, b.dimanche], ['2026-10-26', '2026-11-01']);
      expect(b.seances, 2);
      expect(b.tenu, isTrue);
      expect(b.cible, 12);
      expect(b.plusTravaille?.k, 'pec');
      expect(b.aTravailler, isNotNull);
      expect(b.protJours, isNull);
    });
    test('semaine vide : pas de bilan ; protéines comptées si notées', () {
      expect(bilanSemaine(h, {}, '2026-11-20', cat), isNull);
      final b = bilanSemaine(h, {'prot': {'2026-10-28': 150, '2026-10-29': 80}}, '2026-11-03', cat, 140)!;
      expect(b.protJours, 1);
    });
    test('visible le lundi et le mardi', () {
      expect([jourDuBilan('2026-11-02'), jourDuBilan('2026-11-03'), jourDuBilan('2026-11-04')], [true, true, false]);
    });
    test('objectif de protéines : 2 g/kg pour prendre du muscle, 120 g sans poids', () {
      expect(objectifProteines({}), 120);
      expect(objectifProteines({'objectif': 0, 'profil': {'Poids': 70}}), 140);
      expect(objectifProteines({'protObj': 150}), 150);
    });
  });
}
