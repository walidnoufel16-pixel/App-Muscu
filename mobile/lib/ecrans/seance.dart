/* La séance en cours, mode Suivi (docs/produit/mode-suivi/cahier-des-charges.md, § 4) :
   - par exercice, la colonne « Précédent », la pastille « Ton record » et la charge proposée
     (« ↑ 5 kg », « Pourquoi 85 kg ? ») ;
   - les cases KG / RÉPS préremplies avec la proposition : on valide d'une touche si on la suit,
     on corrige sinon. Première fois sur un exercice à charge : case KG vide ;
   - le minuteur de repos après chaque série validée ;
   - toucher un exercice ouvre sa fiche (photos départ / fin animées, exécution, erreurs) ;
   - « Terminer la séance » range la séance dans le compte (historique et Progrès du site).
   Mode Guidé seulement (comme le site, lib/logique/forme.dart) : « Comment tu te sens ? » en tête (la charge
   proposée des exercices pas commencés suit la forme du jour), l'effort visé (RPE 8) et, à la fin de chaque
   exercice, « C'était comment pour un RPE 8 ? », rangé avec l'exercice. Rien de tout ça en mode Suivi.
   Séance combinée : ses blocs cardio à leur place entre les exercices (lib/logique/combinee.dart), chacun lancé
   dans le cardio guidé (ecrans/cardio.dart) et noté « fait aujourd'hui » une fois joué, comme le site.
   Échauffement en tête, comme la partie « Échauffement » du site (seance-vues.tsx, Echauffement) : ses étapes
   (lib/logique/echauffement.dart) dans une feuille, puis, hors séance de Soin, l'échauffement Soin en option
   pour la zone sensible (EchauffementSoin, lib/logique/soin.dart). */
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/brouillon.dart';
import '../donnees/compte.dart';
import '../logique/cardio.dart';
import '../logique/charge.dart';
import '../logique/combinee.dart';
import '../logique/echauffement.dart';
import '../logique/forme.dart';
import '../logique/mode.dart' show Mode, jourDe, modeDe, nb;
import '../logique/modele.dart';
import '../logique/soin.dart' show ZoneEchauffement, echauffementSoin;
import 'cardio.dart';
import 'editer_seance.dart';
import 'fiche.dart';
import 'plus_entrainements.dart' show LigneExercice;
import 'vignette.dart';

num? _lire(String t) => num.tryParse(t.trim().replaceAll(',', '.'));
String _ecrire(num v) => v == 0 ? '' : nb(v);

class _Ligne {
  final TextEditingController v;
  final TextEditingController reps;
  bool ok;
  _Ligne(num v, num reps, {this.ok = false})
      : v = TextEditingController(text: _ecrire(v)),
        reps = TextEditingController(text: _ecrire(reps));
  void dispose() {
    v.dispose();
    reps.dispose();
  }
}

class _Exo {
  final int j; // index de l'exercice dans la séance
  final ExLibre ex;
  final Exercice x;
  final Ctx c;
  final List<_Ligne> lignes;
  int ts = 0;
  bool pourquoi = false;
  int? feel;
  _Exo(this.j, this.ex, this.x, this.c, this.lignes);
  bool get fini => lignes.isNotEmpty && lignes.every((l) => l.ok);
  bool get entame => lignes.any((l) => l.ok);
  bool get deuxChamps => x.ch == 'kg' || x.ch == 'lest';
}

class EcranSeance extends StatefulWidget {
  const EcranSeance({super.key, required this.compte, required this.i});
  final Compte compte;
  final int i;

  @override
  State<EcranSeance> createState() => _EcranSeanceState();
}

class _EcranSeanceState extends State<EcranSeance> {
  late final SeanceLibre _s;
  final _exos = <_Exo>[];
  final _auj = jourDe(DateTime.now());

  /// Mode Guidé : forme du jour, effort visé, « C'était comment ? ».
  bool get _guide => modeDe(_compte.etat?.a) == Mode.guide;

