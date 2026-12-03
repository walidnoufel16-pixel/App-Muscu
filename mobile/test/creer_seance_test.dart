// Mode Guidé, étape 3 à l'écran, avec le vrai catalogue : « Créer une séance pour moi » (ecrans/creer_seance.dart)
// jusqu'à l'aperçu et la séance rangée comme le site (avisIgnores compris), l'avis d'Oxa dans l'aperçu et dans
// l'éditeur (réglages enregistrés), le corps de Mes séances en mode Guidé, et le bilan de la semaine de Progrès.
// Les écritures sont faites sur un document local (comme le serveur le ferait).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/bilan_semaine.dart';
import 'package:oxa/ecrans/creer_seance.dart';
import 'package:oxa/ecrans/editer_seance.dart';
import 'package:oxa/logique/mode.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/progres.dart' show lundiDe;
import 'package:oxa/logique/seances.dart' as seances;
import 'package:oxa/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'catalogue.dart';

class CompteLocal extends Compte {
  CompteLocal(this.doc)
      : super(SupabaseClient('https://exemple.supabase.co', 'sb_publishable_test', authOptions: const AuthClientOptions(autoRefreshToken: false))) {
    pseudo = 'Walid';
    catalogue = cat;
    etat = Etat.depuis(doc);
  }
  Map<String, dynamic> doc;

  void _maj(Map<String, dynamic> d) {
    doc = d;
    etat = Etat.depuis(doc);
    notifyListeners();
  }

  @override
  Future<({String? err, int? i})> ajouterSeanceOxa(String nom, List<Map<String, dynamic>> ex,
      {required List<String> m, required int duree, required int obj, bool garder = false, String? pour, String? auj, List<String> avisIgnores = const []}) async {
    final r = seances.ajouterSeanceOxa(doc, nom, ex,
        m: m, duree: duree, obj: obj, garder: garder, pour: pour, auj: auj, avisIgnores: avisIgnores, id: 'test');
    _maj(r.doc);
    return (err: null, i: r.i);
  }

  @override
  Future<String?> creerSeance(String nom, List<String> ids, {List<Map<String, dynamic>?>? reglages, List<Map<String, dynamic>>? blocs}) async {
    _maj(seances.creerSeance(doc, nom, ids, catalogue, reglages: reglages, blocs: blocs));
    return null;
  }

  @override
  Future<String?> modifierSeance(int i, String signature, String nom, List<seances.ExModifie> ex, {List<Map<String, dynamic>>? blocs}) async {
    _maj(seances.modifierSeance(doc, i, nom, ex, catalogue, blocs: blocs));
    return null;
  }

  @override
  Future<String?> changer(Object Function(Map<String, dynamic> doc) changer, {String echec = ''}) async {
    final r = changer(doc);
    if (r is String) return r;
    _maj(r as Map<String, dynamic>);
    return null;
  }
}

Widget app(Widget w) => MaterialApp(theme: themeOxa(Brightness.light), home: w);

