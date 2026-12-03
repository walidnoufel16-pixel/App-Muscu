// Cardio guidé (lib/logique/cardio.dart) : mêmes cas de test que web/tests/cardio.test.ts, puis le minuteur
// à l'écran (ecrans/cardio.dart) avec une horloge de test.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/ecrans/cardio.dart';
import 'package:oxa/logique/cardio.dart';
import 'package:oxa/theme.dart';

void main() {
  group('cardio', () {
    test('fractionné intermédiaire : 5 min + 8 × 60 s + 7 × 90 s + 3 min', () {
      final P = construireSeance(FormatCardio.fractionne, Machine.ram, reglagesDe(FormatCardio.fractionne, 1));
      expect(dureeTotale(P), 300 + 8 * 60 + 7 * 90 + 180);
      expect(P.take(4).map((p) => p.type), [TypePhase.echauf, TypePhase.effort, TypePhase.recup, TypePhase.effort]);
      expect(P.where((p) => p.type == TypePhase.effort), hasLength(8));
      expect(P[P.length - 2].type, TypePhase.effort); // pas de récupération après le dernier effort
    });
    test('tabata : blocs de 8 × (20 s + 10 s) séparés d\'une pause', () {
      final P = construireSeance(FormatCardio.tabata, Machine.pdc, reglagesDe(FormatCardio.tabata, 0));
      expect(P.where((p) => p.type == TypePhase.effort), hasLength(16));
      expect(P.where((p) => p.type == TypePhase.pause), hasLength(1));
      expect(P.firstWhere((p) => p.type == TypePhase.effort).consigne, 'Burpees');
    });
    test('chaque format et niveau donne une séance cohérente', () {
      for (final f in ordreFormats) {
        for (final n in [0, 1, 2]) {
          final P = construireSeance(f, f == FormatCardio.emom ? Machine.pdc : Machine.velo, reglagesDe(f, n));
          expect(P.length, greaterThan(2));
          expect(P.every((p) => p.duree > 0), isTrue);
          expect(dureeTotale(P), greaterThan(8 * 60));
        }
      }
    });
    test('ou() suit les changements de phase et la fin', () {
      final P = construireSeance(FormatCardio.fractionne, Machine.tapis, reglagesDe(FormatCardio.fractionne, 1));
      expect(ou(P, 0).phase!.type, TypePhase.echauf);
      expect(ou(P, 299.9).phase!.type, TypePhase.echauf);
      expect(ou(P, 300).phase!.type, TypePhase.effort);
      expect(ou(P, 300).reste, 60);
      expect(ou(P, 360).phase!.type, TypePhase.recup);
      expect(changements(P)[0], 300);
      expect(ou(P, 1e6).fini, isTrue);
    });
    test('bilan : temps d\'effort et tours terminés', () {
      final P = construireSeance(FormatCardio.fractionne, Machine.tapis, reglagesDe(FormatCardio.fractionne, 1));
      expect(bilanCardio(P, 300 + 60 + 90 + 30), (minutes: 8, effort: 90, tours: 1)); // deux efforts entamés, un fini
    });
    test('partage : encodé dans le format des séances partagées, puis relu à l\'identique', () {
      final s = SeanceCardio('Rameur du mardi', FormatCardio.fractionne, Machine.ram, 2, reglagesDe(FormatCardio.fractionne, 2).avec({'effort': 75}));
      final ex = encoderCardio(s);
      expect(ex.length, lessThanOrEqualTo(12));
      for (final e in ex) {
        expect(e['id'], matches(RegExp(r'^[A-Za-z0-9]{1,20}$')));
        expect(e['s'], greaterThanOrEqualTo(1));
        expect(e['r'], lessThanOrEqualTo(1000));
      }
      expect(decoderCardio(s.nom, jsonDecode(jsonEncode(ex))), s);
      expect(decoderCardio('x', [{'id': 'dc', 's': 3, 'r': 8}]), isNull);
    });
  });

  group('cardio : nouveaux formats', () {
    test('4×4 norvégien : 4 min d\'effort, 3 min de récupération, 10 min d\'échauffement', () {
      final P = construireSeance(FormatCardio.norvegien, Machine.tapis, reglagesDe(FormatCardio.norvegien, 1));
      expect(P.where((p) => p.type == TypePhase.effort).map((p) => p.duree), [240, 240, 240]);
      expect(P.where((p) => p.type == TypePhase.recup), hasLength(2));
      expect((P[0].type, P[0].duree), (TypePhase.echauf, 600));
    });
    test('30/30 : blocs de tours égaux, pause entre les blocs', () {
      final P = construireSeance(FormatCardio.trente, Machine.velo, reglagesDe(FormatCardio.trente, 2));
      expect(P.where((p) => p.type == TypePhase.effort), hasLength(24));
      expect(P.where((p) => p.type == TypePhase.pause), hasLength(1));
    });
    test('pyramide : monte jusqu\'au sommet puis redescend', () {
      final P = construireSeance(FormatCardio.pyramide, Machine.ram, reglagesDe(FormatCardio.pyramide, 1));
      expect(P.where((p) => p.type == TypePhase.effort).map((p) => p.duree), [30, 60, 90, 120, 90, 60, 30]);
      expect(P.firstWhere((p) => p.titre == 'Sommet').duree, 120);
    });
    test('sprints en côte : seulement sur tapis, vélo ou stairmaster, consigne de pente', () {
      expect(machinesDe(FormatCardio.cote), [Machine.tapis, Machine.velo, Machine.stair]);
      final P = construireSeance(FormatCardio.cote, Machine.tapis, reglagesDe(FormatCardio.cote, 0));
      expect(P.where((p) => p.type == TypePhase.effort), hasLength(6));
      expect(P.firstWhere((p) => p.type == TypePhase.effort).consigne, contains('Inclinaison'));
    });
    test('endurance à paliers : 3 paliers d\'intensité croissante', () {
      final P = construireSeance(FormatCardio.paliers, Machine.ellip, reglagesDe(FormatCardio.paliers, 1)).where((p) => p.type == TypePhase.continu).toList();
      expect(P.map((p) => p.titre), ['Palier 1 sur 3', 'Palier 2 sur 3', 'Palier 3 sur 3']);
      expect(P.map((p) => p.rpe), ['RPE 3', 'RPE 4', 'RPE 5']);
      expect(P.fold<int>(0, (s, p) => s + p.duree), 30 * 60);
    });
    test('partage : les nouveaux formats voyagent aussi', () {
      for (final f in [FormatCardio.norvegien, FormatCardio.trente, FormatCardio.pyramide, FormatCardio.cote, FormatCardio.paliers]) {
        final s = SeanceCardio('x', f, Machine.tapis, 1, reglagesDe(f, 1));
        final ex = encoderCardio(s);
        for (final e in ex) {
          expect(e['s'], lessThanOrEqualTo(20));
          expect(e['r'], lessThanOrEqualTo(1000));
        }
        expect(decoderCardio('x', ex), s);
      }
    });
  });

  group('réglages et compte', () {
    test('durée visée : 20 min de fractionné, mise en route comprise', () {
      final r = reglagesPour(FormatCardio.fractionne, 1, 20);
      expect((dureeTotale(construireSeance(FormatCardio.fractionne, Machine.velo, r)) / 60 - 20).abs(), lessThanOrEqualTo(2));
    });
    test('niveau proposé selon la régularité', () {
      expect([niveauDe(null), niveauDe(0), niveauDe(2), niveauDe(4)], [1, 0, 1, 2]);
    });
    test('séance enregistrée (SEANCES_CARDIO) et séance faite (CARDIO), comme le site', () {
      final s = SeanceCardio('Vélo du jeudi', FormatCardio.endurance, Machine.velo, 0, reglagesDe(FormatCardio.endurance, 0));
      final r = creerSeanceCardio({'A': {}, 'SEANCES_CARDIO': [{'nom': 'Autre', 'f': 'tabata', 'm': 'ram', 'n': 1, 'r': {}}]}, s);
      expect(r.i, 1);
      expect((r.doc['SEANCES_CARDIO'] as List)[1], {'nom': 'Vélo du jeudi', 'f': 'endurance', 'm': 'velo', 'n': 0, 'r': s.r.versJson()});
      expect(SeanceCardio.depuis((r.doc['SEANCES_CARDIO'] as List)[1]), s);
      expect(SeanceCardio.depuis((r.doc['SEANCES_CARDIO'] as List)[0])!.r, reglagesDe(FormatCardio.tabata, 1));
      final d = noterCardio(r.doc, nom: 'Vélo du jeudi', f: FormatCardio.endurance, m: Machine.velo, min: 20, effort: 1140, ts: 1000, ref: 'b1');
      expect(d['CARDIO'], [{'nom': 'Vélo du jeudi', 'f': 'endurance', 'm': 'velo', 'min': 20, 'effort': 1140, 'ts': 1000, 'ref': 'b1'}]);
      expect(modifierSeanceCardio(d, 1, 'Pas le bon nom', s), isA<String>());
    });
  });

  testWidgets('le minuteur annonce les phases, se met en pause et renvoie le temps écoulé', (t) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    var maintenant = DateTime(2026, 12, 3, 18);
    final P = construireSeance(FormatCardio.fractionne, Machine.velo, reglagesDe(FormatCardio.fractionne, 0));
    num? fin = -1;
    await t.pumpWidget(MaterialApp(
      theme: themeOxa(Brightness.light),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => fin = await Navigator.of(context).push<num>(MaterialPageRoute(builder: (_) => EcranMinuteur(phases: P, titre: 'Test', horloge: () => maintenant))),
          child: const Text('go'),
        ),
      ),
    ));
    await t.tap(find.text('go'));
    /* le minuteur se rafraîchit sans arrêt : pas de pumpAndSettle tant qu'il tourne */
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Échauffement'), findsOneWidget);
    expect(find.text('5:00'), findsOneWidget);
    maintenant = maintenant.add(const Duration(seconds: 301));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Effort'), findsOneWidget);
    expect(find.text('1 / 6'), findsOneWidget);
    await t.tap(find.byTooltip('Pause'));
    await t.pump();
    expect(find.text('EN PAUSE'), findsOneWidget);
    maintenant = maintenant.add(const Duration(minutes: 10)); // la pause ne compte pas
    await t.tap(find.byTooltip('Reprendre'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Effort'), findsOneWidget);
    await t.tap(find.text('Arrêter'));
    await t.pumpAndSettle(); // en pause le temps de confirmer
    await t.tap(find.widgetWithText(TextButton, 'Arrêter').last);
    await t.pumpAndSettle();
    expect(fin, closeTo(301, 1));
  });
}
