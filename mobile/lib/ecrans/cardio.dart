/* Cardio guidé (lib/logique/cardio.dart), comme le site :
   - les réglages (web/components/repere/reglages-cardio.tsx) : le résumé avec la frise de la séance, puis la
     machine, le style (format), la durée et l'intensité ; les durées au pas près restent à portée, repliées ;
   - la préparation (web/app/entrainement/cardio/page.tsx) : une nouvelle séance (« Enregistrer », « Créer et
     démarrer », rangée dans SEANCES_CARDIO), une séance enregistrée ou un bloc d'une séance combinée ;
   - le minuteur plein écran (web/components/repere/minuteur.tsx) : efforts et récupérations annoncés par un
     signal sonore et une vibration, décompte 3-2-1, pause, phase passée, arrêt. Le temps se calcule depuis
     l'heure de départ : il reste juste après un passage en arrière-plan.
   La séance faite est notée dans CARDIO (un bloc avec sa référence `ref`), au-delà d'une minute. */
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/cardio.dart';
import '../logique/combinee.dart' show BlocCardio;
import 'vignette.dart';

/// Ce que règle l'écran : format, machine, niveau (intensité) et réglages.
class ChoixCardio {
  final FormatCardio f;
  final Machine m;
  final int n;
  final Reglages r;
  const ChoixCardio(this.f, this.m, this.n, this.r);
  ChoixCardio avec({FormatCardio? f, Machine? m, int? n, Reglages? r}) => ChoixCardio(f ?? this.f, m ?? this.m, n ?? this.n, r ?? this.r);
  @override
  bool operator ==(Object other) => other is ChoixCardio && other.f == f && other.m == m && other.n == n && other.r == r;
  @override
  int get hashCode => Object.hash(f, m, n, r);
}

const iconeFormat = {
  FormatCardio.fractionne: Icons.ssid_chart,
  FormatCardio.tabata: Icons.bolt,
  FormatCardio.emom: Icons.timer_outlined,
  FormatCardio.endurance: Icons.monitor_heart_outlined,
  FormatCardio.norvegien: Icons.local_fire_department_outlined,
  FormatCardio.trente: Icons.repeat,
  FormatCardio.pyramide: Icons.change_history,
  FormatCardio.cote: Icons.landscape_outlined,
  FormatCardio.paliers: Icons.stairs_outlined,
};

String _enMin(int s) => s % 60 != 0 ? mmss(s) : '${s ~/ 60} min';

/// Champs réglables selon le format : clé, libellé, pas, min, max, affichage.
typedef _Champ = (String, String, int, int, int, String Function(int));
final _champs = <FormatCardio, List<_Champ>>{
  FormatCardio.fractionne: [('effort', 'Effort', 15, 15, 300, mmss), ('recup', 'Récupération', 15, 15, 300, mmss), ('tours', 'Tours', 1, 2, 20, (v) => '$v')],
  FormatCardio.tabata: [('blocs', 'Blocs de 8 tours', 1, 1, 6, (v) => '$v'), ('pauseBlocs', 'Pause entre blocs', 15, 30, 180, mmss)],
  FormatCardio.emom: [('tours', 'Minutes', 1, 4, 30, (v) => '$v'), ('reps', 'Répétitions par minute', 1, 4, 30, (v) => '$v')],
  FormatCardio.endurance: [('duree', 'Durée', 5, 10, 90, (v) => '$v min')],
  FormatCardio.norvegien: [('effort', 'Effort', 30, 120, 300, mmss), ('recup', 'Récupération', 30, 60, 240, mmss), ('tours', 'Tours', 1, 2, 6, (v) => '$v')],
  FormatCardio.trente: [('tours', 'Tours par bloc', 1, 4, 20, (v) => '$v'), ('blocs', 'Blocs', 1, 1, 4, (v) => '$v'), ('pauseBlocs', 'Pause entre blocs', 15, 30, 240, mmss)],
  FormatCardio.pyramide: [('effort', 'Pas de la pyramide', 15, 15, 60, mmss), ('tours', "Marches jusqu'au sommet", 1, 2, 6, (v) => '$v'), ('recup', 'Récupération', 15, 15, 180, mmss)],
  FormatCardio.cote: [('effort', 'Sprint', 5, 10, 60, mmss), ('recup', 'Récupération', 15, 30, 180, mmss), ('tours', 'Sprints', 1, 3, 15, (v) => '$v')],
  FormatCardio.paliers: [('duree', 'Durée', 3, 12, 90, (v) => '$v min'), ('tours', 'Paliers', 1, 2, 5, (v) => '$v')],
};
final List<_Champ> _communs = [('echauf', 'Échauffement', 60, 0, 600, _enMin), ('calme', 'Retour au calme', 60, 0, 600, _enMin)];
const _durees = [10, 15, 20, 30, 45];
const _intensites = [('Tranquille', 'récup longue'), ('Soutenu', 'équilibré'), ('Costaud', 'efforts longs')];

