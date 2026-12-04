# Oxa Plan v3 — plan de refonte (web d'abord)

Document de passation pour une nouvelle session. Décidé avec Walid le 4 décembre 2026.
À lire en entier avant de commencer, avec `CLAUDE.md` (habitudes de travail).

## 0. Ce qu'on veut, en une phrase

Passer d'un plan de 8 semaines **écrit une fois par une IA** à un **coach qui construit et ajuste
le programme en continu** : un moteur de règles dans l'app construit les séances à partir de la
bibliothèque d'exercices, l'IA n'écrit plus que les textes.

### Décisions prises
- **Web d'abord.** Flutter (`mobile/`) viendra après les tests de Walid : ne pas y toucher.
- **Accès inchangé** : Oxa Plan reste réservé aux comptes que Walid autorise
  (`programme_autorise()`, `web/lib/fonctionnalites.ts`). Ce sera une option payante plus tard :
  garder **un seul point d'entrée** pour l'accès (`useProgrammeActif`) pour pouvoir le brancher
  sur un abonnement sans toucher au reste. Rien sur le paiement maintenant.
- **Plus de limite à 8 semaines** : des blocs qui s'enchaînent.
- **Temps par séance** au cœur de la construction.
- **Questionnaire plus court sans perte de qualité**.
- **Volume compté en séries effectives pondérées par muscle** (voir §3).
- **v2 reste en place** tant que Walid n'a pas validé la v3 : la v3 s'active derrière un
  interrupteur (§8). Chaque lot peut donc être fusionné en production sans risque.

### Hors périmètre
Paiement, Flutter, Oxa Street / Run / Meal, refonte visuelle générale.

## 1. Ce qui existe (à réutiliser, pas à réécrire)

| Quoi | Où |
|---|---|
| Bibliothèque d'exercices (schéma `pat`/`pat2`, matériel `eq`/`acc`/`ou`/`bt`, charge `ch`, plafonds RPE) | `web/lib/data/exercices.ts`, type `Exercice` dans `web/lib/data/types.ts` |
| Schémas moteurs → muscles | `PAT2MUSC` dans `web/lib/data/referentiels.ts` |
| Muscles principaux / secondaires d'un exercice | `web/lib/logic/muscles-cibles.ts` |
| Rôle (Base, Complément, Isolation, Gainage), polyarticulaire | `web/lib/logic/roles.ts` |
| Disponibilité matériel, préférences, remplaçant, variante | `exoDispo`, `prefOk`, `remplacant`, `variante` dans `web/lib/logic/core.ts`, `web/lib/logic/variantes.ts` |
| Progression des charges, charge de départ, RPE | `suggere`, `chargeDepart`, `departProfil`, `progressionLibre`, `rpeOf` dans `core.ts` |
| Historique durable, records | `web/lib/logic/historique.ts`, `records.ts` (`Etat.HIST`) |
| Constructeur de séance libre (durée, priorités, zones à ménager, lombaires) | `web/lib/logic/generer-seance.ts`, `assistant.ts` |
| Récupération par muscle, activités extérieures | `recommandation.ts`, `forme.ts`, `Etat.ACTIVITES` |
| Agenda (séances programmées) | `web/lib/logic/agenda.ts` |
| Questionnaire actuel | `web/lib/logic/questionnaire.ts`, `web/app/questionnaire/page.tsx` |
| Plan v2 (IA) et périodisation 8 semaines | `supabase/functions/generer/index.ts`, `week`/`phaseDe`/`periode` dans `core.ts` |
| Écrans programme | `web/app/entrainement/programme/page.tsx`, `web/components/repere/programme-vues.tsx`, `synthese.tsx` |
| Synchronisation de l'état entre appareils | `web/lib/store.ts`, `web/lib/logic/fusion.ts` |

