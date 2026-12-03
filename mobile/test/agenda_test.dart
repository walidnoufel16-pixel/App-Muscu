// L'agenda (lib/logique/agenda.dart) : les cas de test de web/tests/agenda.test.ts que l'appli reprend (grille,
// modifier l'agenda, rappels, séance programmée), puis la vue Mois à l'écran (ecrans/agenda.dart).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/agenda.dart';
import 'package:oxa/logique/agenda.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const auj = '2026-11-05'; // jeudi
Map<String, dynamic> pecs(String d, [Map<String, dynamic> x = const {}]) => {
      'id': 'p$d',
      'd': d,
      'nom': 'Pecs et triceps',
      'quoi': {'t': 'libre', 'i': 0},
      ...x,
    };
Map<String, dynamic> ligne(String d, [String nom = 'Pecs et triceps']) => {'d': d, 's': 'L|0', 'nom': nom, 'vol': 1000, 'ser': 9, 'ex': {}};
Etat etatDe(List<Map<String, dynamic>> h, List<Map<String, dynamic>> a) => Etat.depuis({'HIST': h, 'AGENDA': a});

class CompteLocal extends Compte {
  CompteLocal(this.doc) : super(SupabaseClient('https://exemple.supabase.co', 'sb_publishable_test', authOptions: const AuthClientOptions(autoRefreshToken: false))) {
    etat = Etat.depuis(doc);
  }
  Map<String, dynamic> doc;
  @override
  Future<String?> changer(Object Function(Map<String, dynamic> doc) changer, {String echec = ''}) async {
    final r = changer(doc);
    if (r is String) return r;
    doc = r as Map<String, dynamic>;
    etat = Etat.depuis(doc);
    notifyListeners();
    return null;
  }
}