Widget _titreSection(BuildContext context, String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(t.toUpperCase(),
          style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
    );

/// Les réglages d'une séance cardio, communs à la nouvelle séance, à la séance enregistrée et au bloc.
class ReglagesCardio extends StatefulWidget {
  const ReglagesCardio({super.key, required this.compte, required this.choix, required this.onChange, this.avecFormat = true});
  final Compte compte;
  final ChoixCardio choix;
  final ValueChanged<ChoixCardio> onChange;
  final bool avecFormat;

  @override
  State<ReglagesCardio> createState() => _ReglagesCardioState();
}

class _ReglagesCardioState extends State<ReglagesCardio> {
  bool _detail = false;

  void _changer(ChoixCardio c) {
    HapticFeedback.selectionClick();
    widget.onChange(c);
  }

  @override
  Widget build(BuildContext context) {
    final ch = widget.choix, f = ch.f, m = ch.m, n = ch.n, r = ch.r;
    final c = Theme.of(context).colorScheme, gris = c.onSurfaceVariant;
    final phases = construireSeance(f, m, r), total = dureeTotale(phases), minutes = (total / 60).round();
    final famille = familles.firstWhere((x) => x.formats.contains(f), orElse: () => familles.first);
    /* durées proposées : celles que le format atteint à 2 minutes près */
    final durees = _durees.where((d) => (dureeTotale(construireSeance(f, m, reglagesPour(f, n, d, r))) / 60 - d).abs() <= 2).toList();
    int? choisie;
    for (final d in durees) {
      final e = (d - total / 60).abs();
      if (e <= 2 && (choisie == null || e < (choisie - total / 60).abs())) choisie = d;
    }
    void format(FormatCardio g) => _changer(ChoixCardio(g, machinesDe(g).contains(m) ? m : machinesDe(g).first, n, reglagesPour(g, n, minutes)));
    final k = widget.avecFormat ? 3 : 2;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(22)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Expanded(child: Text(nomSeanceCardio(f, m), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            Text('$minutes', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            Text(' min', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: gris)),
          ]),
          const SizedBox(height: 10),
          Frise(phases: phases),
          const SizedBox(height: 8),
          Text(resumeCardio(f, r), style: TextStyle(fontSize: 13.5, color: gris)),
        ]),
      ),
      const SizedBox(height: 22),
      _titreSection(context, '1 · Sur quoi ?'),
      SizedBox(
        height: 112,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final x in machinesDe(f))
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _changer(ch.avec(m: x)),
                child: SizedBox(
                  width: 78,
                  child: Column(children: [
                    Container(
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: x == m ? c.primary : Colors.transparent, width: 2.5)),
                      padding: const EdgeInsets.all(2),
                      child: Vignette(photo: widget.compte.photos[machines[x]!.ex], taille: 66),
                    ),
                    const SizedBox(height: 4),
                    Text(machines[x]!.nom,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: TextStyle(fontSize: 12, height: 1.15, fontWeight: x == m ? FontWeight.w700 : FontWeight.w500)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      if (widget.avecFormat) ...[
        const SizedBox(height: 14),
        _titreSection(context, '2 · Quel style ?'),
        SegmentedButton<String>(
          segments: [for (final x in familles) ButtonSegment(value: x.nom, label: Text(x.nom))],
          selected: {famille.nom},
          showSelectedIcon: false,
          onSelectionChanged: (s) {
            final fam = familles.firstWhere((x) => x.nom == s.first);
            if (fam.nom != famille.nom) format(fam.formats.first);
          },
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final g in famille.formats)
            ChoiceChip(
              avatar: Icon(iconeFormat[g], size: 18),
              label: Text(formats[g]!.nom),
              selected: g == f,
              showCheckmark: false,
              onSelected: (_) => format(g),
            ),
        ]),
        const SizedBox(height: 8),
        Text(formats[f]!.texte, style: TextStyle(fontSize: 13, height: 1.4, color: gris)),
      ],
      const SizedBox(height: 22),
      _titreSection(context, '$k · Combien de temps ?'),
      Row(children: [
        for (final d in durees)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _Case(
                choisie: d == choisie,
                onTap: () => _changer(ch.avec(r: reglagesPour(f, n, d, r))),
                semantique: '$d minutes',
                enfant: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('$d', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  Text('min', style: TextStyle(fontSize: 10.5, color: gris)),
                ]),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 22),
      _titreSection(context, '${k + 1} · À quelle intensité ?'),
      Row(children: [
        for (var i = 0; i < 3; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _Case(
                choisie: i == n,
                onTap: () => _changer(ch.avec(n: i, r: reglagesPour(f, i, minutes))),
                enfant: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_intensites[i].$1, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  Text(_intensites[i].$2, style: TextStyle(fontSize: 11.5, color: gris)),
                ]),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 22),
      Material(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          ListTile(
            title: const Text('Ajuster les durées en détail', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
            trailing: Icon(_detail ? Icons.expand_less : Icons.expand_more),
            onTap: () => setState(() => _detail = !_detail),
          ),
          if (_detail) ...[
            for (final (cle, lib, pas, min, max, aff) in [..._champs[f]!, ..._communs])
              Container(
                decoration: BoxDecoration(border: Border(top: BorderSide(color: c.outlineVariant.withValues(alpha: 0.6)))),
                padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                child: Row(children: [
                  Expanded(child: Text(lib, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500))),
                  IconButton.filledTonal(
                    tooltip: '$lib : moins',
                    onPressed: r[cle] <= min ? null : () => _changer(ch.avec(r: r.avec({cle: math.max(min, r[cle] - pas)}))),
                    icon: const Icon(Icons.remove, size: 18),
                  ),
                  SizedBox(width: 62, child: Text(aff(r[cle]), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
                  IconButton.filledTonal(
                    tooltip: '$lib : plus',
                    onPressed: r[cle] >= max ? null : () => _changer(ch.avec(r: r.avec({cle: math.min(max, r[cle] + pas)}))),
                    icon: const Icon(Icons.add, size: 18),
                  ),
                ]),
              ),
            Container(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: c.outlineVariant.withValues(alpha: 0.6)))),
              padding: const EdgeInsets.all(16),
              child: Text(
                f == FormatCardio.endurance
                    ? machines[m]!.continu
                    : "À l'effort : ${machines[m]!.effort} En récupération : ${machines[m]!.recup[0].toLowerCase()}${machines[m]!.recup.substring(1)}",
                style: TextStyle(fontSize: 12.5, height: 1.4, color: gris),
              ),
            ),
          ],
        ]),
      ),
    ]);
  }
}

