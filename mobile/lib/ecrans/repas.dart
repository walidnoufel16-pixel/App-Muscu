/* L'onglet Repas, Oxa Meal (comme web/app/repas/page.tsx) : chaque rubrique répond à une question.
   - Aujourd'hui : mes besoins, mes protéines, une idée par repas ; le type de journée en pastille.
   - Ma semaine : le budget en une ligne (il ouvre les réglages de la semaine et du budget), la semaine
     jour par jour, et la liste de courses (bouton toujours à portée de pouce).
   - Recettes : un seul rang de filtres, dont « Mon frigo » (ce que j'ai déjà).
   Mode Suivi : les recettes seulement (selon les préférences), sans Aujourd'hui ni Ma semaine.
   Les préférences repas ont une seule porte, la même dans les deux modes : la roue en haut à droite,
   à côté de l'avatar du Profil. */
import 'dart:convert';

import 'package:flutter/services.dart' show HapticFeedback, rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../donnees/compte.dart';
import '../logique/budget.dart';
import '../logique/mode.dart' show Mode, jourDe, modeDe;
import '../logique/modele.dart';
import '../logique/repas.dart';
import 'avatar_profil.dart';
import 'repas_elements.dart';

typedef Ecrire = Future<bool> Function(Object Function(Map<String, dynamic> doc) changer);

const _jours = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

class EcranRepas extends StatefulWidget {
  const EcranRepas({super.key, required this.compte});
  final Compte compte;

  @override
  State<EcranRepas> createState() => _EcranRepasState();
}

class _EcranRepasState extends State<EcranRepas> {
  String _vue = 'jour';
  /// Le type de journée choisi à la main (sinon : séance faite aujourd'hui ou non).
  bool? _seance;

  Compte get compte => widget.compte;

  @override
  void initState() {
    super.initState();
    if (!donneesRepasPretes) _charger();
  }

