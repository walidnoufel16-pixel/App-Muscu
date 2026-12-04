/* Oxa Street, comme la rubrique du site (web/components/repere/street.tsx, VueStreet) : deux onglets.
   Programmes : le test d'entrée (quatre maxima, une fois ; il conseille un niveau et revient toutes les
   6 semaines), « Une séance street sur mesure » (la seule porte vers la version street de « Créer une séance
   pour moi », dans les deux modes comme sur le site), les trois programmes par niveau (le conseillé mis en avant), puis « Comment progresser ».
   Toucher une séance d'un programme la montre sans rien ajouter ; « Ajouter à mes séances » range les séances
   du niveau dans Mes séances (groupe Street workout, hors de la liste des séances suivies) et ouvre la séance A.
   Une fois ajoutées, toucher une séance l'ouvre.
   Familles : chaque famille de la variante la plus facile à la plus dure ; toucher un exercice ouvre sa fiche
   (qui montre l'étape d'avant et la suivante).
   Logique : lib/logique/street.dart. Ouvert seulement depuis « Plus d'entraînements ». */
import 'package:flutter/services.dart' show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/mode.dart' show jourDe;
import '../logique/modele.dart';
import '../logique/street.dart';
import 'creer_seance.dart';
import 'fiche.dart';
import 'plus_entrainements.dart';
import 'vignette.dart';

class EcranStreet extends StatefulWidget {
  const EcranStreet({super.key, required this.compte});
  final Compte compte;

  @override
  State<EcranStreet> createState() => _EcranStreetState();
}

class _EcranStreetState extends State<EcranStreet> {
  var _onglet = 'programmes';
  Compte get compte => widget.compte;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Oxa Street', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListenableBuilder(
        listenable: compte,
        builder: (context, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'programmes', label: Text('Programmes')),
              ButtonSegment(value: 'familles', label: Text('Familles')),
            ],
            selected: {_onglet},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _onglet = s.first),
          ),
          const SizedBox(height: 14),
          if (_onglet == 'programmes') ..._programmes(context) else ..._familles(context),
        ]),
      ),
    );
  }

  List<Widget> _programmes(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final a = compte.etat?.a ?? const <String, dynamic>{};
    final tests = testsDe(a);
    final conseil = tests.isEmpty ? null : niveauConseille(tr: tests.last.tr, di: tests.last.di);
    return [
      _TestEntree(compte: compte, tests: tests),
      const SizedBox(height: 12),
      /* une séance street composée pour soi : un bouton ici plutôt qu'un onglet à part */
      Material(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => EcranCreerSeance(compte: compte, street: true))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.auto_awesome, size: 20, color: c.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Une séance street sur mesure', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  Text('Tu choisis les muscles et la durée, Oxa compose avec le poids du corps et la barre.',
                      style: TextStyle(fontSize: 12.5, height: 1.3, color: c.onSurfaceVariant)),
                ]),
              ),
              Icon(Icons.arrow_forward, size: 18, color: c.onSurfaceVariant),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 12),
      for (final p in donneesStreet.programmes) ...[
        _CarteProgramme(compte: compte, p: p, conseille: p.niv == conseil),
        const SizedBox(height: 12),
      ],
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Comment progresser', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final t in const [
            "Chaque exercice a une fourchette de répétitions. Quand toutes tes séries atteignent le haut de la fourchette, passe à la variante suivante de sa famille (indiquée dans sa fiche).",
            "Enchaîne le tirage et la poussée de la séance, puis récupère : la séance tient en 40 à 50 minutes.",
            "Toutes les 5 à 6 semaines, fais une semaine légère (moitié des séries), puis refais le test.",
          ])
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('•  ', style: TextStyle(fontSize: 13.5, height: 1.4)),
                Expanded(child: Text(t, style: const TextStyle(fontSize: 13.5, height: 1.4))),
              ]),
            ),
        ]),
      ),
    ];
  }

  List<Widget> _familles(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
        child: const Text(
          "Chaque famille est rangée de la variante la plus facile à la plus dure : quand tu atteins le haut de ta fourchette de répétitions, passe à l'étape suivante.",
          style: TextStyle(fontSize: 13.5, height: 1.4),
        ),
      ),
      for (final f in donneesStreet.familles) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
          child: Text(f.n, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        ),
        for (final (n, o) in f.ex.where((o) => compte.catalogue[o] != null).indexed) ...[
          LigneExercice(
            compte: compte,
            id: o,
            onTap: () => ouvrirFiche(context, compte, o),
            devant: SizedBox(
              width: 26,
              child: Text('${n + 1}', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
            ),
          ),
          const SizedBox(height: 6),
        ],
      ],
    ];
  }
}

