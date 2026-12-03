/* Les morceaux de l'onglet Repas (comme web/components/repere/repas.tsx et assiettes.tsx) : couleurs du
   module (orange, une nuance de fond par rubrique), préférences, choix d'aliments, besoins du jour, bilan
   des protéines, cartes et fiche de recette, assiettes selon l'objectif. La logique est dans
   lib/logique/repas.dart, budget.dart et assiette.dart. */
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../logique/assiette.dart';
import '../logique/budget.dart';
import '../logique/repas.dart';

/* ---------------- couleurs du module ---------------- */

const orangeRepas = Color(0xFFF08A24);
const _encreClaire = Color(0xFFB45309);
const _texteRepas = Color(0xFF1A1106);

/// Le thème de l'onglet Repas : l'orange d'Oxa Meal, et en clair une nuance de fond par rubrique.
ThemeData themeRepas(ThemeData t, String vue) {
  final clair = t.brightness == Brightness.light;
  final plate = clair ? orangeRepas : const Color(0xFFF59A3C);
  final fond = !clair
      ? t.colorScheme.surface
      : vue == 'jour'
          ? const Color(0xFFFFF3DF)
          : vue == 'semaine'
              ? const Color(0xFFFFECD9)
              : const Color(0xFFFFE6D8);
  final s = t.colorScheme.copyWith(
    primary: plate,
    onPrimary: _texteRepas,
    secondary: clair ? _encreClaire : const Color(0xFFFFB066),
    surface: fond,
    surfaceContainer: clair ? const Color(0xFFFFFAF4) : t.colorScheme.surfaceContainer,
    onSurface: clair ? _texteRepas : t.colorScheme.onSurface,
    onSurfaceVariant: clair ? const Color(0xFF85542B) : t.colorScheme.onSurfaceVariant,
    outline: clair ? const Color(0xFFF3D0AD) : t.colorScheme.outline,
  );
  return t.copyWith(
    colorScheme: s,
    scaffoldBackgroundColor: fond,
    appBarTheme: t.appBarTheme.copyWith(backgroundColor: fond),
    inputDecorationTheme: t.inputDecorationTheme.copyWith(fillColor: s.surfaceContainer),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: plate,
        foregroundColor: _texteRepas,
        minimumSize: const Size.fromHeight(48),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

extension CouleursRepas on BuildContext {
  ColorScheme get cs => Theme.of(this).colorScheme;
  /// L'orange en fond léger (cartes mises en avant).
  Color get doux => cs.primary.withValues(alpha: 0.16);
  /// L'orange lisible en texte.
  Color get encre => cs.secondary;
}

/// Une carte du module : fond clair, coins arrondis.
class Carte extends StatelessWidget {
  const Carte({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.couleur, this.onTap, this.rayon = 20});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? couleur;
  final VoidCallback? onTap;
  final double rayon;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(rayon);
    return Material(
      color: couleur ?? context.cs.surfaceContainer,
      borderRadius: r,
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? Padding(padding: padding, child: child) : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Une pastille à toucher (régime, filtre…) : pleine quand elle est choisie.
class Puce extends StatelessWidget {
  const Puce(this.texte, {super.key, required this.on, required this.onTap, this.badge});
  final String texte;
  final bool on;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final s = context.cs;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? s.onSurface : s.surfaceContainer,
        shape: StadiumBorder(side: BorderSide(color: on ? s.onSurface : s.outline)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(texte, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: on ? s.surface : s.onSurfaceVariant)),
              if (badge != null) ...[
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: context.doux, borderRadius: BorderRadius.circular(99)),
                  child: Text(badge!, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: context.encre)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// Petit titre en capitales (« PETIT-DÉJEUNER »).
class Surtitre extends StatelessWidget {
  const Surtitre(this.texte, {super.key});
  final String texte;
  @override
  Widget build(BuildContext context) => Text(texte.toUpperCase(),
      style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w600, color: context.cs.onSurfaceVariant));
}

/// Une feuille qui monte du bas : titre, texte, contenu qui défile, pied fixe.
Future<T?> ouvrirFeuille<T>(BuildContext context, {required String titre, String? texte, required WidgetBuilder contenu, WidgetBuilder? pied}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.cs.surface,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.92),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Flexible(
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
              Text(titre, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              if (texte != null) ...[
                const SizedBox(height: 4),
                Text(texte, style: TextStyle(fontSize: 13.5, height: 1.35, color: ctx.cs.onSurfaceVariant)),
              ],
              const SizedBox(height: 14),
              contenu(ctx),
            ]),
          ),
          if (pied != null)
            DecoratedBox(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: ctx.cs.outline))),
              child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), child: pied(ctx)),
            ),
        ]),
      ),
    ),
  );
}

/// − n + (jours, personnes).
class CompteurRepas extends StatelessWidget {
  const CompteurRepas({super.key, required this.v, required this.min, required this.max, required this.onChange, required this.label});
  final int v, min, max;
  final ValueChanged<int> onChange;
  final String label;

  @override
  Widget build(BuildContext context) {
    Widget bouton(IconData i, String l, bool actif, int n) => IconButton.filledTonal(
          tooltip: l,
          visualDensity: VisualDensity.compact,
          onPressed: actif ? () => onChange(n) : null,
          icon: Icon(i, size: 16),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      bouton(Icons.remove, '$label : moins', v > min, v - 1),
      SizedBox(width: 30, child: Text('$v', textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
      bouton(Icons.add, '$label : plus', v < max, v + 1),
    ]);
  }
}

/// Case ronde de la liste de courses.
class Coche extends StatelessWidget {
  const Coche({super.key, required this.on});
  final bool on;
  @override
  Widget build(BuildContext context) => Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? context.cs.primary : null,
          border: Border.all(color: on ? context.cs.primary : context.cs.outline, width: 2),
        ),
        child: on ? Icon(Icons.check, size: 15, color: context.cs.onPrimary) : null,
      );
}

