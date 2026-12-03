// La forme du jour et l'effort conseillé (mode Guidé) : mêmes cas que web/tests/forme.test.ts, puis l'écran de
// séance en Guidé (« Comment tu te sens ? », effort visé, « C'était comment ? ») et rien de tout ça en Suivi.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/seance.dart';
import 'package:oxa/logique/forme.dart';
import 'package:oxa/logique/mode.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'catalogue.dart';

final auj = jourDe(DateTime.now());
Forme F(int s, int e, int c, [List<int> d = const []]) => Forme(auj, s, e, c, d);

class CompteLocal extends Compte {
  CompteLocal(this.doc)
      : super(SupabaseClient('https://exemple.supabase.co', 'sb_publishable_test', authOptions: const AuthClientOptions(autoRefreshToken: false))) {
    catalogue = cat;
    etat = Etat.depuis(doc);
  }
  Map<String, dynamic> doc;
  @override
  Future<String?> changer(Object Function(Map<String, dynamic> doc) changer, {String echec = ''}) async {
    doc = changer(doc) as Map<String, dynamic>;
    etat = Etat.depuis(doc);
    notifyListeners();
    return null;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('niveaux', () {
    expect(niveau(F(0, 0, 0)), -2);
    expect(niveau(F(0, 1, 2)), -1);
    expect(niveau(F(1, 1, 1)), 0);
    expect(niveau(F(2, 2, 2)), 1);
  });

  test("ne compte que celle d'aujourd'hui", () {
    expect(formeDuJour({'forme': {...F(0, 0, 0).versJson(), 'd': '2020-01-01'}}, auj), isNull);
    expect(formeDuJour({'forme': F(0, 0, 0).versJson()}, auj), isNotNull);
  });

  test("ajuste la charge et l'explique", () {
    final dc = cat['dc']!;
    final a = ajuster(dc, 60, 8, 2.5, F(0, 0, 0), false);
    expect(a.v, 55);
    expect(a.texte, contains('−5 kg'));
    expect(ajuster(dc, 60, 8, 2.5, F(1, 1, 2), false), (v: 60, reps: 8, texte: null));
    expect(ajuster(dc, 60, 8, 2.5, F(2, 2, 2), false).texte, contains('Grande forme'));
    final d = ajuster(dc, 60, 8, 2.5, F(1, 1, 2), true);
    expect(d.v, 57.5);
    expect(d.texte, contains('douloureuse'));
    expect(ajuster(dc, 60, 8, 2.5, null, false), (v: 60, reps: 8, texte: null));
  });

  test('effort visé', () {
    expect(rirTxt(8), 'il te reste 2 répétitions');
    expect(sansRpe(cat['dc']), isFalse);
  });

  Map<String, dynamic> doc(String mode) => {
        'A': {'mode': mode, 'accueil': true},
        'SEANCES': [
          {'nom': 'Push', 'ex': [{'id': 'dc', 's': 1, 'r': 8, 'p': '90 s'}]},
        ],
        'HIST': [
          {'d': decaler(auj, -2), 's': 'L|0', 'ex': {'dc': [0, 0, 60, 8, 1]}, 'det': [{'id': 'dc', 's': [[60, 8]], 'f': 1}]},
        ],
      };

  testWidgets('mode Guidé : forme du jour, charge ajustée, effort visé, « C\'était comment ? »', (t) async {
    t.view.physicalSize = const Size(390 * 3, 1400 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final c = CompteLocal(doc('guide'));
    await t.pumpWidget(MaterialApp(theme: themeOxa(Brightness.light), home: EcranSeance(compte: c, i: 0)));
    await t.pumpAndSettle();
    expect(find.text('Répondre'), findsOneWidget);
    expect(find.textContaining('à la fin de chaque série'), findsOneWidget);
    await t.tap(find.text('Répondre'));
    await t.pumpAndSettle();
    for (final o in ['Mauvais', 'À plat', 'Fortes']) {
      await t.tap(find.text(o));
      await t.pump();
    }
    await t.tap(find.text("C'est parti"));
    await t.pumpAndSettle();
    expect((c.doc['A'] as Map)['forme'], isNotNull);
    expect(find.textContaining('Forme du jour'), findsWidgets);
    expect(find.widgetWithText(TextField, '55'), findsOneWidget); // 60 kg − 2 paliers
    await t.tap(find.byTooltip('Valider la série'));
    await t.pump();
    await t.tap(find.text('Passer')); // le minuteur de repos
    await t.pump();
    expect(find.text("C'était comment pour un RPE 8 ?"), findsOneWidget);
    await t.tap(find.text('Facile'));
    await t.pump();
    expect(find.textContaining("Trop facile pour l'effort visé."), findsOneWidget);
  });

  testWidgets('mode Suivi : ni forme du jour, ni effort visé', (t) async {
    await t.pumpWidget(MaterialApp(theme: themeOxa(Brightness.light), home: EcranSeance(compte: CompteLocal(doc('suivi')), i: 0)));
    await t.pumpAndSettle();
    expect(find.text('Comment tu te sens ?'), findsNothing);
    expect(find.textContaining('à la fin de chaque série'), findsNothing);
  });
}
