/* Profil › Profil sportif, comme le site (ProfilSportif et EditeurProfil de web/components/repere/profil-sportif.tsx) :
   sexe, âge, taille et poids, objectif, niveau, séances par semaine et durée, muscles prioritaires, autres sports.
   Toucher une ligne ouvre sa question dans une feuille ; ce qui a été changé est rangé dans le compte en
   la refermant (le document est relu juste avant, seuls ces champs changent). L'éditeur sert aussi à la
   mise en route du mode Guidé (mise_en_route.dart). Logique : lib/logique/profil_sportif.dart. */
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/materiel.dart' show reglerSexe, sexes;
import '../logique/mode.dart' show jourDe, nb;
import '../logique/profil_sportif.dart';

typedef Changement = Map<String, dynamic> Function(Map<String, dynamic> doc);

/// Les réponses d'une question en cours : affichées tout de suite, rangées dans le compte en une fois
/// (rejouées sur le document relu sur le serveur).
class Reponses extends ChangeNotifier {
  Reponses(Map<String, dynamic>? a) : _doc = {'A': Map<String, dynamic>.from(a ?? const {})};
  Map<String, dynamic> _doc;
  final List<Changement> _faits = [];

  Map<String, dynamic> get a => _doc['A'] as Map<String, dynamic>;
  bool get vide => _faits.isEmpty;

  void changer(Changement f) {
    _doc = f(_doc);
    _faits.add(f);
    notifyListeners();
  }

  /// Range dans le compte ce qui a changé. Renvoie un message d'erreur, ou null.
  Future<String?> ranger(Compte compte) async {
    if (_faits.isEmpty) return null;
    final l = [..._faits];
    final err = await compte.reglerProfil((d) => l.fold(d, (x, f) => f(x)));
    if (err == null) _faits.clear();
    return err;
  }
}

class EcranProfilSportif extends StatelessWidget {
  const EcranProfilSportif({super.key, required this.compte});
  final Compte compte;

  Future<void> _ouvrir(BuildContext context, Ligne k) async {
    final r = Reponses(compte.etat?.a);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.9),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              EditeurProfil(k: k, reponses: r),
              const SizedBox(height: 20),
              FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Enregistrer')),
            ]),
          ),
        ),
      ),
    );
    final err = await r.ranger(compte);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: compte,
      builder: (context, _) {
        final lignes = lignesProfil(compte.etat?.a ?? const {});
        final faits = lignes.where((l) => l.v != null).length;
        Widget groupe(List<LigneProfil> l) => Material(
              color: c.surfaceContainer,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (var i = 0; i < l.length; i++) ...[
                  if (i > 0) Divider(height: 1, indent: 16, color: c.outline),
                  ListTile(
                    title: Text(l[i].n, style: const TextStyle(fontSize: 15.5)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 170),
                        child: Text(l[i].v ?? 'À compléter',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: l[i].v == null
                                ? TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.secondary)
                                : TextStyle(fontSize: 14.5, color: c.onSurfaceVariant)),
                      ),
                      Icon(Icons.chevron_right, size: 20, color: c.onSurfaceVariant),
                    ]),
                    onTap: compte.etat == null ? null : () => _ouvrir(context, l[i].k),
                  ),
                ],
              ]),
            );
        return Scaffold(
          appBar: AppBar(title: const Text('Profil sportif', style: TextStyle(fontWeight: FontWeight.w700))),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              groupe(lignes.sublist(0, 3)),
              const SizedBox(height: 10),
              groupe(lignes.sublist(3)),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(children: [
                  Text('Profil complété', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                          value: faits / lignes.length, minHeight: 6, backgroundColor: c.outline, color: c.primary),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('$faits/${lignes.length}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: Text('Sert à calibrer tes séances (volume, répétitions, charges) et tes besoins en protéines et en énergie.',
                    style: TextStyle(fontSize: 12.5, height: 1.35, color: c.onSurfaceVariant)),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Une question du profil sportif (feuille de Profil, mise en route du mode Guidé).
class EditeurProfil extends StatelessWidget {
  const EditeurProfil({super.key, required this.k, required this.reponses});
  final Ligne k;
  final Reponses reponses;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: reponses,
      builder: (context, _) {
        final a = reponses.a;
        final maj = reponses.changer;
        final (titre, texte) = switch (k) {
          Ligne.sexe => ('Sexe', "Sert au calcul de ta dépense d'énergie, au schéma du corps et à la répartition du volume."),
          Ligne.age => ('Âge', "Sert au calcul de ta dépense d'énergie et de tes besoins en protéines."),
          Ligne.corps => ('Taille et poids', "Ton poids s'ajoute aussi à ta courbe dans Progrès."),
          Ligne.objectif => ('Ton objectif', 'Un seul. Il règle les répétitions, le repos et tes besoins en protéines.'),
          Ligne.niveau => ('Ton niveau', "Sur les six derniers mois. C'est ce qui règle le volume que ton corps encaisse aujourd'hui."),
          Ligne.rythme => ('Ton rythme', "Ton objectif de séances par semaine (il compte pour ta série) et la durée habituelle d'une séance."),
          Ligne.gene => ('Une zone à ménager ?',
              'Une gêne ou une ancienne blessure : Oxa évite les mouvements qui la chargent. Une vraie douleur se montre à un médecin.'),
          Ligne.prio => ('Muscles prioritaires', "Deux au maximum, sinon plus rien n'est prioritaire."),
          Ligne.sport => ('Autres sports', 'Trois au maximum. Ils comptent dans tes besoins en énergie et dans les séances proposées.'),
        };
        final g = groupesDe(a);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          EnTeteQuestion(titre: titre, texte: texte),
          const SizedBox(height: 12),
          ...switch (k) {
            Ligne.sexe => [
                Choix(l: [for (var i = 0; i < sexes.length; i++) (v: i, n: sexes[i], d: null)], v: a['sexe'], auChoix: (v) => maj((d) => reglerSexe(d, v))),
              ],
            Ligne.age => [
                Compteur(
                    label: 'Âge',
                    v: ageDe(a),
                    unite: 'ans',
                    pas: bornesAge.pas,
                    auChangement: (v) => maj((d) => reglerAge(d, v))),
              ],
            Ligne.corps => [
                Compteur(
                    label: 'Taille',
                    v: tailleDe(a),
                    unite: 'cm',
                    pas: bornesTaille.pas,
                    auChangement: (v) => maj((d) => reglerTaille(d, v))),
                const SizedBox(height: 8),
                Compteur(
                    label: 'Poids',
                    v: poidsDe(a),
                    unite: 'kg',
                    pas: bornesPoids.pas,
                    auChangement: (v) {
                      final j = jourDe(DateTime.now());
                      maj((d) => reglerPoids(d, j, v));
                    }),
              ],
            Ligne.objectif => [
                Choix(l: [for (final o in objectifs) (v: o.v, n: o.n, d: o.d)], v: a['objectif'], auChoix: (v) => maj((d) => choisirObjectif(d, v))),
              ],
            Ligne.niveau => [
                Choix(l: [for (final o in niveaux) (v: o.v, n: o.n, d: o.d)], v: niveauDe(a), auChoix: (v) => maj((d) => choisirNiveau(d, v))),
              ],
            Ligne.rythme => [
                const SousTitre('Séances par semaine'),
                Pastilles(
                    l: [for (var v = 1; v <= 6; v++) (v: v, n: '$v')],
                    actif: (v) => a['objHebdo'] == v,
                    auToucher: (v) => maj((d) => choisirSeancesSemaine(d, v))),
                const SizedBox(height: 14),
                const SousTitre("Durée d'une séance"),
                Pastilles(
                    l: [for (final v in durees) (v: v, n: '$v min')],
                    actif: (v) => ((a['duree'] as num?) ?? 45) == v,
                    auToucher: (v) => maj((d) => choisirDuree(d, v))),
              ],
            Ligne.gene => [
                Pastilles(
                    l: [(v: -1, n: 'Rien'), for (var i = 0; i < zonesGene.length; i++) (v: i, n: zonesGene[i])],
                    actif: (v) => v == -1 ? rienAMenager(a) : geneDe(a).contains(v),
                    auToucher: (v) => maj((d) => basculerGene(d, v))),
              ],
            Ligne.prio => [
                Pastilles(
                    l: [for (var i = 0; i < g.length; i++) (v: i, n: g[i])],
                    actif: (v) => prioDe(a).contains(v),
                    auToucher: (v) => maj((d) => basculerPrio(d, v))),
              ],
            Ligne.sport => [
                Pastilles(
                    l: [(v: 0, n: 'Aucun'), for (var i = 1; i < sports.length; i++) (v: i, n: sports[i])],
                    actif: (v) => v == 0 ? aucunSport(a) : sportsDe(a).contains(v),
                    auToucher: (v) => maj((d) => basculerSport(d, v))),
              ],
          },
        ]);
      },
    );
  }
}