  /// La charge proposée, ajustée à la forme du jour en mode Guidé.
  Ctx _ctx(int j) {
    final c = ctxLibre(_compte.etat!, widget.i, j, _compte.catalogue)!;
    final x = _compte.catalogue[c.id];
    if (!_guide || x == null) return c;
    final f = selonForme(_compte.etat!.a, _auj, c.id, x, c.v, c.reps, c.why, _compte.catalogue);
    return Ctx(k: c.k, id: c.id, n: c.n, v: f.v, reps: f.reps, why: f.why, repos: c.repos, prev: c.prev, vide: c.vide, max: c.max);
  }
  int _debut = DateTime.now().millisecondsSinceEpoch;
  bool _occupe = false;

  Timer? _minuteur;
  int _finRepos = 0;
  int _reste = 0;

  Compte get _compte => widget.compte;

  @override
  void initState() {
    super.initState();
    final e = _compte.etat!;
    _s = e.seances[widget.i]!;
    for (var j = 0; j < _s.ex.length; j++) {
      final x = _compte.catalogue[_s.ex[j].id];
      if (ctxLibre(e, widget.i, j, _compte.catalogue) == null || x == null) continue;
      final c = _ctx(j);
      final n = math.max(1, c.n);
      _exos.add(_Exo(j, _s.ex[j], x, c, [for (var k = 0; k < n; k++) _Ligne(c.v, c.reps)]));
    }
    _reprendre();
  }

  /// Une séance commencée sur ce téléphone (il y a moins de 6 h) : on la reprend telle quelle.
  Future<void> _reprendre() async {
    final uid = _compte.idUtilisateur;
    if (uid == null) return;
    final b = await Brouillons.lire(uid, widget.i, _s.signature);
    if (b == null || !mounted) return;
    setState(() {
      _debut = b.debut;
      for (var k = 0; k < _exos.length && k < b.ex.length; k++) {
        final e = _exos[k], m = b.ex[k];
        if (m.id != e.ex.id || m.series.isEmpty) continue;
        for (final l in e.lignes) {
          l.dispose();
        }
        e.lignes
          ..clear()
          ..addAll(m.series.map((s) => _Ligne(s.v, s.reps, ok: s.ok == true)));
        e.ts = m.ts;
        e.feel = m.feel;
      }
    });
  }

  List<Serie> _series(_Exo e) => [
        for (final l in e.lignes) Serie(v: _lire(l.v.text) ?? 0, reps: e.deuxChamps ? (_lire(l.reps.text) ?? 0) : 0, ok: l.ok),
      ];

  void _garder() {
    final uid = _compte.idUtilisateur;
    if (uid == null) return;
    Brouillons.garder(uid, widget.i, SeanceEnCours(_s.signature, _debut, [for (final e in _exos) ExEnCours(e.ex.id, _series(e), e.ts, e.feel)]));
  }

