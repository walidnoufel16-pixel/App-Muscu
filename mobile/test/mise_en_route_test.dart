// La mise en route du mode Guidé et Profil › Profil sportif, à l'écran : ouverte d'elle-même pour un compte
// en Guidé, en passant en Guidé dans Profil, « Plus tard », le profil une question par écran, les 48 h,
// et la fin sur Mes séances. Les écritures sont faites sur un document local (comme le serveur le ferait).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/accueil.dart';
import 'package:oxa/ecrans/profil_sportif.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Un compte dont le document vit en mémoire : relu, modifié, rangé.
class CompteLocal extends Compte {
  CompteLocal(this.doc) : super(SupabaseClient('https://exemple.supabase.co', 'sb_publishable_test',
            authOptions: const AuthClientOptions(autoRefreshToken: false))) {
    pseudo = 'Walid';
    etat = Etat.depuis(doc);
  }
  Map<String, dynamic> doc;
  int ecritures = 0;

  Map<String, dynamic> get a => doc['A'] as Map<String, dynamic>;

  @override
  Future<String?> reglerProfil(Map<String, dynamic> Function(Map<String, dynamic> doc) changer) async {
    doc = changer(doc);
    ecritures++;
    etat = Etat.depuis(doc);
    notifyListeners();
    return null;
  }

  @override
  Future<String?> changerMode(m) => reglerProfil((d) => {...d, 'A': <String, dynamic>{...(d['A'] as Map<String, dynamic>), 'mode': m.name}});
}

Widget app(Widget w) => MaterialApp(theme: themeOxa(Brightness.light), home: w);