/// Bouton « une autre idée » des suggestions et de la semaine.
class BoutonAutre extends StatelessWidget {
  const BoutonAutre({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
        tooltip: label,
        onPressed: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        icon: const Icon(Icons.autorenew, size: 19),
      );
}

/// Budget de la semaine saisi à la main, en euros (vide : pas de budget).
class ChampBudget extends StatefulWidget {
  const ChampBudget({super.key, required this.v, required this.onChange});
  final num? v;
  final ValueChanged<num?> onChange;
  @override
  State<ChampBudget> createState() => _ChampBudgetState();
}

class _ChampBudgetState extends State<ChampBudget> {
  late final _t = TextEditingController(text: widget.v != null ? nombre(widget.v!) : '');

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  void _valider() {
    final x = num.tryParse(_t.text.replaceAll(',', '.'));
    widget.onChange(x != null && x > 0 ? math.min(rond(x), 2000) : null);
  }

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 86,
          child: TextField(
            controller: _t,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            onSubmitted: (_) => _valider(),
            onTapOutside: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              _valider();
            },
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'Autre',
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              fillColor: context.doux,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text('€ / semaine', style: TextStyle(fontSize: 13, color: context.cs.onSurfaceVariant)),
      ]);
}

/* ---------------- préférences ---------------- */

/// « Végétarien · halal · sans lactose · 30 min max »
String resumePrefs(PrefsRepas p) {
  final sans = p.allergies.map((k) => nomAllergie(k).toLowerCase()).toList();
  return [
    regimes[p.regime.clamp(0, 3).toInt()],
    if (p.culte > 0) cultes[p.culte.clamp(0, 2).toInt()].toLowerCase(),
    if (sans.isNotEmpty) 'sans ${sans.join(', ')}',
    tempsRepas[p.temps.clamp(0, 2).toInt()],
  ].join(' · ');
}

/// Les préférences repas, une question repliable par réglage. `recettes` (mode Suivi : Repas réduit aux
/// recettes) : sans le budget courses, qui sert à la semaine.
class FormPrefs extends StatelessWidget {
  const FormPrefs({super.key, required this.p, required this.onChange, this.recettes = false});
  final PrefsRepas p;
  final ValueChanged<PrefsRepas> onChange;
  final bool recettes;

  List<String> _bascule(List<String> l, String x) => l.contains(x) ? l.where((y) => y != x).toList() : [...l, x];
  String _liste(Iterable<String> l, String vide) => l.isEmpty ? vide : l.join(', ');

  @override
  Widget build(BuildContext context) {
    final aide = TextStyle(fontSize: 12.5, height: 1.4, color: context.cs.onSurfaceVariant);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Groupe(titre: '1 · Ton régime', resume: regimes[p.regime.clamp(0, 3).toInt()], children: [
        for (var i = 0; i < regimes.length; i++) Puce(regimes[i], on: p.regime == i, onTap: () => onChange(p.copie(regime: i))),
      ]),
      Groupe(titre: '2 · Halal ou casher', resume: cultes[p.culte.clamp(0, 2).toInt()], children: [
        for (var i = 0; i < cultes.length; i++) Puce(cultes[i], on: p.culte == i, onTap: () => onChange(p.copie(culte: i))),
        if (p.culte > 0)
          SizedBox(
            width: double.infinity,
            child: Text(
              p.culte == 1
                  ? 'Sans porc. Pour la viande, choisis-la certifiée halal.'
                  : 'Sans porc ni fruits de mer, et jamais viande et laitage dans le même plat. Pour la viande, choisis-la certifiée casher.',
              style: aide,
            ),
          ),
      ]),
      Groupe(titre: '3 · Allergies ou intolérances', resume: _liste(p.allergies.map(nomAllergie), 'Aucune'), children: [
        for (final (k, n) in allergiesRepas) Puce(n, on: p.allergies.contains(k), onTap: () => onChange(p.copie(allergies: _bascule(p.allergies, k)))),
      ]),
      Groupe(titre: "4 · Ce que tu n'aimes pas", resume: _liste(p.exclus.map(nomAliment), 'Rien'), children: [
        ChoixAliments(
          replie: true,
          choisis: p.exclus,
          perso: p.perso,
          onBasculer: (id) => onChange(p.copie(exclus: _bascule(p.exclus, id))),
          onAjouter: (a) => onChange(p.copie(perso: [...p.perso, a], exclus: [...p.exclus, a.id])),
        ),
      ]),
      Groupe(titre: '5 · Temps de cuisine en semaine', resume: tempsRepas[p.temps.clamp(0, 2).toInt()], children: [
        for (var i = 0; i < tempsRepas.length; i++) Puce(tempsRepas[i], on: p.temps == i, onTap: () => onChange(p.copie(temps: i))),
      ]),
      Groupe(titre: '6 · Ton matériel', resume: _liste(p.mat.map(nomMateriel), 'Aucun'), children: [
        for (final (k, n) in materielsRepas) Puce(n, on: p.mat.contains(k), onTap: () => onChange(p.copie(mat: _bascule(p.mat, k)))),
      ]),
      if (!recettes)
        Groupe(titre: '7 · Ton budget courses', resume: p.budget != null ? '${euros(p.budget!)} par semaine' : 'Pas de budget', children: [
          Puce('Pas de budget', on: p.budget == null, onTap: () => onChange(p.copie(budget: () => null))),
          for (final x in const [30, 50, 70, 100]) Puce(euros(x), on: p.budget == x, onTap: () => onChange(p.copie(budget: () => x))),
          ChampBudget(key: ValueKey(p.budget), v: p.budget, onChange: (v) => onChange(p.copie(budget: () => v))),
          SizedBox(
            width: double.infinity,
            child: Text(
              "Pour la liste de courses de la semaine. L'app estime ce qu'elle coûte et te propose des recettes moins chères si tu dépasses.",
              style: aide,
            ),
          ),
        ]),
      const SizedBox(height: 8),
      Carte(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: SwitchListTile(
          value: p.kcal,
          onChanged: (v) => onChange(p.copie(kcal: v)),
          title: const Text('Afficher les calories', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500)),
          subtitle: const Text('kcal, glucides et lipides en plus des protéines', style: TextStyle(fontSize: 12.5)),
        ),
      ),
    ]);
  }
}