  void _dire(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  void _valider(_Exo e, int k) {
    final l = e.lignes[k];
    if (l.ok) {
      setState(() => l.ok = false);
      _garder();
      return;
    }
    final v = _lire(l.v.text) ?? 0, reps = _lire(l.reps.text) ?? 0;
    if (e.x.ch == 'kg' && v <= 0) return _dire('Indique la charge de cette série.');
    if (e.deuxChamps && reps <= 0) return _dire('Indique le nombre de répétitions.');
    if (!e.deuxChamps && v <= 0) return _dire(e.x.ch == 'temps' ? 'Indique la durée tenue.' : e.x.ch == 'dist' ? 'Indique la distance.' : 'Indique le nombre de répétitions.');
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    setState(() {
      l.ok = true;
      e.ts = DateTime.now().millisecondsSinceEpoch;
      /* la série suivante, encore vide, part de celle qu'on vient de faire */
      if (k + 1 < e.lignes.length) {
        final s = e.lignes[k + 1];
        if (!s.ok && s.v.text.isEmpty) s.v.text = l.v.text;
        if (!s.ok && s.reps.text.isEmpty) s.reps.text = l.reps.text;
      }
    });
    _garder();
    _lancerRepos(secondesDe(e.ex.p));
  }

  void _ajouterSerie(_Exo e) {
    final d = e.lignes.isNotEmpty ? e.lignes.last : null;
    setState(() => e.lignes.add(_Ligne(_lire(d?.v.text ?? '') ?? 0, _lire(d?.reps.text ?? '') ?? 0)));
    _garder();
  }

  void _retirerSerie(_Exo e) {
    if (e.lignes.length <= 1 || e.lignes.last.ok) return;
    setState(() => e.lignes.removeLast().dispose());
    _garder();
  }

  void _lancerRepos(int sec) {
    _minuteur?.cancel();
    _finRepos = DateTime.now().millisecondsSinceEpoch + sec * 1000;
    _tic();
    _minuteur = Timer.periodic(const Duration(milliseconds: 500), (_) => _tic());
  }

  void _tic() {
    final r = ((_finRepos - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
    if (r <= 0) {
      _minuteur?.cancel();
      if (_reste > 0) HapticFeedback.heavyImpact();
    }
    if (mounted) setState(() => _reste = math.max(0, r));
  }

  void _decaler(int s) {
    _finRepos += s * 1000;
    _tic();
  }

  void _passer() {
    _minuteur?.cancel();
    setState(() => _reste = 0);
  }

  /// Un bloc cardio est fait s'il a été joué aujourd'hui.
  bool _blocFait(BlocCardio b) {
    final auj = DateUtils.dateOnly(DateTime.now());
    return (_compte.etat?.cardio ?? const []).any((h) =>
        h['ref'] == b.id && h['ts'] is num && DateUtils.dateOnly(DateTime.fromMillisecondsSinceEpoch((h['ts'] as num).toInt())) == auj);
  }

  Future<void> _lancerBloc(BlocCardio b) async {
    await ouvrirCardio(context, _compte, source: CardioBloc(widget.i, _s.nom, b));
    if (mounted) setState(() {});
  }

  int get _validees => _exos.fold(0, (n, e) => n + e.lignes.where((l) => l.ok).length);
  int get _total => _exos.fold(0, (n, e) => n + e.lignes.length);

  Future<void> _terminer() async {
    if (_validees == 0) return _dire('Coche au moins une série pour enregistrer ta séance.');
    if (_validees < _total) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Terminer la séance ?'),
          content: Text('${_total - _validees} série${_total - _validees > 1 ? 's' : ''} pas cochée${_total - _validees > 1 ? 's' : ''} : elle${_total - _validees > 1 ? 's' : ''} ne compter${_total - _validees > 1 ? 'ont' : 'a'} pas.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Continuer')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Terminer')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _occupe = true);
    final maintenant = DateTime.now().millisecondsSinceEpoch;
    final journaux = [
      for (final e in _exos)
        () {
          final s = _series(e);
          if (!s.any((x) => x.ok == true)) return null;
          return Journal(
            ex: e.ex.id,
            done: s.every((x) => x.ok == true),
            series: s,
            nb: s.length,
            v: s.map((x) => x.v).reduce(math.max),
            reps: s.first.reps,
            ts: e.ts > 0 ? e.ts : maintenant,
            why: e.c.why,
            feel: _guide ? e.feel : null,
          );
        }(),
    ];
    /* les journaux suivent l'ordre des exercices de la séance (un exercice inconnu est sauté) */
    final parIndex = List<Journal?>.filled(_s.ex.length, null);
    for (var k = 0; k < _exos.length; k++) {
      parIndex[_exos[k].j] = journaux[k];
    }
    final min = math.max(1, ((maintenant - _debut) / 60000).round());
    final err = await _compte.enregistrer(widget.i, _s.signature, parIndex, min: min);
    if (!mounted) return;
    setState(() => _occupe = false);
    if (err != null) return _dire(err);
    final uid = _compte.idUtilisateur;
    if (uid != null) await Brouillons.oublier(uid, widget.i);
    if (mounted) Navigator.pop(context, true);
  }

  /// « Comment tu te sens ? » : la forme du jour rangée dans le compte, puis la charge proposée des exercices pas
  /// encore commencés suit. « Passer » la masque pour la journée.
  Future<void> _forme() async {
    final f0 = formeDuJour(_compte.etat?.a ?? const {}, _auj);
    final r = await showModalBottomSheet<Object>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _FeuilleForme(auj: _auj, init: f0, entamee: _validees > 0),
    );
    if (r == null || !mounted) return;
    final err = await _compte.changer((doc) => r is Forme ? noterForme(doc, r) : passerForme(doc, _auj));
    if (!mounted) return;
    if (err != null) return _dire(err);
    if (r is! Forme) return setState(() {});
    setState(() {
      for (var k = 0; k < _exos.length; k++) {
        final e = _exos[k];
        if (e.entame) continue;
        final c = _ctx(e.j);
        for (final l in e.lignes) {
          l.dispose();
        }
        e.lignes
          ..clear()
          ..addAll([for (var n = 0; n < math.max(1, c.n); n++) _Ligne(c.v, c.reps)]);
        _exos[k] = _Exo(e.j, e.ex, e.x, c, e.lignes)..feel = e.feel;
      }
    });
    _garder();
  }

  /// Modifier la séance (nom, exercices) ou la supprimer : on revient ensuite à « Mes séances »,
  /// qui montre la nouvelle version. Une séance en cours sur ce téléphone repart de zéro.
  Future<void> _modifierSeance() async {
    if (_validees > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Modifier la séance ?'),
          content: const Text('Les séries déjà cochées aujourd\'hui ne seront pas gardées. Termine d\'abord la séance pour les enregistrer.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Modifier')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    final fait = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => EcranEditerSeance(compte: _compte, i: widget.i)));
    if (fait == true && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _minuteur?.cancel();
    for (final e in _exos) {
      for (final l in e.lignes) {
        l.dispose();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_s.nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'Modifier la séance',
            icon: const Icon(Icons.edit_outlined),
            onPressed: _occupe ? null : _modifierSeance,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text('$_validees/$_total séries',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: t.colorScheme.onSurfaceVariant)),
            ),
          ),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 140),
          children: [
            if (_exos.isEmpty && _s.blocs.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Text('Cette séance n\'a pas d\'exercice. Ajoute-les sur le site Oxa.',
                    textAlign: TextAlign.center, style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
              ),
            if (_exos.isNotEmpty) ...[_ligneEchauffement(), const SizedBox(height: 12)],
            if (_guide && _exos.isNotEmpty) ...[_ligneForme(), const SizedBox(height: 12)],
            for (final x in ordre(_s.ex, _s.blocs))
              if (x.estBloc)
                ...[_carteBloc(x.b!), const SizedBox(height: 12)]
              else if (_exos.where((e) => e.j == x.i).firstOrNull case final e?)
                ...[_carte(e), const SizedBox(height: 12)],
            if (_guide && _exos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'Effort visé '),
                    TextSpan(text: 'RPE $rpeVise', style: TextStyle(fontWeight: FontWeight.w700, color: t.colorScheme.onSurface)),
                    TextSpan(text: ' : ${rirTxt(rpeVise)} à la fin de chaque série.'),
                  ]),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: t.colorScheme.onSurfaceVariant),
                ),
              ),
            if (_exos.isNotEmpty)
              FilledButton(
                onPressed: _occupe ? null : _terminer,
                child: _occupe
                    ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Text('Terminer la séance'),
              ),
          ],
        ),
      ),
      bottomNavigationBar: _reste > 0 ? _barreRepos(t) : null,
    );
  }

  /// L'échauffement de la séance, sur une ligne : il s'ouvre dans une feuille (la partie « Échauffement » du site).
  Widget _ligneEchauffement() {
    final c = Theme.of(context).colorScheme;
    final ech = echauffementDe([for (final e in _s.ex) e.id], _compte.catalogue);
    final soin = _s.soin == null && echauffementSoin(_compte.etat?.a ?? const {}, _auj).isNotEmpty;
    return Material(
      color: c.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(Icons.local_fire_department_outlined, color: c.secondary),
        title: Text('Échauffement · ${ech.min} min', style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(soin ? '${ech.l.length} étapes · en option pour ta zone sensible' : '${ech.l.length} étapes avant de toucher aux charges'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (f) => FractionallySizedBox(
            heightFactor: 0.9,
            child: _FeuilleEchauffement(
              compte: _compte,
              etapes: ech,
              soin: _s.soin == null ? echauffementSoin(_compte.etat?.a ?? const {}, _auj) : const [],
              onFiche: (id) {
                Navigator.pop(f);
                ouvrirFiche(context, _compte, id);
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Un bloc cardio de la séance combinée : il se lance dans le cardio guidé.
  Widget _carteBloc(BlocCardio b) {
    final c = Theme.of(context).colorScheme, fait = _blocFait(b);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: fait ? c.surfaceContainer : c.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.primary.withValues(alpha: fait ? 0.6 : 0.4)),
      ),
      child: Row(children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(14)),
          child: Icon(iconeFormat[b.f], color: c.onPrimary, size: 28),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('BLOC CARDIO', style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w700, color: c.primary)),
            Text(formats[b.f]!.nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            Text('${machines[b.m]!.nom} · ${minutesBloc(b)} min${fait ? " · fait aujourd'hui" : ''}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
          ]),
        ),
        if (fait)
          CircleAvatar(radius: 18, backgroundColor: c.primary, child: Icon(Icons.check, size: 18, color: c.onPrimary, semanticLabel: "Fait aujourd'hui"))
        else
          FilledButton.icon(
            onPressed: _occupe ? null : () => _lancerBloc(b),
            icon: const Icon(Icons.play_arrow, size: 18),
            label: const Text('Lancer'),
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14), minimumSize: const Size(0, 40)),
          ),
      ]),
    );
  }

  Widget _carte(_Exo e) {
    final t = Theme.of(context), c = t.colorScheme, gris = c.onSurfaceVariant;
    final var_ = e.c.variation(_compte.catalogue);
    final colValeur = switch (e.x.ch) { 'kg' => 'KG', 'lest' => '+KG', 'temps' => 'SEC', 'dist' => 'M', _ => 'RÉPS' };
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          /* toucher la photo ou le nom ouvre la fiche (animation du mouvement, exécution) */
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => ouvrirFiche(context, _compte, e.ex.id),
              child: Row(children: [
                Vignette(photo: _compte.photos[e.ex.id], taille: 48),
                const SizedBox(width: 12),
                Expanded(child: Text(e.x.n, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
          if (var_ != 0) _pastille('${var_ > 0 ? '↑' : '↓'} ${nb(var_.abs())} kg', c.primary.withValues(alpha: 0.16), c.secondary),
        ]),
        const SizedBox(height: 3),
        Text(
          e.c.prev != null
              ? 'Précédent : ${resumeDe(e.c.prev!, e.x)}'
              : e.c.vide
                  ? 'Première fois : note ta charge, Oxa s\'en souviendra.'
                  : 'Première fois sur cet exercice.',
          style: TextStyle(fontSize: 13, color: gris),
        ),
        if (e.c.max != null) ...[
          const SizedBox(height: 6),
          _pastille('Ton record : ${fmtMax(e.x.ch, e.c.max!)}', const Color(0x1FF59E0B), const Color(0xFFB45309)),
        ],
        if (e.c.why != null) ...[
          const SizedBox(height: 4),
          InkWell(
            onTap: () => setState(() => e.pourquoi = !e.pourquoi),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                e.pourquoi ? e.c.why! : (e.x.ch == 'kg' ? 'Pourquoi ${nb(e.c.v)} kg ?' : 'Pourquoi ?'),
                style: TextStyle(fontSize: 13, height: 1.35, color: c.secondary, fontWeight: e.pourquoi ? FontWeight.w400 : FontWeight.w600),
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        DefaultTextStyle(
          style: TextStyle(fontSize: 11, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: gris),
          child: Row(children: [
            const SizedBox(width: 50, child: Text('SÉRIE')),
            const Expanded(child: Text('PRÉCÉDENT')),
            SizedBox(width: 66, child: Text(colValeur, textAlign: TextAlign.center)),
            if (e.deuxChamps) const SizedBox(width: 8),
            if (e.deuxChamps) const SizedBox(width: 56, child: Text('RÉPS', textAlign: TextAlign.center)),
            const SizedBox(width: 48),
          ]),
        ),
        for (var k = 0; k < e.lignes.length; k++) _ligne(e, k),
        Row(children: [
          TextButton.icon(
            onPressed: () => _ajouterSerie(e),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Série'),
            style: TextButton.styleFrom(foregroundColor: c.secondary, padding: const EdgeInsets.symmetric(horizontal: 4)),
          ),
          if (e.lignes.length > 1 && !e.lignes.last.ok)
            TextButton.icon(
              onPressed: () => _retirerSerie(e),
              icon: const Icon(Icons.remove, size: 18),
              label: const Text('Série'),
              style: TextButton.styleFrom(foregroundColor: gris, padding: const EdgeInsets.symmetric(horizontal: 4)),
            ),
        ]),
        if (_guide && e.fini && !sansRpe(e.x)) _ressenti(e),
      ]),
    );
  }

  /// « C'était comment pour un RPE 8 ? » à la fin d'un exercice (mode Guidé), et ce qu'Oxa en fera.
  Widget _ressenti(_Exo e) {
    final c = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 4, bottom: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.surfaceContainerHighest.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('C\'était comment pour un RPE $rpeVise ?', style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          segments: [for (var k = 0; k < ressentis.length; k++) ButtonSegment(value: k, label: Text(ressentis[k]))],
          selected: {?e.feel},
          emptySelectionAllowed: true,
          showSelectedIcon: false,
          onSelectionChanged: (v) {
            HapticFeedback.selectionClick();
            setState(() => e.feel = v.isEmpty ? null : v.first);
            _garder();
          },
        ),
        if (e.feel != null) ...[
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: conseils[e.feel!].$1, style: TextStyle(fontWeight: FontWeight.w700, color: c.onSurface)),
              TextSpan(text: ' ${conseils[e.feel!].$2}'),
            ]),
            style: TextStyle(fontSize: 13, height: 1.35, color: c.onSurfaceVariant),
          ),
        ],
      ]),
    );
  }

  /// La ligne « Comment tu te sens ? » (pas encore répondu) ou « Forme du jour … · Modifier ».
  Widget _ligneForme() {
    final c = Theme.of(context).colorScheme;
    final a = _compte.etat?.a ?? const <String, dynamic>{};
    final f = formeDuJour(a, _auj);
    if (f == null && (a['formePassee'] == _auj || _validees > 0)) return const SizedBox.shrink();
    final n = f == null ? 0 : niveau(f);
    return Material(
      color: c.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _occupe ? null : _forme,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Icon(Icons.battery_5_bar, size: 20, color: f == null ? c.primary : (n < 0 ? const Color(0xFFF59E0B) : const Color(0xFF16A34A))),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                f == null
                    ? TextSpan(children: [
                        const TextSpan(text: 'Comment tu te sens ?', style: TextStyle(fontWeight: FontWeight.w600)),
                        TextSpan(text: ' · les charges s\'adaptent', style: TextStyle(color: c.onSurfaceVariant)),
                      ])
                    : TextSpan(children: [
                        const TextSpan(text: 'Forme du jour '),
                        TextSpan(text: nomsNiveau[n], style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (n != 0) TextSpan(text: ' · charges ajustées', style: TextStyle(color: c.onSurfaceVariant)),
                        if (f.douleur.isNotEmpty)
                          TextSpan(
                              text: ' · ${f.douleur.where((i) => i >= 0 && i < zonesDouleur.length).map((i) => zonesDouleur[i]).join(', ').toLowerCase()} à ménager',
                              style: TextStyle(color: c.onSurfaceVariant)),
                      ]),
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
            Text(f == null ? 'Répondre' : 'Modifier', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.secondary)),
          ]),
        ),
      ),
    );
  }

  Widget _ligne(_Exo e, int k) {
    final c = Theme.of(context).colorScheme;
    final l = e.lignes[k];
    final p = e.c.prev;
    final ps = p == null || p.series.isEmpty ? null : p.series[math.min(k, p.series.length - 1)];
    final fond = l.ok ? c.primary.withValues(alpha: 0.12) : Colors.transparent;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        SizedBox(width: 50, child: Padding(padding: const EdgeInsets.only(left: 12), child: Text('${k + 1}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)))),
        Expanded(
          child: Text(ps == null ? '—' : fmtSerie(e.x, ps),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant)),
        ),
        _champ(l.v, l.ok, 66, decimal: e.x.ch == 'kg' || e.x.ch == 'lest', indice: e.x.ch == 'lest' ? '0' : '—'),
        if (e.deuxChamps) const SizedBox(width: 8),
        if (e.deuxChamps) _champ(l.reps, l.ok, 56),
        SizedBox(
          width: 48,
          height: 44,
          child: IconButton(
            onPressed: () => _valider(e, k),
            tooltip: l.ok ? 'Décocher la série' : 'Valider la série',
            icon: Icon(l.ok ? Icons.check_circle : Icons.check_circle_outline, size: 30, color: l.ok ? c.primary : c.onSurfaceVariant),
          ),
        ),
      ]),
    );
  }

  Widget _champ(TextEditingController ctl, bool ok, double largeur, {bool decimal = false, String indice = '—'}) {
    final c = Theme.of(context).colorScheme;
    return SizedBox(
      width: largeur,
      height: 40,
      child: TextField(
        controller: ctl,
        readOnly: ok,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.,]' : r'[0-9]')), LengthLimitingTextInputFormatter(6)],
        onChanged: (_) => _garder(),
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.onSurface),
        decoration: InputDecoration(
          hintText: indice,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          fillColor: ok ? Colors.transparent : c.surface,
        ),
      ),
    );
  }

  Widget _pastille(String texte, Color fond, Color encre) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: fond, borderRadius: BorderRadius.circular(99)),
        child: Text(texte, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: encre)),
      );

  Widget _barreRepos(ThemeData t) {
    final m = _reste ~/ 60, s = (_reste % 60).toString().padLeft(2, '0');
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        decoration: BoxDecoration(color: t.colorScheme.onSurface, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text('Repos  $m:$s', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: t.colorScheme.surface)),
            ),
          ),
          for (final (txt, f) in [('−15', () => _decaler(-15)), ('+15', () => _decaler(15)), ('Passer', _passer)])
            TextButton(
              onPressed: f,
              style: TextButton.styleFrom(
                foregroundColor: t.colorScheme.primary,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(44, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(txt),
            ),
        ]),
      ),
    );
  }
}