**Attention** : `web/tests/parite.test.ts` fige le comportement de `week()` et de la v2. Ne pas modifier
ce chemin : la v3 vit à côté (nouveau champ d'état, nouveaux modules).

## 2. Architecture

```
web/lib/logic/plan3/
  muscles.ts       pondération exercice → muscles (séries effectives)
  temps.ts         coût en temps d'une série, d'un exercice, d'une séance, supersets
  decoupage.ts     jours + durée + niveau → découpage de la semaine
  selection.ts     choix des exercices par créneau (score, contraintes, graine)
  dosage.ts        séries, répétitions, repos, RIR selon bloc et objectif
  blocs.ts         types de blocs, enchaînement, semaines d'allègement
  ajustement.ts    signaux (stagnation, fatigue, assiduité) → décisions
  seance-jour.ts   séance du jour, version courte « j'ai moins de temps »
  index.ts         API publique : construireBloc, semaineDe, seanceDuJour, bilanBloc, blocSuivant
```

- **Fonctions pures, déterministes** : même entrée, même sortie. Le hasard (variété des exercices)
  passe par une graine (`hasardDe` existe déjà) dérivée du profil et du numéro de bloc.
- **Tout tourne sur le téléphone** : instantané, hors ligne, sans quota.
- **Le serveur** ne sert plus qu'aux textes (§7).
- **Pensé pour Flutter** : chaque module est testé par des **fixtures JSON** (entrée → sortie attendue)
  rangées dans `web/tests/fixtures/plan3/`. Le portage Flutter rejouera les mêmes fixtures.

### Modèle de données
Nouveau champ facultatif `Etat.PROG` (ne pas toucher à `PLAN`, `wk`, `FINI`) :

```ts
type Prog = {
  v: 3;
  cree: number;                 // horodatage
  profil: ProfilPlan;           // réponses utiles au moteur (copie figée au démarrage du bloc)
  jours: number[];              // jours d'entraînement (0 = lundi)
  duree: number;                // minutes par séance : 30 | 45 | 60 | 75 | 90
  blocs: Bloc[];                // historique des blocs, le dernier est en cours
  textes?: TextesPlan;          // intro + choix (IA ou modèles), facultatif
};
type Bloc = {
  n: number;                    // numéro du bloc (graine)
  type: "fondation" | "hypertrophie" | "force" | "maintien" | "allegement";
  debut: number;                // horodatage
  semaines: number;             // durée prévue (allègement compris)
  seances: SquelettePlan[];     // exercices figés pour le bloc (le dosage est calculé à la volée)
  cibles: Record<Muscle, [number, number]>; // séries effectives / semaine
  raison: string;               // pourquoi ce bloc (affiché au bilan)
  fin?: { quand: number; bilan: BilanBloc };
};
```

Les exercices sont **figés dans le bloc** (le programme ne change pas si la bibliothèque évolue) ;
séries, répétitions et charges se calculent à la volée depuis le bloc, la semaine et `HIST`.
Vérifier que `fusion.ts` fusionne correctement le nouveau champ entre deux appareils (le plus récent gagne,
par bloc).

## 3. Compter le volume : séries effectives pondérées

1. **Série effective** = série de travail à 0–4 répétitions de la réserve (RIR). Les échauffements ne comptent pas.
2. **Pondération** : un exercice compte **1** pour ses muscles principaux, **0,5** pour ses secondaires.
   Exemple : développé couché → pectoraux 1, triceps 0,5, deltoïdes antérieurs 0,5.
   Source : `pat`/`pat2`, `PAT2MUSC`, `muscles-cibles.ts`. Créer une table `muscles.ts` testée ; corriger
   à la main les cas faux (comme `POLY_OUI` dans `roles.ts`).
3. **Par muscle, pas par grand groupe** : pectoraux, dos largeur (grand dorsal), dos épaisseur
   (trapèzes moyens, rhomboïdes), deltoïdes antérieurs / latéraux / postérieurs, biceps, triceps,
   quadriceps, ischio-jambiers, fessiers, mollets, abdominaux, lombaires (+ adducteurs, avant-bras en complément).
4. **Plafond par séance** : 8 séries effectives par muscle (6 pour un débutant). Au-delà, répartir
   sur une autre séance. Viser **2 fois par semaine** par muscle dès 3 séances.
5. **Cibles hebdomadaires de départ** (séries effectives par muscle, grands muscles) :

   | Niveau | Départ | Plafond |
   |---|---|---|
   | Reprise / débutant | 6–10 | 12 |
   | Intermédiaire | 10–14 | 18 |
   | Confirmé | 12–18 | 22 |

   Petits muscles (deltoïdes latéraux/postérieurs, bras, mollets) : le travail indirect compte, l'isolation complète.
   Muscles prioritaires : +2 à +4. Groupes exclus : 0, volume redistribué aux prioritaires (plafond respecté).
   Plus de 50 ans : −10 à −20 % et une récupération plus longue. Sport extérieur : retirer le volume des
   muscles qu'il sollicite (logique existante dans `recommandation.ts`).
6. **Objectif force** : en plus du volume, compter les **séries lourdes** (3–6 répétitions, RIR 1–3) sur les
   principaux : 6 à 12 par semaine et par mouvement principal.
7. **La cible évolue** : +1 à +2 séries par muscle prioritaire à chaque bloc si la personne progresse
   et récupère ; −2 si signaux de fatigue (§5).

Ces valeurs sont des points de départ : les regrouper dans un seul fichier de constantes, commentées,
pour que Walid puisse les ajuster.

## 4. Construction d'une semaine

### 4.1 Découpage selon jours et durée
| Jours | Découpage |
|---|---|
| 2 | Full body A / B |
| 3 | Full body A / B / C (≤ 60 min) ; Haut / Bas / Full body (≥ 75 min) |
| 4 | Haut / Bas × 2 |
| 5 | Haut / Bas / Push / Pull / Jambes, ou Haut / Bas × 2 + Full body court |
| 6 | Push / Pull / Jambes × 2 |

Espacement : éviter le même muscle principal deux jours de suite (les jours réels sont connus).
Pas de séance « bonus » séparée : si la personne veut plus, elle ajoute un jour.

### 4.2 Créneaux puis sélection
Chaque séance = une liste de **créneaux** (schéma moteur + rôle) : 1 à 3 principaux en tête, puis
compléments, puis isolation, gainage en fin. La sélection remplit chaque créneau avec le meilleur exercice :
- filtres stricts : matériel (`exoDispo`), blessures, groupes exclus, préférences de matériel (`prefOk`) ;
- score : rôle adapté, niveau (plafond RPE débutant `capDeb`), exercices déjà faits par la personne (`HIST`),
  variété avec le bloc précédent (principaux changés si stagnation), graine pour départager.

### 4.3 Budget temps
Coût d'une série = exécution (≈ 40 s, 60 s pour un principal lourd) + repos :

| Rôle | Repos |
|---|---|
| Principal lourd (force) | 3 min |
| Principal | 2 min – 2 min 30 |
| Complément | 90 s |
| Isolation / gainage | 60 s |

Plus : échauffement du premier principal (≈ 6 min), 1 min de changement par exercice.
Le moteur remplit la séance jusqu'à la durée choisie (tolérance ±5 min).
**Supersets** quand le temps manque : deux exercices sans muscle principal commun
(tirage + poussée, biceps + triceps, jambes + gainage) ; le repos commun ≈ le plus long des deux.
Jamais de superset sur un principal lourd en bloc force.
Si le volume cible ne tient pas dans le temps disponible : le dire à l'écran (« pour atteindre ton
objectif, il faudrait 15 min ou un jour de plus ») plutôt que de dépasser.