  Future<void> _charger() async {
    try {
      chargerDonneesRepas(jsonDecode(await rootBundle.loadString('assets/repas.json')) as Map<String, dynamic>);
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<bool> _ecrire(Object Function(Map<String, dynamic> doc) changer) async {
    final err = await compte.changer(changer);
    if (err != null && mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(err)));
    return err == null;
  }

  /// La seule porte des préférences repas : la roue de l'en-tête, dans les deux modes.
  Future<void> _preferences(BuildContext context, PrefsRepas p, bool suivi) async {
    var brouillon = p;
    final ok = await ouvrirFeuille<bool>(
      context,
      titre: 'Préférences repas',
      texte: 'Les recettes proposées en tiennent compte partout.',
      contenu: (ctx) => StatefulBuilder(
        builder: (ctx, maj) => FormPrefs(p: brouillon, recettes: suivi, onChange: (q) => maj(() => brouillon = q)),
      ),
      pied: (ctx) => FilledButton(
        onPressed: () {
          HapticFeedback.lightImpact();
          Navigator.pop(ctx, true);
        },
        child: const Text('Enregistrer'),
      ),
    );
    if (ok == true) await _ecrire((doc) => avecPrefs(doc, (_) => brouillon.copie(fait: true)));
  }

  @override
  Widget build(BuildContext context) {
    if (!donneesRepasPretes) {
      return Scaffold(
        appBar: AppBar(title: const Text('Oxa Meal', style: TextStyle(fontWeight: FontWeight.w700)), actions: [AvatarProfil(compte: compte)]),
        body: const Center(child: Text('Chargement des recettes…')),
      );
    }
    return ListenableBuilder(
      listenable: compte,
      builder: (context, _) {
        final e = compte.etat ?? const Etat();
        final a = e.a, p = prefsDe(a), suivi = modeDe(a) == Mode.suivi;
        final vue = suivi ? 'recettes' : _vue;
        final auj = jourDe(DateTime.now());
        /* jour de séance : déjà entraîné aujourd'hui (musculation, cardio ou course), sinon au choix */
        final actif = e.hist.any((l) => l.d == auj) ||
            e.cardio.any((c) => c['ts'] is num && jourDe(DateTime.fromMillisecondsSinceEpoch((c['ts'] as num).toInt())) == auj) ||
            e.sorties.any((s) => s['d'] == auj);
        final seance = _seance ?? actif;
        final b = besoins(e, seance);
        final semaine = vue == 'semaine' ? _DonneesSemaine(p, semaineDe(a), b) : null;
        return Theme(
          data: themeRepas(Theme.of(context), vue),
          child: Builder(
            builder: (context) => Scaffold(
              appBar: AppBar(
                title: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Surtitre('Repas'),
                  Text('Oxa Meal', style: TextStyle(fontWeight: FontWeight.w700)),
                ]),
                actions: [
                  IconButton.filledTonal(
                    tooltip: 'Préférences repas',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _preferences(context, p, suivi);
                    },
                    icon: const Icon(Icons.settings_outlined, size: 20),
                  ),
                  AvatarProfil(compte: compte),
                ],
              ),
              floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
              floatingActionButton: semaine == null
                  ? null
                  : _BoutonCourses(d: semaine, onTap: () => ouvrirCoursesSemaine(context, compte: compte, b: b, ecrire: _ecrire)),
              body: ListView(
                padding: EdgeInsets.fromLTRB(16, 4, 16, semaine != null ? 100 : 24),
                children: [
                  if (!p.fait) ...[
                    /* préférences jamais réglées : une invitation, pas un passage obligé ; la porte reste la roue */
                    Carte(
                      couleur: context.doux,
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        Icon(Icons.tune, color: context.encre),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text.rich(TextSpan(children: [
                            TextSpan(text: 'Choisis tes préférences culinaires\n', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.encre)),
                            TextSpan(
                              text: "Régime, allergies, ce que tu n'aimes pas, ton temps : touche la roue en haut, les recettes s'adaptent.",
                              style: TextStyle(fontSize: 13, height: 1.35, color: context.cs.onSurfaceVariant),
                            ),
                          ])),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (!suivi) ...[
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'jour', label: Text("Aujourd'hui")),
                        ButtonSegment(value: 'semaine', label: Text('Ma semaine')),
                        ButtonSegment(value: 'recettes', label: Text('Recettes')),
                      ],
                      selected: {vue},
                      onSelectionChanged: (s) {
                        HapticFeedback.selectionClick();
                        setState(() => _vue = s.first);
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (vue == 'jour')
                    _Jour(
                      e: e,
                      p: p,
                      b: b,
                      auj: auj,
                      seance: seance,
                      onSeance: (v) => setState(() => _seance = v),
                      ecrire: _ecrire,
                    ),
                  if (semaine != null) _Semaine(d: semaine, compte: compte, ecrire: _ecrire),
                  if (vue == 'recettes') _Recettes(compte: compte, p: p, b: b, ecrire: _ecrire),
                  const SizedBox(height: 12),
                  const Prudence(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<void> _partager(String titre, String texte) async {
  try {
    await SharePlus.instance.share(ShareParams(text: texte, subject: titre));
  } catch (_) {}
}

/* ---------------- aujourd'hui ---------------- */

class _Jour extends StatefulWidget {
  const _Jour({required this.e, required this.p, required this.b, required this.auj, required this.seance, required this.onSeance, required this.ecrire});
  final Etat e;
  final PrefsRepas p;
  final Besoins b;
  final String auj;
  final bool seance;
  final ValueChanged<bool> onSeance;
  final Ecrire ecrire;

  @override
  State<_Jour> createState() => _JourState();
}

class _JourState extends State<_Jour> {
  final _decal = <String, int>{};

  @override
  Widget build(BuildContext context) {
    final p = widget.p, b = widget.b, auj = widget.auj, seance = widget.seance;
    final s = suggestions(p, auj, seance, _decal);
    final repas = [for (final c in creneaux) if (s[c] != null) (s[c]!, c)];
    /* le repas qui suit la séance : d'après l'heure de la séance faite aujourd'hui (sinon le dîner) */
    final ts = widget.e.hist.where((l) => l.d == auj && l.ts != null).lastOrNull?.ts;
    final recup = seance ? repasRecuperation(ts != null ? DateTime.fromMillisecondsSinceEpoch(ts).hour : null) : null;
    final liste = listeCourses([for (final (r, c) in repas) CaseSemaine(0, c, r, false)], b, p.pers, p.stock);
    final nb = liste.fold<int>(0, (n, x) => n + x.l.length);
    final manges = mangesDe(widget.e.a, auj);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      /* le type de journée : deviné (séance faite aujourd'hui), touché pour l'inverser */
      Align(
        alignment: Alignment.centerLeft,
        child: Semantics(
          label: 'Type de journée : ${seance ? 'Jour de séance' : 'Jour de repos'}. Changer',
          button: true,
          excludeSemantics: true,
          child: ActionChip(
            avatar: Icon(seance ? Icons.fitness_center : Icons.weekend, size: 16, color: context.encre),
            label: Text(seance ? 'Jour de séance' : 'Jour de repos', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            backgroundColor: context.cs.surfaceContainer,
            side: BorderSide.none,
            shape: const StadiumBorder(),
            onPressed: () {
              HapticFeedback.selectionClick();
              widget.onSeance(!seance);
            },
          ),
        ),
      ),
      const SizedBox(height: 10),
      CarteBilanProteines(bilan: bilanProteines(repas, b)),
      const SizedBox(height: 10),
      CarteBesoins(b: b, kcal: p.kcal),
      const SizedBox(height: 16),
      Row(children: [
        const Expanded(child: Text("Idées pour aujourd'hui", style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
        if (nb > 0)
          TextButton.icon(
            onPressed: () => ouvrirFeuille<void>(
              context,
              titre: 'Courses du jour',
              texte: "Pour les repas proposés aujourd'hui${p.pers > 1 ? ', pour ${p.pers} personnes' : ''}"
                  "${p.stock.isNotEmpty ? ' · sans ce qui est déjà dans ton frigo' : ''}",
              contenu: (ctx) => _Rayons(liste: liste),
              pied: (ctx) => FilledButton.icon(
                onPressed: () => _partager('Courses du jour', 'Courses du jour Oxa\n\n${texteCourses(liste, const [])}'),
                icon: const Icon(Icons.ios_share, size: 18),
                label: const Text('Partager la liste'),
              ),
            ),
            icon: const Icon(Icons.shopping_cart_outlined, size: 18),
            label: const Text('Courses du jour'),
            style: TextButton.styleFrom(foregroundColor: context.encre),
          ),
      ]),
      const SizedBox(height: 6),
      for (final (r, c) in repas)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: CarteRecette(
            r: r,
            c: c,
            b: b,
            p: p,
            onOuvrir: () => ouvrirFiche(context, r, b: b, p: p, a: widget.e.a, c: c),
            droite: BoutonAutre(label: 'Une autre idée : ${nomCreneau[c]}', onTap: () => setState(() => _decal[c] = (_decal[c] ?? 0) + 1)),
            sous: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (recup == c)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('✦ Repas de récupération, après ta séance', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: context.encre)),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: _Mange(fait: manges.contains(c), onTap: () => widget.ecrire((doc) => basculerMange(doc, auj, c))),
              ),
            ]),
          ),
        ),
      const SizedBox(height: 4),
      ConseilsNutrition(vegan: p.regime == 3),
    ]);
  }
}

/// « J'ai mangé ça » : le repas est marqué comme mangé.
class _Mange extends StatelessWidget {
  const _Mange({required this.fait, required this.onTap});
  final bool fait;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        toggled: fait,
        child: Material(
          color: fait ? context.cs.primary : context.doux,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (fait) ...[Icon(Icons.check, size: 14, color: context.cs.onPrimary), const SizedBox(width: 4)],
                Text(fait ? 'Mangé' : "J'ai mangé ça",
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fait ? context.cs.onPrimary : context.encre)),
              ]),
            ),
          ),
        ),
      );
}

