/* « Plus d'entraînements », comme l'écran du site (web/app/entrainement/plus/page.tsx) : tout ce qui n'est pas
   la musculation, rangé hors de Mes séances. Sa seule porte : la ligne du bas de l'onglet Séances, dans les deux
   modes. Il ouvre, dans l'ordre du site, Oxa Street (ecrans/street.dart), Oxa Run (ecrans/course.dart : plans
   10 km, semi, marathon et Hyrox, et la saisie des sorties), Soin & mobilité (ecrans/soin.dart) et Cardio (ici :
   les séances cardio enregistrées et « Séance cardio », le cardio guidé d'ecrans/cardio.dart). Oxa Plan s'y
   ajoutera. Les défis n'y sont pas : ils restent dans Progrès. Pas de punaise pour épingler sur l'accueil
   comme sur le site : un entraînement n'a qu'une porte dans l'appli. */
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/cardio.dart';
import '../logique/modele.dart';
import 'cardio.dart';
import 'course.dart';
import 'mes_seances.dart';
import 'seance.dart';
import 'soin.dart';
import 'street.dart';
import 'vignette.dart';

/// Une rubrique de « Plus d'entraînements ».
enum Rubrique { street, course, soin, cardio }

/* Les univers de marque (Oxa Street, Oxa Run) ne se traduisent pas ; textes du site (plus-entrainements.tsx). */
const _def = {
  Rubrique.street: (nom: 'Oxa Street', texte: 'Poids du corps et barre, programmes par niveau', icone: Icons.sports_gymnastics, fond: Color(0xFF3F4A5C)),
  Rubrique.course: (nom: 'Oxa Run', texte: '10 km, semi, marathon ou Hyrox : un plan jusqu\'au jour J', icone: Icons.directions_run, fond: Color(0xFF9A4A1C)),
  Rubrique.soin: (nom: 'Soin & mobilité', texte: 'Routines courtes par zone, pour bouger sans douleur', icone: Icons.healing_outlined, fond: Color(0xFF5D6B55)),
  Rubrique.cardio: (nom: 'Cardio', texte: 'Fractionné ou endurance, seul ou dans une séance combinée', icone: Icons.monitor_heart_outlined, fond: Color(0xFF9F1239)),
};

/// La ligne « Plus d'entraînements » du bas de l'onglet Séances (sa seule porte).
class LignePlusEntrainements extends StatelessWidget {
  const LignePlusEntrainements({super.key, required this.compte});
  final Compte compte;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EcranPlusEntrainements(compte: compte))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.explore_outlined, color: c.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text("Plus d'entraînements", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('Street workout, course & Hyrox, soin & mobilité, cardio', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
            ]),
          ),
          Icon(Icons.chevron_right, color: c.onSurfaceVariant),
        ]),
      ),
    );
  }
}

class EcranPlusEntrainements extends StatelessWidget {
  const EcranPlusEntrainements({super.key, required this.compte});
  final Compte compte;

  void _ouvrir(BuildContext context, Rubrique r) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => switch (r) {
          Rubrique.street => EcranStreet(compte: compte),
          Rubrique.course => EcranCourse(compte: compte),
          Rubrique.soin => EcranSoin(compte: compte),
          Rubrique.cardio => EcranCardioRubrique(compte: compte),
        },
      ));

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text("Plus d'entraînements", style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text("D'autres façons de t'entraîner avec Oxa. Ta récupération et ton agenda suivent partout.",
              style: TextStyle(fontSize: 14, height: 1.35, color: c.onSurfaceVariant)),
        ),
        for (final r in Rubrique.values) ...[
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _ouvrir(context, r),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.surfaceContainer,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.outlineVariant.withValues(alpha: 0.6)),
              ),
              child: Row(children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(color: _def[r]!.fond, borderRadius: BorderRadius.circular(14)),
                  child: Icon(_def[r]!.icone, color: Colors.white, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(_def[r]!.nom, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(_def[r]!.texte, style: TextStyle(fontSize: 13, height: 1.3, color: c.onSurfaceVariant)),
                  ]),
                ),
                Icon(Icons.chevron_right, color: c.onSurfaceVariant),
              ]),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }
}

/// Ouvre la séance `i` de Mes séances (routine de soin, séance d'un programme street) et dit « Bravo » une
/// fois enregistrée.
Future<void> ouvrirSeance(BuildContext context, Compte compte, int i) async {
  final fait = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EcranSeance(compte: compte, i: i)));
  if (fait == true && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Séance enregistrée. Bravo !')));
  }
}

/// Rubrique Cardio : les séances cardio enregistrées, et « Séance cardio » pour en faire ou en créer une.
class EcranCardioRubrique extends StatelessWidget {
  const EcranCardioRubrique({super.key, required this.compte});
  final Compte compte;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: compte,
      builder: (context, _) {
        final e = compte.etat;
        final l = [
          for (var i = 0; i < (e?.seancesCardio.length ?? 0); i++)
            if (SeanceCardio.depuis(e!.seancesCardio[i]) case final s?) (i: i, s: s),
        ];
        return Scaffold(
          appBar: AppBar(title: const Text('Cardio', style: TextStyle(fontWeight: FontWeight.w700))),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(_def[Rubrique.cardio]!.texte, style: TextStyle(fontSize: 14, height: 1.35, color: c.onSurfaceVariant)),
            ),
            FilledButton.icon(
              onPressed: () => ouvrirCardio(context, compte),
              icon: const Icon(Icons.monitor_heart_outlined),
              label: const Text('Séance cardio'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
            if (l.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
                child: Text('MES SÉANCES CARDIO',
                    style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
              ),
            for (final x in l) ...[
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => ouvrirCardio(context, compte, source: CardioEnregistre(x.i)),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(20)),
                  child: Row(children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(12)),
                      child: Icon(iconeFormat[x.s.f], color: c.onPrimaryContainer),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(x.s.nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(
                          '${formats[x.s.f]!.nom} · ${machines[x.s.m]!.nom} · ${(dureeTotale(construireSeance(x.s.f, x.s.m, x.s.r)) / 60).round()} min',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
                        ),
                      ]),
                    ),
                    IconButton(
                      tooltip: 'Partager',
                      onPressed: () => EcranMesSeances.partager(context, compte, x.i, cardio: true),
                      icon: Icon(x.s.code != null ? Icons.check : Icons.ios_share, size: 20, color: c.onSurfaceVariant),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ]),
        );
      },
    );
  }
}

/// Un exercice d'une liste (rubrique Soin, familles Street) : vignette, nom, muscles ; le toucher ouvre sa fiche.
class LigneExercice extends StatelessWidget {
  const LigneExercice({super.key, required this.compte, required this.id, required this.onTap, this.devant});
  final Compte compte;
  final String id;
  final VoidCallback onTap;
  final Widget? devant;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final Exercice? x = compte.catalogue[id];
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          ?devant,
          Vignette(photo: compte.photos[id]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x?.n ?? id, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              if ((x?.m ?? '').isNotEmpty)
                Text(x!.m, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
            ]),
          ),
          Icon(Icons.chevron_right, size: 20, color: c.onSurfaceVariant),
        ]),
      ),
    );
  }
}
