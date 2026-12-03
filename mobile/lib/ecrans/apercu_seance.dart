/* L'aperçu d'une séance construite par Oxa (séance du jour, première séance, « Programmer demain »), comme le
   composeur du site ouvert par « Voir la séance » : pourquoi, l'échauffement (lib/logique/echauffement.dart), les
   exercices avec séries, répétitions, repos et rôle, chacun remplaçable par une variante (lib/logique/variantes.dart).
   « Commencer » range la séance comme le site (SEANCES, auto tant qu'on ne la garde pas) et ouvre l'écran de
   séance (ecrans/seance.dart), qui l'enregistre comme les autres. « Garder dans Mes séances » la range sans
   la commencer ; pour demain, « Programmer demain » la pose dans l'agenda du site, et « Programmer un autre jour »
   à la date choisie. Au-dessus des exercices, l'avis d'Oxa (ecrans/avis_oxa.dart), comme dans le composeur du site :
   les avis refusés au choix des muscles (`avisIgnores`) suivent la séance. */
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/assistant.dart';
import '../logique/echauffement.dart';
import '../logique/avis_seance.dart' show BrouillonAvis;
import '../logique/mode.dart' show dateDe, decaler, jourDe, nb;
import '../logique/roles.dart' show roleDe;
import '../logique/muscles_du_jour.dart' show nomsRoles;
import '../logique/variantes.dart';
import 'avis_oxa.dart';
import 'fiche.dart';
import 'seance.dart';
import 'vignette.dart';

class EcranApercuSeance extends StatefulWidget {
  const EcranApercuSeance({
    super.key,
    required this.compte,
    required this.nom,
    required this.muscles,
    required this.ex,
    this.raison,
    this.pour,
    this.auj,
    this.duree,
    this.obj,
    this.avisIgnores = const [],
  });
  final Compte compte;
  final String nom;
  final List<String> muscles;
  final List<ExGen> ex;
  final String? raison;

  /// Un jour à venir : la séance se programme ce jour-là au lieu de se commencer.
  final String? pour;
  final String? auj;

  /// Durée et objectif choisis dans l'assistant (sinon ceux du profil), et les suggestions refusées.
  final int? duree, obj;
  final List<String> avisIgnores;

  @override
  State<EcranApercuSeance> createState() => _EcranApercuSeanceState();
}

class _EcranApercuSeanceState extends State<EcranApercuSeance> {
  late final _brouillon = BrouillonAvis([for (final e in widget.ex) e.copie()],
      obj: widget.obj ?? objProfil(compte.etat?.a ?? const {}), genM: widget.muscles, avisIgnores: widget.avisIgnores);
  List<ExGen> get _ex => _brouillon.ex;
  bool _occupe = false;
  bool _echauffement = false;

  Compte get compte => widget.compte;