/// Une question repliable : le titre, la réponse résumée, et les choix une fois ouverte.
class Groupe extends StatefulWidget {
  const Groupe({super.key, required this.titre, required this.resume, required this.children});
  final String titre, resume;
  final List<Widget> children;
  @override
  State<Groupe> createState() => _GroupeState();
}

class _GroupeState extends State<Groupe> {
  bool _ouvert = false;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Carte(
          rayon: 18,
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            InkWell(
              onTap: () => setState(() => _ouvert = !_ouvert),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.titre, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      Text(widget.resume, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: context.cs.onSurfaceVariant)),
                    ]),
                  ),
                  Icon(_ouvert ? Icons.expand_less : Icons.expand_more, color: context.cs.onSurfaceVariant),
                ]),
              ),
            ),
            if (_ouvert)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Wrap(spacing: 6, runSpacing: 6, children: widget.children),
              ),
          ]),
        ),
      );
}

/// Choix d'aliments : une loupe, les rayons (repliables ou non), chaque aliment avec son emoji, et l'ajout
/// d'un aliment qui manque (gardé dans les préférences, badge « perso »).
class ChoixAliments extends StatefulWidget {
  const ChoixAliments({super.key, required this.choisis, required this.perso, required this.onBasculer, required this.onAjouter, this.replie = false});
  final List<String> choisis;
  final List<AlimentPerso> perso;
  final ValueChanged<String> onBasculer;
  final ValueChanged<AlimentPerso> onAjouter;
  final bool replie;
  @override
  State<ChoixAliments> createState() => _ChoixAlimentsState();
}

class _ChoixAlimentsState extends State<ChoixAliments> {
  String _q = '';
  bool _ajout = false;
  final _ouverts = <String>{};

  Widget _pastille(String id) => Puce('${emojiDe(id)} ${nomAliment(id)}',
      on: widget.choisis.contains(id), badge: estPerso(id) ? 'perso' : null, onTap: () => widget.onBasculer(id));

  @override
  Widget build(BuildContext context) {
    final trouves = chercherAliments(_q, widget.perso);
    return SizedBox(
      width: double.infinity,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          onChanged: (v) => setState(() => _q = v),
          decoration: InputDecoration(
            hintText: 'Rechercher un aliment…',
            prefixIcon: const Icon(Icons.search, size: 20),
            isDense: true,
            fillColor: context.cs.surface,
          ),
        ),
        const SizedBox(height: 8),
        if (_q.trim().isNotEmpty)
          trouves.isEmpty
              ? Text('Rien trouvé : ajoute-le ci-dessous.', style: TextStyle(fontSize: 13, color: context.cs.onSurfaceVariant))
              : Wrap(spacing: 6, runSpacing: 6, children: [for (final id in trouves) _pastille(id)])
        else
          for (final ray in alimentsParRayon(widget.perso))
            if (widget.replie)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: context.cs.surface,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    InkWell(
                      onTap: () => setState(() => _ouverts.contains(ray.k) ? _ouverts.remove(ray.k) : _ouverts.add(ray.k)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(children: [
                          Expanded(child: Text(ray.n, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
                          if (ray.l.where(widget.choisis.contains).isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                              decoration: BoxDecoration(color: context.cs.primary, borderRadius: BorderRadius.circular(99)),
                              child: Text('${ray.l.where(widget.choisis.contains).length}',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.cs.onPrimary)),
                            ),
                          Icon(_ouverts.contains(ray.k) ? Icons.expand_less : Icons.expand_more, size: 20, color: context.cs.onSurfaceVariant),
                        ]),
                      ),
                    ),
                    if (_ouverts.contains(ray.k))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        child: Wrap(spacing: 6, runSpacing: 6, children: [for (final id in ray.l) _pastille(id)]),
                      ),
                  ]),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(padding: const EdgeInsets.only(left: 2, bottom: 6), child: Surtitre(ray.n)),
                  Wrap(spacing: 6, runSpacing: 6, children: [for (final id in ray.l) _pastille(id)]),
                ]),
              ),
        const SizedBox(height: 4),
        if (_ajout)
          FormAliment(
            nom0: _q,
            existants: widget.perso,
            onAnnuler: () => setState(() => _ajout = false),
            onValider: (a) {
              widget.onAjouter(a);
              setState(() {
                _ajout = false;
                _q = '';
              });
            },
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _ajout = true),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Ajouter un aliment'),
              style: TextButton.styleFrom(foregroundColor: context.encre),
            ),
          ),
      ]),
    );
  }
}

