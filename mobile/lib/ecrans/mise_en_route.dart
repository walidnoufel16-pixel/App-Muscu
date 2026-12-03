/* La mise en route du mode Guidé, comme le site (AccueilPremier de web/components/repere/accueil-premier.tsx) :
   bienvenue, le profil sportif une question par écran (le même que Profil, avec le matériel ; pas le
   questionnaire Oxa Plan), puis « Tu t'es entraîné ces dernières 48 h ? » : les muscles déclarés comptent
   dans la récupération (A.avant), sans fausse séance dans l'historique. La fin, comme Fin du site : les
   muscles prêts et ceux qui récupèrent, ta première séance proposée (ou repos : cardio doux, « Programmer
   demain »), « Des muscles à ne pas travailler ? » (A.recoSans, la proposition change tout de suite) et
   « Je choisis mes muscles » ; puis Mes séances. « Plus tard » la referme : elle ne s'ouvre
   plus d'elle-même, le profil reste à compléter dans Profil. Chaque écran range ses réponses dans le
   compte en passant au suivant. Logique : lib/logique/profil_sportif.dart. */
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/mode.dart' show jourDe;
import '../logique/modele.dart';
import '../logique/profil_sportif.dart';
import '../logique/recommandation.dart';
import '../logique/recuperation.dart';
import 'accueil_suivi.dart' show orangeRecup;
import 'corps_du_jour.dart';
import 'materiel.dart' show MonMateriel;
import 'profil_sportif.dart';
import 'seance_du_jour.dart';

/// Ce que renvoie l'écran en se fermant : true si la mise en route est terminée.
class EcranMiseEnRoute extends StatefulWidget {
  const EcranMiseEnRoute({super.key, required this.compte});
  final Compte compte;

  @override
  State<EcranMiseEnRoute> createState() => _EcranMiseEnRouteState();
}

class _EcranMiseEnRouteState extends State<EcranMiseEnRoute> {
  /// 0 bienvenue ; 1 à 10 le profil ; 11 les 48 h.
  int _etape = 0;
  late Reponses _r = Reponses(widget.compte.etat?.a);
  bool _occupe = false;
  int _quand = 0;
  final List<String> _muscles = [];

  Compte get compte => widget.compte;
  static final _n = questions.length;

  void _dire(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  /// Range les réponses de l'écran, puis passe à l'étape [e].
  Future<void> _aller(int e) async {
    if (_occupe) return;
    setState(() => _occupe = true);
    final k = _etape >= 1 && _etape <= _n ? questions[_etape - 1] : null;
    if (k == 'rythme' && e > _etape) _r.changer(validerRythme);
    final err = await _r.ranger(compte);
    if (!mounted) return;
    setState(() {
      _occupe = false;
      if (err != null) return;
      _etape = e;
      _r = Reponses(compte.etat?.a);
    });
    if (err != null) _dire(err);
  }

  Future<void> _plusTard() async {
    if (_occupe) return;
    setState(() => _occupe = true);
    await _r.ranger(compte);
    final err = await compte.reglerProfil(passerMiseEnRoute);
    if (!mounted) return;
    setState(() => _occupe = false);
    /* même sans réseau, on referme : elle ne se rouvrira pas avant la prochaine ouverture de l'appli */
    if (err != null) _dire(err);
    Navigator.of(context).pop(false);
  }

  Future<void> _terminer() async {
    if (_occupe) return;
    setState(() => _occupe = true);
    final auj = jourDe(DateTime.now());
    final err = await compte.reglerProfil((d) => terminerMiseEnRoute(d, auj, _quand, _muscles));
    if (!mounted) return;
    setState(() => _occupe = false);
    if (err != null) return _dire(err);
    setState(() => _etape = _n + 2);
  }

  void _retour() {
    if (_etape == _n + 2) {
      Navigator.of(context).pop(true);
    } else if (_etape == 0) {
      _plusTard();
    } else {
      _aller(_etape - 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (fait, _) {
        if (!fait) _retour();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: switch (_etape) {
                  0 => _bienvenue(),
                  final e when e <= _n => _question(e),
                  final e when e == _n + 1 => _avant48(),
                  _ => ListenableBuilder(listenable: compte, builder: (context, _) => _fin()),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bas({required String libelle, required VoidCallback? ok, required Widget second, required VoidCallback onSecond}) {
    final c = Theme.of(context).colorScheme;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (_occupe) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator()),
      FilledButton(onPressed: _occupe ? null : ok, child: Text(libelle)),
      TextButton(
        onPressed: _occupe ? null : onSecond,
        style: TextButton.styleFrom(foregroundColor: c.onSurfaceVariant, minimumSize: const Size.fromHeight(44)),
        child: second,
      ),
    ]);
  }

  Widget get _retourTexte => const Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.chevron_left, size: 18), Text('Retour')]);

