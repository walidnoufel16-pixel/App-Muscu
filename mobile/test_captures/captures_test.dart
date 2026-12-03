// Captures temporaires à 390 px de large (cardio, séance combinée, agenda, défis et badges), générées par la CI.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oxa/donnees/compte.dart';
import 'package:oxa/ecrans/agenda.dart';
import 'package:oxa/ecrans/cardio.dart';
import 'package:oxa/ecrans/defis_badges.dart';
import 'package:oxa/ecrans/editer_seance.dart';
import 'package:oxa/ecrans/seance.dart';
import 'package:oxa/logique/cardio.dart';
import 'package:oxa/logique/combinee.dart';
import 'package:oxa/logique/defis.dart';
import 'package:oxa/logique/mode.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final auj = jourDe(DateTime.now());
String j(int k) => decaler(auj, k);

class CompteLocal extends Compte {
  CompteLocal(this.doc) : super(SupabaseClient('https://exemple.supabase.co', 'sb_publishable_test', authOptions: const AuthClientOptions(autoRefreshToken: false))) {
    pseudo = 'Walid';
    etat = Etat.depuis(doc);
  }
  Map<String, dynamic> doc;
  @override
  Future<Defi?> lireDefi(String code) async => Defi.depuis({
        'code': code, 'nom': 'Décembre au top', 'type': 'seances', 'cible': 12, 'debut': j(-10), 'fin': j(18),
        'participants': [
          {'pseudo': 'Sam', 'score': 7, 'moi': false},
          {'pseudo': 'Walid', 'score': 5, 'moi': true},
          {'pseudo': 'Inès', 'score': 3, 'moi': false},
        ],
      });
}

Map<String, dynamic> ligne(String d, String nom, Map<String, List<num>> ex, [num vol = 4000]) => {'d': d, 's': 'L|0', 'nom': nom, 'vol': vol, 'ser': 12, 'ex': ex};

Future<void> polices() async {
  final racine = Platform.environment['FLUTTER_ROOT'] ?? '';
  final dossier = '$racine/bin/cache/artifacts/material_fonts';
  Future<void> charger(String famille, List<String> fichiers) async {
    final l = FontLoader(famille);
    for (final f in fichiers) {
      final x = File('$dossier/$f');
      if (x.existsSync()) l.addFont(Future.value(x.readAsBytesSync().buffer.asByteData()));
    }
    await l.load();
  }

  await charger('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf', 'Roboto-Light.ttf']);
  await charger('MaterialIcons', ['MaterialIcons-Regular.otf']);
}

Future<void> capture(WidgetTester t, Widget w, String nom, {double haut = 844, Future<void> Function()? avant}) async {
  t.view.physicalSize = Size(390 * 2, haut * 2);
  t.view.devicePixelRatio = 2;
  final th = themeOxa(Brightness.light);
  const police = TextStyle(fontFamily: 'Roboto', fontSize: 16, fontWeight: FontWeight.w600);
  await t.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: th.copyWith(filledButtonTheme: FilledButtonThemeData(style: th.filledButtonTheme.style!.copyWith(textStyle: const WidgetStatePropertyAll(police)))),
    home: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: w),
  ));
  await t.pump();
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 800)));
  await t.pump(const Duration(milliseconds: 500));
  if (avant != null) await avant();
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  await t.pump(const Duration(milliseconds: 500));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$nom.png'));
}

