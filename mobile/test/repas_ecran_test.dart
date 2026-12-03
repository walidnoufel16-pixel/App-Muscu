// L'onglet Repas à l'écran : les recettes seulement en Suivi, les trois rubriques en Guidé, les préférences
// par leur seule porte (la roue de l'en-tête), la fiche d'une recette, « J'ai mangé ça » et le budget de la
// semaine. Les écritures sont faites sur un document local (comme le serveur le ferait).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/repas.dart';
import 'package:oxa/ecrans/repas_elements.dart' show CarteRecette;
import 'package:oxa/logique/mode.dart' show jourDe;
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/repas.dart';
import 'package:oxa/theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CompteLocal extends Compte {
  CompteLocal(this.doc) : super(SupabaseClient('https://exemple.supabase.co', 'sb_publishable_test',
            authOptions: const AuthClientOptions(autoRefreshToken: false))) {
    pseudo = 'Walid';
    etat = Etat.depuis(doc);
  }
  Map<String, dynamic> doc;

  Map<String, dynamic> get a => doc['A'] as Map<String, dynamic>;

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

Widget app(Compte c) => MaterialApp(theme: themeOxa(Brightness.light), home: EcranRepas(compte: c));

void haut(WidgetTester t) {
  t.view.physicalSize = const Size(390 * 3, 1400 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  chargerDonneesRepas(jsonDecode(File('assets/repas.json').readAsStringSync()) as Map<String, dynamic>);

  testWidgets('mode Suivi : les recettes seulement, filtrées selon les préférences', (t) async {
    haut(t);
    final c = CompteLocal({
      'A': {'mode': 'suivi', 'repas': {'fait': true, 'regime': 3}},
    });
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    expect(find.text("Aujourd'hui"), findsNothing);
    expect(find.text('Ma semaine'), findsNothing);
    final n = recettesPour(prefsDe(c.a)).length;
    expect(find.text('$n recettes pour toi'), findsOneWidget);
    expect(find.byTooltip('Préférences repas'), findsOneWidget);
    expect(find.textContaining('Choisis tes préférences', findRichText: true), findsNothing);
    /* la recherche */
    await t.enterText(find.byType(TextField), 'zzzz');
    await t.pumpAndSettle();
    expect(find.text('Aucune recette ne correspond.'), findsOneWidget);
  });

  testWidgets('préférences : la roue les ouvre, « Enregistrer » les range dans le compte', (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'suivi'}});
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    expect(find.textContaining('Choisis tes préférences', findRichText: true), findsOneWidget);
    await t.tap(find.byTooltip('Préférences repas'));
    await t.pumpAndSettle();
    expect(find.text('7 · Ton budget courses'), findsNothing); // en Suivi, pas de budget de la semaine
    await t.tap(find.text('1 · Ton régime'));
    await t.pumpAndSettle();
    await t.tap(find.text('Végétarien'));
    await t.pumpAndSettle();
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    final p = prefsDe(c.a);
    expect([p.fait, p.regime], [true, 2]);
    expect(find.textContaining('Choisis tes préférences', findRichText: true), findsNothing);
    expect(find.text('${recettesPour(p).length} recettes pour toi'), findsOneWidget);
  });

  testWidgets('mode Guidé : Aujourd\'hui (besoins, idées, « J\'ai mangé ça »), Ma semaine, Recettes', (t) async {
    haut(t);
    final c = CompteLocal({
      'A': {'mode': 'guide', 'objectif': 0, 'sexe': 0, 'profil': {'Âge': 28, 'Taille': 180, 'Poids': 80}, 'repas': {'fait': true}},
    });
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    expect(find.text("Aujourd'hui"), findsOneWidget);
    expect(find.text('Tes besoins du jour'), findsOneWidget);
    expect(find.text('Jour de repos'), findsOneWidget);
    await t.tap(find.text('Jour de repos'));
    await t.pumpAndSettle();
    expect(find.text('Jour de séance'), findsOneWidget);
    await t.tap(find.text("J'ai mangé ça").first);
    await t.pumpAndSettle();
    expect(mangesDe(c.a, jourDe(DateTime.now())), hasLength(1));
    expect(find.text('Mangé'), findsOneWidget);

    await t.tap(find.text('Ma semaine'));
    await t.pumpAndSettle();
    expect(find.text('Jour par jour'), findsOneWidget);
    expect(find.textContaining('Lundi', findRichText: true), findsOneWidget);
    expect(find.textContaining('Courses de la semaine'), findsOneWidget);
    expect(find.text('Fixer un budget pour la semaine'), findsOneWidget);

    await t.tap(find.text('Recettes'));
    await t.pumpAndSettle();
    expect(find.textContaining('recettes pour toi'), findsOneWidget);
    expect(find.text('🧊 Mon frigo'), findsOneWidget);
  });

  testWidgets('la fiche d\'une recette : portion, assiettes, ingrédients, préparation', (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'suivi', 'repas': {'fait': true}}});
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    final r = recettesPour(prefsDe(c.a)).firstWhere((x) => x.m == 'repas');
    await t.enterText(find.byType(TextField), r.n);
    await t.pumpAndSettle();
    await t.tap(find.descendant(of: find.byType(CarteRecette), matching: find.text(r.n)).first);
    await t.pumpAndSettle();
    expect(find.text('Ingrédients'), findsOneWidget);
    expect(find.text('Ton assiette, selon ton objectif'), findsOneWidget);
    expect(find.text('1 personne'), findsOneWidget);
    await t.tap(find.byTooltip('Une personne de plus'));
    await t.pumpAndSettle();
    expect(find.text('2 personnes'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Préparation'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('Préparation'), findsOneWidget);
  });

  testWidgets('Ma semaine : le budget se règle, la jauge dit ce qu\'il reste', (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'guide', 'repas': {'fait': true, 'budget': 500}}});
    await t.pumpWidget(app(c));
    await t.pumpAndSettle();
    await t.tap(find.text('Ma semaine'));
    await t.pumpAndSettle();
    expect(find.textContaining('Il te reste environ'), findsOneWidget);
    await t.tap(find.text('Paramétrer'));
    await t.pumpAndSettle();
    expect(find.text('Ma semaine et mon budget'), findsOneWidget);
    expect(find.text('Budget des courses'), findsOneWidget);
    await t.tap(find.byTooltip('jours : plus'));
    await t.pumpAndSettle();
    expect(semaineDe(c.a).jours, 6);
  });
}