class EnTeteQuestion extends StatelessWidget {
  const EnTeteQuestion({super.key, required this.titre, required this.texte});
  final String titre, texte;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titre, style: const TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(texte, style: TextStyle(fontSize: 13.5, height: 1.35, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ]);
}

class SousTitre extends StatelessWidget {
  const SousTitre(this.texte, {super.key});
  final String texte;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 2),
        child: Text(texte, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      );
}

/// Un choix parmi plusieurs, en cartes (une seule réponse).
class Choix extends StatelessWidget {
  const Choix({super.key, required this.l, required this.v, required this.auChoix});
  final List<({int v, String n, String? d})> l;
  final Object? v;
  final ValueChanged<int> auChoix;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(children: [
      for (final x in l)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: c.surfaceContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: v == x.v ? c.primary : Colors.transparent, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => auChoix(x.v),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(x.n, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                      if (x.d != null) Text(x.d!, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Icon(v == x.v ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      color: v == x.v ? c.primary : c.outline, semanticLabel: v == x.v ? 'choisi' : null),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// Des pastilles à cocher.
class Pastilles extends StatelessWidget {
  const Pastilles({super.key, required this.l, required this.actif, required this.auToucher});
  final List<({int v, String n})> l;
  final bool Function(int v) actif;
  final ValueChanged<int> auToucher;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final x in l)
          FilterChip(
            label: Text(x.n),
            selected: actif(x.v),
            showCheckmark: false,
            shape: const StadiumBorder(),
            onSelected: (_) => auToucher(x.v),
          ),
      ]);
}

/// Un nombre réglé par − et + (âge, taille, poids).
class Compteur extends StatelessWidget {
  const Compteur({super.key, required this.label, required this.v, required this.unite, required this.pas, required this.auChangement});
  final String label, unite;
  final num v, pas;
  final ValueChanged<num> auChangement;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget bouton(IconData i, String nom, num delta) => IconButton.filledTonal(
          tooltip: '$label $nom',
          onPressed: () => auChangement(v + delta),
          icon: Icon(i, size: 18),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
        bouton(Icons.remove, 'moins', -pas),
        SizedBox(
          width: 112,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(nb(v), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
              const SizedBox(width: 4),
              Text(unite, style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
            ]),
          ),
        ),
        bouton(Icons.add, 'plus', pas),
      ]),
    );
  }
}