  Widget _progression(int i) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(children: [
        for (var k = 0; k < _n; k++) ...[
          if (k > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
                height: 4, decoration: BoxDecoration(color: k < i ? c.primary : c.outline, borderRadius: BorderRadius.circular(2))),
          ),
        ],
      ]),
    );
  }

  Widget _surtitre(String t, {Color? couleur}) => Text(t.toUpperCase(),
      style: TextStyle(
          fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: couleur ?? Theme.of(context).colorScheme.onSurfaceVariant));

  Widget _bienvenue() {
    final c = Theme.of(context).colorScheme;
    final p = compte.pseudo;
    final etapes = [
      ('Ton profil sportif', '$_n questions · 1 min'),
      ('Tes dernières 48 h', 'pour savoir quels muscles sont prêts'),
      ('Ta première séance', 'proposée par Oxa, selon ta récupération'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: ListView(children: [
          const SizedBox(height: 24),
          _surtitre('Bienvenue', couleur: c.secondary),
          const SizedBox(height: 4),
          Text(p.isEmpty ? 'Bienvenue sur Oxa' : 'Bienvenue sur Oxa, $p',
              style: const TextStyle(fontSize: 28, height: 1.15, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text("Pour des séances à ta mesure, Oxa doit d'abord te connaître.",
              style: TextStyle(fontSize: 15, height: 1.35, color: c.onSurfaceVariant)),
          const SizedBox(height: 20),
          for (var k = 0; k < etapes.length; k++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                  child: Text('${k + 1}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.secondary)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(etapes[k].$1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    Text(etapes[k].$2, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
                  ]),
                ),
              ]),
            ),
        ]),
      ),
      _bas(libelle: 'Commencer · 1 min', ok: () => _aller(1), second: const Text('Plus tard'), onSecond: _plusTard),
    ]);
  }

  Widget _question(int i) {
    final k = questions[i - 1];
    return ListenableBuilder(
      listenable: _r,
      builder: (context, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _progression(i),
        Expanded(
          child: ListView(children: [
            _surtitre('$i / $_n · Profil sportif'),
            const SizedBox(height: 8),
            if (k == 'materiel') ...[
              const EnTeteQuestion(titre: 'Ton matériel', texte: "Oxa ne te propose que des exercices faisables là où tu t'entraînes."),
              const SizedBox(height: 12),
              MonMateriel(compte: compte),
            ] else
              EditeurProfil(k: Ligne.values.byName(k), reponses: _r),
          ]),
        ),
        _bas(
          libelle: 'Suivant',
          ok: questionRepondue(k, _r.a) ? () => _aller(i + 1) : null,
          second: _retourTexte,
          onSecond: _retour,
        ),
      ]),
    );
  }

  Widget _avant48() {
    final c = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _progression(_n + 1),
      Expanded(
        child: ListView(children: [
          _surtitre('Dernière question · Avant Oxa'),
          const SizedBox(height: 8),
          const EnTeteQuestion(
              titre: "Tu t'es entraîné ces dernières 48\u00a0h\u00a0?",
              texte: 'Oxa en tient compte pour ne pas te faire retravailler des muscles qui récupèrent.'),
          const SizedBox(height: 16),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Non')),
              ButtonSegment(value: 1, label: Text('Hier')),
              ButtonSegment(value: 2, label: Text('Avant-hier')),
            ],
            selected: {_quand},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => _quand = s.first),
          ),
          if (_quand > 0) ...[
            const SizedBox(height: 20),
            const SousTitre('Quels muscles ?'),
            Pastilles(
              l: [for (var i = 0; i < musclesAvant.length; i++) (v: i, n: nomAvant(musclesAvant[i]))],
              actif: (i) => _muscles.contains(musclesAvant[i]),
              auToucher: (i) => setState(() {
                final g = musclesAvant[i];
                if (!_muscles.remove(g)) _muscles.add(g);
              }),
            ),
            const SizedBox(height: 8),
            Text('Ils comptent dans ta récupération, sans séance ajoutée à ton historique.',
                style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
          ],
        ]),
      ),
      _bas(
        libelle: 'Terminer',
        ok: _quand == 0 || _muscles.isNotEmpty ? _terminer : null,
        second: _retourTexte,
        onSecond: _retour,
      ),
    ]);
  }

  /* ---------------- la fin : muscles prêts, ta première séance ---------------- */

  String _nom(String g) => g == 'isc' ? 'Ischios et fessiers' : nomRecup(g);

  Future<void> _voir(Proposition p, String auj, {bool demain = false}) async {
    final fait = await ouvrirProposition(context, compte, p, auj, demain: demain, bravo: false);
    if (!mounted) return;
    if (fait || demain) Navigator.of(context).pop(true);
  }

  void _choisirMuscles() {
    final e = compte.etat;
    if (e == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Mes muscles du jour')),
        body: ListenableBuilder(
          listenable: compte,
          builder: (context, _) => ListView(padding: const EdgeInsets.all(16), children: [
            CorpsDuJour(compte: compte, etat: compte.etat ?? e, auj: jourDe(DateTime.now()), titre: "Qu'est-ce que tu travailles aujourd'hui ?"),
          ]),
        ),
      ),
    ));
  }

  Future<void> _ecarter(String z) async {
    final err = await compte.reglerProfil((d) => basculerEcarte(d, z));
    if (err != null && mounted) _dire(err);
  }

  Widget _fin() {
    final c = Theme.of(context).colorScheme;
    final e = compte.etat ?? const Etat();
    final auj = jourDe(DateTime.now());
    final eg = etatGroupes(e.hist, auj, compte.catalogue, effortsEndurance(e));
    final r = recoPour(e, auj, auj, compte.catalogue);
    /* les muscles écartés n'apparaissent ni prêts ni en récupération */
    final ecartes = ecartesDe(e.a['recoSans']);
    final exclus = {for (final z in ecartes) ...(z == 'bras' ? const ['bic', 'tri'] : [z])};
    final vus = groupes.where((g) => !exclus.contains(g)).toList();
    final recup = vus.where((g) => !eg[g]!.recupere).toList(), prets = vus.where((g) => eg[g]!.recupere).toList();
    final p = r.type == 'seance' ? r.propositions.firstOrNull : null;
    final raison = recup.isNotEmpty
        ? '${phrase(recup.map(_nom).toList())} ${nombre(recup) == 1 ? 'récupère' : 'récupèrent'} encore. Construite avec ton matériel.'
        : 'Construite avec ton matériel, à ton niveau.';
    Widget pastille(String t, Color fond, Color texte) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: texte)),
        );
    final blanc = FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF0A0A0C), minimumSize: const Size.fromHeight(44));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: ListView(children: [
          const SizedBox(height: 12),
          _surtitre('Profil prêt', couleur: c.secondary),
          const SizedBox(height: 4),
          const Text("Aujourd'hui, tes muscles", style: TextStyle(fontSize: 26, height: 1.15, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (recup.isEmpty)
              pastille('Tous prêts', c.primary.withValues(alpha: 0.15), c.secondary)
            else ...[
              for (final g in prets) pastille('${_nom(g)} · prêt', c.primary.withValues(alpha: 0.15), c.secondary),
              for (final g in recup) pastille('${_nom(g)} · récupère', orangeRecup.withValues(alpha: 0.16), const Color(0xFFB45309)),
            ],
          ]),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c.primary, Color.lerp(c.primary, Colors.black, 0.22)!]),
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: c.onPrimary),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('TA PREMIÈRE SÉANCE', style: TextStyle(fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w700, color: c.onPrimary.withValues(alpha: 0.75))),
                const SizedBox(height: 6),
                Text(p?.nom ?? "Repos aujourd'hui", style: const TextStyle(fontSize: 21, height: 1.15, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  p != null
                      ? raison
                      : (r.pause ?? "Tes muscles récupèrent : c'est pendant le repos qu'ils se construisent.") +
                          (r.demain != null ? ' Demain : ${r.demain!.nom.toLowerCase()}.' : ''),
                  style: TextStyle(fontSize: 13.5, height: 1.35, color: c.onPrimary.withValues(alpha: 0.85)),
                ),
                const SizedBox(height: 14),
                if (p != null)
                  FilledButton(style: blanc, onPressed: () => _voir(p, auj), child: const Text('Voir la séance'))
                else
                  Row(children: [
                    Expanded(child: FilledButton(style: blanc, onPressed: () => ouvrirCardioDoux(context), child: const Text('Cardio doux'))),
                    if (r.demain != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _voir(r.demain!, auj, demain: true),
                          style: OutlinedButton.styleFrom(
                              foregroundColor: c.onPrimary, side: BorderSide(color: c.onPrimary.withValues(alpha: 0.4), width: 1.5), minimumSize: const Size.fromHeight(44)),
                          child: const Text('Programmer demain'),
                        ),
                      ),
                    ],
                  ]),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          const SousTitre('Des muscles à ne pas travailler ?'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final z in zonesEcartables)
              FilterChip(
                label: Text(nomZone(z),
                    style: TextStyle(fontWeight: FontWeight.w600, decoration: ecartes.contains(z) ? TextDecoration.lineThrough : null, decorationThickness: 2)),
                selected: ecartes.contains(z),
                showCheckmark: false,
                onSelected: (_) => _ecarter(z),
              ),
          ]),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: _choisirMuscles,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: const Text('Je choisis mes muscles'),
          ),
        ]),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(true),
        style: TextButton.styleFrom(foregroundColor: c.onSurfaceVariant, minimumSize: const Size.fromHeight(44)),
        child: const Text('Plus tard'),
      ),
    ]);
  }
}