/// La feuille « Comment tu te sens ? » : trois questions et les douleurs du jour. Renvoie la forme, ou
/// 'passer' pour la masquer aujourd'hui.
class _FeuilleForme extends StatefulWidget {
  const _FeuilleForme({required this.auj, required this.init, required this.entamee});
  final String auj;
  final Forme? init;
  final bool entamee;
  @override
  State<_FeuilleForme> createState() => _FeuilleFormeState();
}

class _FeuilleFormeState extends State<_FeuilleForme> {
  late final _rep = <String, int>{
    if (widget.init case final f?) ...{'sommeil': f.sommeil, 'energie': f.energie, 'courbatures': f.courbatures},
  };
  late final _douleur = <int>{...?widget.init?.douleur};

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final complet = questionsForme.every((q) => _rep.containsKey(q.k));
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text('Comment tu te sens ?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
            TextButton(onPressed: () => Navigator.pop(context, 'passer'), child: const Text('Passer')),
          ]),
          Text('Les charges proposées s\'adaptent à ta forme du jour${widget.entamee ? ' (pour les exercices pas encore commencés)' : ''}.',
              style: TextStyle(fontSize: 12.5, height: 1.35, color: c.onSurfaceVariant)),
          for (final q in questionsForme) ...[
            const SizedBox(height: 12),
            Text(q.q, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.onSurfaceVariant)),
            const SizedBox(height: 6),
            SegmentedButton<int>(
              segments: [for (var k = 0; k < q.o.length; k++) ButtonSegment(value: k, label: Text(q.o[k]))],
              selected: {?_rep[q.k]},
              emptySelectionAllowed: true,
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() {
                if (v.isNotEmpty) _rep[q.k] = v.first;
              }),
            ),
          ],
          const SizedBox(height: 12),
          Text('Une douleur aujourd\'hui ?', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.onSurfaceVariant)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < zonesDouleur.length; i++)
              FilterChip(
                label: Text(zonesDouleur[i]),
                selected: _douleur.contains(i),
                onSelected: (on) => setState(() => on ? _douleur.add(i) : _douleur.remove(i)),
              ),
          ]),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: complet
                ? () => Navigator.pop(
                    context, Forme(widget.auj, _rep['sommeil']!, _rep['energie']!, _rep['courbatures']!, _douleur.toList()..sort()))
                : null,
            child: const Text('C\'est parti'),
          ),
        ]),
      ),
    );
  }
}