/// Petit formulaire : nom, rayon, emoji.
class FormAliment extends StatefulWidget {
  const FormAliment({super.key, required this.nom0, required this.existants, required this.onValider, required this.onAnnuler});
  final String nom0;
  final List<AlimentPerso> existants;
  final ValueChanged<AlimentPerso> onValider;
  final VoidCallback onAnnuler;
  @override
  State<FormAliment> createState() => _FormAlimentState();
}

class _FormAlimentState extends State<FormAliment> {
  late final _n = TextEditingController(text: widget.nom0);
  String _ray = 'leg';
  String _e = emojisRayon['leg']!.first;

  @override
  void dispose() {
    _n.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rayons = donneesRepas.rayons.where((x) => x.k != 'base');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: context.cs.primary.withValues(alpha: 0.4))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: _n,
          maxLength: 40,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(hintText: "Nom de l'aliment", isDense: true, counterText: ''),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final x in rayons)
            Puce(x.n, on: _ray == x.k, onTap: () => setState(() {
                  _ray = x.k;
                  _e = (emojisRayon[x.k] ?? emojisRayon['autre']!).first;
                })),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (final x in emojisRayon[_ray] ?? emojisRayon['autre']!)
            InkWell(
              onTap: () => setState(() => _e = x),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _e == x ? context.doux : context.cs.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: _e == x ? Border.all(color: context.cs.primary, width: 2) : null,
                ),
                child: Text(x, style: const TextStyle(fontSize: 19)),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: widget.onAnnuler, child: const Text('Annuler'))),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
              onPressed: _n.text.trim().length < 2 ? null : () => widget.onValider(nouvelAliment(_n.text, _ray, _e, widget.existants)),
              child: const Text('Ajouter'),
            ),
          ),
        ]),
      ]),
    );
  }
}

/* ---------------- besoins et protéines ---------------- */

/// « Ces repas t'apportent x g de protéines, ton besoin est de X g », et de quoi compléter s'il manque.
class CarteBilanProteines extends StatelessWidget {
  const CarteBilanProteines({super.key, required this.bilan, this.semaine = false});
  final BilanProteines bilan;
  final bool semaine;

  @override
  Widget build(BuildContext context) {
    final ok = bilan.manque == 0, pct = math.min(1.0, bilan.apport / math.max(1, bilan.besoin));
    final gros = TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: ok ? context.encre : context.cs.onSurface);
    return Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(
          TextSpan(style: const TextStyle(fontSize: 14.5, height: 1.35), children: [
            TextSpan(text: semaine ? "Ces repas t'apportent en moyenne " : "Ces repas t'apportent "),
            TextSpan(text: '${bilan.apport} g', style: gros),
            TextSpan(text: semaine ? ' de protéines par jour.\n' : ' de protéines.\n'),
            const TextSpan(text: 'Ton besoin pour ces repas : '),
            TextSpan(text: '${bilan.besoin} g', style: gros.copyWith(color: context.cs.onSurface)),
          ]),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(value: pct, minHeight: 8, backgroundColor: context.doux, color: context.cs.primary),
        ),
        const SizedBox(height: 8),
        Text(
          ok
              ? "C'est bon : rien à compter, les portions sont déjà calculées pour toi."
              : 'Il manque environ ${bilan.manque} g : un skyr (+15 g) ou deux œufs (+12 g) suffit.',
          style: TextStyle(fontSize: 12.5, height: 1.35, color: context.cs.onSurfaceVariant),
        ),
      ]),
    );
  }
}

class CarteBesoins extends StatelessWidget {
  const CarteBesoins({super.key, required this.b, required this.kcal});
  final Besoins b;
  final bool kcal;

  @override
  Widget build(BuildContext context) {
    final petit = TextStyle(fontSize: 12.5, height: 1.4, color: context.cs.onSurfaceVariant);
    Widget chiffre(String v, String n, {bool accent = false}) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: accent ? context.doux : context.cs.surface, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v, style: TextStyle(fontSize: 22, height: 1, fontWeight: FontWeight.w700, color: accent ? context.encre : null)),
              const SizedBox(height: 4),
              Text(n, style: TextStyle(fontSize: 11.5, height: 1.3, color: context.cs.onSurfaceVariant)),
            ]),
          ),
        );
    return Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Tes besoins du jour', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            chiffre('${b.p} g', 'protéines', accent: true),
            const SizedBox(width: 8),
            if (kcal) ...[
              chiffre('${b.kcal}', 'kcal'),
              const SizedBox(width: 8),
              chiffre('${b.g} g', 'glucides · ${b.l} g lipides'),
            ] else ...[
              chiffre('4', 'repas, dont une collation'),
              const SizedBox(width: 8),
              chiffre('½', "de l'assiette en légumes, midi et soir"),
            ],
          ]),
        ),
        if (b.eau != null && b.eau! > 0) ...[
          const SizedBox(height: 10),
          Row(children: [
            const Icon(Icons.water_drop, size: 16, color: Color(0xFF2F8FD8)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Eau : environ ${nombre(rond(b.eau! / 100) / 10)} l dans la journée${b.seance ? ", dont un demi-litre par heure de sport" : ''}.',
                style: petit,
              ),
            ),
          ]),
        ],
        if (b.ajustement != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(12)),
            child: Text(b.ajustement!, style: petit),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          b.seance
              ? "Jour de séance : un peu plus de féculents, surtout au repas d'avant et à la collation d'après."
              : 'Jour de repos : un peu moins de féculents, plus de légumes et de bonnes graisses.',
          style: petit.copyWith(fontSize: 12),
        ),
      ]),
    );
  }
}

