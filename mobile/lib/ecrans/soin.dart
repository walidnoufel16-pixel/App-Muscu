/* Soin & mobilité, comme la rubrique du site (web/components/repere/soin.tsx, VueSoin) : une zone par onglet
   (d'abord la zone sensible déclarée, sinon les épaules), sa routine en tête, puis les exercices de la zone
   (le toucher ouvre sa fiche) et l'avertissement. Toucher la routine la lance : retrouvée dans Mes séances si
   elle y est déjà, sinon ajoutée (groupe Soin, hors de la liste des séances suivies), puis ouverte.
   Logique : lib/logique/soin.dart. Ouvert seulement depuis « Plus d'entraînements ». */
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/mode.dart' show jourDe;
import '../logique/soin.dart';
import 'fiche.dart';
import 'plus_entrainements.dart';
import 'vignette.dart';

class EcranSoin extends StatefulWidget {
  const EcranSoin({super.key, required this.compte});
  final Compte compte;

  @override
  State<EcranSoin> createState() => _EcranSoinState();
}

class _EcranSoinState extends State<EcranSoin> {
  Compte get compte => widget.compte;
  late String _zone = zonesASoigner(compte.etat?.a ?? const {}, jourDe(DateTime.now())).firstOrNull ?? donneesSoin.zones.first.k;
  bool _enCours = false;

  Future<void> _lancer(String z) async {
    if (_enCours) return;
    var i = compte.etat?.seances.indexWhere((s) => s?.soin == z) ?? -1;
    if (i < 0) {
      setState(() => _enCours = true);
      final err = await compte.changer((doc) {
        final r = lancerRoutine(doc, z);
        i = r.i;
        return r.doc;
      });
      if (mounted) setState(() => _enCours = false);
      if (!mounted) return;
      if (err != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(err)));
        return;
      }
    }
    if (mounted && i >= 0) await ouvrirSeance(context, compte, i);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final d = donneesSoin;
    final r = routineDe(_zone);
    final sensibles = zonesASoigner(compte.etat?.a ?? const {}, jourDe(DateTime.now()));
    return Scaffold(
      appBar: AppBar(title: const Text('Soin & mobilité', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        /* les zones, en pastilles */
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final z in d.zones)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(zonesSoinCourt[z.k] ?? z.n, style: const TextStyle(fontWeight: FontWeight.w600)),
                  avatar: sensibles.contains(z.k) && _zone != z.k ? Icon(Icons.healing, size: 16, color: c.primary) : null,
                  selected: _zone == z.k,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _zone = z.k),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        _CarteRoutine(compte: compte, r: r, enCours: _enCours, onTap: () => _lancer(r.z)),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
          child: Text(r.but, style: TextStyle(fontSize: 13.5, height: 1.35, color: c.onSurfaceVariant)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Text(d.zones.firstWhere((z) => z.k == _zone).n.toUpperCase(),
              style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
        ),
        for (final o in d.exercices[_zone] ?? const <String>[])
          if (compte.catalogue[o] != null) ...[
            LigneExercice(compte: compte, id: o, onTap: () => ouvrirFiche(context, compte, o)),
            const SizedBox(height: 6),
          ],
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text(d.avertissement, style: TextStyle(fontSize: 12.5, height: 1.4, color: c.onSurfaceVariant)),
        ),
      ]),
    );
  }
}

/// La carte d'une routine : vignettes, « Routine · nom », nombre d'exercices et durée, bouton pour démarrer.
class _CarteRoutine extends StatelessWidget {
  const _CarteRoutine({required this.compte, required this.r, required this.enCours, required this.onTap});
  final Compte compte;
  final RoutineSoin r;
  final bool enCours;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: enCours ? null : onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.surfaceContainer,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.primary, width: 2),
        ),
        child: Row(children: [
          VignettesSeance(photos: [for (final e in r.ex.take(3)) compte.photos[e.id]], taille: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Routine · ${r.nom}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('${r.ex.length} exercices · environ ${minutesRoutine(r, compte.catalogue)} min',
                  style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
            ]),
          ),
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
            child: enCours
                ? Padding(padding: const EdgeInsets.all(9), child: CircularProgressIndicator(strokeWidth: 2, color: c.onPrimary))
                : Icon(Icons.play_arrow_rounded, color: c.onPrimary, semanticLabel: 'Démarrer la routine'),
          ),
        ]),
      ),
    );
  }
}