class _Case extends StatelessWidget {
  const _Case({required this.choisie, required this.onTap, required this.enfant, this.semantique});
  final bool choisie;
  final VoidCallback onTap;
  final Widget enfant;
  final String? semantique;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: choisie,
      label: semantique,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          decoration: BoxDecoration(
            color: choisie ? c.primaryContainer : c.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: choisie ? c.primary : c.outlineVariant, width: choisie ? 2 : 1),
          ),
          child: enfant,
        ),
      ),
    );
  }
}

/// La frise de la séance : chaque phase à sa durée, l'effort en plein, la récupération en clair.
class Frise extends StatelessWidget {
  const Frise({super.key, required this.phases, this.legende = true});
  final List<Phase> phases;
  final bool legende;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme, gris = c.onSurfaceVariant;
    Color couleur(TypePhase t) => switch (t) {
      TypePhase.effort || TypePhase.continu => c.primary,
      TypePhase.recup || TypePhase.pause => c.primary.withValues(alpha: 0.35),
      _ => gris.withValues(alpha: 0.3),
    };
    double haut(TypePhase t) => switch (t) {
      TypePhase.effort => 30,
      TypePhase.continu => 21,
      TypePhase.recup || TypePhase.pause => 13.5,
      _ => 9,
    };
    Widget point(Color k, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: k, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 5),
          Flexible(child: Text(t, style: TextStyle(fontSize: 11.5, color: gris))),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 30,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final p in phases)
            Expanded(
              flex: math.max(1, p.duree),
              child: Container(
                height: haut(p.type),
                margin: const EdgeInsets.only(right: 2),
                decoration: BoxDecoration(color: couleur(p.type), borderRadius: BorderRadius.circular(4)),
              ),
            ),
        ]),
      ),
      if (legende) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 14, runSpacing: 4, children: [
          point(gris.withValues(alpha: 0.3), 'Mise en route et retour au calme'),
          point(c.primary, 'Effort'),
          if (phases.any((p) => p.type == TypePhase.recup || p.type == TypePhase.pause)) point(c.primary.withValues(alpha: 0.35), 'Récupération'),
        ]),
      ],
    ]);
  }
}