/// Repères simples et sûrs pour le sportif (pas des prescriptions).
class ConseilsNutrition extends StatefulWidget {
  const ConseilsNutrition({super.key, required this.vegan});
  final bool vegan;
  @override
  State<ConseilsNutrition> createState() => _ConseilsNutritionState();
}

class _ConseilsNutritionState extends State<ConseilsNutrition> {
  int? _ouvert;

  @override
  Widget build(BuildContext context) {
    final l = [
      ('💪', 'Créatine',
          "Le complément le mieux étudié pour la force : 3 à 5 g par jour, tous les jours, à n'importe quelle heure. Pas besoin de « charge ». Garde une bonne hydratation."),
      ('☀️', 'Vitamine D', "D'octobre à mars, le soleil ne suffit plus en France. Un dosage sanguin chez ton médecin dit s'il faut compléter."),
      ('🐟', 'Oméga-3',
          "Deux portions de poisson gras par semaine (saumon, sardines, maquereau) ; sinon noix, colza et lin, ou un complément d'huile de poisson ou d'algue."),
      if (widget.vegan)
        ('🌱', 'B12 et fer (végan)',
            'La vitamine B12 se complète toujours en alimentation végane. Pour le fer, associe légumineuses et vitamine C (agrumes, poivron), et évite le thé ou le café pendant le repas.'),
      ('🧂', 'Sel et chaleur', "Après une séance longue ou très transpirée, un peu de sel dans le repas suivant aide à récupérer l'eau perdue."),
    ];
    return Carte(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Conseils nutrition', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        for (var i = 0; i < l.length; i++)
          InkWell(
            onTap: () => setState(() => _ouvert = _ouvert == i ? null : i),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(l[i].$1, style: const TextStyle(fontSize: 15)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l[i].$2, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                  Icon(_ouvert == i ? Icons.expand_less : Icons.expand_more, size: 20, color: context.cs.onSurfaceVariant),
                ]),
                if (_ouvert == i)
                  Padding(
                    padding: const EdgeInsets.only(left: 30, top: 6),
                    child: Text(l[i].$3, style: TextStyle(fontSize: 13.5, height: 1.45, color: context.cs.onSurfaceVariant)),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class Prudence extends StatelessWidget {
  const Prudence({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          'Des repères généraux, pas un avis médical. En cas de pathologie, de grossesse ou de trouble alimentaire, parles-en à un médecin ou à un diététicien.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.5, height: 1.45, color: context.cs.onSurfaceVariant),
        ),
      );
}

/* ---------------- recettes ---------------- */

/* dans les tests, pas de photo à aller chercher sur Internet : la pastille */
final _sansReseau = Platform.environment.containsKey('FLUTTER_TEST');

String? urlPhoto(Recette r, {bool large = false}) => r.photo == null
    ? null
    : 'https://images.unsplash.com/${r.photo!.img}?${large ? 'w=1080&h=540&crop=entropy' : 'w=240&h=240'}&fit=crop&auto=format&q=70';

/// Vignette d'une recette : sa photo, ou une pastille colorée selon le moment (pas de photo, hors ligne).
class VignetteRecette extends StatelessWidget {
  const VignetteRecette({super.key, required this.r, this.large = false, this.taille = 64});
  final Recette r;
  final bool large;
  final double taille;

  @override
  Widget build(BuildContext context) {
    final (IconData icone, List<Color> teintes) = switch (r.m) {
      'matin' => (Icons.wb_twilight, const [Color(0xFFFDE68A), Color(0xFFFDBA74)]),
      'collation' => (Icons.cookie, const [Color(0xFFFECDD3), Color(0xFFF9A8D4)]),
      _ => (Icons.ramen_dining, const [Color(0xFFA7F3D0), Color(0xFF5EEAD4)]),
    };
    final pastille = DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(colors: teintes, begin: Alignment.topLeft, end: Alignment.bottomRight)),
      child: Center(child: Icon(icone, color: Colors.white.withValues(alpha: 0.9), size: (large ? 72 : taille) * 0.5)),
    );
    final url = urlPhoto(r, large: large);
    final img = url == null || _sansReseau
        ? pastille
        : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => pastille, loadingBuilder: (_, enfant, ch) => ch == null ? enfant : pastille);
    return ClipRRect(
      borderRadius: BorderRadius.circular(large ? 22 : 14),
      child: SizedBox(width: large ? double.infinity : taille, height: large ? 160 : taille, child: img),
    );
  }
}

/// Une recette dans une liste : vignette, nom, temps, protéines à ta portion, coût.
class CarteRecette extends StatelessWidget {
  const CarteRecette({super.key, required this.r, required this.b, required this.p, this.c, required this.onOuvrir, this.droite, this.sous});
  final Recette r;
  final Besoins b;
  final PrefsRepas p;
  final String? c;
  final VoidCallback onOuvrir;
  final Widget? droite, sous;