/// La partie « Échauffement » de la séance : la durée, les étapes (l'exercice qui l'illustre ouvre sa fiche),
/// puis l'échauffement Soin en option pour la zone sensible (EchauffementSoin du site).
class _FeuilleEchauffement extends StatelessWidget {
  const _FeuilleEchauffement({required this.compte, required this.etapes, required this.soin, required this.onFiche});
  final Compte compte;
  final ({int min, List<Etape> l}) etapes;
  final List<ZoneEchauffement> soin;
  final void Function(String id) onFiche;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final gris = TextStyle(fontSize: 13.5, height: 1.4, color: c.onSurfaceVariant);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
      const Text('Échauffement', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(Icons.schedule, size: 16, color: c.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'Environ ${etapes.min} minutes', style: const TextStyle(fontWeight: FontWeight.w600)),
              const TextSpan(text: ' avant de toucher aux charges'),
            ])),
          ),
          Text('${etapes.l.length} étapes', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
        ]),
      ),
      for (var k = 0; k < etapes.l.length; k++)
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.outlineVariant),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 26,
              child: Text('${k + 1}', style: TextStyle(fontSize: 22, height: 1, fontWeight: FontWeight.w700, color: c.primary)),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(etapes.l[k].nom, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600))),
                  const SizedBox(width: 8),
                  Text(etapes.l[k].duree, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
                ]),
                const SizedBox(height: 4),
                Text(etapes.l[k].texte, style: gris),
                if (etapes.l[k].ex case final id? when compte.catalogue[id] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: LigneExercice(compte: compte, id: id, onTap: () => onFiche(id)),
                  ),
              ]),
            ),
          ]),
        ),
      if (soin.isNotEmpty)
        Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(22)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.healing, size: 16, color: c.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text('En option, pour ta zone sensible', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.primary)),
              ),
            ]),
            const SizedBox(height: 4),
            Text('Deux ou trois de ces exercices avant de charger, en douceur.', style: gris.copyWith(fontSize: 12.5)),
            for (final z in soin) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                child: Text(z.nom, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
              ),
              for (final id in z.ex)
                if (compte.catalogue[id] != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: LigneExercice(compte: compte, id: id, onTap: () => onFiche(id)),
                  ),
            ],
          ]),
        ),
    ]);
  }
}