const _champs = [('tr', 'Tractions'), ('po', 'Pompes'), ('di', 'Dips'), ('sq', 'Squats')];

/// Le test d'entrée : le dernier résultat (et l'écart avec le précédent), puis « Faire le test ».
class _TestEntree extends StatelessWidget {
  const _TestEntree({required this.compte, required this.tests});
  final Compte compte;
  final List<TestStreet> tests;

  Future<void> _faire(BuildContext context) async {
    final t = await showModalBottomSheet<TestStreet>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => const _FeuilleTest(),
    );
    if (t == null || !context.mounted) return;
    final err = await compte.changer((doc) => noterTest(doc, t));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(err ?? 'Niveau conseillé : ${programmeDe(niveauConseille(tr: t.tr, di: t.di)).nom}')));
  }

  @override
  Widget build(BuildContext context) {
    const blanc = Colors.white;
    final dernier = tests.lastOrNull, avant = tests.length > 1 ? tests[tests.length - 2] : null;
    final auj = jourDe(DateTime.now());
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: const Color(0xFF3F4A5C), borderRadius: BorderRadius.circular(22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text("TEST D'ENTRÉE", style: TextStyle(fontSize: 11.5, letterSpacing: 1.2, fontWeight: FontWeight.w700, color: blanc.withValues(alpha: 0.8))),
        const SizedBox(height: 6),
        if (dernier != null) ...[
          Row(children: [
            for (final (k, n) in _champs)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(color: blanc.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                  child: Column(children: [
                    Text('${dernier.valeur(k)}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: blanc)),
                    Text(n, style: TextStyle(fontSize: 11, color: blanc.withValues(alpha: 0.85))),
                    if (avant != null && dernier.valeur(k) != avant.valeur(k))
                      Text('${dernier.valeur(k) > avant.valeur(k) ? '+' : ''}${dernier.valeur(k) - avant.valeur(k)}',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: blanc.withValues(alpha: 0.9))),
                  ]),
                ),
              ),
          ]),
          const SizedBox(height: 8),
          Text(
            testARefaire(dernier, auj)
                ? '6 semaines depuis ton dernier test : refais-le pour mesurer tes progrès.'
                : 'Prochain test dans 6 semaines, après ta semaine légère.',
            style: TextStyle(fontSize: 13, height: 1.35, color: blanc.withValues(alpha: 0.9)),
          ),
        ] else
          Text('Fais une fois ton maximum en tractions, pompes, dips et squats : Oxa te conseille le bon niveau.',
              style: TextStyle(fontSize: 14, height: 1.4, color: blanc.withValues(alpha: 0.9))),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: blanc, foregroundColor: const Color(0xFF0A0A0C)),
          onPressed: () => _faire(context),
          icon: const Icon(Icons.arrow_forward, size: 18),
          label: Text(dernier != null ? 'Refaire le test' : 'Faire le test'),
        ),
      ]),
    );
  }
}

/// La feuille du test : quatre maxima, puis « Voir mon niveau ».
class _FeuilleTest extends StatefulWidget {
  const _FeuilleTest();
  @override
  State<_FeuilleTest> createState() => _FeuilleTestState();
}

class _FeuilleTestState extends State<_FeuilleTest> {
  final _v = {for (final (k, _) in _champs) k: TextEditingController()};