void main() {
  group('grille', () {
    test('commence le lundi de la semaine, sur 14 jours', () {
      expect(debutGrille(auj), '2026-11-02');
      final J = joursAgenda(etatDe([], []), debutGrille(auj), auj);
      expect(J, hasLength(14));
      expect(J[13].d, '2026-11-15');
    });
    test('nom court pour la case', () {
      expect(nomCourt('Pecs et triceps'), 'Pecs');
      expect(nomCourt('Pectoraux · Dos'), 'Pectoraux');
      expect(nomCourt("Recommandation d'Oxa"), 'Recommanda…');
    });
    test('les autres activités du jour', () {
      final e = Etat.depuis({'ACTIVITES': [{'id': 'a', 'd': '2026-11-03', 'sp': 'foot', 'min': 90, 'int': 1, 'm': ['qua']}]});
      final J = joursAgenda(e, '2026-11-02', auj, 3);
      expect(J.map((j) => j.act.length), [0, 1, 0]);
    });
  });

  group("modifier l'agenda", () {
    test('déplacer : un prévu simple change de jour ; une répétition ne bouge que ce jour-là', () {
      final A = [pecs('2026-11-06'), pecs('2026-11-03', {'id': 'h', 'hebdo': true})];
      deplacer(A, 'p2026-11-06', '2026-11-06', '2026-11-07');
      expect(A[0]['d'], '2026-11-07');
      deplacer(A, 'h', '2026-11-10', '2026-11-11');
      expect(A[1]['sauf'], ['2026-11-10']);
      expect(A[2], containsPair('d', '2026-11-11'));
      expect(A[2], containsPair('nom', 'Pecs et triceps'));
      expect(A[2].containsKey('hebdo'), isFalse);
    });
    test('retirer : ce jour seulement, ou toute la répétition', () {
      final A = [pecs('2026-11-03', {'id': 'h', 'hebdo': true})];
      retirer(A, 'h', '2026-11-10');
      expect(A[0]['sauf'], ['2026-11-10']);
      retirer(A, 'h', 'tout');
      expect(A, isEmpty);
    });
    test('variante pour un jour d\'une répétition : la répétition garde la séance, ce jour-là prend la variante', () {
      final A = [
        pecs('2026-11-03', {'id': 'h', 'hebdo': true, 'rappel': {'veille': true, 'h': 20}}),
      ];
      remplacerLe(A, 'h', '2026-11-10', {'t': 'libre', 'i': 3}, 'Pecs et triceps (variante)');
      expect(A[0]['sauf'], ['2026-11-10']);
      expect(A[1], {
        'd': '2026-11-10',
        'nom': 'Pecs et triceps (variante)',
        'quoi': {'t': 'libre', 'i': 3},
        'rappel': {'veille': true, 'h': 20},
        'id': A[1]['id'],
      });
    });
    test('refaire une séance faite = la programmer un autre jour', () {
      final A = <Map<String, dynamic>>[];
      final p = programmer(A, {'d': '2026-11-09', 'nom': 'Pecs et triceps', 'quoi': {'t': 'libre', 'i': 0}});
      expect(p['id'], isNotEmpty);
      expect(joursAgenda(etatDe([ligne('2026-11-02')], A), '2026-11-02', auj)[7].prevus, hasLength(1));
    });
  });

  group("rappels d'agenda", () {
    final A = [
      pecs('2026-11-06', {'rappel': {'veille': true, 'h': 20}}),
      pecs('2026-11-05', {'id': 'j', 'nom': 'Jambes', 'rappel': {'veille': false, 'h': 7}}),
    ];
    test('la veille à 20 h pour le lendemain, le jour même à 7 h', () {
      expect(rappelsDus(etatDe([], A), auj, 20).map((x) => x.p.nom), ['Pecs et triceps']);
      expect(rappelsDus(etatDe([], A), auj, 7).map((x) => x.p.nom), ['Jambes']);
      expect(rappelsDus(etatDe([], A), auj, 19), isEmpty);
    });
    test('le jour même : rien si la séance est déjà faite', () {
      expect(rappelsDus(etatDe([ligne(auj, 'Jambes')], A), auj, 7), isEmpty);
    });
  });

  group('séance programmée depuis l\'appli', () {
    test('un jour à venir : le rappel habituel', () {
      final r = programmerNouvelle({'A': {'rappelAgenda': {'veille': false, 'h': 7}}, 'SEANCES': [{'nom': 'Dos', 'ex': []}]}, '2026-11-06', 0, auj);
      expect(r.doc['AGENDA'], hasLength(1));
      expect(r.p, containsPair('rappel', {'veille': false, 'h': 7}));
      expect(r.p, containsPair('quoi', {'t': 'libre', 'i': 0}));
      expect(r.p['nom'], 'Dos');
      final r2 = programmerNouvelle({'A': {}, 'SEANCES': [{'nom': 'Jambes', 'ex': []}]}, '2026-11-06', 0, auj);
      expect(r2.p['rappel'], {'veille': true, 'h': 20});
    });
    test("aujourd'hui : sans rappel (il serait déjà passé) ; les prévus du site restent", () {
      final r = programmerNouvelle({'A': {}, 'SEANCES': [{'nom': 'Dos', 'ex': []}], 'AGENDA': [pecs('2026-11-10', {'plan': true, 'x': 1})]}, auj, 0, auj);
      expect(r.p.containsKey('rappel'), isFalse);
      expect((r.doc['AGENDA'] as List).first, pecs('2026-11-10', {'plan': true, 'x': 1}));
    });
  });

  testWidgets('vue Mois : points sous les jours, le jour touché, programmer une séance', (t) async {
    t.view.physicalSize = const Size(390 * 3, 1400 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final c = CompteLocal({
      'A': {},
      'SEANCES': [
        {'nom': 'Haut du corps', 'ex': [{'id': 'dc', 's': 3, 'r': 8, 'p': '2 min'}]},
        {'nom': 'Oxa', 'ex': [{'id': 'dc', 's': 3, 'r': 8, 'p': '2 min'}], 'auto': true},
      ],
      'HIST': [ligne('2026-11-03', 'Haut du corps')],
      'AGENDA': [pecs('2026-11-10')],
      'CARDIO': [],
    });
    await t.pumpWidget(MaterialApp(theme: themeOxa(Brightness.light), home: EcranAgenda(compte: c, aujourdhui: auj)));
    await t.pumpAndSettle();
    expect(find.text('Novembre 2026'), findsWidgets);
    expect(find.text("JEUDI 5 NOVEMBRE · AUJOURD'HUI"), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('jour-2026-11-03')));
    await t.pumpAndSettle();
    expect(find.text('Haut du corps'), findsOneWidget);
    expect(find.text('Faite'), findsOneWidget);
    expect(find.text('Programmer une séance ce jour-là'), findsNothing); // jour passé
    await t.tap(find.byKey(const ValueKey('jour-2026-11-07')));
    await t.pumpAndSettle();
    await t.tap(find.text('Programmer une séance ce jour-là'));
    await t.pumpAndSettle();
    expect(find.text('Oxa'), findsNothing); // une séance d'Oxa pas gardée n'est pas dans Mes séances
    await t.tap(find.text('Haut du corps'));
    await t.pumpAndSettle();
    final p = (c.doc['AGENDA'] as List).last as Map;
    expect(p['d'], '2026-11-07');
    expect(p['quoi'], {'t': 'libre', 'i': 0});
    expect(p['rappel'], {'veille': true, 'h': 20});
    expect(find.text('Prévue'), findsOneWidget);
    await t.tap(find.byTooltip('Mois suivant'));
    await t.pumpAndSettle();
    expect(find.text('Décembre 2026'), findsWidgets);
  });

  testWidgets('vue Semaine : deux semaines en cases, le nom court des séances, deux semaines plus tard', (t) async {
    t.view.physicalSize = const Size(390 * 3, 1400 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final c = CompteLocal({
      'A': {},
      'SEANCES': [{'nom': 'Haut du corps', 'ex': [{'id': 'dc', 's': 3, 'r': 8, 'p': '2 min'}]}],
      'HIST': [ligne('2026-11-03', 'Haut du corps')],
      'AGENDA': [pecs('2026-11-10')],
    });
    await t.pumpWidget(MaterialApp(theme: themeOxa(Brightness.light), home: EcranAgenda(compte: c, aujourdhui: auj)));
    await t.pumpAndSettle();
    await t.tap(find.text('Semaine'));
    await t.pumpAndSettle();
    expect(find.text('Deux semaines'), findsOneWidget);
    expect(find.text('Cette semaine et la suivante'), findsOneWidget);
    expect(find.byKey(const ValueKey('case-2026-11-02')), findsOneWidget);
    expect(find.byKey(const ValueKey('case-2026-11-15')), findsOneWidget);
    expect(find.text('Haut du co…'), findsOneWidget); // fait le 3
    expect(find.text('Pecs'), findsOneWidget); // prévu le 10
    await t.tap(find.byKey(const ValueKey('case-2026-11-10')));
    await t.pumpAndSettle();
    expect(find.text('Prévue'), findsOneWidget);
    await t.tap(find.byTooltip('Deux semaines plus tard'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('case-2026-11-16')), findsOneWidget);
    expect(find.text('Cette semaine et la suivante'), findsNothing);
  });
}
