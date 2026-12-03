// Partager une séance par un code et en importer une : mêmes règles que partager, partagerCardio et importer
// de web/lib/store.ts (12 éléments au plus, bornes, « (reçue) »).
import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/cardio.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/partage.dart';

import 'catalogue.dart';

void main() {
  test('une séance voyage sans ses charges ; ses blocs cardio la suivent s\'il reste de la place', () {
    final s = SeanceLibre.depuis({
      'nom': 'Push',
      'ex': [{'id': 'dc', 's': 4, 'r': 8, 'p': '2 min', 'v': 80}],
      'blocs': [{'id': 'b1', 'apres': 1, 'f': 'tabata', 'm': 'ram', 'n': 1}],
    });
    final e = encoderSeance(s);
    expect(e.ex.first, {'id': 'dc', 's': 4, 'r': 8, 'p': '2 min'});
    expect(e.ex.last['id'], 'bloccardio');
    expect(e.blocsLaisses, isFalse);
    final long = SeanceLibre.depuis({
      'nom': 'Long',
      'ex': [for (var i = 0; i < 12; i++) {'id': 'dc', 's': 3, 'r': 8, 'p': '90 s'}],
      'blocs': [{'id': 'b1', 'apres': 1, 'f': 'tabata', 'm': 'ram', 'n': 1}],
    });
    expect(encoderSeance(long).ex, hasLength(12));
    expect(encoderSeance(long).blocsLaisses, isTrue);
  });

  test('importer une séance : exercices connus, bornés, « (reçue) », blocs à leur place', () {
    final r = importerSeance(
      {'SEANCES': [], 'A': {}},
      '<b>Push</b>',
      [
        {'id': 'dc', 's': 40, 'r': 0, 'p': '<script>'},
        {'id': 'inconnu', 's': 3, 'r': 8, 'p': '90 s'},
        {'id': 'bloccardio', 's': 1, 'r': 0, 'p': '1,5'},
      ],
      cat,
    ) as Import;
    expect(r.nom, 'bPush/b');
    expect(r.cardio, isFalse);
    final s = (r.doc['SEANCES'] as List).single as Map;
    expect(s['nom'], 'bPush/b (reçue)');
    expect(s['ex'], [{'id': 'dc', 's': 10, 'r': 1, 'p': 'script'}]);
    expect(((s['blocs'] as List).single as Map)['apres'], 1);
    expect(importerSeance({}, 'Vide', [{'id': 'inconnu'}], cat), 'Cette séance ne contient aucun exercice reconnu.');
  });

  test('importer une séance cardio : dans SEANCES_CARDIO', () {
    final c = SeanceCardio('Tabata', FormatCardio.values.first, Machine.values.first, 1, reglagesDe(FormatCardio.values.first, 1));
    final r = importerSeance({'SEANCES_CARDIO': []}, 'Tabata', encoderCardio(c), cat) as Import;
    expect(r.cardio, isTrue);
    expect(((r.doc['SEANCES_CARDIO'] as List).single as Map)['nom'], 'Tabata (reçue)');
  });

  test('le code est noté sur la séance ; un code saisi est nettoyé', () {
    final d = noterCode({'SEANCES': [{'nom': 'A', 'ex': []}]}, 0, 'AB2CD');
    expect(SeanceLibre.depuis(((d['SEANCES'] as List).first as Map).cast<String, dynamic>()).code, 'AB2CD');
    expect(noterCode({'SEANCES_CARDIO': [{'nom': 'C'}]}, 0, 'XY3ZW', cardio: true)['SEANCES_CARDIO'], [{'nom': 'C', 'code': 'XY3ZW'}]);
    expect(codeSaisi(' ab-2c d '), 'AB2CD');
  });
}
