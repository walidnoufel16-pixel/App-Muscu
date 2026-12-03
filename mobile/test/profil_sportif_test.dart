// Le profil sportif et la mise en route du mode Guidé : mêmes règles que web/components/repere/profil-sportif.tsx
// (niveauDe, profilMinimal, resumeCalcul, lignesProfil, EditeurProfil) et accueil-premier.tsx (Question, Avant48,
// « Plus tard »).
import 'package:flutter_test/flutter_test.dart';
import 'package:oxa/logique/profil_sportif.dart';
import 'package:oxa/logique/recuperation.dart' show effortsDeclares;

Map<String, dynamic> a(Map<String, dynamic> d) => d['A'] as Map<String, dynamic>;

void main() {
  group('lecture', () {
    test('niveau : 0 et 1 = je débute ou je reprends', () {
      expect(niveauDe({}), isNull);
      expect(niveauDe({'regularite': 0}), 1);
      expect(niveauDe({'regularite': 1}), 1);
      expect(niveauDe({'regularite': 3}), 3);
    });
    test('profil minimal : objectif, niveau et séances par semaine', () {
      expect(profilMinimal({'objectif': 0, 'regularite': 2}), isFalse);
      expect(profilMinimal({'objectif': 0, 'regularite': 2, 'objHebdo': 3}), isTrue);
    });
    test('« Calculée pour »', () {
      expect(resumeCalcul({'regularite': 2, 'objectif': 0}), 'régulier · muscle · 45 min');
      expect(resumeCalcul({'objectif': 1, 'duree': 60}), 'force · 60 min');
      expect(resumeCalcul({}, duree: 30), '30 min');
    });
    test('les 8 lignes, à compléter tant qu\'il n\'y a pas de réponse', () {
      final l = lignesProfil({});
      expect(l.map((x) => x.n), ['Sexe', 'Âge', 'Taille et poids', 'Objectif', 'Niveau', 'Séances par semaine', 'Muscles prioritaires', 'Autres sports']);
      expect(l.every((x) => x.v == null), isTrue);
      expect(resumeSportif({}), isNull);
    });
    test('les lignes remplies', () {
      final l = lignesProfil({
        'sexe': 1,
        'profil': {'Âge': 28, 'Taille': 168},
        'poids': [['2026-11-30', 61.5]],
        'objectif': 2,
        'regularite': 0,
        'objHebdo': 3,
        'prio': [0, 9],
        'sport': [0],
      });
      expect(l.map((x) => x.v), [
        'Femme', '28 ans', '168 cm · 61,5 kg', "M'affiner", 'Débutant', '3 · 45 min', 'Fessiers et ischio-jambiers', 'Aucun',
      ]);
      expect(resumeSportif({'sexe': 0}), 'Homme');
    });
    test('muscles prioritaires dans l\'ordre du sexe', () {
      expect(groupesDe({'sexe': 0}).first, 'Pectoraux');
      expect(groupesDe({'sexe': 1}).first, 'Fessiers et ischio-jambiers');
      expect(groupesDe({}).first, 'Dos');
    });
  });

  group('réglages : seul le champ change', () {
    final doc = {'A': {'mode': 'guide', 'materiel': 2}, 'SEANCES': [], 'HIST': []};
    test('objectif, niveau, rythme', () {
      final d = choisirDuree(choisirSeancesSemaine(choisirNiveau(choisirObjectif(doc, 1), 2), 4), 60);
      expect(a(d), {'mode': 'guide', 'materiel': 2, 'objectif': 1, 'regularite': 2, 'objHebdo': 4, 'duree': 60});
      expect(d['SEANCES'], same(doc['SEANCES']));
    });
    test('« Suivant » sur le rythme : 45 min vaut réponse, une durée choisie reste', () {
      expect(a(validerRythme(doc))['duree'], 45);
      expect(a(validerRythme(choisirDuree(doc, 30)))['duree'], 30);
    });
    test('âge et taille bornés, poids ajouté à la courbe de Progrès', () {
      expect(a(reglerAge(doc, 8))['profil'], {'Âge': 12});
      expect(a(reglerTaille(reglerAge(doc, 31), 300))['profil'], {'Âge': 31, 'Taille': 230});
      final d = reglerPoids({'A': {'poids': [['2026-12-01', 80]]}}, '2026-12-03', 79.5);
      expect(a(d)['profil'], {'Poids': 79.5});
      expect(a(d)['poids'], [['2026-12-01', 80], ['2026-12-03', 79.5]]);
      expect(poidsDe(a(d)), 79.5);
    });
    test('valeurs de départ des compteurs', () {
      expect(ageDe({}), 30);
      expect(tailleDe({'sexe': 1}), 165);
      expect(tailleDe({}), 177);
      expect(poidsDe({}), 70);
    });
    test('muscles prioritaires : deux au maximum, le plus ancien part', () {
      var d = basculerPrio(doc, 0);
      d = basculerPrio(d, 3);
      d = basculerPrio(d, 5);
      expect(a(d)['prio'], [3, 5]);
      expect(a(basculerPrio(d, 3))['prio'], [5]);
    });
    test('autres sports : trois au maximum, « Aucun » les retire, le dernier retiré laisse « Aucun »', () {
      var d = basculerSport(doc, 1);
      expect(aucunSport(a(d)), isFalse);
      d = basculerSport(basculerSport(basculerSport(d, 2), 3), 4);
      expect(a(d)['sport'], [2, 3, 4]);
      expect(a(basculerSport(d, 0))['sport'], [0]);
      expect(a(basculerSport(basculerSport(doc, 5), 5))['sport'], [0]);
      expect(aucunSport({'sport': [0]}), isTrue);
    });
    test('zones à ménager : « Rien », puis triées', () {
      expect(rienAMenager(a(basculerGene(doc, -1))), isTrue);
      expect(a(basculerGene(basculerGene(doc, 2), 0))['blessure'], [0, 2]);
      expect(a(basculerGene(basculerGene(doc, 2), 2))['blessure'], <int>[]);
    });
  });

  group('mise en route', () {
    test('s\'ouvre d\'elle-même en Guidé, ni faite ni remise à plus tard', () {
      expect(miseEnRouteAOuvrir({}), isTrue);
      expect(miseEnRouteAOuvrir({'mode': 'suivi'}), isFalse);
      expect(miseEnRouteAOuvrir({'mode': 'guide', 'accueil': true}), isFalse);
      expect(miseEnRouteAOuvrir({'mode': 'guide', 'accueilPasse': true}), isFalse);
      expect(miseEnRouteAOuvrir(null), isFalse);
    });
    test('objectif, niveau et rythme demandent une réponse', () {
      expect(questionRepondue('objectif', {}), isFalse);
      expect(questionRepondue('niveau', {'regularite': 2}), isTrue);
      expect(questionRepondue('rythme', {}), isFalse);
      expect(questionRepondue('age', {}), isTrue);
      expect(questions.length, 10);
    });
    test('les 48 h : dans la récupération (A.avant), sans séance dans l\'historique', () {
      final doc = {'A': {'objectif': 0, 'regularite': 2, 'objHebdo': 3}, 'HIST': []};
      final d = terminerMiseEnRoute(doc, '2026-12-03', 1, ['pec', 'tri']);
      expect(a(d)['avant'], {'d': '2026-12-02', 'm': ['pec', 'tri']});
      expect(a(d)['accueil'], isTrue);
      expect(a(d)['miseEnRoute'], isTrue);
      expect(d['HIST'], isEmpty);
      expect(effortsDeclares(a(d)['avant']).map((e) => e.jours), [2]);
    });
    test('« Non » efface une ancienne déclaration ; profil incomplet : pas de miseEnRoute', () {
      final d = terminerMiseEnRoute({'A': {'avant': {'d': '2026-11-01', 'm': ['dos']}}}, '2026-12-03', 0, const []);
      expect(a(d).containsKey('avant'), isFalse);
      expect(a(d)['accueil'], isTrue);
      expect(a(d).containsKey('miseEnRoute'), isFalse);
    });
    test('« Plus tard » : accueilPasse, sauf si l\'accueil est déjà fait', () {
      expect(a(passerMiseEnRoute({'A': {}}))['accueilPasse'], isTrue);
      expect(a(passerMiseEnRoute({'A': {'accueil': true}})).containsKey('accueilPasse'), isFalse);
    });
    test('les muscles des 48 h : ischios avec les fessiers', () {
      expect(nomAvant('isc'), 'Ischios et fessiers');
      expect(musclesAvant, isNot(contains('avb')));
    });
  });
}
