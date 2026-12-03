// « Plus d'entraînements » à l'écran : sa seule porte en bas de l'onglet Séances (Suivi et Guidé), le cardio qui
// n'a plus de porte dans Mes séances, Soin & mobilité (la routine de la zone sensible lancée et rangée dans le
// groupe Soin) et Oxa Street (test d'entrée, programme conseillé, programme ajouté, familles). Les écritures sont
// faites sur un document local (comme le serveur le ferait).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/mes_seances.dart';
import 'package:oxa/ecrans/plus_entrainements.dart';
import 'package:oxa/ecrans/seance.dart';
import 'package:oxa/logique/mode.dart' show jourDe;
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/soin.dart';
import 'package:oxa/logique/street.dart';
import 'package:oxa/theme.dart';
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

  List<Map<String, dynamic>> get seances => [for (final s in doc['SEANCES'] as List) Map<String, dynamic>.from(s as Map)];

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

Widget app(Widget w) => MaterialApp(theme: themeOxa(Brightness.light), home: w);

void haut(WidgetTester t) {
  t.view.physicalSize = const Size(390 * 3, 2400 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

void main() {
  final donnees = jsonDecode(File('assets/entrainements.json').readAsStringSync()) as Map<String, dynamic>;
  chargerSoin(donnees);
  chargerStreet(donnees);

  for (final mode in ['suivi', 'guide']) {
    testWidgets('mode $mode : une seule ligne « Plus d\'entraînements » en bas de Séances, plus de cardio dans Mes séances', (t) async {
      haut(t);
      final c = CompteLocal({
        'A': {'mode': mode},
        'SEANCES': [
          {'nom': 'Jambes', 'ex': [{'id': 'sq', 's': 3, 'r': 8, 'p': '2 min'}]},
        ],
        'SEANCES_CARDIO': [
          {'nom': 'Vélo du mardi', 'f': 'endurance', 'm': 'velo'},
        ],
      });
      await t.pumpWidget(app(EcranMesSeances(compte: c)));
      await t.pumpAndSettle();
      final ligne = find.text("Plus d'entraînements");
      await t.scrollUntilVisible(ligne, 300);
      expect(ligne, findsOneWidget);
      expect(find.text('Séance cardio'), findsNothing);
      expect(find.text('Vélo du mardi'), findsNothing);
      await t.tap(ligne);
      await t.pumpAndSettle();
      expect(find.byType(EcranPlusEntrainements), findsOneWidget);
      for (final n in ['Oxa Street', 'Soin & mobilité', 'Cardio']) {
        expect(find.text(n), findsOneWidget);
      }
      expect(find.textContaining('Défis'), findsNothing);
      /* Cardio : la séance enregistrée et « Séance cardio » */
      await t.tap(find.text('Cardio'));
      await t.pumpAndSettle();
      expect(find.text('Vélo du mardi'), findsOneWidget);
      expect(find.text('Séance cardio'), findsOneWidget);
    });
  }

  testWidgets('Soin & mobilité : la zone sensible d\'abord, sa routine lancée dans le groupe Soin', (t) async {
    haut(t);
    final c = CompteLocal({
      'A': {'mode': 'suivi', 'blessure': [1]},
      'SEANCES': [
        {'nom': 'Jambes', 'ex': [{'id': 'sq', 's': 3, 'r': 8, 'p': '2 min'}]},
      ],
    });
    await t.pumpWidget(app(EcranPlusEntrainements(compte: c)));
    await t.tap(find.text('Soin & mobilité'));
    await t.pumpAndSettle();
    final r = routineDe('dos');
    expect(find.text('Routine · ${r.nom}'), findsOneWidget);
    expect(find.text('${r.ex.length} exercices · environ ${minutesRoutine(r, cat)} min'), findsOneWidget);
    expect(find.text(donneesSoin.avertissement), findsOneWidget);
    /* une autre zone */
    await t.ensureVisible(find.text('Genoux'));
    await t.pumpAndSettle();
    await t.tap(find.text('Genoux'));
    await t.pumpAndSettle();
    expect(find.text('Routine · ${routineDe('genoux').nom}'), findsOneWidget);
    await t.ensureVisible(find.text('Bas du dos'));
    await t.pumpAndSettle();
    await t.tap(find.text('Bas du dos'));
    await t.pumpAndSettle();
    await t.tap(find.text('Routine · ${r.nom}'));
    await t.pumpAndSettle();
    expect(c.seances.length, 2);
    expect(c.seances[1]['soin'], 'dos');
    expect([for (final e in c.seances[1]['ex'] as List) (e as Map)['id']], [for (final e in r.ex) e.id]);
    expect(find.byType(EcranSeance), findsOneWidget);
    /* relancée : retrouvée, pas ajoutée une 2e fois */
    await t.pageBack();
    await t.pumpAndSettle();
    await t.tap(find.text('Routine · ${r.nom}'));
    await t.pumpAndSettle();
    expect(c.seances.length, 2);
  });

  testWidgets("Oxa Street : le test d'entrée conseille un niveau, le programme s'ajoute à Mes séances", (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'suivi'}, 'SEANCES': <Object>[]});
    await t.pumpWidget(app(EcranPlusEntrainements(compte: c)));
    await t.tap(find.text('Oxa Street'));
    await t.pumpAndSettle();
    expect(find.text("Conseillé d'après ton test"), findsNothing);
    await t.tap(find.text('Faire le test'));
    await t.pumpAndSettle();
    for (final (k, v) in [('tr', '6'), ('po', '25'), ('di', '10'), ('sq', '40')]) {
      await t.enterText(find.byKey(ValueKey('test-$k')), v);
      await t.pump();
    }
    for (final v in ['6', '25', '10', '40']) {
      expect(find.text(v), findsOneWidget, reason: v);
    }
    final voir = find.ancestor(of: find.text('Voir mon niveau'), matching: find.bySubtype<ButtonStyleButton>());
    expect(t.widget<ButtonStyleButton>(voir).onPressed, isNotNull);
    await t.tap(voir);
    await t.pumpAndSettle();
    final tests = testsDe(c.doc['A'] as Map<String, dynamic>);
    expect([tests.single.tr, tests.single.po, tests.single.di, tests.single.sq, tests.single.d], [6, 25, 10, 40, jourDe(DateTime.now())]);
    expect(find.text("Conseillé d'après ton test"), findsOneWidget);
    expect(find.text('Refaire le test'), findsOneWidget);
    /* une séance se montre sans rien ajouter */
    final f = programmeDe('debutant');
    await t.tap(find.text('B · ${f.seances[1].nom}', findRichText: true).first);
    await t.pumpAndSettle();
    expect(find.text('Séance B · ${f.seances[1].nom}'), findsOneWidget);
    expect(c.seances, isEmpty);
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();
    /* le programme des Fondations ajouté : ses trois séances, la séance A ouverte */
    await t.tap(find.text('Ajouter à mes séances').first);
    await t.pumpAndSettle();
    expect([for (final s in c.seances) s['street']], ['debutant-A', 'debutant-B', 'debutant-C']);
    expect(find.byType(EcranSeance), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Dans Mes séances · ouvrir la séance A'), findsOneWidget);
    /* les familles */
    await t.tap(find.text('Familles'));
    await t.pumpAndSettle();
    expect(find.text(donneesStreet.familles.first.n), findsOneWidget);
  });
}
