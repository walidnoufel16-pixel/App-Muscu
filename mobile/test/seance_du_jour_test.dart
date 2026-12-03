// La séance du jour du mode Guidé (ecrans/seance_du_jour.dart) et son aperçu (ecrans/apercu_seance.dart), à
// l'écran, avec le vrai catalogue : la proposition, « Voir la séance », « Commencer » (rangée comme le site puis
// ouverte dans l'écran de séance), le repos (cardio doux en cardio guidé, « Programmer demain »), « Ignorer aujourd'hui », la
// séance déjà faite. Les écritures sont faites sur un document local (comme le serveur le ferait).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/mes_seances.dart';
import 'package:oxa/logique/mode.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/seances.dart' as seances;
import 'package:oxa/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'catalogue.dart';

class CompteLocal extends Compte {
  CompteLocal(this.doc) : super(SupabaseClient('https://exemple.supabase.co', 'sb_publishable_test',
            authOptions: const AuthClientOptions(autoRefreshToken: false))) {
    pseudo = 'Walid';
    catalogue = cat;
    etat = Etat.depuis(doc);
  }
  Map<String, dynamic> doc;

  @override
  Future<({String? err, int? i})> ajouterSeanceOxa(String nom, List<Map<String, dynamic>> ex,
      {required List<String> m, required int duree, required int obj, bool garder = false, String? pour, String? auj, List<String> avisIgnores = const []}) async {
    final r = seances.ajouterSeanceOxa(doc, nom, ex,
        m: m, duree: duree, obj: obj, garder: garder, pour: pour, auj: auj, avisIgnores: avisIgnores, id: 'test');
    doc = r.doc;
    etat = Etat.depuis(doc);
    notifyListeners();
    return (err: null, i: r.i);
  }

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

Widget app(Compte c) => MaterialApp(theme: themeOxa(Brightness.light), home: EcranMesSeances(compte: c));

void haut(WidgetTester t) {
  t.view.physicalSize = const Size(390 * 3, 1400 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

final auj = jourDe(DateTime.now());
String jour(int k) => decaler(auj, k);
Map<String, dynamic> ligne(String d, Map<String, int> ex) => {
      'd': d,
      's': 'L|0',
      'nom': 'Séance',
      'ex': {for (final e in ex.entries) e.key: [50, 500, 60, 10, e.value]},
    };

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('la séance du jour : voir, puis commencer (rangée comme le site, ouverte dans la séance)', (t) async {
    haut(t);
    final c = CompteLocal({
      'A': {'mode': 'guide', 'regularite': 2, 'objHebdo': 5, 'duree': 45, 'objectif': 0},
      'SEANCES': [],
      'HIST': [ligne(jour(-2), {'dc': 4, 'dh': 3, 'tri': 3})],
    });
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    expect(find.text('TA SÉANCE DU JOUR'), findsOneWidget);
    expect(find.text('Voir la séance'), findsOneWidget);
    await t.tap(find.text('Voir la séance'));
    await t.pumpAndSettle();
    expect(find.textContaining('Échauffement · '), findsOneWidget);
    expect(find.text('Garder dans Mes séances'), findsOneWidget);
    await t.tap(find.text('Commencer'));
    await t.pumpAndSettle();
    final s = (c.doc['SEANCES'] as List).last as Map;
    expect(s['auto'], isTrue);
    expect((s['gen'] as Map)['d'], 45);
    expect((s['ex'] as List).first, containsPair('ro', isA<String>()));
    expect((s['ex'] as List).first.containsKey('k'), isFalse);
    expect(find.text('Répondre'), findsOneWidget); // la séance ouverte, en Guidé : « Comment tu te sens ? »
  });

  testWidgets('repos après une séance hier (3 par semaine) : cardio doux, programmer demain', (t) async {
    haut(t);
    final c = CompteLocal({
      'A': {'mode': 'guide', 'regularite': 2, 'objHebdo': 3},
      'SEANCES': [],
      'HIST': [ligne(jour(-1), {'sq': 4, 'dc': 4, 'tr': 4})],
    });
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    expect(find.text("REPOS AUJOURD'HUI"), findsOneWidget);
    expect(find.textContaining('Entraîné hier'), findsOneWidget);
    /* « Cardio doux » : le cardio guidé, en endurance douce, rangé dans les séances cardio comme le site */
    await t.tap(find.text('Cardio doux'));
    await t.pumpAndSettle();
    expect(find.text('CARDIO · ENDURANCE DOUCE'), findsOneWidget);
    expect(find.text('Endurance douce · Tapis de course'), findsWidgets);
    await t.tap(find.widgetWithText(OutlinedButton, 'Enregistrer'));
    await t.pumpAndSettle();
    final sc = (c.doc['SEANCES_CARDIO'] as List).single as Map;
    expect([sc['f'], sc['m'], sc['n']], ['endurance', 'tapis', 1]);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Programmer demain').first);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Programmer demain'));
    await t.pumpAndSettle();
    final a = (c.doc['AGENDA'] as List).single as Map;
    expect(a['d'], jour(1));
    expect(a['quoi'], {'t': 'libre', 'i': 0});
    expect(a['rappel'], {'veille': true, 'h': 20});
    expect(((c.doc['SEANCES'] as List).single as Map)['auto'], isTrue);
  });

  testWidgets("« Ignorer aujourd'hui » masque la carte", (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'guide'}, 'SEANCES': []});
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    expect(find.text('TA SÉANCE DU JOUR'), findsOneWidget);
    await t.tap(find.text("Ignorer aujourd'hui"));
    await t.pumpAndSettle();
    expect(find.text('TA SÉANCE DU JOUR'), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('repere.reco.ignoree'), auj);
  });

  testWidgets("séance faite aujourd'hui : bravo, et l'idée pour demain", (t) async {
    haut(t);
    final c = CompteLocal({
      'A': {'mode': 'guide', 'objHebdo': 5},
      'SEANCES': [],
      'HIST': [ligne(auj, {'dc': 4, 'dh': 3, 'tri': 3})],
    });
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    expect(find.text("AUJOURD'HUI · FAITE"), findsOneWidget);
    expect(find.textContaining('Demain : '), findsOneWidget);
    expect(find.text('Programmer demain'), findsOneWidget);
  });

  testWidgets('mode Suivi : pas de séance du jour', (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'suivi'}, 'SEANCES': []});
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    expect(find.text('TA SÉANCE DU JOUR'), findsNothing);
  });
}
