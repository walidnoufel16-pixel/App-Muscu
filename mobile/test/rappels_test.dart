// Les rappels du téléphone : mêmes cas que web/tests/rappels.test.ts (logique du serveur), puis ce qui est posé
// d'avance (jours sans séance à 18 h, séances programmées la veille ou le jour même).
import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/mode.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/rappels.dart';

String j(int n) => decaler('2026-11-20', -n);
const auj = '2026-11-20';

void main() {
  test('seuil : 4 jours pour un rythme serré, écart habituel + 2 pour un rythme espacé', () {
    expect(seuil([j(20), j(18), j(16), j(14)], auj), 4);
    expect(seuil([j(24), j(19), j(14), j(9)], auj), 7);
    expect(seuil([j(3)], auj), 4);
  });

  test('niveaux à 4, 8 et 15 jours, rien avant', () {
    final base = [j(30), j(28), j(26)];
    expect(niveauDu([...base, j(3)], auj).niveau, 0);
    expect(niveauDu([...base, j(4)], auj).niveau, 1);
    expect(niveauDu([...base, j(8)], auj).niveau, 2);
    expect(niveauDu([...base, j(15)], auj).niveau, 3);
    expect(niveauDu([], auj).niveau, 0);
  });

  test('propose la séance libre la moins récente ; le cardio et la course comptent', () {
    final e = Etat.depuis({
      'HIST': [{'d': j(10), 's': 'L|0'}, {'d': j(5), 's': 'L|1'}],
      'SEANCES': [{'nom': 'Haut du corps', 'ex': [{'id': 'dc'}]}, {'nom': 'Jambes', 'ex': [{'id': 'sq'}]}],
      'CARDIO': [{'ts': DateTime(2026, 11, 19, 8).millisecondsSinceEpoch}],
      'SORTIES': [{'d': j(2)}],
    });
    expect(seanceAProposer(e), (i: 0, nom: 'Haut du corps'));
    expect(joursActifs(e).last, j(1));
    expect(texteRappel(1, 5, seanceAProposer(e)).corps, "Ta séance Haut du corps t'attend.");
  });

  test('posés d\'avance : à 18 h, au seuil, + 4 et + 11 jours ; rien si une séance est programmée', () {
    final e = Etat.depuis({'HIST': [{'d': '2026-11-20', 's': 'L|0'}], 'SEANCES': [{'nom': 'Push', 'ex': [{'id': 'dc'}]}]});
    final l = rappelsAPlanifier(e, DateTime(2026, 11, 20, 19));
    expect(l.map((r) => r.quand), [DateTime(2026, 11, 24, 18), DateTime(2026, 11, 28, 18), DateTime(2026, 12, 5, 18)]);
    expect(l.first.titre, '4 jours de repos, tes muscles sont prêts');
    final prevue = Etat.depuis({
      'HIST': [{'d': '2026-11-20', 's': 'L|0'}],
      'AGENDA': [{'id': 'a', 'd': '2026-11-25', 'nom': 'Push', 'quoi': {'t': 'libre', 'i': 0}}],
    });
    expect(rappelsAPlanifier(prevue, DateTime(2026, 11, 20, 19)).map((r) => r.cle), isNot(contains('repos-1')));
  });

  test('agenda : la veille ou le jour même à l\'heure choisie ; rien de passé ni de déjà fait', () {
    final e = Etat.depuis({
      'AGENDA': [
        {'id': 'a', 'd': '2026-11-22', 'nom': 'Push', 'quoi': {'t': 'libre', 'i': 0}, 'rappel': {'veille': true, 'h': 20}},
        {'id': 'b', 'd': '2026-11-20', 'nom': 'Jambes', 'quoi': {'t': 'libre', 'i': 1}, 'rappel': {'veille': false, 'h': 21}},
        {'id': 'c', 'd': '2026-11-20', 'nom': 'Dos', 'quoi': {'t': 'libre', 'i': 2}, 'rappel': {'veille': true, 'h': 20}},
      ],
    });
    final l = rappelsAPlanifier(e, DateTime(2026, 11, 20, 10));
    expect(l.map((r) => '${r.titre} ${r.quand}'), ['Aujourd\'hui : Jambes ${DateTime(2026, 11, 20, 21)}', 'Demain : Push ${DateTime(2026, 11, 21, 20)}']);
    final fait = Etat.depuis({...{'AGENDA': [(e.agenda[1])]}, 'HIST': [{'d': '2026-11-20', 's': 'L|1'}]});
    expect(rappelsAPlanifier(fait, DateTime(2026, 11, 20, 10)).where((r) => r.cle.startsWith('agenda')), isEmpty);
  });
}