  @override
  Widget build(BuildContext context) {
    final f = portion(r, b, c), m = macros(r, f), manque = protManquantes(r, b, c);
    final gris = TextStyle(fontSize: 12.5, color: context.cs.onSurfaceVariant);
    return Carte(
      padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
      child: Row(children: [
        Expanded(
          child: InkWell(
            onTap: onOuvrir,
            borderRadius: BorderRadius.circular(14),
            child: Row(children: [
              VignetteRecette(r: r),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (c != null) Surtitre(nomCreneau[c]!),
                  Text(r.n, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, height: 1.2, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.schedule, size: 13, color: context.cs.onSurfaceVariant),
                      const SizedBox(width: 3),
                      Text('${r.min} min', style: gris),
                    ]),
                    Text('${m.p} g de protéines${manque > 0 ? ' + $manque g à ajouter' : ''}',
                        style: gris.copyWith(fontWeight: FontWeight.w600, color: context.encre)),
                    if (p.kcal) Text('${m.kcal} kcal', style: gris),
                    Text('≈ ${euros(coutRecette(r, f, p.prix))}', style: gris),
                  ]),
                  ?sous,
                ]),
              ),
            ]),
          ),
        ),
        droite ?? Icon(Icons.chevron_right, color: context.cs.onSurfaceVariant),
      ]),
    );
  }
}

/// Ouvre la fiche d'une recette, à la portion de la personne ; le nombre de personnes se règle.
Future<void> ouvrirFiche(BuildContext context, Recette r, {required Besoins b, required PrefsRepas p, required Map<String, dynamic> a, String? c, int pers0 = 1}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: context.cs.surface,
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.94),
        child: FicheRecette(r: r, b: b, p: p, a: a, c: c, pers0: pers0),
      ),
    );

class FicheRecette extends StatefulWidget {
  const FicheRecette({super.key, required this.r, required this.b, required this.p, required this.a, this.c, this.pers0 = 1});
  final Recette r;
  final Besoins b;
  final PrefsRepas p;
  final Map<String, dynamic> a;
  final String? c;
  final int pers0;
  @override
  State<FicheRecette> createState() => _FicheRecetteState();
}

class _FicheRecetteState extends State<FicheRecette> {
  late int _pers = widget.pers0;

  @override
  Widget build(BuildContext context) {
    final r = widget.r, b = widget.b, c = widget.c, p = widget.p;
    final f = portion(r, b, c), m = macros(r, f), reg = regimeDe(r), alg = allergenesDe(r);
    final profil = widget.a['profil'] is Map ? widget.a['profil'] as Map : const {};
    final mineur = (profil['Âge'] is num ? profil['Âge'] as num : 30) < 18;
    final gris = TextStyle(fontSize: 13.5, height: 1.4, color: context.cs.onSurfaceVariant);
    final gluc = glucManquants(r, b, c), prot = protManquantes(r, b, c);
    Widget encart(String t) => Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(color: context.doux, borderRadius: BorderRadius.circular(12)),
          child: Text(t, style: TextStyle(fontSize: 13, height: 1.4, color: context.encre)),
        );
    Widget macro(String v, String n, {bool accent = false}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: accent ? context.doux : context.cs.surfaceContainer, borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Text(v, style: TextStyle(fontSize: 19, height: 1, fontWeight: FontWeight.w700, color: accent ? context.encre : null)),
              const SizedBox(height: 4),
              Text(n, style: TextStyle(fontSize: 11, color: context.cs.onSurfaceVariant)),
            ]),
          ),
        );
    final cout = _pers > 1
        ? 'Coût estimé : environ ${euros(coutRecette(r, f + _pers - 1, p.prix))} pour $_pers personnes, prix moyens en supermarché.'
        : 'Coût estimé : environ ${euros(coutRecette(r, f, p.prix))} la portion, prix moyens en supermarché.';
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), shrinkWrap: true, children: [
      VignetteRecette(r: r, large: true),
      if (r.photo != null && !_sansReseau)
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 4),
          child: Text('Photo : ${r.photo!.auteur} sur Unsplash', style: TextStyle(fontSize: 11, color: context.cs.onSurfaceVariant)),
        ),
      const SizedBox(height: 10),
      Text(r.n, style: const TextStyle(fontSize: 23, height: 1.2, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(
        '${r.min} min · ${reg > 0 ? regimes[reg] : 'Avec viande'}${alg.isNotEmpty ? ' · Contient : ${alg.map((k) => nomAllergie(k).toLowerCase()).join(', ')}' : ''}',
        style: gris,
      ),
      const SizedBox(height: 12),
      Row(children: [
        macro('${m.p} g', 'protéines', accent: true),
        const SizedBox(width: 6),
        if (p.kcal) ...[
          macro('${m.g} g', 'glucides'),
          const SizedBox(width: 6),
          macro('${m.l} g', 'lipides'),
          const SizedBox(width: 6),
          macro('${m.kcal}', 'kcal'),
        ] else
          Expanded(
            flex: 3,
            child: Text('Pour une portion à ta mesure (×${nombre(f)} la recette de base).', style: gris.copyWith(fontSize: 12.5)),
          ),
      ]),
      if (r.m == 'repas') AssiettesObjectif(r: r, mineur: mineur),
      if (gluc > 0)
        encart("Journée d'endurance : ajoute environ $gluc g de glucides à ce repas, par exemple un bol de riz, deux tranches de pain ou une banane."),
      if (prot > 0) encart('Pour tenir ton objectif à ce repas, ajoute environ $prot g de protéines : un skyr, deux œufs ou un verre de lait.'),
      const SizedBox(height: 18),
      Row(children: [
        const Expanded(child: Text('Ingrédients', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
        IconButton.filledTonal(
          tooltip: 'Une personne de moins',
          visualDensity: VisualDensity.compact,
          onPressed: _pers > 1 ? () => setState(() => _pers--) : null,
          icon: const Icon(Icons.remove, size: 16),
        ),
        SizedBox(width: 92, child: Text(_pers > 1 ? '$_pers personnes' : '1 personne', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5))),
        IconButton.filledTonal(
          tooltip: 'Une personne de plus',
          visualDensity: VisualDensity.compact,
          onPressed: _pers < 8 ? () => setState(() => _pers++) : null,
          icon: const Icon(Icons.add, size: 16),
        ),
      ]),
      const SizedBox(height: 6),
      Carte(
        rayon: 18,
        padding: EdgeInsets.zero,
        child: Column(children: [
          for (final (i, (id, g)) in r.ing.indexed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(border: i == 0 ? null : Border(top: BorderSide(color: context.cs.outline.withValues(alpha: 0.6)))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text('${emojiDe(id)}  ${nomAliment(id)}', style: const TextStyle(fontSize: 14.5))),
                const SizedBox(width: 10),
                Text.rich(TextSpan(children: [
                  TextSpan(text: quantite(id, g * (f + _pers - 1)), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                  if (sec.contains(id)) TextSpan(text: ' (sec)', style: TextStyle(fontSize: 12, color: context.cs.onSurfaceVariant)),
                ])),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      Text(cout, style: gris.copyWith(fontSize: 12.5)),
      if (p.culte > 0 && reg == 0)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(p.culte == 1 ? 'Prends une viande certifiée halal.' : 'Prends une viande certifiée casher.', style: gris.copyWith(fontSize: 12.5)),
        ),
      const SizedBox(height: 18),
      const Text('Préparation', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      for (final (i, t) in r.e.indexed)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Carte(
            rayon: 18,
            padding: const EdgeInsets.all(14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${i + 1}', style: TextStyle(fontSize: 20, height: 1.1, fontWeight: FontWeight.w700, color: context.encre)),
              const SizedBox(width: 12),
              Expanded(child: Text(t, style: const TextStyle(fontSize: 14.5, height: 1.45))),
            ]),
          ),
        ),
      if (r.note.isNotEmpty)
        Carte(
          couleur: context.doux,
          rayon: 18,
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('LE CONSEIL NUTRITION', style: TextStyle(fontSize: 12, letterSpacing: 1, fontWeight: FontWeight.w600, color: context.encre)),
            const SizedBox(height: 4),
            Text(r.note, style: const TextStyle(fontSize: 14, height: 1.45)),
          ]),
        ),
    ]);
  }
}