  void _dire(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<int?> _ranger({bool garder = false, String? pour}) async {
    final a = compte.etat?.a ?? const {};
    setState(() => _occupe = true);
    final r = await compte.ajouterSeanceOxa(widget.nom, [for (final e in _ex) e.versJson()],
        m: widget.muscles,
        duree: widget.duree ?? dureeProfil(a),
        obj: widget.obj ?? objProfil(a),
        garder: garder,
        pour: pour ?? widget.pour,
        auj: widget.auj ?? jourDe(DateTime.now()),
        avisIgnores: widget.avisIgnores);
    if (!mounted) return null;
    setState(() => _occupe = false);
    if (r.err != null) _dire(r.err!);
    return r.i;
  }

  Future<void> _commencer() async {
    HapticFeedback.mediumImpact();
    final i = await _ranger();
    if (i == null || !mounted) return;
    final fait = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EcranSeance(compte: compte, i: i)));
    if (mounted) Navigator.of(context).pop(fait == true);
  }

  /// Gardée dans Mes séances ; pour demain, programmée dans l'agenda (une séance d'Oxa pas gardée, comme le site).
  Future<void> _garder() async {
    final demain = widget.pour != null;
    final i = await _ranger(garder: !demain);
    if (i == null || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(false);
    m
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(demain ? 'Séance programmée pour demain.' : 'Gardée dans Mes séances.')));
  }

  /// « Programmer un autre jour » : la date choisie (aujourd'hui compris, jusqu'à 4 semaines), dans l'agenda du site.
  Future<void> _programmer() async {
    final auj = widget.auj ?? jourDe(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: dateDe(decaler(auj, 1)),
      firstDate: dateDe(auj),
      lastDate: dateDe(decaler(auj, 28)),
      helpText: 'Programmer la séance',
    );
    if (d == null || !mounted) return;
    final jour = jourDe(d);
    final i = await _ranger(pour: jour);
    if (i == null || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(false);
    m
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(jour == auj ? "Séance programmée aujourd'hui." : 'Séance programmée le ${d.day}/${d.month.toString().padLeft(2, '0')}.')));
  }

  Future<void> _changer(int k) async {
    final a = compte.etat?.a ?? const {};
    final v = variantesDe(a, _ex[k].id, compte.catalogue).where((x) => !_ex.any((e) => e.id == x.id)).toList();
    final id = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
            const Text('Changer pour', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Le même mouvement, d\'abord avec ton matériel.', style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            if (v.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Aucune variante.')),
            for (final x in v)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Vignette(photo: compte.photos[x.id], taille: 44),
                title: Text(compte.catalogue[x.id]?.n ?? x.id, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(x.dispo ? x.materiel : '${x.materiel} · pas dans ton matériel'),
                enabled: x.dispo,
                onTap: () => Navigator.of(context).pop(x.id),
              ),
          ]),
        ),
      ),
    );
    if (id == null || !mounted) return;
    setState(() {
      final e = _ex[k];
      _ex[k] = ExGen(id, e.s, e.r, e.p, ro: roleDe(id, compte.catalogue, e.k) ?? e.ro, k: e.k, sup: e.sup);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final cat = compte.catalogue;
    final ech = echauffementDe([for (final e in _ex) e.id], cat);
    final demain = widget.pour != null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.nom, style: const TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Text(
          [
            if (widget.raison != null) widget.raison!,
            '${_ex.length} exercice${_ex.length > 1 ? 's' : ''} · environ ${dureeEstimee(_ex, cat)} min',
          ].join(' · '),
          style: TextStyle(fontSize: 14, height: 1.35, color: c.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        Material(
          color: c.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            ListTile(
              leading: Icon(Icons.local_fire_department_outlined, color: c.secondary),
              title: Text('Échauffement · ${ech.min} min', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(ech.l.map((x) => x.nom).join(' · '), maxLines: _echauffement ? null : 1, overflow: _echauffement ? null : TextOverflow.ellipsis),
              trailing: Icon(_echauffement ? Icons.expand_less : Icons.expand_more),
              onTap: () => setState(() => _echauffement = !_echauffement),
            ),
            if (_echauffement)
              for (final x in ech.l)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${x.nom} · ${x.duree}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(x.texte, style: TextStyle(fontSize: 13, height: 1.35, color: c.onSurfaceVariant)),
                  ]),
                ),
          ]),
        ),
        const SizedBox(height: 12),
        AvisOxa(compte: compte, brouillon: _brouillon, auj: widget.pour ?? widget.auj ?? jourDe(DateTime.now()), onAppliquer: () => setState(() {})),
        for (var k = 0; k < _ex.length; k++) _ligne(k),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_occupe) const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator()),
            if (demain)
              FilledButton(onPressed: _occupe || _ex.isEmpty ? null : _garder, child: const Text('Programmer demain'))
            else ...[
              FilledButton.icon(
                onPressed: _occupe || _ex.isEmpty ? null : _commencer,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Commencer'),
              ),
              Row(children: [
                Expanded(child: TextButton(onPressed: _occupe || _ex.isEmpty ? null : _garder, child: const Text('Garder dans Mes séances'))),
                Expanded(child: TextButton(onPressed: _occupe || _ex.isEmpty ? null : _programmer, child: const Text('Programmer un jour'))),
              ]),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _ligne(int k) {
    final c = Theme.of(context).colorScheme;
    final e = _ex[k], x = compte.catalogue[e.id];
    final unite = x?.ch == 'temps' ? ' s' : '';
    final sup = k > 0 && _ex[k - 1].sup;
    return Container(
      margin: EdgeInsets.only(bottom: e.sup ? 2 : 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.vertical(top: Radius.circular(sup ? 4 : 16), bottom: Radius.circular(e.sup ? 4 : 16)),
      ),
      child: Row(children: [
        GestureDetector(onTap: () => ouvrirFiche(context, compte, e.id), child: Vignette(photo: compte.photos[e.id], taille: 48)),
        const SizedBox(width: 12),
        Expanded(
          child: InkWell(
            onTap: () => ouvrirFiche(context, compte, e.id),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x?.n ?? e.id, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                [
                  '${e.s} × ${nb(e.r)}$unite',
                  e.sup ? 'enchaîne avec le suivant' : 'repos ${e.p}',
                  if (e.ro != null) nomsRoles[e.ro]!,
                ].join(' · '),
                style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
              ),
            ]),
          ),
        ),
        IconButton(tooltip: 'Changer d\'exercice', onPressed: _occupe ? null : () => _changer(k), icon: const Icon(Icons.swap_horiz)),
      ]),
    );
  }
}
