// Défis entre amis (lib/logique/defis.dart) et badges (lib/logique/badges.dart) : mêmes cas de test que
// web/tests/defis.test.ts et la partie badges de web/tests/motivation.test.ts, puis l'affichage dans Progrès
// (ecrans/defis_badges.dart), en lecture seule.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/defis_badges.dart';
import 'package:oxa/logique/badges.dart';
import 'package:oxa/logique/defis.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'catalogue.dart';

int ts(String d) => DateTime.parse('${d}T09:00:00').millisecondsSinceEpoch;
final E = Etat.depuis({
  'A': {},
  'HIST': [
    {'d': '2026-09-30', 's': 'L|0', 'nom': '', 'vol': 9000, 'ser': 9, 'ex': {}},
    {'d': '2026-10-02', 's': 'L|0', 'nom': '', 'vol': 4000, 'ser': 9, 'ex': {}},
    {'d': '2026-10-05', 's': 'L|1', 'nom': '', 'vol': 2500, 'ser': 6, 'ex': {}},
  ],
  'CARDIO': [
    {'nom': '', 'f': 'tabata', 'm': 'ram', 'min': 20, 'effort': 8, 'ts': ts('2026-10-03')},
    {'nom': '', 'f': 'tabata', 'm': 'ram', 'min': 12, 'effort': 8, 'ts': ts('2026-10-05'), 'ref': '1|b'},
  ],
});

Map<String, dynamic> L(String d, [Map<String, List<num>> ex = const {}, num vol = 0]) => {'d': d, 's': 'L|0', 'nom': '', 'vol': vol, 'ser': 1, 'ex': ex};

class CompteLocal extends Compte {
  CompteLocal(Map<String, dynamic> doc)
      : super(SupabaseClient('https://exemple.supabase.co', 'sb_publishable_test', authOptions: const AuthClientOptions(autoRefreshToken: false))) {
    catalogue = cat;
    etat = Etat.depuis(doc);
  }
}