/* ---------------- assiettes selon l'objectif ---------------- */

const _cLegumes = Color(0xFF3F8F6B), _cProteines = Color(0xFFC65D72), _cFeculents = Color(0xFFD8A548), _cPlat = Color(0xFF9C4A3C);

typedef _Part = ({double v, Color c, String e});

/// Une assiette vue de dessus : le premier secteur part de midi vers la gauche (les légumes), les suivants
/// de midi vers la droite. Une assiette normale est dessinée à 84 %.
class _PeintreAssiette extends CustomPainter {
  _PeintreAssiette(this.parts, this.grande, this.bord, this.contour);
  final List<_Part> parts;
  final bool grande;
  final Color bord, contour;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 100 * (grande ? 1 : 0.84), centre = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(centre, 49.5 * k, Paint()..color = bord);
    canvas.drawCircle(centre, 49.5 * k, Paint()
      ..color = contour
      ..style = PaintingStyle.stroke);
    final rect = Rect.fromCircle(center: centre, radius: 41 * k);
    void secteur(double a1, double a2, _Part p) {
      final plein = a2 - a1 >= 359.9;
      if (plein) {
        canvas.drawCircle(centre, 41 * k, Paint()..color = p.c);
      } else {
        final debut = a1 * math.pi / 180, balayage = (a2 - a1) * math.pi / 180;
        canvas.drawArc(rect, debut, balayage, true, Paint()..color = p.c);
        canvas.drawArc(rect, debut, balayage, true, Paint()
          ..color = bord
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 * k
          ..strokeJoin = StrokeJoin.round);
      }
      final milieu = (a1 + a2) / 2 * math.pi / 180;
      final pos = plein ? centre : centre + Offset(math.cos(milieu), math.sin(milieu)) * 24 * k;
      final tp = TextPainter(text: TextSpan(text: p.e, style: TextStyle(fontSize: 11 * k)), textDirection: TextDirection.ltr)..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    final a = parts.first;
    secteur(-90 - 360 * a.v, -90, a);
    var cur = -90.0;
    for (final p in parts.skip(1)) {
      secteur(cur, cur + 360 * p.v, p);
      cur += 360 * p.v;
    }
  }

  @override
  bool shouldRepaint(_PeintreAssiette oldDelegate) => oldDelegate.parts != parts || oldDelegate.grande != grande;
}

typedef _Ligne = ({String nom, String cat, Color c, double Function(Objectif o) fr, bool reste});

/// Les 3 assiettes d'un plat, selon l'objectif : même plat pour tous, chacun prend la colonne de son objectif.
class AssiettesObjectif extends StatelessWidget {
  const AssiettesObjectif({super.key, required this.r, this.mineur = false});
  final Recette r;
  final bool mineur;