### 4.4 Dosage
Répétitions selon l'objectif et le rôle (reprendre `REPS_OBJ` de `generer`), RIR selon le bloc et la
semaine (§5). **Double progression** : on monte les répétitions dans la fourchette, puis la charge
(réutiliser `suggere` / `progressionLibre`).

## 5. Blocs et ajustement continu

### Types de blocs
| Bloc | Durée | Contenu |
|---|---|---|
| Fondation | 4 sem. | Débutant / reprise : technique, RIR 3, volume bas, principaux simples |
| Hypertrophie | 4–6 sem. + allègement | Volume qui monte (+1 série / muscle prioritaire / semaine), RIR 3 → 1 |
| Force | 4–5 sem. + allègement | Répétitions qui baissent, charge qui monte, séries lourdes |
| Maintien | libre | Vacances, période chargée, saison sportive : ⅓ à ½ du volume, intensité gardée |
| Allègement | 1 sem. | −40 % de séries, RIR 4 |

Enchaînement par défaut selon l'objectif (ex. prise de muscle : Fondation si débutant → Hypertrophie →
Hypertrophie → Force courte → …). Les principaux restent **stables pendant un bloc** (progression lisible),
les accessoires peuvent tourner d'un bloc à l'autre.

### Signaux (calculés depuis `HIST` et les notes de séance)
- **Stagnation** : 1RM estimé d'un principal sans progrès sur 3 séances → changer ce principal au bloc suivant.
- **Fatigue** : performance en baisse > 5 % sur 2 séances, ou 2 séances notées « dur » d'affilée →
  allègement anticipé (proposé, pas imposé).