/// D'où vient la séance préparée : nouvelle, enregistrée (SEANCES_CARDIO[i]) ou bloc d'une séance combinée.
sealed class SourceCardio {
  const SourceCardio();
}

class CardioNouveau extends SourceCardio {
  const CardioNouveau();
}

class CardioEnregistre extends SourceCardio {
  final int i;
  const CardioEnregistre(this.i);
}

class CardioBloc extends SourceCardio {
  /// La séance combinée (son index dans SEANCES et son nom) et le bloc.
  final int seance;
  final String nomSeance;
  final BlocCardio bloc;
  const CardioBloc(this.seance, this.nomSeance, this.bloc);
}

/// Ouvre la préparation du cardio guidé : nouvelle séance (format d'office : endurance pour le « Cardio doux »
/// d'un jour de repos), séance enregistrée ou bloc. Renvoie true si une séance a été faite.
Future<bool> ouvrirCardio(BuildContext context, Compte compte, {SourceCardio source = const CardioNouveau(), FormatCardio format = FormatCardio.fractionne}) async {
  final r = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EcranCardio(compte: compte, source: source, format: format)));
  return r == true;
}

class EcranCardio extends StatefulWidget {
  const EcranCardio({super.key, required this.compte, this.source = const CardioNouveau(), this.format = FormatCardio.fractionne});
  final Compte compte;
  final SourceCardio source;
  final FormatCardio format;

  @override
  State<EcranCardio> createState() => _EcranCardioState();
}

class _EcranCardioState extends State<EcranCardio> {
  final _nom = TextEditingController();
  late ChoixCardio _choix;
  ChoixCardio? _avant;
  String _nomAvant = '';
  bool _occupe = false;
  int? _index; // la séance enregistrée (créée ici ou ouverte)

  Compte get _compte => widget.compte;