/// Une liste de courses en lecture : les rayons, chaque aliment avec sa quantité.
class _Rayons extends StatelessWidget {
  const _Rayons({required this.liste});
  final List<RayonCourses> liste;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final x in liste)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Carte(
              rayon: 18,
              padding: EdgeInsets.zero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Surtitre(x.n)),
                for (final a in x.l)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(border: Border(top: BorderSide(color: context.cs.outline.withValues(alpha: 0.6)))),
                    child: Row(children: [
                      Expanded(child: Text(avecEmoji(a.id), style: const TextStyle(fontSize: 14.5))),
                      Text(a.texte, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                    ]),
                  ),
              ]),
            ),
          ),
      ]);
}

/* ---------------- ma semaine ---------------- */

/// Ce que la rubrique Ma semaine calcule une fois : les repas, la liste, le budget.
class _DonneesSemaine {
  _DonneesSemaine(this.p, this.s, this.b)
      : cases = planSemaine(p, s),
        pers = p.pers {
    liste = listeCourses(cases, b, pers, p.stock);
    est = estimer(liste, s.articles, !p.conso, p.prix);
    nbArticles = liste.fold<int>(0, (n, r) => n + r.l.length) + s.articles.length;
    restants = liste.fold<int>(0, (n, r) => n + r.l.where((x) => !s.coches.contains(x.id)).length) +
        s.articles.where((a) => !s.coches.contains(a.id)).length;
  }
  final PrefsRepas p;
  final SemaineRepas s;
  final Besoins b;
  final List<CaseSemaine> cases;
  final int pers;
  late final List<RayonCourses> liste;
  late final Estimation est;
  late final int nbArticles, restants;

  /// null sans budget ; sinon « ok », « limite » (plus de 90 %) ou « depasse ».
  String? get etatBudget {
    final budget = p.budget;
    if (budget == null) return null;
    final part = est.total / budget;
    return part > 1 ? 'depasse' : part > 0.9 ? 'limite' : 'ok';
  }
}

Color _couleurBudget(BuildContext context, String? etat) => etat == 'depasse'
    ? context.cs.error
    : etat == 'limite'
        ? const Color(0xFFF59E0B)
        : context.encre;

class _BoutonCourses extends StatelessWidget {
  const _BoutonCourses({required this.d, required this.onTap});
  final _DonneesSemaine d;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
        heroTag: 'courses-semaine',
        backgroundColor: context.cs.primary,
        foregroundColor: context.cs.onPrimary,
        onPressed: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        icon: const Icon(Icons.shopping_cart_outlined),
        label: Text(d.restants < d.nbArticles
            ? 'Courses de la semaine · ${d.restants} sur ${d.nbArticles}'
            : 'Courses de la semaine · ${d.nbArticles} articles'),
      );
}

class _Semaine extends StatefulWidget {
  const _Semaine({required this.d, required this.compte, required this.ecrire});
  final _DonneesSemaine d;
  final Compte compte;
  final Ecrire ecrire;
  @override
  State<_Semaine> createState() => _SemaineState();
}

class _SemaineState extends State<_Semaine> {
  /* jours dépliés : repliés par défaut, la semaine se lit d'un coup d'œil (jour, repas, coût) */
  final _ouverts = <int>{};

  @override
  Widget build(BuildContext context) {
    final d = widget.d, p = d.p, s = d.s, b = d.b, pers = d.pers;
    final parJour = coutsParJour(d.cases, b, pers, s.jours, p.stock, p.prix);
    final joursPlanifies = [for (var j = 0; j < s.jours; j++) if (d.cases.any((k) => k.jour == j)) j];
    final budget = p.budget, etat = d.etatBudget, couleur = _couleurBudget(context, etat);
    final resume = [s.jours > 1 ? '${s.jours} jours' : '1 jour', pers > 1 ? '$pers personnes' : '1 personne', p.conso ? 'consommé' : 'en caisse'].join(' · ');
    final a = widget.compte.etat?.a ?? const <String, dynamic>{};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (d.cases.isNotEmpty) ...[
        CarteBilanProteines(semaine: true, bilan: bilanProteines([for (final k in d.cases) (k.r, k.c)], b, joursPlanifies.isEmpty ? 1 : joursPlanifies.length)),
        const SizedBox(height: 10),
      ],
      /* le budget en une ligne : touché, il ouvre les réglages de la semaine */
      Semantics(
        button: true,
        label: 'Paramétrer ma semaine et mon budget',
        child: Carte(
          rayon: 22,
          onTap: () => ouvrirReglagesSemaine(context, compte: widget.compte, b: b, ecrire: widget.ecrire),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '≈ ${euros(d.est.total)}', style: const TextStyle(fontSize: 30, height: 1, fontWeight: FontWeight.w700)),
                    if (budget != null) TextSpan(text: '  sur ${euros(budget)}', style: TextStyle(fontSize: 14, color: context.cs.onSurfaceVariant)),
                  ])),
                  const SizedBox(height: 6),
                  Text(resume, style: TextStyle(fontSize: 13, color: context.cs.onSurfaceVariant)),
                ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(99)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.tune, size: 16),
                  SizedBox(width: 4),
                  Text('Paramétrer', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ]),
              ),
            ]),
            if (budget != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: (d.est.total / budget).clamp(0, 1).toDouble(), minHeight: 8, backgroundColor: context.cs.surface, color: couleur),
              ),
              const SizedBox(height: 6),
              Text(
                etat == 'depasse' ? '${euros(d.est.total - budget)} au-dessus de ton budget · voir les échanges' : 'Il te reste environ ${euros(budget - d.est.total)}',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: couleur),
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text('Fixer un budget pour la semaine', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: context.encre)),
            ],
          ]),
        ),
      ),
      const SizedBox(height: 14),
      if (joursPlanifies.isNotEmpty)
        Row(children: [
          const Expanded(child: Text('Jour par jour', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          TextButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              widget.ecrire((doc) => avecSemaine(doc, (x) => x.copie(graine: x.graine + 1, choix: const {}, coches: const [])));
            },
            icon: const Icon(Icons.autorenew, size: 16),
            label: const Text('Autre semaine'),
            style: TextButton.styleFrom(foregroundColor: context.encre),
          ),
        ])
      else
        Carte(
          rayon: 18,
          child: Text(
            'Aucune recette ne correspond à tes réglages (temps, matériel, régime, allergies) : élargis-en un dans « Paramétrer » ou dans tes préférences.',
            style: TextStyle(fontSize: 14, height: 1.4, color: context.cs.onSurfaceVariant),
          ),
        ),
      for (final j in joursPlanifies) ...[
        _JourSemaine(
          j: j,
          du: [for (final k in d.cases) if (k.jour == j) k],
          cout: parJour[j],
          ouvert: _ouverts.contains(j),
          onBasculer: () => setState(() => _ouverts.contains(j) ? _ouverts.remove(j) : _ouverts.add(j)),
          carte: (k) => CarteRecette(
            r: k.r,
            c: k.c,
            b: b,
            p: p,
            onOuvrir: () => ouvrirFiche(context, k.r, b: b, p: p, a: a, c: k.c, pers0: pers),
            sous: k.reste
                ? Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text("Les restes du dîner d'hier", style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: context.encre)),
                  )
                : null,
            droite: k.reste
                ? const SizedBox(width: 40)
                : BoutonAutre(
                    label: 'Changer : ${_jours[j]}, ${nomCreneau[k.c]}',
                    onTap: () {
                      final autre = autreRecette(p, d.cases, k);
                      widget.ecrire((doc) => avecSemaine(doc, (x) => x.copie(choix: {...x.choix, '${k.jour}|${k.c}': autre.id})));
                    },
                  ),
          ),
        ),
        const SizedBox(height: 8),
      ],
      if (joursPlanifies.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            pers > 1
                ? 'Coût de ce que les repas de chaque jour consomment, pour $pers personnes. En caisse, les paquets entiers font un peu plus.'
                : 'Coût de ce que les repas de chaque jour consomment. En caisse, les paquets entiers font un peu plus.',
            style: TextStyle(fontSize: 12, height: 1.45, color: context.cs.onSurfaceVariant),
          ),
        ),
    ]);
  }
}