- **Assiduité** : moins de 70 % des séances faites sur 2 semaines → proposer moins de jours ou une durée
  plus courte. Une séance ratée ne décale pas tout : la suivante de la liste est proposée.
- **Pause** : plus de 10 jours sans séance → semaine de reprise allégée.

### Fin de bloc
Écran de bilan (progrès par principal, volume réalisé vs prévu, assiduité) + bloc suivant proposé avec
sa raison ; la personne peut changer ses jours / sa durée / son objectif avant de continuer.

### Séance du jour
« J'ai moins de temps » (30 / 45 min…) : la séance se raccourcit à la volée en gardant les principaux et
en coupant les accessoires les moins utiles pour le volume de la semaine (ou en passant en supersets).

## 6. Questionnaire v3 (6 écrans + 1 facultatif)

1. **Objectif** (inchangé).
2. **Disponibilité** : jours de la semaine (sélection) + durée (30 / 45 / 60 / 75 / 90).
3. **Niveau** : régularité des 6 derniers mois + depuis combien de temps tu t'entraînes (un écran).
4. **Matériel** : lieu + matériel en plus (kettlebell, élastiques, barre de traction) sur un écran.
5. **Contraintes** : blessures/gênes + sports pratiqués et fréquence.
6. **Toi** : sexe + âge (plus de taille ni de poids pour le plan).
7. **Affiner (facultatif, pré-rempli)** : muscles prioritaires, préférences de matériel, groupes exclus.

Supprimés : « Que fais-tu en ce moment ? », axe de la séance bonus, charges de départ
(la première séance calibre : charge trouvée en visant les répétitions, `chargeDepart` existe).
**Aucune réponse qui influence la v2 ne doit disparaître** sans son équivalent v3 : vérifier par un test que
chaque information utilisée par `generer` a son équivalent dans `ProfilPlan`.
Utilisateurs existants : pré-remplir depuis `Etat.A` (socle → nombre de jours, durée 60 par défaut).

## 7. Textes par l'IA

- La fonction `generer` gagne un mode `textes` (ou une nouvelle fonction `textes-plan`) : entrée = **résumé
  structurel** du bloc (objectif, découpage, durée, type de bloc, priorités, contraintes — **aucun âge, poids,
  charge**), sortie = titre, intro, 3 choix expliqués.