void main() {
  late CompteLocal c;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await polices();
  });
  setUp(() async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    c = CompteLocal({
      'A': {'mode': 'guide', 'regularite': 2, 'objectif': 0, 'defis': ['ABCDE'], 'badges': {'s1': j(-30)}},
      'SEANCES': [
        {
          'nom': 'Jambes + vélo',
          'ex': [
            {'id': 'sq', 's': 4, 'r': 6, 'p': '3 min'},
            {'id': 'sdt', 's': 3, 'r': 6, 'p': '3 min'},
            {'id': 'pr', 's': 3, 'r': 10, 'p': '2 min'},
            {'id': 'lc', 's': 3, 'r': 12, 'p': '90 s'},
          ],
          'blocs': [nouveauBloc(0, FormatCardio.fractionne, Machine.velo, 1, id: 'b0').versJson(), nouveauBloc(4, FormatCardio.endurance, Machine.velo, 0, id: 'b4').versJson()],
        },
        {'nom': 'Haut du corps', 'ex': [{'id': 'dc', 's': 3, 'r': 8, 'p': '2 min'}, {'id': 'tr', 's': 3, 'r': 8, 'p': '2 min'}]},
      ],
      'HIST': [
        ligne(j(-9), 'Haut du corps', {'dc': [100, 2400, 80, 8, 3]}),
        ligne(j(-6), 'Jambes + vélo', {'sq': [120, 2800, 95, 6, 4]}),
        ligne(j(-3), 'Haut du corps', {'dc': [105, 2500, 82.5, 8, 3]}),
        ligne(j(-1), 'Jambes + vélo', {'sq': [125, 2900, 100, 6, 4]}),
      ],
      'CARDIO': [
        {'nom': 'Fractionné · Rameur', 'f': 'fractionne', 'm': 'ram', 'min': 22, 'effort': 480, 'ts': dateDe(j(-4)).add(const Duration(hours: 18)).millisecondsSinceEpoch},
        {'nom': 'Cardio · Jambes + vélo', 'f': 'fractionne', 'm': 'velo', 'min': 20, 'effort': 480, 'ts': DateTime.now().millisecondsSinceEpoch, 'ref': 'b0'},
      ],
      'AGENDA': [
        {'id': 'a1', 'd': j(2), 'nom': 'Haut du corps', 'quoi': {'t': 'libre', 'i': 1}, 'rappel': {'veille': true, 'h': 20}},
        {'id': 'a2', 'd': j(-2), 'nom': 'Jambes + vélo', 'quoi': {'t': 'libre', 'i': 0}},
        {'id': 'a3', 'd': j(5), 'nom': 'Jambes + vélo', 'quoi': {'t': 'libre', 'i': 0}, 'hebdo': true},
      ],
      'ACTIVITES': [{'id': 'f', 'd': j(-5), 'sp': 'foot', 'min': 90, 'int': 1, 'm': ['qua']}],
      'SEANCES_CARDIO': [],
    });
    await c.chargerCatalogue();
  });

  testWidgets('cardio : réglages', (t) async {
    await capture(t, EcranCardio(compte: c), 'cardio-reglages', haut: 1500);
  });

  testWidgets('cardio : minuteur', (t) async {
    var maintenant = DateTime(2026, 12, 3, 18);
    final P = construireSeance(FormatCardio.fractionne, Machine.velo, reglagesDe(FormatCardio.fractionne, 1));
    await capture(t, EcranMinuteur(phases: P, titre: 'Fractionné · Vélo', horloge: () => maintenant), 'cardio-minuteur',
        avant: () async {
      maintenant = maintenant.add(const Duration(seconds: 318));
      await t.pump(const Duration(milliseconds: 300));
    });
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('séance combinée', (t) async {
    await capture(t, EcranSeance(compte: c, i: 0), 'seance-combinee', haut: 1700);
  });

  testWidgets('éditeur : séance combinée', (t) async {
    await capture(t, EcranEditerSeance(compte: c, i: 0), 'editeur-combinee', haut: 1200);
  });

  testWidgets('agenda', (t) async {
    await capture(t, EcranAgenda(compte: c), 'agenda', haut: 1100);
  });

  testWidgets('défis et badges', (t) async {
    await capture(
        t,
        Scaffold(
          appBar: AppBar(title: const Text('Progrès', style: TextStyle(fontWeight: FontWeight.w700))),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            SectionDefis(compte: c, e: c.etat!, auj: auj),
            GrilleBadges(compte: c, e: c.etat!, auj: auj),
          ]),
        ),
        'defis-badges',
        haut: 1100);
  });
}
