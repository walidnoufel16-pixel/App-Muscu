# Oxa mobile (Flutter)

L'appli iOS et Android d'Oxa. À terme, elle remplace l'appli web ; le site reste une vitrine
avec les liens vers l'App Store et le Play Store.

**Version actuelle : mode Suivi, et le mode Guidé sans Oxa Plan (profil sportif, mise en route, séance du jour, avis d'Oxa, bilan de la semaine, « Créer une séance pour moi »), cardio guidé, séances combinées, agenda (vues Semaine et Mois), défis entre amis et badges.** « Créer mon compte » comme sur le site : un surnom et une adresse
facultative, compte créé sans mot de passe (connexion anonyme), l'adresse confirmée par un code
(`lib/logique/inscription.dart`, `ecrans/adresse.dart`, aussi depuis Profil pour un compte sans adresse).
Le document rangé à la création est celui du site : mode Suivi verrouillé (`A.suiviSeul`), accueil du site
passé, Mes séances vide ; le compte marche aussi sur le site.
« J'ai déjà un compte » : connexion par code reçu par mail (comptes du site), « Mes
séances » (prochaine séance, dernière fois), puis la séance : charge proposée et pourquoi,
précédent, record, séries à cocher, minuteur de repos. « Terminer la séance » range la séance
dans le compte, comme le site (journaux dans LOG, ligne du jour dans HIST) : elle apparaît dans
Progrès sur le site. La séance en cours est gardée sur le téléphone jusqu'à la fin.
« Nouvelle séance » : un nom, puis les exercices choisis dans le catalogue (recherche, filtre par
muscle, photos). Le crayon de la séance la modifie (nom, exercices ajoutés, retirés, réordonnés) ou la
supprime, avec les mêmes règles que le site (`lib/logique/seances.dart`) : elle apparaît aussi sur le site.
Trois onglets comme sur le site : Séances, Repas (« Bientôt » en attendant le lot 2), Progrès. Le Profil s'ouvre par
l'avatar en haut à droite (`ecrans/avatar_profil.dart`) : pseudo, profil sportif, matériel, mode Suivi / Guidé, rappels
(notifications locales posées d'avance, `lib/logique/rappels.dart` et `donnees/notifications.dart`, mêmes règles que la
fonction Edge `rappels`), « Inviter un ami », le blog, déconnexion, suppression du compte par la fonction Edge `oublier`.

Lot 1 (navigation et compléments) : partager une séance par un code et en importer une, seulement dans Mes séances
(`lib/logique/partage.dart`, table `seances_partagees` et fonction `lire_seance` comme le site) ; défis entre amis
créés, rejoints, quittés, avec l'envoi de mon score (`lib/logique/defis.dart`) ; vue Semaine de l'agenda ; en mode
Guidé seulement, « Comment tu te sens ? », l'effort visé (RPE 8) et « C'était comment ? » à la fin de chaque exercice
(`lib/logique/forme.dart`, la charge proposée suit la forme du jour).

L'accueil Séances (`ecrans/accueil_suivi.dart`, comme `web/components/repere/accueil-suivi.tsx`), au-dessus de
Mes séances, sauf pour un compte qui n'a encore rien fait : la semaine en anneaux (fait, commencé, prévu sur le site,
manqué) avec la série de semaines et l'objectif (`lib/logique/agenda.dart`, une séance en cours ne compte pas),
puis la récupération des muscles en lecture seule, avec sa feuille (`lib/logique/recuperation.dart` : etatGroupes
et efforts d'endurance, mêmes cas de test que le site ; silhouettes `assets/corps.json` copiées par
`outils/exporter-exercices.mjs`). Toucher un jour fait relit ses séances.

Sous Mes séances, le corps pour composer une séance par muscles (`ecrans/corps_du_jour.dart`, comme `CorpsDuJour`
du site) : « Envie d'autre chose ? Choisis tes muscles du jour » (ou « Qu'est-ce que tu travailles aujourd'hui ? »
sans séance), de face ou de dos, teinté par les séries des 7 derniers jours, avec « Pas encore cette semaine ».
Toucher des muscles propose leurs exercices rangés par rôle (Base, Complément, Isolation, Gainage), et ceux qu'on
coche ouvrent la création de séance, préremplie avec le nom des muscles (`lib/logique/muscles_du_jour.dart` :
`roleDe`, `exosParMuscle`, `parRole`, mêmes cas de test que le site). Les exercices proposés suivent le matériel
du Profil, rappelé sur une ligne « Matériel disponible · Modifier ». Tant que le sexe n'est pas réglé, « Sur quel corps
afficher tes muscles ? » remplace le corps (ChoixSilhouette du site) ; le choix remplit Profil › Sexe.