- Modèle Haiku récent, **réponse au format imposé** (structured outputs) : plus de cascade d'essais ni de
  réparation de JSON.
- Cache par signature du résumé (table `plans_cache` ou nouvelle table), accès `programme_autorise()` gardé.
- **Le moteur n'attend jamais l'IA** : textes modèles écrits en dur (FR/EN) affichés tout de suite,
  remplacés quand la réponse arrive. En cas d'échec, les modèles restent.
- Un texte par fin de bloc aussi (« pourquoi ce bloc »), même principe.

## 8. Coexistence v2 / v3 et activation

- Interrupteur v3 : `localStorage["repere.oxaplan3"] = "1"` pour les tests de Walid, puis (dernier lot)
  une colonne / option dans la fiche admin pour basculer un compte.
- Un compte autorisé sans interrupteur garde la v2, sans changement.
- Un compte v3 qui avait un plan v2 en cours : proposer « Passer au nouvel Oxa Plan » (le questionnaire
  v3 est pré-rempli), l'historique (`HIST`) est conservé et sert au calibrage.
- La suppression de la v2 se fera plus tard, sur décision de Walid.

## 9. Lots (une PR par lot, fusionnée quand la CI est verte, selon `CLAUDE.md`)

Chaque lot est lourd : l'annoncer à Walid en début de session et faire **un lot par session** si la
conversation s'allonge.

| Lot | Contenu | Critères de fin |
|---|---|---|
| 1 | `muscles.ts` (pondération) + `temps.ts` + constantes §3 | Table complète pour tous les exercices non `horsIA` ; tests : chaque exercice a ≥ 1 muscle principal, cas connus (développé couché, squat, tractions, soulevé de terre) |
| 2 | `decoupage.ts`, `selection.ts`, `dosage.ts` → `construireBloc` | Tests d'invariants sur une grille de profils (objectifs × jours 2–6 × durées × matériels × blessures × exclusions) : matériel/blessures/exclusions respectés, durée ±5 min, volume dans la cible ou message « pas assez de temps », plafond par séance, déterminisme (même graine = même résultat), fixtures JSON |
| 3 | `blocs.ts`, `ajustement.ts`, `seance-jour.ts` | Tests : enchaînement par objectif, allègement anticipé sur fatigue simulée, stagnation → principal changé, séance raccourcie à 30 min garde les principaux |
| 4 | Questionnaire v3 + `Etat.PROG` + fusion multi-appareils | Test de correspondance des informations v2 → v3 ; capture 390 px de chaque écran |
| 5 | Écrans : programme (bloc, semaine, séances), séance du jour (« moins de temps »), bilan de bloc | Parcours complet dans l'app lancée avec l'interrupteur, captures 390 px ; v2 inchangée sans l'interrupteur (`parite.test.ts` vert) |
| 6 | Textes IA (fonction serveur, cache, modèles FR/EN) | Textes sans chiffres personnels (test), affichage immédiat des modèles, échec IA sans blocage |
| 7 | Bascule par compte dans la fiche admin + passage v2 → v3 | Walid peut ouvrir la v3 à un compte ; un compte v2 en cours bascule sans perdre son historique |

Après le lot 5, proposer à Walid (tâche lourde, à valider) une revue par l'agent `auditeur-app`
(conception des séances) et `expert-design-fluidite`.

## 10. Règles pour la session qui reprend

- Réponses en français, compte rendu court (voir `CLAUDE.md`).
- `npx vitest run` dans `web/` et lint des fichiers modifiés avant chaque push.
- Ne pas modifier le comportement v2 ni `parite.test.ts`.
- Ne rien changer dans `mobile/`.
- Ne pas commiter `web/AGENTS.md` si `next dev` le modifie.
- Les valeurs chiffrées de §3, §4.3 et §5 sont des points de départ : les garder dans un fichier de
  constantes commenté, et lister à Walid celles qu'il pourrait vouloir ajuster.