class _JourSemaine extends StatelessWidget {
  const _JourSemaine({required this.j, required this.du, required this.cout, required this.ouvert, required this.onBasculer, required this.carte});
  final int j;
  final List<CaseSemaine> du;
  final num cout;
  final bool ouvert;
  final VoidCallback onBasculer;
  final Widget Function(CaseSemaine k) carte;

  @override
  Widget build(BuildContext context) => Carte(
        padding: EdgeInsets.zero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onBasculer();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text.rich(TextSpan(children: [
                      TextSpan(text: _jours[j], style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                      TextSpan(text: '  ${du.length > 1 ? '${du.length} repas' : '1 repas'}', style: TextStyle(fontSize: 12.5, color: context.cs.onSurfaceVariant)),
                    ])),
                    if (!ouvert)
                      Text(du.map((k) => k.r.n).join(' · '),
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: context.cs.onSurfaceVariant)),
                  ]),
                ),
                const SizedBox(width: 8),
                Text('≈ ${euros(cout)}', semanticsLabel: 'Environ ${euros(cout)} ce jour-là', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Icon(ouvert ? Icons.expand_less : Icons.expand_more, color: context.cs.onSurfaceVariant),
              ]),
            ),
          ),
          if (ouvert)
            Container(
              color: context.cs.surface.withValues(alpha: 0.5),
              padding: const EdgeInsets.all(6),
              child: Column(children: [
                for (final k in du) Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: carte(k)),
              ]),
            ),
        ]),
      );
}

/// Réglages de la semaine (jours, personnes, repas) et du budget, dans une feuille qui suit le compte.
Future<void> ouvrirReglagesSemaine(BuildContext context, {required Compte compte, required Besoins b, required Ecrire ecrire}) => ouvrirFeuille<void>(
      context,
      titre: 'Ma semaine et mon budget',
      contenu: (ctx) => ListenableBuilder(
        listenable: compte,
        builder: (ctx, _) {
          final a = compte.etat?.a ?? const <String, dynamic>{};
          final d = _DonneesSemaine(prefsDe(a), semaineDe(a), b);
          final s = d.s;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Carte(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Expanded(child: Text('Nombre de jours', style: TextStyle(fontSize: 14.5))),
                  CompteurRepas(
                    v: s.jours,
                    min: 1,
                    max: 7,
                    label: 'jours',
                    onChange: (v) => ecrire((doc) => avecSemaine(doc, (x) => x.copie(jours: v, choix: const {}))),
                  ),
                ]),
                const SizedBox(height: 6),
                Row(children: [
                  const Expanded(child: Text('Personnes', style: TextStyle(fontSize: 14.5))),
                  CompteurRepas(
                    v: d.pers,
                    min: 1,
                    max: 8,
                    label: 'personnes',
                    onChange: (v) => ecrire((doc) => avecPrefs(doc, (q) => q.copie(pers: v))),
                  ),
                ]),
                const SizedBox(height: 14),
                const Surtitre('Repas à prévoir'),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final c in creneaux)
                    Puce(nomCreneau[c]!, on: s.creneaux.contains(c), onTap: () {
                      final on = s.creneaux.contains(c);
                      ecrire((doc) => avecSemaine(
                          doc,
                          (x) => x.copie(
                                creneaux: on ? x.creneaux.where((y) => y != c).toList() : [for (final y in creneaux) if (y == c || x.creneaux.contains(y)) y],
                                choix: const {},
                              )));
                    }),
                ]),
              ]),
            ),
            const SizedBox(height: 10),
            _CarteBudget(d: d, ecrire: ecrire),
          ]);
        },
      ),
    );

