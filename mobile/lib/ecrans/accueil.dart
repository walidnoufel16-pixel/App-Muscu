/* Les trois onglets de l'appli, comme la barre du site (web/components/repere/tab-bar.tsx) : Séances, Repas,
   Progrès. Le Profil s'ouvre par l'avatar en haut à droite (avatar_profil.dart). Chaque onglet garde sa position
   quand on passe à un autre.
   La mise en route du mode Guidé (mise_en_route.dart) s'ouvre par-dessus : d'elle-même pour un compte en
   Guidé qui ne l'a ni faite ni remise à plus tard, ou en passant en Guidé dans Profil. Terminée, on
   arrive sur Mes séances. */
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/profil_sportif.dart' show miseEnRouteAOuvrir;
import 'mise_en_route.dart';
import 'mes_seances.dart';
import 'progres.dart';
import 'repas.dart';

class EcranAccueil extends StatefulWidget {
  const EcranAccueil({super.key, required this.compte});
  final Compte compte;

  @override
  State<EcranAccueil> createState() => _EcranAccueilState();
}

class _EcranAccueilState extends State<EcranAccueil> {
  int _onglet = 0;
  bool _ouverte = false;

  Compte get compte => widget.compte;

  @override
  void initState() {
    super.initState();
    compte.addListener(_verifier);
    WidgetsBinding.instance.addPostFrameCallback((_) => _verifier());
  }

  @override
  void dispose() {
    compte.removeListener(_verifier);
    super.dispose();
  }

  void _verifier() {
    if (_ouverte || !mounted) return;
    final demande = compte.miseEnRouteDemandee;
    if (!demande && (compte.miseEnRouteVue || compte.charge || !miseEnRouteAOuvrir(compte.etat?.a))) return;
    _ouverte = true;
    compte.miseEnRouteDemandee = false;
    compte.miseEnRouteVue = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final fini = await Navigator.of(context).push<bool>(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => EcranMiseEnRoute(compte: compte)),
      );
      _ouverte = false;
      if (fini == true && mounted) {
        /* ouverte depuis le Profil (passage en Guidé) : on revient aux onglets, sur Mes séances */
        Navigator.of(context).popUntil((r) => r.isFirst);
        setState(() => _onglet = 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _onglet, children: [
        EcranMesSeances(compte: widget.compte),
        EcranRepas(compte: widget.compte),
        EcranProgres(compte: widget.compte),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _onglet,
        onDestinationSelected: (i) => setState(() => _onglet = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Séances'),
          NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: 'Repas'),
          NavigationDestination(icon: Icon(Icons.show_chart_outlined), selectedIcon: Icon(Icons.show_chart), label: 'Progrès'),
        ],
      ),
    );
  }
}
