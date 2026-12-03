/* L'onglet Repas, en attendant son portage (recettes en mode Suivi ; Aujourd'hui, Ma semaine et Recettes en
   mode Guidé, comme web/app/repas) : un simple écran « Bientôt ». */
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import 'avatar_profil.dart';

class EcranRepas extends StatelessWidget {
  const EcranRepas({super.key, required this.compte});
  final Compte compte;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Repas', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [AvatarProfil(compte: compte)],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.restaurant, size: 48, color: c.primary),
            const SizedBox(height: 14),
            const Text('Bientôt', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('Les recettes et tes repas de la semaine arrivent dans l\'appli. En attendant, ils sont sur le site Oxa.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.4, color: c.onSurfaceVariant)),
          ]),
        ),
      ),
    );
  }
}