/// « Budget des courses » : estimation de la liste (fourchette selon le magasin), en caisse ou consommée,
/// jauge face au budget de la semaine, et des échanges de recettes si ça dépasse.
class _CarteBudget extends StatelessWidget {
  const _CarteBudget({required this.d, required this.ecrire});
  final _DonneesSemaine d;
  final Ecrire ecrire;

  @override
  Widget build(BuildContext context) {
    final p = d.p, s = d.s, b = d.b, est = d.est, budget = p.budget, etat = d.etatBudget, couleur = _couleurBudget(context, etat);
    final props = etat != null && etat != 'ok' ? echanges(p, s, b, 3) : const <Echange>[];
    final gris = TextStyle(fontSize: 12.5, height: 1.4, color: context.cs.onSurfaceVariant);
    return Carte(
      rayon: 22,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          const Expanded(child: Text('Budget des courses', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          Text('Prix moyens estimés', style: gris.copyWith(fontSize: 12)),
        ]),
        const SizedBox(height: 8),
        Text.rich(TextSpan(children: [
          TextSpan(text: '≈ ${euros(est.total)}', style: const TextStyle(fontSize: 34, height: 1, fontWeight: FontWeight.w700)),
          if (budget != null) TextSpan(text: '  sur ${euros(budget)}', style: TextStyle(fontSize: 14, color: context.cs.onSurfaceVariant)),
        ])),
        const SizedBox(height: 4),
        Text('Entre ${euros(est.bas)} et ${euros(est.haut)} selon le magasin.', style: gris),
        if (budget != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: (est.total / budget).clamp(0, 1).toDouble(), minHeight: 10, backgroundColor: context.cs.surface, color: couleur),
          ),
          const SizedBox(height: 6),
          Text(etat == 'depasse' ? '${euros(est.total - budget)} au-dessus de ton budget' : 'Il te reste environ ${euros(budget - est.total)}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: couleur)),
        ],
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('Mon budget', style: TextStyle(fontSize: 13.5)),
          ChampBudget(key: ValueKey(budget), v: budget, onChange: (v) => ecrire((doc) => avecPrefs(doc, (q) => q.copie(budget: () => v)))),
        ]),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [ButtonSegment(value: false, label: Text('En caisse')), ButtonSegment(value: true, label: Text('Consommé'))],
          selected: {p.conso},
          onSelectionChanged: (v) => ecrire((doc) => avecPrefs(doc, (q) => q.copie(conso: v.first))),
        ),
        const SizedBox(height: 6),
        Text(
          p.conso
              ? 'Seulement ce que les repas de la semaine utilisent : le reste des paquets te servira plus tard.'
              : 'Paquets entiers : ce que tu paies vraiment au magasin.',
          style: gris.copyWith(fontSize: 12),
        ),
        if (props.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Surtitre('Pour alléger la note'),
          const SizedBox(height: 6),
          for (final e in props)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              decoration: BoxDecoration(color: context.cs.surface, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${_jours[e.k.jour]} · ${nomCreneau[e.k.c]}', style: gris.copyWith(fontSize: 11.5, fontWeight: FontWeight.w500)),
                    Text(e.k.r.n, maxLines: 1, overflow: TextOverflow.ellipsis, style: gris.copyWith(fontSize: 13, decoration: TextDecoration.lineThrough)),
                    Text(e.vers.n, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ]),
                ),
                Text('−${euros(e.gain)}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: context.encre)),
                const SizedBox(width: 6),
                TextButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    ecrire((doc) => avecSemaine(doc, (x) => x.copie(choix: {...x.choix, '${e.k.jour}|${e.k.c}': e.vers.id})));
                  },
                  child: const Text('Échanger'),
                ),
              ]),
            ),
          if (etat == 'depasse')
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: FilledButton(
                onPressed: () async {
                  HapticFeedback.mediumImpact();
                  final x = ajuster(p, s, b), apres = estimerSemaine(p, x, b).total;
                  final messager = ScaffoldMessenger.maybeOf(context);
                  if (await ecrire((doc) => avecSemaine(doc, (_) => x))) {
                    messager?.showSnackBar(SnackBar(
                      content: Text(apres <= budget!
                          ? 'Semaine ajustée : environ ${euros(apres)} au lieu de ${euros(est.total)}.'
                          : 'Après ajustement, ta semaine coûte encore environ ${euros(apres)}. Tu peux retirer un repas ou augmenter ton budget.'),
                    ));
                  }
                },
                child: const Text('Ajuster ma semaine au budget'),
              ),
            ),
        ],
        const SizedBox(height: 8),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            title: const Text('Détail par rayon', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
            children: [
              for (final r in est.rayons)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [Expanded(child: Text(r.n, style: const TextStyle(fontSize: 13.5))), Text(euros(r.total), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))]),
                ),
              if (est.libres > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [const Expanded(child: Text('Mes articles', style: TextStyle(fontSize: 13.5))), Text(euros(est.libres), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))]),
                ),
              const SizedBox(height: 4),
              Text("Prix moyens en supermarché en France, marque distributeur. Touche le prix d'un article de la liste pour mettre celui de ton magasin.", style: gris.copyWith(fontSize: 11.5)),
            ],
          ),
        ),
      ]),
    );
  }
}

/// La liste de courses de la semaine, à cocher au magasin : mes articles, puis les rayons ; le prix se corrige.
Future<void> ouvrirCoursesSemaine(BuildContext context, {required Compte compte, required Besoins b, required Ecrire ecrire}) {
  final cle = GlobalKey<_ListeCoursesState>();
  return ouvrirFeuille<void>(
    context,
    titre: 'Liste de courses',
    contenu: (ctx) => _ListeCourses(key: cle, compte: compte, b: b, ecrire: ecrire),
    pied: (ctx) => FilledButton.icon(
      onPressed: () {
        HapticFeedback.lightImpact();
        cle.currentState?.partager();
      },
      icon: const Icon(Icons.ios_share, size: 18),
      label: const Text('Partager la liste'),
    ),
  );
}

