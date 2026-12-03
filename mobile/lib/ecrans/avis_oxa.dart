/* « L'avis d'Oxa » dans l'aperçu et l'éditeur de séance, comme web/components/repere/avis-seance.tsx : les
   conseils de lib/logique/avis_seance.dart, deux à la fois, chacun avec son bouton (retirer, ajouter,
   déplacer, ajuster) et « Ignorer » (pour cette séance, tant que l'écran est ouvert ; les refus du choix des
   muscles, eux, sont rangés avec la séance : avisIgnores). */
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/assistant.dart' show zonesActives;
import '../logique/avis_seance.dart';
import '../logique/materiel.dart' show selDeclare;
import '../logique/recuperation.dart' show effortsEndurance;

class AvisOxa extends StatefulWidget {
  const AvisOxa({super.key, required this.compte, required this.brouillon, required this.auj, required this.onAppliquer});
  final Compte compte;
  final BrouillonAvis brouillon;

  /// Le jour où la séance se fera (une séance programmée se juge ce jour-là).
  final String auj;

  /// Appelé après qu'un avis a changé le brouillon.
  final VoidCallback onAppliquer;

  @override
  State<AvisOxa> createState() => _AvisOxaState();
}

class _AvisOxaState extends State<AvisOxa> {
  final _ignores = <String>[];
  bool _tout = false;

  @override
  Widget build(BuildContext context) {
    final e = widget.compte.etat;
    if (e == null) return const SizedBox.shrink();
    final cat = widget.compte.catalogue;
    final liste = avisSeance(
      widget.brouillon,
      ContexteAvis(a: e.a, h: e.hist, sel: selDeclare(e.a), zones: zonesActives(e.a, widget.auj), auj: widget.auj, efforts: effortsEndurance(e)),
      cat,
    ).where((a) => !_ignores.contains(a.id)).toList();
    if (liste.isEmpty) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final vus = _tout ? liste : liste.take(2).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(radius: 12, backgroundColor: c.onPrimaryContainer, child: Icon(Icons.check, size: 15, color: c.primaryContainer)),
          const SizedBox(width: 8),
          Text("L'AVIS D'OXA", style: TextStyle(fontSize: 11.5, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: c.onPrimaryContainer)),
        ]),
        for (var k = 0; k < vus.length; k++) ...[
          if (k > 0) Divider(height: 20, color: c.onPrimaryContainer.withValues(alpha: 0.15)) else const SizedBox(height: 10),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: vus[k].titre, style: const TextStyle(fontWeight: FontWeight.w700)),
              TextSpan(text: ' ${vus[k].texte}'),
            ]),
            style: TextStyle(fontSize: 14, height: 1.35, color: c.onPrimaryContainer),
          ),
          const SizedBox(height: 6),
          Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
            if (vus[k].action != null && vus[k].bouton != null) _bouton(vus[k]),
            TextButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() => _ignores.add(vus[k].id));
              },
              style: TextButton.styleFrom(foregroundColor: c.onPrimaryContainer.withValues(alpha: 0.7)),
              child: const Text('Ignorer'),
            ),
          ]),
        ],
        if (liste.length > 2)
          TextButton(
            onPressed: () => setState(() => _tout = !_tout),
            style: TextButton.styleFrom(foregroundColor: c.onPrimaryContainer, padding: EdgeInsets.zero),
            child: Text(_tout
                ? 'Moins de conseils'
                : liste.length - 2 > 1
                ? 'Voir les ${liste.length - 2} autres conseils'
                : "Voir l'autre conseil"),
          ),
      ]),
    );
  }

  Widget _bouton(Avis a) {
    final c = Theme.of(context).colorScheme;
    final retirer = a.action!.t == 'retirer';
    void appliquer() {
      HapticFeedback.lightImpact();
      final o = widget.compte.etat?.a['objectif'];
      appliquerAvis(widget.brouillon, a.action!, widget.compte.catalogue, o is num ? o.toInt() : null);
      widget.onAppliquer();
    }

    final icone = retirer
        ? Icons.remove
        : a.action!.t == 'ajouter'
        ? Icons.add
        : null;
    final texte = Flexible(child: Text(a.bouton!, maxLines: 2, overflow: TextOverflow.ellipsis));
    final enfant = Row(mainAxisSize: MainAxisSize.min, children: [if (icone != null) ...[Icon(icone, size: 16), const SizedBox(width: 4)], texte]);
    return retirer
        ? OutlinedButton(
            onPressed: appliquer,
            style: OutlinedButton.styleFrom(foregroundColor: c.error, backgroundColor: c.surface, visualDensity: VisualDensity.compact),
            child: enfant)
        : FilledButton(onPressed: appliquer, style: FilledButton.styleFrom(visualDensity: VisualDensity.compact), child: enfant);
  }
}