  @override
  void dispose() {
    for (final c in _v.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ok = _v.values.every((x) => x.text.isNotEmpty);
    int n(String k) => int.tryParse(_v[k]!.text) ?? 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text("Test d'entrée", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(
          "Échauffe-toi, puis une série au maximum de chaque, en répétitions propres, avec 3 minutes de repos entre deux. 0 si tu n'y arrives pas encore.",
          style: TextStyle(fontSize: 13.5, height: 1.35, color: c.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 2.2,
          children: [
            for (final (k, nom) in _champs)
              TextField(
                key: ValueKey('test-$k'),
                controller: _v[k],
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                decoration: InputDecoration(labelText: nom, hintText: '0', border: const OutlineInputBorder()),
                onChanged: (_) => setState(() {}),
              ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: ok
              ? () => Navigator.of(context).pop(TestStreet(d: jourDe(DateTime.now()), tr: n('tr'), po: n('po'), di: n('di'), sq: n('sq')))
              : null,
          child: const Text('Voir mon niveau'),
        ),
      ]),
    );
  }
}

/// Un programme : nom, but, pour qui, objectif, répétitions, ses séances, et « Ajouter à mes séances ».
class _CarteProgramme extends StatelessWidget {
  const _CarteProgramme({required this.compte, required this.p, required this.conseille});
  final Compte compte;
  final ProgrammeStreet p;
  final bool conseille;

  Future<void> _ajouter(BuildContext context) async {
    var r = (ajoutees: 0, i: -1);
    final err = await compte.changer((doc) {
      final x = ajouterProgramme(doc, p);
      r = (ajoutees: x.ajoutees, i: x.i);
      return x.doc;
    });
    if (!context.mounted) return;
    if (err != null || r.ajoutees > 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err ?? 'Programme ${p.nom} : ${r.ajoutees} séances ajoutées à Mes séances')));
    }
    if (err == null && r.i >= 0) await ouvrirSeance(context, compte, r.i);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final e = compte.etat;
    final index = {for (final s in p.seances) s.k: e == null ? -1 : indexStreet(e, cleStreet(p, s))};
    final deja = index.values.every((i) => i >= 0);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: conseille ? c.primary : c.outlineVariant.withValues(alpha: 0.6), width: conseille ? 2 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (conseille)
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(99)),
              child: Text("Conseillé d'après ton test", style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.onPrimary)),
            ),
          ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.nom, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(p.but, style: TextStyle(fontSize: 13, height: 1.35, color: c.onSurfaceVariant)),
            ]),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
            child: Text('${p.seances.length} séances / sem.', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (final (t, v) in [('Pour', p.pour), ('Objectif', p.objectif), ('Répétitions', p.fourchette)])
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(color: c.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t, style: TextStyle(fontSize: 11, color: c.onSurfaceVariant)),
                  const SizedBox(height: 2),
                  Text(v, style: const TextStyle(fontSize: 11.5, height: 1.2, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        for (final s in p.seances)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => index[s.k]! >= 0 ? ouvrirSeance(context, compte, index[s.k]!) : _apercu(context, s),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                VignettesSeance(photos: [for (final x in s.ex.take(3)) compte.photos[x.id]], taille: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [TextSpan(text: s.k, style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: ' · ${s.nom}')]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5),
                  ),
                ),
                Text('${s.ex.length} exos', style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
                Icon(Icons.chevron_right, size: 18, color: c.onSurfaceVariant),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
          onPressed: () => _ajouter(context),
          icon: Icon(deja ? Icons.check : Icons.add, size: 18),
          label: Text(deja ? 'Dans Mes séances · ouvrir la séance A' : 'Ajouter à mes séances'),
        ),
      ]),
    );
  }

  /// Une séance du programme, montrée sans rien ajouter à Mes séances.
  Future<void> _apercu(BuildContext context, SeanceStreet s) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        builder: (ctx) => FractionallySizedBox(
          heightFactor: 0.85,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Programme ${p.nom.toLowerCase()}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                Text('Séance ${s.k} · ${s.nom}', style: TextStyle(fontSize: 13, color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
              ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                for (final x in s.ex)
                  if (compte.catalogue[x.id] != null) ...[
                    LigneExercice(
                      compte: compte,
                      id: x.id,
                      onTap: () => ouvrirFiche(ctx, compte, x.id),
                      devant: const SizedBox(width: 2),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
                      child: Text('${prescription(x, compte.catalogue[x.id]!)} · repos ${x.p}',
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _ajouter(context);
                },
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Ajouter le programme à mes séances'),
              ),
            ),
          ]),
        ),
      );
}

/// « 3 × 10 », « 3 × 30 s / côté », « 3 × 20 m », comme l'aperçu du site.
String prescription(ExLibre e, Exercice x) => switch (x.ch) {
      'temps' => '${e.s} × ${e.r} s${x.cote ? ' / côté' : ''}',
      'dist' => '${e.s} × ${e.r} m',
      _ => '${e.s} × ${e.r}${x.cote ? ' / côté' : ''}',
    };
