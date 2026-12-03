// Séances combinées (lib/logique/combinee.dart) : mêmes cas de test que web/tests/combinee.test.ts, puis les blocs
// dans l'avis d'Oxa (durée, « cardio intense avant les jambes ») et dans l'enregistrement de la séance.
import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/assistant.dart' show ExGen;
import 'package:oxa/logique/avis_seance.dart';
import 'package:oxa/logique/cardio.dart';
import 'package:oxa/logique/combinee.dart';
import 'package:oxa/logique/modele.dart';
import 'package:oxa/logique/seances.dart' as seances;

import 'catalogue.dart';

ExGen e(String id, [int s = 3, int r = 8, String p = '2 min']) => ExGen(id, s, r, p);
List<ExGen> get ex => [e('dc'), e('tr'), e('dmh', 3, 10, '90 s')];
BlocCardio bloc(int apres) => nouveauBloc(apres, FormatCardio.trente, Machine.velo, 1, id: 'b$apres');
List<String> ids(List<ExGen> x, List<BlocCardio> b) => [for (final y in ordre(x, b)) y.estBloc ? y.b!.id : y.e!.id];

void main() {
  group('séances combinées', () {
    test('ordre : les blocs se placent après le bon nombre d\'exercices', () {
      expect(ids(ex, [bloc(3), bloc(1)]), ['dc', 'b1', 'tr', 'dmh', 'b3']);
      expect(estCombinee([bloc(3)]), isTrue);
      expect(estCombinee([]), isFalse);
    });
    test('déplacer un bloc au début, au milieu, à la fin', () {
      expect(deplacer(ex, [bloc(3)], 3, 0).blocs[0].apres, 0);
      expect(deplacer(ex, [bloc(3)], 3, 2).blocs[0].apres, 2);
      final r = deplacer(ex, [bloc(0)], 0, 3);
      expect(r.blocs[0].apres, 3);
      expect(r.ex.map((x) => x.id), ['dc', 'tr', 'dmh']);
    });
    test('déplacer un exercice par-dessus un bloc garde le bloc à sa place relative', () {
      final r = deplacer(ex, [bloc(1)], 0, 1); // dc passe après le bloc
      expect([for (final y in ordre(r.ex, r.blocs)) y.estBloc ? 'bloc' : y.e!.id], ['bloc', 'dc', 'tr', 'dmh']);
    });
    test('durée totale : musculation + cardio', () {
      expect(dureeSeance(ex, [bloc(3)], cat), greaterThan(dureeSeance(ex, [], cat)));
    });
    test('un bloc après de la musculation n\'a pas d\'échauffement', () {
      expect(nouveauBloc(2, FormatCardio.fractionne, Machine.ram, 1).r.echauf, 0);
      expect(nouveauBloc(0, FormatCardio.fractionne, Machine.ram, 1).r.echauf, 300);
    });
    test('partage : format, machine, niveau et place voyagent', () {
      final enc = encoderBlocs([bloc(2).copie(n: 2)]);
      expect(enc[0], {'id': 'bloccardio', 's': 6, 'r': 1, 'p': '2,2'});
      final dec = decoderBlocs([{'id': 'dc', 's': 3, 'r': 8}, ...enc]);
      expect(dec, hasLength(1));
      expect((dec[0].f, dec[0].m, dec[0].n, dec[0].apres), (FormatCardio.trente, Machine.velo, 2, 2));
    });
  });

  group("parties d'une séance : soin & mobilité, musculation, cardio", () {
    ExGen s(String id) => ExGen(id, 2, 10, '30 s');
    test('partieDe : soin, muscu, cardio, bloc', () {
      expect(partieDe(Element.ex(0, s('elrot')), cat), Partie.soin);
      expect(partieDe(Element.ex(0, s('enf')), cat), Partie.soin); // posture de l'enfant : rangée dans le soin du dos
      expect(partieDe(Element.ex(0, s('dc')), cat), Partie.muscu);
      expect(partieDe(Element<ExGen>.bloc(bloc(0)), cat), Partie.cardio);
    });
    test('ranger : une nouvelle partie se place à la suite, chaque élément rejoint la sienne', () {
      /* ordre d'ajout : soin, muscu, cardio, puis un 2e soin ajouté à la fin */
      final r = ranger([s('elrot'), s('dc'), s('cbras')], [bloc(2)], cat);
      expect(ids(r.ex, r.blocs), ['elrot', 'cbras', 'dc', 'b2']);
      expect(partiesDe(r.ex, r.blocs, cat), [Partie.soin, Partie.muscu, Partie.cardio]);
      expect([for (final x in sections(r.ex, r.blocs, cat)) (x.p, x.el.length)], [(Partie.soin, 2), (Partie.muscu, 1), (Partie.cardio, 1)]);
    });
    test("l'ordre des parties suit le choix : cardio d'abord si on l'ajoute d'abord", () {
      final r = ranger([s('dc'), s('elrot')], [bloc(0)], cat);
      expect(partiesDe(r.ex, r.blocs, cat), [Partie.cardio, Partie.muscu, Partie.soin]);
    });
    test('monter / descendre une partie entière', () {
      final r = ranger([s('elrot'), s('cbras'), s('dc'), s('tr')], [bloc(4)], cat);
      final m = deplacerPartie(r.ex, r.blocs, Partie.cardio, -1, cat);
      expect(ids(m.ex, m.blocs), ['elrot', 'cbras', 'b4', 'dc', 'tr']);
      final d = deplacerPartie(m.ex, m.blocs, Partie.soin, 1, cat);
      expect(ids(d.ex, d.blocs), ['b4', 'elrot', 'cbras', 'dc', 'tr']);
      final x = deplacerPartie(d.ex, d.blocs, Partie.cardio, -1, cat);
      expect(ids(x.ex, x.blocs), ids(d.ex, d.blocs)); // déjà en tête
    });
  });

  group("l'avis d'Oxa sur une séance combinée", () {
    const sel = ['m0', 'm1', 'm2', 'm3', 'bt'];
    List<Avis> avis(BrouillonAvis l) => avisSeance(l, const ContexteAvis(sel: sel, auj: '2026-11-05'), cat);
    List<ExGen> jambes() => [e('sq', 4, 6, '3 min'), e('sdt', 3, 6, '3 min'), e('pr', 3, 10), e('lc', 3, 12)];
    test('du fractionné avant les jambes : le mettre à la fin', () {
      final l = BrouillonAvis(jambes(), blocs: [nouveauBloc(0, FormatCardio.fractionne, Machine.velo, 1, id: 'x')]);
      final a = avis(l).firstWhere((x) => x.id == 'cardio');
      expect(a.action, const ActionAvis('cardioFin'));
      appliquerAvis(l, a.action!, cat);
      expect(l.blocs.single.apres, l.ex.length);
      expect(avis(l).map((x) => x.id), isNot(contains('cardio')));
    });
    test('une endurance douce pour s\'échauffer, ou du cardio à la fin : rien à dire', () {
      expect(avis(BrouillonAvis(jambes(), blocs: [nouveauBloc(0, FormatCardio.endurance, Machine.velo, 0)])).map((x) => x.id), isNot(contains('cardio')));
      expect(avis(BrouillonAvis(jambes(), blocs: [nouveauBloc(4, FormatCardio.tabata, Machine.velo, 1)])).map((x) => x.id), isNot(contains('cardio')));
    });
    test('la durée compte les blocs : séance longue', () {
      final l = BrouillonAvis(jambes(), blocs: [nouveauBloc(4, FormatCardio.endurance, Machine.velo, 2).copie(r: reglagesDe(FormatCardio.endurance, 2).avec({'duree': 80}))]);
      expect(avis(l).map((x) => x.id), contains('long'));
      expect(avis(BrouillonAvis(jambes())).map((x) => x.id), isNot(contains('long')));
    });
    test('retirer un exercice garde le bloc à sa place', () {
      final l = BrouillonAvis(jambes(), blocs: [nouveauBloc(2, FormatCardio.fractionne, Machine.velo, 1, id: 'x')]);
      appliquerAvis(l, const ActionAvis('retirer', id: 'sq'), cat);
      expect(ids(l.ex, l.blocs), ['sdt', 'x', 'pr', 'lc']);
    });
  });

  group('enregistrer les blocs', () {
    final doc = {
      'SEANCES': [
        {
          'nom': 'Haut + cardio',
          'ex': [{'id': 'dc', 's': 3, 'r': 8, 'p': '2 min'}, {'id': 'tr', 's': 3, 'r': 8, 'p': '2 min'}],
          'blocs': [nouveauBloc(2, FormatCardio.tabata, Machine.ram, 1, id: 'z').versJson()],
        },
      ],
    };
    test('la séance lue garde ses blocs', () {
      final s = Etat.depuis(doc).seances[0]!;
      expect(s.blocs.single.f, FormatCardio.tabata);
      expect(s.blocs.single.apres, 2);
    });
    test('modifier : les blocs placés dans l\'éditeur remplacent les anciens ; aucun bloc, plus de séance combinée', () {
      final x = [const seances.ExModifie('tr', 1), const seances.ExModifie('dc', 0)];
      final d = seances.modifierSeance(doc, 0, 'Haut', x, cat, blocs: [nouveauBloc(0, FormatCardio.endurance, Machine.velo, 0, id: 'y').versJson()]);
      expect(Etat.depuis(d).seances[0]!.blocs.map((b) => (b.id, b.apres)), [('y', 0)]);
      final sans = seances.modifierSeance(doc, 0, 'Haut', x, cat, blocs: []);
      expect(((sans['SEANCES'] as List)[0] as Map).containsKey('blocs'), isFalse);
      final garde = seances.modifierSeance(doc, 0, 'Haut', x, cat);
      expect(Etat.depuis(garde).seances[0]!.blocs.single.id, 'z');
    });
    test('créer une séance combinée', () {
      final d = seances.creerSeance({}, 'Jambes + vélo', ['sq'], cat, blocs: [nouveauBloc(1, FormatCardio.fractionne, Machine.velo, 1).versJson()]);
      expect(Etat.depuis(d).seances.single!.blocs.single.r.echauf, 0);
    });
  });
}