  @override
  Widget build(BuildContext context) {
    final a = assietteDe(r);
    const titre = Text('Ton assiette, selon ton objectif', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700));
    final gris = TextStyle(fontSize: 12.5, height: 1.35, color: context.cs.onSurfaceVariant);
    if (a.bol) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Carte(
          rayon: 18,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            titre,
            const SizedBox(height: 4),
            Text(
              'Se sert en bol, avec du pain : un grand bol et deux tranches en prise de muscle, un bol normal et une tranche sinon. À côté : ${(a.accomp ?? '').toLowerCase()}.',
              style: gris.copyWith(fontSize: 13.5),
            ),
          ]),
        ),
      );
    }
    String noms(List<String> l) => '${l.take(2).map(nomAliment).join(', ')}${l.length > 2 ? '…' : ''}';
    String e1(List<String> l, String defaut) => l.isNotEmpty ? emojiDe(l.first) : defaut;
    final List<_Ligne> lignes;
    final List<_Part> Function(Objectif o) parts;
    if (a.type == 'complet') {
      double partDuPlat(Objectif o) => a.accomp != null ? partPlat[o]! : 1.0;
      lignes = [
        (nom: 'Le plat', cat: 'tout est mélangé', c: _cPlat, fr: partDuPlat, reste: false),
        if (a.accomp != null) (nom: 'Légumes à côté', cat: a.accomp!, c: _cLegumes, fr: (o) => 1 - partPlat[o]!, reste: false),
      ];
      parts = (o) => a.accomp != null
          ? [(v: 1 - partPlat[o]!, c: _cLegumes, e: '🥗'), (v: partPlat[o]!, c: _cPlat, e: e1(a.p, '🍲'))]
          : [(v: 1.0, c: _cPlat, e: e1(a.p, '🍲'))];
    } else {
      final mijote = a.type == 'mijote';
      lignes = [
        mijote
            ? (nom: 'Légumes à côté', cat: a.accomp ?? '', c: _cLegumes, fr: (o) => fractions[o]!.l, reste: true)
            : (nom: noms(a.l), cat: 'légumes', c: _cLegumes, fr: (o) => fractions[o]!.l, reste: true),
        (
          nom: mijote ? 'Le plat mijoté' : noms(a.p),
          cat: mijote ? 'protéines et sauce' : 'protéines',
          c: _cProteines,
          fr: (o) => fractions[o]!.p,
          reste: false,
        ),
        (nom: a.sansFeculent ? 'Pain ou quinoa, à ajouter' : noms(a.f), cat: 'féculents', c: _cFeculents, fr: (o) => fractions[o]!.f, reste: false),
      ];
      parts = (o) => [
            (v: fractions[o]!.l, c: _cLegumes, e: mijote ? '🥗' : e1(a.l, '🥗')),
            (v: fractions[o]!.p, c: _cProteines, e: e1(a.p, '🍗')),
            (v: fractions[o]!.f, c: _cFeculents, e: a.sansFeculent ? '🍞' : e1(a.f, '🍚')),
          ];
    }
    final prot = protParAssiette(r, a);
    Widget fraction(_Ligne l, Objectif o) => Expanded(
          child: Text(
            l.reste && o == Objectif.seche ? 'le reste' : (texteFraction(l.fr(o)).isEmpty ? '—' : texteFraction(l.fr(o))),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: l.reste && o == Objectif.seche ? 12.5 : 18, fontWeight: FontWeight.w600),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Carte(
        rayon: 18,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          titre,
          const SizedBox(height: 2),
          Text('Même plat pour tous : prends la colonne de ton objectif.', style: gris),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            const Spacer(flex: 13),
            for (final o in Objectif.values)
              Expanded(
                flex: 10,
                child: Column(children: [
                  CustomPaint(size: const Size(72, 72), painter: _PeintreAssiette(parts(o), fractions[o]!.grande, context.cs.surfaceContainer, context.cs.outline)),
                  const SizedBox(height: 4),
                  Text(nomObjectif[o]!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, height: 1.15, fontWeight: FontWeight.w600)),
                  Text(fractions[o]!.grande ? 'grande assiette' : 'assiette normale',
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: context.cs.onSurfaceVariant)),
                ]),
              ),
          ]),
          const SizedBox(height: 6),
          for (final l in lignes)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: context.cs.outline.withValues(alpha: 0.6)))),
              child: Row(children: [
                Expanded(
                  flex: 13,
                  child: Row(children: [
                    Container(width: 12, height: 12, decoration: BoxDecoration(color: l.c, borderRadius: BorderRadius.circular(4))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l.nom, style: const TextStyle(fontSize: 13.5, height: 1.2, fontWeight: FontWeight.w600)),
                        Text(l.cat, style: TextStyle(fontSize: 11, height: 1.3, color: context.cs.onSurfaceVariant)),
                      ]),
                    ),
                  ]),
                ),
                for (final o in Objectif.values) Expanded(flex: 10, child: Row(children: [fraction(l, o)])),
              ]),
            ),
          Container(
            padding: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: context.cs.outline.withValues(alpha: 0.6)))),
            child: Row(children: [
              Expanded(flex: 13, child: Text('Protéines par assiette', style: TextStyle(fontSize: 11.5, color: context.cs.onSurfaceVariant))),
              for (final o in Objectif.values)
                Expanded(
                  flex: 10,
                  child: Text('≈ ${prot[o]} g', textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
          if (a.type == 'separe' && a.accomp != null) ...[
            const SizedBox(height: 8),
            Text('Pas assez de légumes dans la recette : complète avec ${a.accomp!.toLowerCase()}.', style: const TextStyle(fontSize: 12.5, height: 1.35)),
          ],
          if (a.gras.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Gras : ${a.gras.map(nomAliment).join(', ').toLowerCase()}, en petite quantité (environ une cuillère à soupe).', style: gris),
          ],
          const SizedBox(height: 8),
          Text(
            "Grande assiette ≈ 28 cm, normale ≈ 24 cm. Remplis d'abord les légumes.${mineur ? '' : ' En sèche, ressers-toi en légumes seulement.'}",
            style: gris.copyWith(fontSize: 12),
          ),
        ]),
      ),
    );
  }
}
