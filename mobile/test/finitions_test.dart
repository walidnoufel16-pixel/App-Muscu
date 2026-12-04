// Finitions du lot 5 à l'écran : « Une séance street sur mesure » d'Oxa Street (la version street de « Créer une
// séance pour moi », avec le matériel du street, dans les deux modes comme sur le site) et l'échauffement Soin
// proposé pendant une séance (EchauffementSoin du site), dans la partie Échauffement de l'écran de séance. Les
// écritures sont faites sur un document local (comme le serveur le ferait).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/apercu_seance.dart';
import 'package:oxa/ecrans/creer_seance.dart';
import 'package:oxa/ecrans/seance.dart';
import 'package:oxa/ecrans/street.dart';
import 'package:oxa/logique/assistant.dart' show seancePour;
import 'package:oxa/logique/materiel.dart' show exoFiltre;
import 'package:oxa/logique/mode.dart' show jourDe;
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/progres.dart' show nomMuscle;
import 'package:oxa/logique/soin.dart';
import 'package:oxa/logique/street.dart';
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
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final donnees = jsonDecode(File('assets/entrainements.json').readAsStringSync()) as Map<String, dynamic>;
  chargerSoin(donnees);
  chargerStreet(donnees);
  final auj = jourDe(DateTime.now());

  for (final mode in ['suivi', 'guide']) {
    testWidgets('mode $mode : « Une séance street sur mesure » compose avec le matériel du street', (t) async {
      haut(t);
      /* le Profil déclare une salle complète : la séance street ne s'en sert pas */
      final c = CompteLocal({
        'A': {'mode': mode, 'materiel': 0, 'objectif': 0, 'duree': 45},
        'SEANCES': [],
      });
      await t.pumpWidget(app(EcranStreet(compte: c)));
      await t.pumpAndSettle();
      final bouton = find.text('Une séance street sur mesure');
      expect(bouton, findsOneWidget);
      await t.tap(bouton);
      await t.pumpAndSettle();

      final ecran = t.widget<EcranCreerSeance>(find.byType(EcranCreerSeance));
      expect(ecran.street, isTrue);
      expect(find.text('Séance street sur mesure'), findsOneWidget);
      expect(find.text('Tu choisis les muscles et la durée, Oxa compose avec le poids du corps et la barre.'), findsOneWidget);
      /* les outils du street à cocher sur place : poids du corps et barre cochés, élastiques et TRX en plus */
      for (final (n, coche) in [('Poids du corps', true), ('Barre de traction', true), ('Élastiques', false), ('TRX', false)]) {
        final puce = find.widgetWithText(FilterChip, n);
        expect(puce, findsOneWidget, reason: n);
        expect(t.widget<FilterChip>(puce).selected, coche, reason: n);
      }
      for (final n in ['Haltères', 'Machines', 'Kettlebell']) {
        expect(find.widgetWithText(FilterChip, n), findsNothing, reason: n);
      }
      expect(find.text('Modifier'), findsNothing);

      /* deux muscles en liste, puis la séance */
      await t.tap(find.text('Liste'));
      await t.pumpAndSettle();
      for (final k in ['pec', 'dos']) {
        final puce = find.widgetWithText(FilterChip, nomMuscle(k));
        await t.ensureVisible(puce);
        await t.pumpAndSettle();
        await t.tap(puce);
        await t.pump();
      }
      expect(find.text('OXA TE SUGGÈRE'), findsNothing);
      await t.tap(find.text('Créer une séance pour moi'));
      await t.pumpAndSettle();
      expect(find.byType(EcranApercuSeance), findsOneWidget);

      final attendu = seancePour(c.etat!, ['pec', 'dos'], auj, cat, duree: 45, obj: 0, sel: materielStreet);
      expect(attendu, isNotEmpty);
      for (final e in attendu) {
        expect(exoFiltre(e.id, materielStreet, cat), isTrue, reason: e.id);
        expect(find.text(cat[e.id]!.n), findsWidgets, reason: e.id);
      }
    });
  }

  testWidgets('séance street sur mesure : décocher la barre retire les exercices à la barre', (t) async {
    haut(t);
    final c = CompteLocal({'A': {'mode': 'guide', 'materiel': 0, 'objectif': 0, 'duree': 45}, 'SEANCES': []});
    await t.pumpWidget(app(EcranCreerSeance(compte: c, street: true)));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilterChip, 'Barre de traction'));
    await t.pump();
    expect(t.widget<FilterChip>(find.widgetWithText(FilterChip, 'Barre de traction')).selected, isFalse);
    await t.tap(find.text('Liste'));
    await t.pumpAndSettle();
    final dos = find.widgetWithText(FilterChip, nomMuscle('dos'));
    await t.ensureVisible(dos);
    await t.pumpAndSettle();
    await t.tap(dos);
    await t.pump();
    await t.tap(find.text('Créer une séance pour moi'));
    await t.pumpAndSettle();
    final attendu = seancePour(c.etat!, ['dos'], auj, cat, duree: 45, obj: 0, sel: ['m3']);
    if (attendu.isEmpty) {
      expect(find.text("Pas d'exercice disponible"), findsOneWidget);
    } else {
      expect(find.byType(EcranApercuSeance), findsOneWidget);
      for (final e in attendu) {
        expect(exoFiltre(e.id, ['m3'], cat), isTrue, reason: e.id);
        expect(find.text(cat[e.id]!.n), findsWidgets, reason: e.id);
      }
    }
  });

  group('échauffement Soin pendant une séance', () {
    Future<void> ouvrir(WidgetTester t, CompteLocal c) async {
      await t.pumpWidget(app(EcranSeance(compte: c, i: 0)));
      await t.pumpAndSettle();
      final ligne = find.textContaining('Échauffement · ');
      expect(ligne, findsOneWidget);
      await t.tap(ligne);
      await t.pumpAndSettle();
    }

    final jambes = {'nom': 'Jambes', 'ex': [{'id': 'sq', 's': 3, 'r': 8, 'p': '2 min'}]};

    for (final mode in ['suivi', 'guide']) {
      testWidgets('mode $mode : la routine de la zone sensible, en option, dans l\'échauffement', (t) async {
        haut(t);
        final c = CompteLocal({'A': {'mode': mode, 'blessure': [0, 2]}, 'SEANCES': [jambes]});
        await ouvrir(t, c);
        expect(find.textContaining('minutes avant de toucher aux charges', findRichText: true), findsOneWidget);
        expect(find.text('En option, pour ta zone sensible'), findsOneWidget);
        expect(find.text('Deux ou trois de ces exercices avant de charger, en douceur.'), findsOneWidget);
        final zones = echauffementSoin(Map<String, dynamic>.from(c.doc['A'] as Map), auj);
        expect([for (final z in zones) z.z], ['epaules', 'genoux']);
        for (final z in zones) {
          expect(find.text(z.nom), findsOneWidget);
          expect(z.ex, hasLength(3));
          for (final id in z.ex) {
            expect(find.text(cat[id]!.n), findsWidgets, reason: id);
          }
        }
        /* toucher un exercice ferme l'échauffement et ouvre sa fiche */
        final id = zones.first.ex.first;
        final ex = find.text(cat[id]!.n).last;
        await t.ensureVisible(ex);
        await t.pumpAndSettle();
        await t.tap(ex);
        await t.pumpAndSettle();
        expect(find.text('En option, pour ta zone sensible'), findsNothing);
        expect(find.text(cat[id]!.n), findsWidgets);
      });
    }

    testWidgets('sans zone sensible : les étapes seulement', (t) async {
      haut(t);
      final c = CompteLocal({'A': {'mode': 'guide'}, 'SEANCES': [jambes]});
      await ouvrir(t, c);
      expect(find.textContaining('minutes avant de toucher aux charges', findRichText: true), findsOneWidget);
      expect(find.text('En option, pour ta zone sensible'), findsNothing);
    });

    testWidgets('séance de Soin : pas d\'échauffement Soin en plus, comme le site', (t) async {
      haut(t);
      final r = routineDe('epaules');
      final c = CompteLocal({
        'A': {'mode': 'guide', 'blessure': [0]},
        'SEANCES': [
          {'nom': r.nom, 'soin': 'epaules', 'ex': [for (final e in r.ex) {'id': e.id, 's': e.s, 'r': e.r, 'p': e.p}]},
        ],
      });
      await t.pumpWidget(app(EcranSeance(compte: c, i: 0)));
      await t.pumpAndSettle();
      final ligne = find.textContaining('Échauffement · ');
      if (ligne.evaluate().isNotEmpty) {
        expect(find.textContaining('zone sensible'), findsNothing);
        await t.tap(ligne);
        await t.pumpAndSettle();
      }
      expect(find.text('En option, pour ta zone sensible'), findsNothing);
    });
  });
}