  @override
  void initState() {
    super.initState();
    final s = widget.source;
    switch (s) {
      case CardioNouveau():
        final n = niveauDe(_compte.etat?.a['regularite']);
        _choix = ChoixCardio(widget.format, machinesDe(widget.format).first, n, reglagesDe(widget.format, n));
      case CardioEnregistre(:final i):
        final x = i < (_compte.etat?.seancesCardio.length ?? 0) ? SeanceCardio.depuis(_compte.etat!.seancesCardio[i]) : null;
        _choix = x == null ? ChoixCardio(FormatCardio.fractionne, Machine.velo, 1, reglagesDe(FormatCardio.fractionne, 1)) : ChoixCardio(x.f, x.m, x.n, x.r);
        _avant = _choix;
        _nom.text = _nomAvant = x?.nom ?? '';
        _index = i;
      case CardioBloc(:final bloc):
        _choix = ChoixCardio(bloc.f, bloc.m, bloc.n, bloc.r);
        _avant = _choix;
    }
  }

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  void _dire(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  String get _titre => switch (widget.source) {
    CardioBloc(:final nomSeance) => 'Cardio · $nomSeance',
    _ => _nom.text.trim().isEmpty ? nomSeanceCardio(_choix.f, _choix.m) : _nom.text.trim(),
  };

  bool get _modifiee => _avant != null && (_choix != _avant || (widget.source is CardioEnregistre && _nom.text.trim() != _nomAvant));

  /// Range la séance (nouvelle) ou ses nouveaux réglages (séance enregistrée, bloc). Renvoie true si c'est fait.
  Future<bool> _sauver() async {
    setState(() => _occupe = true);
    final s = SeanceCardio(_titre.length > 60 ? _titre.substring(0, 60) : _titre, _choix.f, _choix.m, _choix.n, _choix.r);
    String? err;
    switch (widget.source) {
      case CardioNouveau():
        err = await _compte.changer((doc) {
          final r = creerSeanceCardio(doc, s);
          _index = r.i;
          return r.doc;
        });
      case CardioEnregistre(:final i):
        err = await _compte.changer((doc) => modifierSeanceCardio(doc, i, _nomAvant, s));
      case CardioBloc(:final seance, :final bloc):
        err = await _compte.changer((doc) {
          final l = [...((doc['SEANCES'] as List?) ?? const [])];
          final x = seance < l.length && l[seance] is Map ? Map<String, dynamic>.from(l[seance] as Map) : null;
          final blocs = [...((x?['blocs'] as List?) ?? const [])];
          final k = blocs.indexWhere((b) => b is Map && b['id'] == bloc.id);
          if (x == null || k < 0) return 'Cette séance a été modifiée sur le site entre-temps.';
          blocs[k] = {...Map<String, dynamic>.from(blocs[k] as Map), 'f': _choix.f.name, 'm': _choix.m.name, 'n': _choix.n, 'r': _choix.r.versJson()};
          l[seance] = {...x, 'blocs': blocs};
          return {...doc, 'SEANCES': l, 'ts': DateTime.now().millisecondsSinceEpoch};
        });
    }
    if (!mounted) return false;
    setState(() => _occupe = false);
    if (err != null) {
      _dire(err);
      return false;
    }
    _avant = _choix;
    _nomAvant = s.nom;
    return true;
  }

  Future<void> _enregistrer({bool demarrer = false}) async {
    FocusScope.of(context).unfocus();
    final nouvelle = widget.source is CardioNouveau && _index == null;
    if (nouvelle || _modifiee) {
      if (!await _sauver()) return;
      if (!mounted) return;
      if (!demarrer) _dire(nouvelle ? '« $_titre » ajoutée à tes séances cardio' : 'Séance enregistrée');
    }
    if (demarrer) await _demarrer();
  }

  Future<void> _demarrer() async {
    final phases = construireSeance(_choix.f, _choix.m, _choix.r);
    final ecoule = await Navigator.of(context).push<num>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => EcranMinuteur(phases: phases, titre: _titre),
    ));
    if (ecoule == null || ecoule < 60 || !mounted) return;
    final b = bilanCardio(phases, ecoule);
    final ref = switch (widget.source) {
      CardioBloc(:final bloc) => bloc.id,
      _ => null,
    };
    setState(() => _occupe = true);
    final err = await _compte.changer(
      (doc) => noterCardio(doc, nom: _titre, f: _choix.f, m: _choix.m, min: b.minutes, effort: b.effort, ts: DateTime.now().millisecondsSinceEpoch, ref: ref),
      echec: "Séance cardio non enregistrée : vérifie ta connexion et réessaie.",
    );
    if (!mounted) return;
    setState(() => _occupe = false);
    if (err != null) return _dire(err);
    final semaine = (_compte.etat?.cardio ?? const [])
        .where((h) => h['ts'] is num && DateTime.now().millisecondsSinceEpoch - (h['ts'] as num) < 7 * 864e5)
        .length;
    await _bilan(b, semaine);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _bilan(({int minutes, int effort, int tours}) b, int semaine) {
    final endurance = _choix.f == FormatCardio.endurance;
    final cases = [
      ('minutes', b.minutes, false),
      (endurance ? 'minutes en endurance' : "minutes à l'effort", (b.effort / 60).round(), false),
      if (!endurance) ("tours d'effort", b.tours, false),
      ('séances cardio sur 7 jours', semaine, true),
    ];
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final c = Theme.of(context).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Bien joué !', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: c.primary)),
              Text(_titre, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.1,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final (n, v, accent) in cases)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: accent ? c.primaryContainer : c.surfaceContainer, borderRadius: BorderRadius.circular(16)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('$v', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                        Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
                      ]),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Terminer')),
            ]),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final phases = construireSeance(_choix.f, _choix.m, _choix.r);
    final minutes = (dureeTotale(phases) / 60).round();
    final s = widget.source;
    final avecNom = s is! CardioBloc;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s is CardioBloc ? 'BLOC CARDIO' : 'CARDIO · ${formats[_choix.f]!.nom.toUpperCase()}',
              style: TextStyle(fontSize: 11.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: t.colorScheme.onSurfaceVariant)),
          Text(s is CardioNouveau && _index == null ? 'Séance cardio' : _titre,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
        ]),
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 120), children: [
          ReglagesCardio(compte: _compte, choix: _choix, avecFormat: s is CardioNouveau, onChange: (c) => setState(() => _choix = c)),
          if (avecNom) ...[
            const SizedBox(height: 22),
            _titreSection(context, 'Nom de la séance'),
            TextField(
              controller: _nom,
              maxLength: 60,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: nomSeanceCardio(_choix.f, _choix.m),
                counterText: '',
                filled: true,
                fillColor: t.colorScheme.surfaceContainer,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
          ],
          if (_modifiee) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: _occupe ? null : () => _enregistrer(),
              child: Text(s is CardioBloc ? 'Enregistrer ces réglages dans la séance' : 'Enregistrer ces réglages'),
            ),
          ],
        ]),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(children: [
          if (s is CardioNouveau && _index == null) ...[
            Expanded(
              flex: 2,
              child: SizedBox(height: 52, child: OutlinedButton(onPressed: _occupe ? null : () => _enregistrer(), child: const Text('Enregistrer'))),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 3,
            child: SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _occupe ? null : () => _enregistrer(demarrer: true),
                icon: const Icon(Icons.play_arrow),
                label: Text(s is CardioNouveau && _index == null ? 'Créer et démarrer' : 'Démarrer · $minutes min',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Le minuteur plein écran. Renvoie, en se refermant, le temps écoulé en secondes (null : rien à noter).
/// Une phase « libre » (Oxa Run : un km, un atelier Hyrox, un test) dure jusqu'à son bouton : le chrono y monte
/// vers l'objectif, et la phase est prolongée de 30 s tant qu'on ne l'a pas touché (comme le minuteur du site).
class EcranMinuteur extends StatefulWidget {
  const EcranMinuteur({super.key, required this.phases, required this.titre, this.horloge});
  final List<Phase> phases;
  final String titre;
  /// L'heure (pour les tests) ; par défaut, celle du téléphone.
  final DateTime Function()? horloge;

  @override
  State<EcranMinuteur> createState() => _EcranMinuteurState();
}

class _EcranMinuteurState extends State<EcranMinuteur> {
  late final DateTime Function() _maintenant = widget.horloge ?? DateTime.now;
  late final DateTime _debut = _maintenant();
  DateTime? _pause;
  Duration _cumulPause = Duration.zero;
  num _saut = 0;
  Timer? _tic;
  int _phase = 0;
  int _dernierBip = -1;
  bool _fini = false;
  /// Les phases, les libres prolongées tant qu'on n'a pas touché leur bouton.
  late final List<Phase> _p = [...widget.phases];

  int get _total => dureeTotale(_p);

  num _ecouleA(DateTime t) {
    final pause = _pause != null ? t.difference(_pause!) : Duration.zero;
    return math.max(0, (t.difference(_debut) - _cumulPause - pause).inMilliseconds / 1000 + _saut);
  }

  @override
  void initState() {
    super.initState();
    _tic = Timer.periodic(const Duration(milliseconds: 250), (_) => _avancer());
  }

  @override
  void dispose() {
    _tic?.cancel();
    super.dispose();
  }

  /// Signal à chaque changement de phase, décompte 3-2-1 avant la fin d'une phase d'au moins 8 s.
  void _avancer() {
    if (_pause != null || _fini) return;
    final e = _ecouleA(_maintenant());
    final l = ou(_p, e);
    if (l.phase?.libre != null && l.reste < 1) {
      setState(() => _p[l.i] = _p[l.i].avecDuree(_p[l.i].duree + 30));
      return;
    }
    if (e >= _total) return _finir();
    final o = ou(_p, e);
    if (o.i != _phase) {
      _phase = o.i;
      _dernierBip = -1;
      SystemSound.play(SystemSoundType.alert);
      if (o.phase?.type == TypePhase.effort) {
        HapticFeedback.heavyImpact();
        Future.delayed(const Duration(milliseconds: 160), HapticFeedback.heavyImpact);
      } else {
        HapticFeedback.mediumImpact();
      }
    }
    final reste = o.reste.ceil();
    if (o.phase != null && o.phase!.libre == null && o.phase!.duree >= 8 && reste <= 3 && reste >= 1 && reste != _dernierBip) {
      _dernierBip = reste;
      SystemSound.play(SystemSoundType.click);
      HapticFeedback.selectionClick();
    }
    if (mounted) setState(() {});
  }

  void _finir([num? e]) {
    if (_fini) return;
    _fini = true;
    _tic?.cancel();
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.heavyImpact();
    final x = math.min<num>(_total, e ?? _ecouleA(_maintenant()));
    Navigator.of(context).pop(x >= 60 ? x : null);
  }

  void _basculerPause() {
    final t = _maintenant();
    setState(() {
      if (_pause != null) {
        _cumulPause += t.difference(_pause!);
        _pause = null;
      } else {
        _pause = t;
      }
    });
  }

  void _passer() {
    final o = ou(_p, _ecouleA(_maintenant()));
    if (o.phase == null) return;
    setState(() => _saut += o.reste + 0.01);
    _avancer();
  }

  /// Arrêter : le chrono se fige le temps de confirmer, et reprend si on renonce.
  Future<void> _arreter() async {
    final dejaEnPause = _pause != null;
    if (!dejaEnPause) _basculerPause();
    final e = _ecouleA(_maintenant());
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Arrêter la séance ?'),
        content: Text(e >= 60 ? "Ce que tu as fait jusqu'ici est enregistré." : "Moins d'une minute : rien ne sera enregistré."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Continuer')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Arrêter')),
        ],
      ),
    );
    if (!mounted) return;
    if (ok == true) return _finir(e);
    if (!dejaEnPause) _basculerPause();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ecoule = _ecouleA(_maintenant());
    final o = ou(_p, ecoule);
    final p = o.phase;
    final effort = p?.type == TypePhase.effort;
    final fond = effort ? c.primary : c.surface, encre = effort ? c.onPrimary : c.onSurface, doux = encre.withValues(alpha: 0.72);
    /* phase libre : le chrono monte (temps passé), l'anneau se remplit vers l'objectif */
    final objectif = p?.libre != null ? widget.phases[o.i].duree : 0;
    final part = p == null ? 0.0 : (p.libre != null ? math.min(1.0, o.depuis / objectif) : o.reste / p.duree).toDouble();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (pop, _) {
        if (!pop) _arreter();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        color: fond,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: DefaultTextStyle.merge(
                style: TextStyle(color: encre),
                child: Column(children: [
                  Row(children: [
                    TextButton.icon(
                      onPressed: _arreter,
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Arrêter'),
                      style: TextButton.styleFrom(foregroundColor: encre, backgroundColor: encre.withValues(alpha: 0.1)),
                    ),
                    Expanded(child: Text(widget.titre, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: doux))),
                    SizedBox(
                      width: 64,
                      child: Text(p?.tour != null ? '${p!.tour} / ${p.tours}' : '', textAlign: TextAlign.right, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                  if (_pause != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('EN PAUSE', style: TextStyle(fontSize: 13, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: doux)),
                    ),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (p?.blocs != null && p!.blocs! > 1)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Text('BLOC ${p.bloc} SUR ${p.blocs}', style: TextStyle(fontSize: 12, letterSpacing: 1, fontWeight: FontWeight.w700, color: doux)),
                        ),
                      SizedBox.square(
                        dimension: 270,
                        child: Stack(alignment: Alignment.center, children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: part,
                              strokeWidth: 14,
                              strokeCap: StrokeCap.round,
                              backgroundColor: encre.withValues(alpha: 0.15),
                              color: effort ? c.onPrimary : (p?.type == TypePhase.recup || p?.type == TypePhase.pause ? c.onSurfaceVariant : c.primary),
                            ),
                          ),
                          Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(p == null ? 'Terminé' : p.titre ?? nomPhase[p.type]!, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                            Text(p?.libre != null ? mmss(o.depuis.floor()) : mmss(o.reste.ceil()),
                                style: TextStyle(
                                    fontSize: 76,
                                    height: 1.05,
                                    fontWeight: FontWeight.w700,
                                    color: !effort && p?.libre == null && o.reste <= 3 ? c.primary : encre)),
                            if (p?.libre != null) Text('objectif ${mmss(objectif)}', style: TextStyle(fontSize: 12.5, color: doux)),
                            if (p != null)
                              Container(
                                margin: const EdgeInsets.only(top: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(color: encre.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
                                child: Text(p.rpe, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                              ),
                          ]),
                        ]),
                      ),
                      const SizedBox(height: 22),
                      if (p?.consigne != null)
                        Text(p!.consigne!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w500)),
                      if (o.suivante != null) ...[
                        const SizedBox(height: 12),
                        Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: 'Ensuite : '),
                            TextSpan(text: o.suivante!.titre ?? nomPhase[o.suivante!.type], style: const TextStyle(fontWeight: FontWeight.w700)),
                            TextSpan(text: ' · ${o.suivante!.libre != null ? o.suivante!.rpe : mmss(o.suivante!.duree)}'),
                          ]),
                          style: TextStyle(fontSize: 14, color: doux),
                        ),
                      ],
                    ]),
                  ),
                  Row(children: [
                    SizedBox(width: 48, child: Text(mmss(ecoule.floor()), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: doux))),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: o.progression.toDouble().clamp(0, 1),
                          minHeight: 6,
                          backgroundColor: encre.withValues(alpha: 0.15),
                          color: effort ? c.onPrimary : c.primary,
                        ),
                      ),
                    ),
                    SizedBox(width: 48, child: Text(mmss(_total), textAlign: TextAlign.right, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: doux))),
                  ]),
                  if (p?.libre != null) ...[
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _passer,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        backgroundColor: effort ? c.onPrimary : c.primary,
                        foregroundColor: effort ? c.primary : c.onPrimary,
                      ),
                      child: Text('${p!.libre} →', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(width: 56),
                    const SizedBox(width: 24),
                    SizedBox.square(
                      dimension: 80,
                      child: IconButton.filled(
                        tooltip: _pause != null ? 'Reprendre' : 'Pause',
                        onPressed: _basculerPause,
                        style: IconButton.styleFrom(backgroundColor: effort ? c.onPrimary : c.primary, foregroundColor: effort ? c.primary : c.onPrimary),
                        icon: Icon(_pause != null ? Icons.play_arrow : Icons.pause, size: 36),
                      ),
                    ),
                    const SizedBox(width: 24),
                    SizedBox.square(
                      dimension: 56,
                      child: IconButton.filledTonal(
                        tooltip: 'Passer la phase',
                        onPressed: _passer,
                        style: IconButton.styleFrom(backgroundColor: encre.withValues(alpha: 0.12), foregroundColor: encre),
                        icon: const Icon(Icons.skip_next, size: 28),
                      ),
                    ),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Les réglages d'un bloc cardio dans l'éditeur de séance (ajouter ou modifier) : renvoie le choix validé.
Future<ChoixCardio?> reglerBloc(BuildContext context, Compte compte, ChoixCardio depart, {bool nouveau = true}) =>
    Navigator.of(context).push<ChoixCardio>(MaterialPageRoute(builder: (_) => _EcranBloc(compte: compte, depart: depart, nouveau: nouveau)));

class _EcranBloc extends StatefulWidget {
  const _EcranBloc({required this.compte, required this.depart, required this.nouveau});
  final Compte compte;
  final ChoixCardio depart;
  final bool nouveau;
  @override
  State<_EcranBloc> createState() => _EcranBlocState();
}

class _EcranBlocState extends State<_EcranBloc> {
  late ChoixCardio _choix = widget.depart;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.nouveau ? 'Ajouter un bloc cardio' : 'Bloc cardio', style: const TextStyle(fontWeight: FontWeight.w700))),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 120), children: [
          ReglagesCardio(compte: widget.compte, choix: _choix, onChange: (c) => setState(() => _choix = c)),
        ]),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _choix),
              child: Text(widget.nouveau ? 'Ajouter à la séance' : 'Valider', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      );
}