Profil › Mon matériel (`ecrans/materiel.dart`, comme `mon-materiel.tsx`) : où tu t'entraînes, puis barre de traction,
TRX, kettlebell et élastiques, dans les mêmes champs du compte que le site (`A.materiel`, `A.barre`, `A.trx`, `A.acc`).
Le filtre (`lib/logique/materiel.dart` : `selDeclare`, `exoFiltre`, mêmes cas de test que `salle-street.test.ts` et
`premiere-seance.test.ts`) part du matériel du site pour un compte qui ne l'a jamais réglé (salle complète, barre de
traction) et retire les exercices des machines absentes. « Ma salle » (`ecrans/ma_salle.dart`, comme `ma-salle.tsx`), en
salle complète et en home gym : les machines et postes par zone (`assets/salle.json`, POSTES et ZONES_SALLE de
`web/lib/data/salle.ts` copiés par `outils/exporter-exercices.mjs`), à décocher quand ils manquent, « Toutes », « Aucune »,
photo en grand ; même champ du compte que le site (`A.sansPostes`, `lib/logique/salle.dart`, mêmes cas de test).
Profil › Profil sportif (`ecrans/profil_sportif.dart`, comme `profil-sportif.tsx`) : sexe, âge, taille et poids,
objectif, niveau, séances par semaine et durée, muscles prioritaires, autres sports, dans les mêmes champs du compte que
le site (`A.sexe`, `A.profil`, `A.objectif`, `A.regularite`, `A.objHebdo`, `A.duree`, `A.prio`, `A.sport` ; le poids s'ajoute
aussi aux pesées de Progrès). Toucher une ligne ouvre sa question ; ce qui change est rangé en refermant la feuille
(`lib/logique/profil_sportif.dart`, mêmes règles que le site).

Mode Guidé, étape 1 (sans Oxa Plan : ni questionnaire, ni programme sur 8 semaines). Passer en Guidé dans Profil ouvre
la mise en route (`ecrans/mise_en_route.dart`, comme `accueil-premier.tsx`) ; elle s'ouvre aussi d'elle-même pour un compte
en Guidé qui ne l'a ni faite ni remise à plus tard (`A.accueil`, `A.accueilPasse`). Bienvenue, le profil sportif une question
par écran avec le matériel et les zones à ménager (`A.blessure`), puis « Tu t'es entraîné ces dernières 48 h ? » : les muscles
déclarés comptent dans la récupération (`A.avant`), sans fausse séance dans l'historique. « Plus tard » la referme pour de bon.
La fin, comme Fin du site : les muscles prêts et ceux qui récupèrent, ta première séance proposée (ou repos : cardio doux,
« Programmer demain »), « Des muscles à ne pas travailler ? » (`A.recoSans`, la proposition change tout de suite),
« Je choisis mes muscles » (le corps du jour), puis Mes séances.