void haut(WidgetTester t) {
  t.view.physicalSize = const Size(390 * 3, 1000 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Future<void> suivant(WidgetTester t) async {
  await t.tap(find.text('Suivant'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('compte en Guidé sans mise en route : elle s\'ouvre, « Plus tard » la referme pour de bon', (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'guide'}, 'SEANCES': []});
    await t.pumpWidget(app(EcranAccueil(compte: c)));
    await t.pumpAndSettle();
    expect(find.text('Bienvenue sur Oxa, Walid'), findsOneWidget);
    expect(find.text('Ton profil sportif'), findsOneWidget);
    await t.tap(find.text('Plus tard'));
    await t.pumpAndSettle();
    expect(find.text('Bienvenue sur Oxa, Walid'), findsNothing);
    expect(c.a['accueilPasse'], isTrue);
    expect(c.a.containsKey('accueil'), isFalse);
  });

  testWidgets('compte en Suivi, ou mise en route déjà faite : rien ne s\'ouvre', (t) async {
    for (final a in [{'mode': 'suivi'}, {'mode': 'guide', 'accueil': true}]) {
      await t.pumpWidget(app(EcranAccueil(compte: CompteLocal({'A': a, 'SEANCES': []}))));
      await t.pumpAndSettle();
      expect(find.textContaining('Bienvenue sur Oxa'), findsNothing);
    }
  });

  testWidgets('passer en Guidé dans Profil : la mise en route, puis Mes séances', (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'suivi', 'accueilPasse': true}, 'SEANCES': [], 'HIST': []});
    await t.pumpWidget(app(EcranAccueil(compte: c)));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Profil').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Guidé'));
    await t.pumpAndSettle();
    expect(c.a['mode'], 'guide');
    expect(find.text('Commencer · 1 min'), findsOneWidget);
    await t.tap(find.text('Commencer · 1 min'));
    await t.pumpAndSettle();

    // 1 sexe
    expect(find.text('1 / 10 · PROFIL SPORTIF'), findsOneWidget);
    await t.tap(find.text('Femme'));
    await t.pump();
    await suivant(t);
    expect(c.a['sexe'], 1);
    // 2 âge : rien d'inventé si on n'y touche pas
    expect(find.text('Âge'), findsWidgets);
    await suivant(t);
    expect(c.a.containsKey('profil'), isFalse);
    // 3 taille et poids
    await t.tap(find.byTooltip('Taille plus'));
    await t.pump();
    expect(find.text('166'), findsOneWidget);
    await suivant(t);
    expect(c.a['profil'], {'Taille': 166});
    // 4 objectif : une réponse est demandée
    await t.tap(find.text('Suivant'));
    await t.pump();
    expect(find.text('Ton objectif'), findsOneWidget);
    await t.tap(find.text('Prendre du muscle'));
    await t.pump();
    await suivant(t);
    // 5 niveau
    await t.tap(find.text('Régulier'));
    await t.pump();
    await suivant(t);
    // 6 rythme : 45 min par défaut
    await t.tap(find.text('3'));
    await t.pump();
    await suivant(t);
    expect(c.a['objHebdo'], 3);
    expect(c.a['duree'], 45);
    // 7 matériel, 8 gêne, 9 muscles prioritaires, 10 sports
    expect(find.text('Ton matériel'), findsOneWidget);
    await suivant(t);
    await t.tap(find.text('Genoux'));
    await t.pump();
    await suivant(t);
    expect(c.a['blessure'], [2]);
    expect(find.text('Fessiers et ischio-jambiers'), findsOneWidget);
    await suivant(t);
    await t.tap(find.text('Escalade'));
    await t.pump();
    await suivant(t);
    expect(c.a['sport'], [7]);

    // les 48 h
    expect(find.textContaining("Tu t'es entraîné ces dernières 48"), findsOneWidget);
    await t.tap(find.text('Hier'));
    await t.pumpAndSettle();
    expect(tester(t, 'Terminer').onPressed, isNull);
    await t.tap(find.text('Ischios et fessiers'));
    await t.pump();
    await t.tap(find.text('Terminer'));
    await t.pumpAndSettle();
    expect(c.a['avant']['m'], ['isc']);
    expect(c.a['accueil'], isTrue);
    expect(c.a['miseEnRoute'], isTrue);
    expect(c.doc['HIST'], isEmpty);
    // la fin : les muscles, la première séance, les muscles à écarter
    expect(find.text("Aujourd'hui, tes muscles"), findsOneWidget);
    expect(find.text('Ischios et fessiers · récupère'), findsOneWidget);
    expect(find.text('TA PREMIÈRE SÉANCE'), findsOneWidget);
    expect(find.text('Des muscles à ne pas travailler ?'), findsOneWidget);
    await t.ensureVisible(find.text('Bras'));
    await t.tap(find.text('Bras'));
    await t.pumpAndSettle();
    expect(c.a['recoSans'], ['bras']);
    expect(find.text('Biceps · prêt'), findsNothing);
    expect(find.text('Je choisis mes muscles'), findsOneWidget);
    await t.tap(find.text('Plus tard'));
    await t.pumpAndSettle();
    // de retour sur Mes séances, avec la séance du jour
    expect(find.text('Séances'), findsWidgets);
    expect(find.text('Guidé'), findsNothing); // le Profil est refermé
    expect(find.text('TA SÉANCE DU JOUR'), findsOneWidget);
  });

  testWidgets('Profil › Profil sportif : les lignes, la feuille, rangé en la refermant', (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'guide', 'accueil': true, 'sexe': 0}});
    await t.pumpWidget(app(EcranProfilSportif(compte: c)));
    expect(find.text('Homme'), findsOneWidget);
    expect(find.text('À compléter'), findsNWidgets(7));
    expect(find.text('1/8'), findsOneWidget);
    await t.tap(find.text('Séances par semaine'));
    await t.pumpAndSettle();
    await t.tap(find.text('4'));
    await t.tap(find.text('60 min'));
    await t.pump();
    expect(c.ecritures, 0);
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    expect(c.ecritures, 1);
    expect(c.a['objHebdo'], 4);
    expect(c.a['duree'], 60);
    expect(find.text('4 · 60 min'), findsOneWidget);
  });
}

FilledButton tester(WidgetTester t, String texte) => t.widget<FilledButton>(find.ancestor(of: find.text(texte), matching: find.byType(FilledButton)));