class _ListeCourses extends StatefulWidget {
  const _ListeCourses({super.key, required this.compte, required this.b, required this.ecrire});
  final Compte compte;
  final Besoins b;
  final Ecrire ecrire;
  @override
  State<_ListeCourses> createState() => _ListeCoursesState();
}

class _ListeCoursesState extends State<_ListeCourses> {
  /* cochées et articles tenus ici dès le toucher (au magasin, le réseau peut traîner), puis rangés dans le compte */
  late List<String> _coches = semaineDe(widget.compte.etat?.a).coches;
  late List<ArticleLibre> _articles = semaineDe(widget.compte.etat?.a).articles;
  bool _ajout = false;

  _DonneesSemaine get _d {
    final a = widget.compte.etat?.a ?? const <String, dynamic>{};
    return _DonneesSemaine(prefsDe(a), semaineDe(a).copie(coches: _coches, articles: _articles), widget.b);
  }

  void _ranger() {
    final coches = _coches, articles = _articles;
    widget.ecrire((doc) => avecSemaine(doc, (x) => x.copie(coches: coches, articles: articles)));
  }

  void _cocher(String id) {
    HapticFeedback.selectionClick();
    setState(() => _coches = _coches.contains(id) ? _coches.where((y) => y != id).toList() : [..._coches, id]);
    _ranger();
  }

  void partager() {
    final d = _d;
    _partager('Liste de courses',
        'Liste de courses Oxa\n\n${texteCourses(d.liste, _coches, _articles)}\n\nBudget estimé : environ ${euros(d.est.total)}');
  }

  Future<void> _prix(String id, PrefsRepas p) async {
    final pack = emballage(id) ?? 1000;
    final actuel = (prixKg(id, p.prix) ?? 0) * pack / 1000;
    final t = TextEditingController();
    final r = await ouvrirFeuille<({bool ok, num? kg})>(
      context,
      titre: avecEmoji(id),
      texte: 'Prix moyen : environ ${euros((donneesRepas.prix[id]?.$1 ?? 0) * pack / 1000)} pour ${quantite(id, pack, true)}.',
      contenu: (ctx) => Carte(
        child: Row(children: [
          Expanded(child: Text('Chez toi, pour ${quantite(id, pack, true)}', style: const TextStyle(fontSize: 14.5))),
          SizedBox(
            width: 96,
            child: TextField(
              controller: t,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.right,
              decoration: InputDecoration(hintText: nombre((actuel * 100).round() / 100), isDense: true, fillColor: ctx.cs.surface),
            ),
          ),
          const SizedBox(width: 6),
          const Text('€'),
        ]),
      ),
      pied: (ctx) => Row(children: [
        Expanded(
          child: OutlinedButton(
            onPressed: p.prix[id] == null ? null : () => Navigator.pop(ctx, (ok: true, kg: null)),
            child: const Text('Prix moyen'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton(
            onPressed: () {
              final v = num.tryParse(t.text.replaceAll(',', '.'));
              if (v != null && v > 0) Navigator.pop(ctx, (ok: true, kg: (v / pack * 1000 * 100).round() / 100));
            },
            child: const Text('Enregistrer'),
          ),
        ),
      ]),
    );
    if (r == null || !r.ok) return;
    await widget.ecrire((doc) => avecPrefs(doc, (q) {
          final prix = {...q.prix};
          if (r.kg == null) {
            prix.remove(id);
          } else {
            prix[id] = r.kg!;
          }
          return q.copie(prix: prix);
        }));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.compte,
        builder: (context, _) {
          final d = _d, p = d.p;
          final ligne = BorderSide(color: context.cs.outline.withValues(alpha: 0.6));
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              '${d.restants} sur ${d.nbArticles} à prendre${p.stock.isNotEmpty ? ' · sans ce qui est déjà dans ton frigo' : ''}',
              style: TextStyle(fontSize: 13.5, color: context.cs.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            /* articles ajoutés à la main */
            Carte(
              padding: EdgeInsets.zero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_articles.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 4), child: Surtitre('Mes articles')),
                for (final a in _articles)
                  Container(
                    decoration: BoxDecoration(border: Border(top: ligne)),
                    child: Row(children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => _cocher(a.id),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                            child: Row(children: [
                              Coche(on: _coches.contains(a.id)),
                              const SizedBox(width: 12),
                              Text(a.e, style: const TextStyle(fontSize: 18)),
                              const SizedBox(width: 8),
                              Expanded(child: _Barre(texte: a.n, barre: _coches.contains(a.id))),
                              if (a.q.isNotEmpty) Text(a.q, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              if (a.prix != null) ...[const SizedBox(width: 6), Text(euros(a.prix!), style: TextStyle(fontSize: 12.5, color: context.cs.onSurfaceVariant))],
                            ]),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Retirer ${a.n}',
                        onPressed: () {
                          setState(() {
                            _articles = _articles.where((x) => x.id != a.id).toList();
                            _coches = _coches.where((y) => y != a.id).toList();
                          });
                          _ranger();
                        },
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ]),
                  ),
                if (_ajout)
                  _AjoutArticle(
                    onAnnuler: () => setState(() => _ajout = false),
                    onAjouter: (a) {
                      setState(() {
                        _articles = [..._articles, a];
                        _ajout = false;
                      });
                      _ranger();
                    },
                  )
                else
                  InkWell(
                    onTap: () => setState(() => _ajout = true),
                    child: Container(
                      decoration: BoxDecoration(border: _articles.isEmpty ? null : Border(top: ligne)),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      child: Row(children: [
                        Icon(Icons.add, size: 18, color: context.encre),
                        const SizedBox(width: 8),
                        Text('Ajouter un article', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: context.encre)),
                      ]),
                    ),
                  ),
              ]),
            ),
            for (final ray in d.liste) ...[
              const SizedBox(height: 10),
              Carte(
                padding: EdgeInsets.zero,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 4), child: Surtitre(ray.n)),
                  for (final x in ray.l)
                    Container(
                      decoration: BoxDecoration(border: Border(top: ligne)),
                      child: Row(children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _cocher(x.id),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                              child: Row(children: [
                                Coche(on: _coches.contains(x.id)),
                                const SizedBox(width: 12),
                                Text(emojiDe(x.id), style: const TextStyle(fontSize: 18)),
                                const SizedBox(width: 8),
                                Expanded(child: _Barre(texte: nomAliment(x.id), barre: _coches.contains(x.id))),
                                Text(x.texte, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              ]),
                            ),
                          ),
                        ),
                        /* prix estimé : touché, il se corrige au prix de son magasin */
                        TextButton(
                          onPressed: () => _prix(x.id, p),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(68, 36),
                            foregroundColor: p.prix[x.id] != null ? context.encre : context.cs.onSurfaceVariant,
                          ),
                          child: Text(euros(d.est.lignes[x.id] ?? 0),
                              semanticsLabel: 'Prix de ${nomAliment(x.id)} : environ ${euros(d.est.lignes[x.id] ?? 0)}. Modifier',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: p.prix[x.id] != null ? FontWeight.w600 : FontWeight.w400,
                                decoration: TextDecoration.underline,
                                decorationStyle: TextDecorationStyle.dotted,
                              )),
                        ),
                      ]),
                    ),
                ]),
              ),
            ],
          ]);
        },
      );
}