void haut(WidgetTester t) {
  t.view.physicalSize = const Size(390 * 3, 1600 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('créer une séance pour moi : la suggestion refusée suit la séance, puis Garder', (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'guide', 'regularite': 2, 'objectif': 0}, 'SEANCES': []});
    await t.pumpWidget(app(EcranCreerSeance(compte: c)));
    await t.pumpAndSettle();
    expect(find.text("Aucun muscle choisi pour l'instant."), findsOneWidget);
    await t.tap(find.text('Haut du corps'));
    await t.pumpAndSettle();
    /* pecs et dos sans lombaires : Oxa suggère d'en ajouter ; « Non merci » */
    expect(find.text('OXA TE SUGGÈRE'), findsOneWidget);
    expect(find.textContaining('+ Lombaires.'), findsOneWidget);
    await t.tap(find.text('Non merci'));
    await t.pumpAndSettle();
    expect(find.textContaining('+ Lombaires.'), findsNothing);
    await t.tap(find.text('60 min'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Créer une séance pour moi'));
    await t.pumpAndSettle();
    expect(find.text('Haut du corps'), findsOneWidget);
    expect(find.textContaining('Échauffement · '), findsOneWidget);
    /* séance construite par Oxa sur ces muscles : pas de conseil d'équilibre (gainage) */
    expect(find.textContaining('Pas de lombaires ni de gainage.'), findsNothing);
    expect(find.text('Programmer un jour'), findsOneWidget);
    await t.tap(find.text('Garder dans Mes séances'));
    await t.pumpAndSettle();
    final s = (c.doc['SEANCES'] as List).single as Map;
    expect(s['nom'], 'Haut du corps');
    expect(s['gen'], {'m': ['pec', 'dos', 'epa', 'bic', 'tri'], 'd': 60, 'obj': 0});
    expect(s['avisIgnores'], ['gainage']);
    expect(s.containsKey('auto'), isFalse);
  });

  testWidgets("l'avis d'Oxa dans l'éditeur : « Garder 4 séries » est enregistré", (t) async {
    haut(t);
    final c = CompteLocal({
      'A': {'mode': 'guide'},
      'SEANCES': [
        {
          'nom': 'Pecs',
          'ex': [
            {'id': 'dc', 's': 6, 'r': 10, 'p': '2 min', 'ro': 'b'},
            {'id': 'rw', 's': 3, 'r': 10, 'p': '90 s'},
            {'id': 'tri', 's': 3, 'r': 12, 'p': '60 s'},
          ],
        },
      ],
    });
    await t.pumpWidget(app(EcranEditerSeance(compte: c, i: 0)));
    await t.pumpAndSettle();
    expect(find.text("L'AVIS D'OXA"), findsOneWidget);
    expect(find.textContaining('6 séries sur « '), findsOneWidget);
    expect(find.text('6 × 10 · repos 2 min'), findsOneWidget);
    await t.tap(find.text('Garder 4 séries'));
    await t.pumpAndSettle();
    expect(find.text('4 × 10 · repos 2 min'), findsOneWidget);
    expect(find.textContaining('6 séries sur « '), findsNothing);
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    final ex = ((c.doc['SEANCES'] as List).single as Map)['ex'] as List;
    expect(ex[0], {'id': 'dc', 's': 4, 'r': 10, 'p': '2 min', 'ro': 'b'});
    expect(ex[1], {'id': 'rw', 's': 3, 'r': 10, 'p': '90 s'});
  });

  testWidgets("mode Suivi : pas d'avis dans l'éditeur", (t) async {
    haut(t);
    final c = CompteLocal({
      'A': {'mode': 'suivi'},
      'SEANCES': [
        {'nom': 'Pecs', 'ex': [{'id': 'dc', 's': 6, 'r': 10, 'p': '2 min'}, {'id': 'rw', 's': 3, 'r': 10, 'p': '90 s'}, {'id': 'tri', 's': 3, 'r': 12, 'p': '60 s'}]},
      ],
    });
    await t.pumpWidget(app(EcranEditerSeance(compte: c, i: 0)));
    await t.pumpAndSettle();
    expect(find.text("L'AVIS D'OXA"), findsNothing);
  });

  testWidgets('bilan de la semaine : le lundi et le mardi seulement', (t) async {
    haut(t);
    final lundi = lundiDe('2026-11-03');
    final c = CompteLocal({
      'A': {'mode': 'guide', 'objHebdo': 2, 'regularite': 2},
      'HIST': [
        {'d': decaler(lundi, -6), 's': 'L|0', 'nom': 'A', 'ex': {'dc': [60, 600, 60, 10, 9]}},
        {'d': decaler(lundi, -3), 's': 'L|0', 'nom': 'B', 'ex': {'tr': [60, 600, 60, 10, 6], 'sq': [60, 600, 60, 10, 4]}},
      ],
    });
    Widget carte(String auj) => app(Scaffold(body: ListView(children: [CarteBilanSemaine(compte: c, e: c.etat!, auj: auj)])));
    await t.pumpWidget(carte('2026-11-03'));
    await t.pumpAndSettle();
    expect(find.text('Objectif tenu'), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);
    expect(find.textContaining('pecs, 9 séries'), findsOneWidget);
    await t.tap(find.text('Objectif tenu'));
    await t.pumpAndSettle();
    expect(find.text('SÉRIES PAR MUSCLE · CIBLE 12'), findsOneWidget);
    await t.pumpWidget(carte('2026-11-04'));
    await t.pumpAndSettle();
    expect(find.text('Objectif tenu'), findsNothing);
  });
}
