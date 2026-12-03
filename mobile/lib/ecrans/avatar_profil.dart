/* Le Profil en un toucher, en haut à droite des onglets (comme web/components/repere/avatar-profil.tsx) :
   l'initiale du compte dans une pastille. Le Profil n'est plus un onglet. */
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import 'profil.dart';

class AvatarProfil extends StatelessWidget {
  const AvatarProfil({super.key, required this.compte});
  final Compte compte;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final p = compte.pseudo.trim();
    return Padding(
      padding: const EdgeInsets.only(right: 12, left: 4),
      child: Tooltip(
        message: 'Profil',
        child: Semantics(
          button: true,
          label: 'Profil',
          excludeSemantics: true,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranProfil(compte: compte)));
            },
            child: CircleAvatar(
              radius: 18,
              backgroundColor: c.onSurface.withValues(alpha: 0.08),
              foregroundColor: c.onSurface,
              child: p.isEmpty
                  ? const Icon(Icons.person, size: 20)
                  : Text(p.substring(0, 1).toUpperCase(), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ),
    );
  }
}