class _Barre extends StatelessWidget {
  const _Barre({required this.texte, required this.barre});
  final String texte;
  final bool barre;
  @override
  Widget build(BuildContext context) => Text(texte,
      style: TextStyle(
        fontSize: 14.5,
        color: barre ? context.cs.onSurfaceVariant : null,
        decoration: barre ? TextDecoration.lineThrough : null,
      ));
}

/// « + Ajouter un article » : nom, quantité libre, prix facultatif, emoji.
class _AjoutArticle extends StatefulWidget {
  const _AjoutArticle({required this.onAjouter, required this.onAnnuler});
  final ValueChanged<ArticleLibre> onAjouter;
  final VoidCallback onAnnuler;
  @override
  State<_AjoutArticle> createState() => _AjoutArticleState();
}

class _AjoutArticleState extends State<_AjoutArticle> {
  final _n = TextEditingController(), _q = TextEditingController(), _px = TextEditingController();
  String _e = '🛒';

  @override
  void dispose() {
    _n.dispose();
    _q.dispose();
    _px.dispose();
    super.dispose();
  }

  void _valider() {
    final n = _n.text.trim();
    if (n.length < 2) return;
    HapticFeedback.lightImpact();
    final prix = num.tryParse(_px.text.replaceAll(',', '.'));
    final q = _q.text.trim();
    widget.onAjouter(ArticleLibre('art:${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}', n.length > 40 ? n.substring(0, 40) : n,
        q.length > 20 ? q.substring(0, 20) : q, _e, prix != null && prix > 0 ? (prix * 100).round() / 100 : null));
  }

  @override
  Widget build(BuildContext context) {
    final emojis = [...emojisRayon['autre']!, ...emojisRayon['leg']!.take(4), ...emojisRayon['fru']!.take(4)];
    InputDecoration deco(String h) => InputDecoration(hintText: h, isDense: true, fillColor: context.cs.surface);
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: context.cs.outline.withValues(alpha: 0.6)))),
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(flex: 5, child: TextField(controller: _n, autofocus: true, onChanged: (_) => setState(() {}), onSubmitted: (_) => _valider(), decoration: deco('Article'))),
          const SizedBox(width: 6),
          Expanded(flex: 3, child: TextField(controller: _q, onSubmitted: (_) => _valider(), decoration: deco('Quantité'))),
          const SizedBox(width: 6),
          Expanded(
            flex: 3,
            child: TextField(
              controller: _px,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onSubmitted: (_) => _valider(),
              decoration: deco('Prix €'),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (final x in emojis)
            InkWell(
              onTap: () => setState(() => _e = x),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _e == x ? context.doux : context.cs.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: _e == x ? Border.all(color: context.cs.primary, width: 2) : null,
                ),
                child: Text(x, style: const TextStyle(fontSize: 18)),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: widget.onAnnuler, child: const Text('Annuler'))),
          const SizedBox(width: 8),
          Expanded(child: FilledButton(onPressed: _n.text.trim().length < 2 ? null : _valider, child: const Text('Ajouter'))),
        ]),
      ]),
    );
  }
}

/* ---------------- recettes ---------------- */

const _filtres = [
  ('tout', 'Tout'),
  ('matin', 'Petit-déjeuner'),
  ('repas', 'Plats'),
  ('collation', 'Collations et desserts'),
  ('rapide', 'Rapide'),
  ('post', 'Après la séance'),
  ('budget', 'Petit budget'),
  ('batch', 'Batch cooking'),
];

/// Le filtre des recettes : moment, étiquette, « Petit budget » (le tiers le moins cher de chaque moment,
/// d'après les prix ; les desserts vont avec les collations), et la recherche.
bool filtreRecette(Recette r, String f, String q, PrefsRepas p) =>
    (f == 'tout' || f == 'frigo' || r.m == f || (f == 'collation' && r.a('dessert')) || (f == 'budget' ? petitBudget(r, p.prix) : r.a(f))) &&
    trouveRecette(r, q);

class _Recettes extends StatefulWidget {
  const _Recettes({required this.compte, required this.p, required this.b, required this.ecrire});
  final Compte compte;
  final PrefsRepas p;
  final Besoins b;
  final Ecrire ecrire;
  @override
  State<_Recettes> createState() => _RecettesState();
}