Mode Guidé, étape 2 : la séance du jour proposée par Oxa (`ecrans/seance_du_jour.dart`, comme CarteDuJour et CarteReco de
`accueil-entrainement.tsx`), en tête de l'onglet Séances, sous la semaine et la récupération ; l'accueil Suivi reste
pour le mode Suivi. Une séance d'Oxa commencée et pas finie (« Reprendre »), une séance programmée aujourd'hui sur le site
(« Commencer »), déjà faite (bravo, « Programmer demain »), sinon la proposition : « Voir la séance », « Autre idée »,
« Ignorer aujourd'hui » ; un jour de repos (rythme, récupération) : « Cardio doux » (le cardio guidé en endurance douce), « Séance quand même », « Programmer demain ».
La proposition (`lib/logique/recommandation.dart` : recommander, recoDuJour, recoPour avec l'agenda du site, muscles écartés)
suit la récupération, le niveau, le rythme, les activités ; la séance (`lib/logique/assistant.dart` : construireCases,
seancePour, zones à ménager, lombaires qui récupèrent) suit le profil sportif et le matériel, avec le même hasard que le
site : mêmes réglages, même séance (vérifié dans les tests). L'aperçu (`ecrans/apercu_seance.dart`) montre l'échauffement
(`lib/logique/echauffement.dart`) et les exercices avec leur rôle (`lib/logique/roles.dart`), chacun remplaçable par une
variante (`lib/logique/variantes.dart`). « Commencer » la range comme le site (SEANCES, `auto` et `gen`, hors de Mes séances
tant qu'on ne la garde pas) et l'ouvre dans l'écran de séance, qui l'enregistre comme les autres ; « Garder dans Mes séances » ;
« Programmer demain » la pose dans l'agenda du site (AGENDA, avec le rappel habituel). La veille d'une sortie dure du plan
de course (Oxa Run, courseDureLe), les jambes sont écartées.

Mode Guidé, étape 3. « Créer une séance pour moi » (`ecrans/creer_seance.dart`, comme `web/app/entrainement/assistant`, onglet
Muscu) : les muscles (Full body, Haut du corps, Bas du corps, sur le corps ou en liste, avec ceux travaillés au passage), la
suggestion d'Oxa sur ce choix (avisMuscles : « + Lombaires », « + Dos »…, ou « À savoir » pour un muscle qui récupère), le
matériel du Profil, la durée et l'objectif ; la séance est construite par seancePour (même hasard que le site) et s'ouvre dans
l'aperçu : « Commencer », « Garder dans Mes séances », « Programmer un jour » (agenda du site, à la date choisie). Une suggestion
refusée (« Non merci ») est rangée avec la séance (`avisIgnores`) et ne revient plus. L'assistant s'ouvre depuis « Je choisis
mes muscles » de la mise en route et, en mode Guidé, depuis le corps de Mes séances (« Créer ma séance » avec les muscles cochés ;
en Suivi, le corps ouvre toujours le choix des exercices).
L'avis d'Oxa (`ecrans/avis_oxa.dart`, comme `avis-seance.tsx`) dans l'aperçu et dans l'éditeur de séance en mode Guidé : deux
conseils à la fois (récupération, zones à ménager, volume, équilibre, ordre, réglages), chacun avec son bouton (retirer, ajouter,
remplacer, déplacer, ajuster) et « Ignorer » ; l'éditeur montre alors séries, répétitions et repos, et enregistre ce que l'avis a
réglé. Pas de conseil d'équilibre sur une séance qu'Oxa vient de construire. Logique : `lib/logique/avis_seance.dart`, mêmes cas
de test que `avis-seance.test.ts`, blocs cardio des séances combinées compris (la durée les compte, « Du cardio intense avant
les jambes » et « Mettre le cardio à la fin ») ; le gabarit en cases du composeur guidé, `gabarit.ts`, n'est pas repris.
Le bilan de la semaine (`ecrans/bilan_semaine.dart`, comme `bilan-semaine.tsx`), le lundi et le mardi en tête de Progrès :
séances sur l'objectif en anneau, record, muscle le plus travaillé, celui à travailler ; en feuille, les séries par muscle face à
la cible du niveau, les records, les protéines si elles sont notées sur le site, et « Partager ma semaine » (copie le texte).
Logique : `lib/logique/bilan_semaine.dart`, mêmes cas de test que le bilan de `gains-rapides.test.ts`.

Progrès (`lib/logique/progres.dart`, mêmes calculs et cas de test que `web/app/progres`) :
la semaine (série de semaines, objectif, séries comparées à la semaine d'avant, calendrier de 4 semaines),
les séries par muscle sur 7 jours, la progression par exercice (charge, séries, 1RM estimé, « Prochaine fois »)
et les records. Toucher un jour du calendrier ouvre ses séances relues comme sur le site (`ecrans/jour.dart`),
avec « Retirer de mon historique » après confirmation (`lib/logique/retirer.dart`, mêmes règles et cas de test
que `retirerDeHistorique`). Le poids du corps (`lib/logique/poids.dart`, comme SectionPoids du site) : « Suivre mon poids »
tant qu'aucune pesée n'est notée, puis la courbe des pesées et « Noter » (A.poids, une par jour, les 120 dernières, entre
30 et 300 kg ; le poids du Profil suit). En bas, en lecture seule (`ecrans/defis_badges.dart`, comme `defis.tsx` et `motivation.tsx`,
sans partage ni animations) : les défis entre amis suivis par le compte (`A.defis`, lus sur le serveur par `lire_defi` :
jours restants, progression, rang, classement en feuille ; on les crée et les rejoint sur le site) et les badges, obtenus
d'abord, avec leur progression ou leur date (`A.badges`, notée par le site). Logique : `lib/logique/defis.dart` (mêmes cas de test
que `defis.test.ts`) et `lib/logique/badges.dart` (la partie badges de `motivation.ts`, mêmes cas de test).

Cardio guidé (`ecrans/cardio.dart`, logique `lib/logique/cardio.dart`, mêmes cas de test que `cardio.test.ts`). « Séance cardio »
sous Mes séances, ou « Cardio doux » d'un jour de repos (en endurance douce) : les réglages comme `reglages-cardio.tsx` (le résumé
et la frise, la machine, le style parmi les neuf formats, la durée, l'intensité, les durées en détail), un nom, puis « Enregistrer »
ou « Créer et démarrer » (SEANCES_CARDIO, comme l'assistant du site). Les séances cardio enregistrées sont listées sous Mes séances.
Le minuteur plein écran comme `minuteur.tsx` : la phase, le chrono en anneau, l'effort conseillé (RPE), la consigne, la suivante ;
un signal sonore et une vibration à chaque changement de phase, un décompte 3-2-1 ; pause, phase passée, « Arrêter » (au-delà d'une
minute, ce qui est fait est gardé). Le temps se calcule depuis l'heure de départ : il reste juste après un passage en arrière-plan
(l'écran n'est pas maintenu allumé). La séance faite est notée dans CARDIO comme le site, puis le bilan (minutes, minutes à l'effort,
tours, séances cardio sur 7 jours).

Séances combinées (`lib/logique/combinee.dart`, mêmes cas de test que `combinee.test.ts`) : les blocs cardio (`blocs` de SEANCES)
à leur place entre les exercices dans l'écran de séance, lancés dans le cardio guidé et notés « fait aujourd'hui » (CARDIO avec `ref`,
comme le site) ; dans l'éditeur, « Ajouter un bloc cardio » (à la fin, sans échauffement après des exercices), le déplacer avec sa
poignée, le régler d'une touche, le retirer.

L'agenda, vue Mois (`ecrans/agenda.dart`, comme la vue Mois de `web/app/entrainement/agenda`), par le calendrier de Mes séances :
des points sous les jours (fait, prévu, manqué, Oxa Run, autre activité), un mois après l'autre ; toucher un jour montre ses séances
faites, programmées ou manquées, et « Programmer une séance » y pose une séance de Mes séances (AGENDA, avec le rappel habituel pour
un jour à venir). Logique : `lib/logique/agenda.dart` complété (programmer, retirer, déplacer, variante d'un jour, rappels, nom
court, mêmes cas de test que `agenda.test.ts`). Pas de vue Semaine ni de réglage des rappels (sur le site).

- Même projet Supabase que le site : table `etats`, un document JSON par compte.
- `lib/logique/` : logique pure, reprise de `web/lib/logic/` avec les mêmes cas de test
  (`mode.ts`, la charge proposée de `core.ts`, l'historique de `historique.ts`, la séance du jour de
  `recommandation.ts`, `assistant.ts`, `generer-seance.ts`, `roles.ts`, `echauffement.ts`, `variantes.ts`, `avis-seance.ts`,
  `bilan-semaine.ts`, `cardio.ts`, `combinee.ts`, `agenda.ts`, `defis.ts`, les badges de `motivation.ts`).
- Pour écrire, l'appli relit le document du compte juste avant et n'y change que ce qu'on vient de faire
  (séance faite, séance créée, modifiée ou supprimée, séance d'Oxa rangée ou programmée (avec ses avis refusés), séance retirée de l'historique,
  séance cardio enregistrée ou faite, blocs cardio d'une séance combinée, séance programmée dans l'agenda).
- `assets/exercices.json` : copie du catalogue du site (avec horsIA et côté par côté, pour les séances construites), à régénérer après chaque changement :
  `node outils/exporter-exercices.mjs` (la CI vérifie qu'elle est à jour). Il copie aussi les textes
  des fiches (`assets/fiches.json`).
- `assets/photos/` et `assets/photos.json` : la vignette de chaque exercice (la même que sur le
  site), en WebP ; `assets/fiche/` : les photos en grand de la fiche (photo unique et duo
  départ / fin qui s'anime, 10,7 Mo). À régénérer après un changement de photos : `python3 -I outils/exporter-photos.py`.
  Les photos Unsplash ne sont pas copiées : l'appli les affiche depuis leurs serveurs.

```bash
flutter test
flutter analyze
flutter run
```

Identifiant de l'appli : `app.oxafit.oxa` (modifiable tant que rien n'est publié).

Oxa Run (`ecrans/course.dart`, comme `web/components/repere/course.tsx` et `web/app/entrainement/course/page.tsx`) : sa seule
porte est la rubrique « Oxa Run » de « Plus d'entraînements » (deux modes, juste après Oxa Street). Sans plan : « Prépare une
course » et le questionnaire (10 km, semi, marathon ou Hyrox ; catégorie et machines pour Hyrox ; chrono récent, « Je débute » ou
« Pas encore 30 min » ; sorties et jours de la semaine ; renfo). Le plan (COURSE) pose ses sorties dans l'agenda du site et
range ses séances de renfo dans Mes séances. L'écran du plan : niveau actuel, objectif, allures, la semaine, « Sortie libre »,
pause et reprise, « Modifier mon plan », tout le plan, suppression. Une séance : son déroulé, le minuteur guidé (phases libres
« Km fini », « Atelier fini » pour Hyrox) et « Noter ». La saisie d'une sortie (SORTIES) n'existe que là ; elle allège la semaine
suivante si elle est trop dure ou douloureuse, et relève les allures. Logique : `lib/logique/course.dart`, comparée à la
référence calculée par le site (`test/course_site.json`, écrite par `web/tests/course-mobile.test.ts`).