void main() {
  group('défis', () {
    const debut = '2026-10-01', fin = '2026-10-07';
    test('score selon le type, sur la période seulement', () {
      expect(scoreDe(E, TypeDefi.seances, debut, fin), 3); // 2 muscu + 1 cardio seul (le bloc combiné ne compte pas en plus)
      expect(scoreDe(E, TypeDefi.tonnage, debut, fin), 6500);
      expect(scoreDe(E, TypeDefi.cardio, debut, fin), 32);
    });
    test('dates', () {
      expect(finDe('2026-10-04', 1), '2026-10-10');
      expect(joursRestants('2026-10-10', '2026-10-04'), 7);
      expect(joursRestants('2026-10-10', '2026-10-12'), 0);
      expect(termine('2026-10-10', '2026-10-11'), isTrue);
    });
    test('codes', () {
      expect(nouveauCode(), matches(RegExp(r'^[A-HJ-NP-Z2-9]{5}$')));
      expect(codePropre(' ab-c2 3 '), 'ABC23');
    });
    test('lu tel que le serveur le renvoie ; valeurs affichées', () {
      final d = Defi.depuis({
        'code': 'ABCDE', 'nom': '<b>Octobre</b>', 'type': 'tonnage', 'cible': 20000, 'debut': debut, 'fin': fin,
        'participants': [{'pseudo': 'Sam', 'score': 21000, 'moi': false}, {'pseudo': 'Walid', 'score': 800, 'moi': true}],
      })!;
      expect(d.nom, 'Octobre');
      expect(d.participants.last.moi, isTrue);
      expect(valeurDefi(TypeDefi.tonnage, 21000), '21 t');
      expect(valeurDefi(TypeDefi.tonnage, 6500), '6,5 t');
      expect(valeurDefi(TypeDefi.tonnage, 800), '800 kg');
      expect(valeurDefi(TypeDefi.seances, 1), '1 séance');
      expect(valeurDefi(TypeDefi.cardio, 32), '32 min');
      expect(Defi.depuis({'type': 'inconnu'}), isNull);
    });
  });

  group('défis suivis', () {
    test('suivre (20 au plus), ne plus suivre, réussite notée une fois', () {
      var doc = <String, dynamic>{'A': {'defis': [for (var i = 0; i < 20; i++) 'C$i']}};
      doc = suivreDefi(doc, 'NEUF1');
      expect(codesSuivis(doc['A'] as Map<String, dynamic>), hasLength(20));
      expect(codesSuivis(doc['A'] as Map<String, dynamic>).last, 'NEUF1');
      expect(codesSuivis(suivreDefi(doc, 'NEUF1')['A'] as Map<String, dynamic>), hasLength(20));
      expect(codesSuivis(oublierDefi(doc, 'NEUF1')['A'] as Map<String, dynamic>), isNot(contains('NEUF1')));
      final d = Defi('ABCDE', 'Oct', TypeDefi.seances, 4, '2026-10-01', '2026-10-28', const [Participant('Moi', 5, true)]);
      final ok = noterReussite({'A': {}}, d, '2026-10-10')!;
      expect((ok['A'] as Map)['defisOk'], {'ABCDE': '2026-10-10'});
      expect(noterReussite(ok, d, '2026-10-11'), isNull);
    });
    test('mon score : envoyé s\'il a changé, pendant le défi (et le lendemain de la fin)', () {
      final d = Defi('ABCDE', 'Oct', TypeDefi.seances, 8, '2026-10-01', '2026-10-07', const [Participant('Sam', 5, false), Participant('Moi', 3, true)]);
      expect(scoreAEnvoyer(d, 3, '2026-10-05'), isFalse);
      expect(scoreAEnvoyer(d, 6, '2026-10-08'), isTrue);
      expect(scoreAEnvoyer(d, 6, '2026-10-09'), isFalse);
      expect(avecMonScore(d, 6).participants.first.pseudo, 'Moi');
    });
    test('création : objectifs et nom proposés', () {
      expect(typesDefi[TypeDefi.seances]!.cibles[2], 12);
      expect(exempleDefi(TypeDefi.seances, 12, 4), '12 séances en 4 semaines');
      expect(exempleDefi(TypeDefi.km, 50, 1), '50 km courus en 1 semaine');
    });
  });

  group('badges', () {
    test('première séance, 100 kg au couché, poids du corps ; plus de badge en tonnes', () {
      final s = stats(
          Etat.depuis({
            'A': {'poids': [['2026-09-01', 80]]},
            'HIST': [L('2026-09-01', {'dc': [110, 2000, 100, 3, 3]}, 12000)],
          }),
          '2026-10-07',
          cat);
      final ids = badges.where((b) => b.valeur(s) >= b.cible).map((b) => b.id).toList();
      expect(ids, containsAll(['s1', 'dc100', 'pdc']));
      expect(badges.any((b) => RegExp(r'^t\d').hasMatch(b.id)), isFalse);
      expect(ids, isNot(contains('sq100')));
      expect(nouveaux(s, {'s1': '2026-09-01'}).map((b) => b.id), isNot(contains('s1')));
    });
    test('identifiants uniques', () {
      expect(badges.map((b) => b.id).toSet().length, badges.length);
    });
    test('cardio, séance combinée et course', () {
      final s = stats(E, '2026-10-07', cat);
      expect((s.cardio, s.combinees, s.tabata, s.seances), (1, 1, 2, 4));
      final c = stats(Etat.depuis({'SORTIES': [{'d': '2026-10-01', 'km': 12, 'sec': 3600, 'course': true}]}), '2026-10-07', cat);
      expect((c.sorties, c.courses, c.km, c.heuresCardio), (1, 1, 12, 1));
    });
  });

  testWidgets('dans Progrès : les défis suivis (classement en feuille) et les badges', (t) async {
    t.view.physicalSize = const Size(390 * 3, 1800 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final c = CompteLocal({
      'A': {'defis': ['ABCDE'], 'badges': {'s1': '2026-09-30'}},
      'HIST': [L('2026-09-30')],
    });
    Future<Defi?> lire(String code) async => Defi.depuis({
          'code': code, 'nom': 'Octobre', 'type': 'seances', 'cible': 8, 'debut': '2026-10-01', 'fin': '2026-10-28',
          'participants': [{'pseudo': 'Sam', 'score': 5, 'moi': false}, {'pseudo': 'Walid', 'score': 3, 'moi': true}],
        });
    await t.pumpWidget(MaterialApp(
      theme: themeOxa(Brightness.light),
      home: Scaffold(
        body: ListView(children: [
          SectionDefis(compte: c, e: c.etat!, auj: '2026-10-07', lire: lire),
          GrilleBadges(compte: c, e: c.etat!, auj: '2026-10-07'),
        ]),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.text('Octobre'), findsOneWidget);
    expect(find.text('Rejoindre'), findsOneWidget);
    expect(find.text('Créer un défi'), findsOneWidget);
    expect(find.text('22 jours'), findsOneWidget);
    expect(find.text('2e sur 2'), findsOneWidget);
    await t.tap(find.text('Octobre'));
    await t.pumpAndSettle();
    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('Objectif : 8 séances · code ABCDE'), findsOneWidget);
    expect(find.text('Inviter des amis'), findsOneWidget);
    expect(find.text('Quitter ce défi'), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    expect(find.text('BADGES · 1 SUR ${badges.length}'), findsOneWidget);
    await t.tap(find.text('Premier pas'));
    await t.pumpAndSettle();
    expect(find.text('Obtenu le 30 septembre 2026'), findsOneWidget);
  });
}