class _RecettesState extends State<_Recettes> {
  String _f = 'tout';
  String _q = '';
  bool _voirAutres = false;
  final _recherche = TextEditingController();

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  /// « Mon frigo » : on touche ce qu'on a ; rangé dans les préférences en refermant la feuille.
  Future<void> _frigo(PrefsRepas p) async {
    var stock = p.stock, perso = p.perso;
    final voir = await ouvrirFeuille<bool>(
      context,
      titre: 'Mon frigo',
      texte: 'Touche ce que tu as dans ton frigo et tes placards : sel, huile et épices sont comptés d\'office. Ta liste de courses le retire aussi.',
      contenu: (ctx) => StatefulBuilder(
        builder: (ctx, maj) => ChoixAliments(
          choisis: stock,
          perso: perso,
          onBasculer: (id) => maj(() => stock = stock.contains(id) ? stock.where((x) => x != id).toList() : [...stock, id]),
          onAjouter: (a) => maj(() {
            perso = [...perso, a];
            stock = [...stock, a.id];
          }),
        ),
      ),
      pied: (ctx) => FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Voir ce que je peux cuisiner')),
    );
    final change = stock.length != p.stock.length || stock.any((x) => !p.stock.contains(x)) || perso.length != p.perso.length;
    if (change) await widget.ecrire((doc) => avecPrefs(doc, (q) => q.copie(stock: stock, perso: perso, fait: true)));
    if (voir == true && mounted) setState(() => _f = 'frigo');
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p, b = widget.b, stock = p.stock;
    final a = widget.compte.etat?.a ?? const <String, dynamic>{};
    void ouvrir(Recette r) => ouvrirFiche(context, r, b: b, p: p, a: a);
    final gris = TextStyle(fontSize: 12.5, color: context.cs.onSurfaceVariant);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          Puce('🧊 Mon frigo${stock.isNotEmpty ? ' (${stock.length})' : ''}', on: _f == 'frigo', onTap: () => setState(() => _f = 'frigo')),
          for (final (k, n) in _filtres) ...[const SizedBox(width: 6), Puce(n, on: _f == k, onTap: () => setState(() => _f = k))],
        ]),
      ),
      const SizedBox(height: 10),
      if (_f == 'frigo') ...[
        /* la porte du frigo : cette carte */
        Carte(
          rayon: 18,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          onTap: () => _frigo(p),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(stock.isNotEmpty ? '${stock.length} aliments dans mon frigo' : 'Mon frigo est vide',
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                Text(
                  stock.isNotEmpty
                      ? stock.take(6).map((id) => '${emojiDe(id)} ${nomAliment(id).toLowerCase()}').join(', ')
                      : 'Touche ce que tu as : je te dis ce que tu peux cuisiner.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: gris,
                ),
              ]),
            ),
            Icon(Icons.edit_outlined, size: 18, color: context.cs.onSurfaceVariant),
          ]),
        ),
        if (stock.isNotEmpty)
          for (final c in avecCeQueJai(p, stock).take(15))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: CarteRecette(
                r: c.r,
                b: b,
                p: p,
                onOuvrir: () => ouvrir(c.r),
                sous: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    c.manque.isNotEmpty ? 'Il te manque : ${c.manque.map((id) => '${emojiDe(id)} ${nomAliment(id).toLowerCase()}').join(', ')}' : 'Tu as tout',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: gris.copyWith(fontWeight: FontWeight.w500, color: c.manque.isEmpty ? context.encre : null),
                  ),
                ),
              ),
            ),
      ] else
        ..._liste(context, p, b, ouvrir, gris),
    ]);
  }

  List<Widget> _liste(BuildContext context, PrefsRepas p, Besoins b, void Function(Recette) ouvrir, TextStyle gris) {
    final liste = [for (final r in recettesPour(p)) if (filtreRecette(r, _f, _q, p)) r];
    /* les recettes qui demandent plus de temps ou un autre matériel : comptées, et montrées sur demande (ou dès qu'on cherche) */
    final autres = [
      for (final r in recettes)
        if (horsReglages(r, p) case final why? when filtreRecette(r, _f, _q, p)) (r: r, why: why),
    ];
    final montrerAutres = _voirAutres || _q.trim().isNotEmpty;
    return [
      TextField(
        controller: _recherche,
        textInputAction: TextInputAction.search,
        onChanged: (v) => setState(() => _q = v),
        decoration: InputDecoration(
          hintText: 'Chercher un plat ou un ingrédient',
          prefixIcon: const Icon(Icons.search, size: 20),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
          suffixIcon: _q.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Effacer',
                  onPressed: () {
                    _recherche.clear();
                    setState(() => _q = '');
                  },
                  icon: const Icon(Icons.close, size: 18),
                ),
        ),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(liste.length > 1 ? '${liste.length} recettes pour toi' : '${liste.length} recette pour toi', style: gris),
      ),
      for (final r in liste) Padding(padding: const EdgeInsets.only(top: 8), child: CarteRecette(r: r, b: b, p: p, onOuvrir: () => ouvrir(r))),
      if (autres.isNotEmpty)
        if (montrerAutres) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 4, 0),
            child: Text('Hors de tes réglages de temps ou de matériel', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          for (final x in autres)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: CarteRecette(
                r: x.r,
                b: b,
                p: p,
                onOuvrir: () => ouvrir(x.r),
                sous: Padding(padding: const EdgeInsets.only(top: 4), child: Text('Demande : ${x.why}', style: gris.copyWith(fontWeight: FontWeight.w500))),
              ),
            ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton(
              onPressed: () => setState(() => _voirAutres = true),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44), shape: const StadiumBorder()),
              child: Text(autres.length > 1
                  ? 'Voir ${autres.length} autres recettes (plus longues ou autre matériel)'
                  : 'Voir 1 autre recette (plus longue ou autre matériel)'),
            ),
          ),
      if (liste.isEmpty && !(montrerAutres && autres.isNotEmpty))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text('Aucune recette ne correspond.', textAlign: TextAlign.center, style: gris.copyWith(fontSize: 14)),
        ),
    ];
  }
}
