/* Créer ou modifier une séance de « Mes séances », comme le composeur du site
   (web/app/entrainement/composer/page.tsx) : le nom, puis les exercices pris dans le catalogue,
   qu'on retire ou réordonne (poignée à droite). La séance s'enregistre dans le compte
   (document relu juste avant d'écrire) et apparaît aussi sur le site. Une séance existante
   peut être supprimée. Depuis le corps de Mes séances (ecrans/corps_du_jour.dart), elle arrive avec le
   nom des muscles et les exercices déjà cochés. En mode Guidé, l'avis d'Oxa (ecrans/avis_oxa.dart) au-dessus des
   exercices, comme le composeur du site, avec séries, répétitions et repos de chaque exercice : ce qu'il règle est
   enregistré avec la séance ; les avis refusés au choix des muscles (avisIgnores) restent ignorés.
   Séance combinée (lib/logique/combinee.dart) : « Ajouter un bloc cardio » le pose à la fin ; il se déplace entre
   les exercices avec sa poignée, se règle d'une touche (ecrans/cardio.dart) et se retire, comme le composeur du site. */
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/assistant.dart' show ExGen;
import '../logique/avis_seance.dart' show BrouillonAvis;
import '../logique/cardio.dart';
import '../logique/combinee.dart' as cb;
import '../logique/mode.dart';
import '../logique/seances.dart';
import 'avis_oxa.dart';
import 'cardio.dart';
import 'choix_exercices.dart';
import 'vignette.dart';

/// Un exercice de la séance, avec sa position avant modification (`o`, null : ajouté ici).
class _Ligne extends ExGen {
  final int? o;
  final String _avant;
  _Ligne(super.id, super.s, super.r, super.p, [this.o]) : _avant = '$id|$s|$r|$p';

  /// Inchangée depuis l'ouverture : la séance garde ses propres réglages tels quels.
  bool get intacte => o != null && _avant == '$id|$s|$r|$p';
}

class EcranEditerSeance extends StatefulWidget {
  /// `i` null : nouvelle séance ; sinon la séance `i` de la liste du compte.
  /// Pour une nouvelle séance, `nom` et `ids` la préremplissent (le corps de Mes séances).
  const EcranEditerSeance({super.key, required this.compte, this.i, this.nom, this.ids = const []});
  final Compte compte;
  final int? i;
  final String? nom;
  final List<String> ids;

  @override
  State<EcranEditerSeance> createState() => _EcranEditerSeanceState();
}

class _EcranEditerSeanceState extends State<EcranEditerSeance> {
  final _nom = TextEditingController();
  late final BrouillonAvis _brouillon;
  List<ExGen> get _lignes => _brouillon.ex;
  String? _signature;
  bool _occupe = false;

  Compte get _compte => widget.compte;
  bool get _nouvelle => widget.i == null;

  @override
  void initState() {
    super.initState();
    final i = widget.i;
    final s = i == null ? null : _compte.etat?.seances[i];
    _brouillon = BrouillonAvis([], obj: s?.obj?.toInt(), genM: s?.genM, avisIgnores: s?.avisIgnores ?? const [], enregistree: s != null, blocs: [...?s?.blocs]);
    if (s != null) {
      _signature = s.signature;
      _nom.text = s.nom;
      for (var j = 0; j < s.ex.length; j++) {
        final e = s.ex[j];
        _lignes.add(_Ligne(e.id, e.s, e.r, e.p, j));
      }
    } else if (i == null) {
      _nom.text = widget.nom ?? '';
      _lignes.addAll(widget.ids.map(_nouvelle_));
    }
  }

  _Ligne _nouvelle_(String id) {
    final d = exParDefaut(id, _compte.catalogue);
    return _Ligne(id, d['s'] as int, d['r'] as int, d['p'] as String);
  }

  bool get _guide => modeDe(_compte.etat?.a ?? const {}) == Mode.guide;

  /// Ajoute un bloc cardio à la fin de la séance (sans échauffement s'il vient après des exercices).
  Future<void> _ajouterBloc() async {
    FocusScope.of(context).unfocus();
    final n = niveauDe(_compte.etat?.a['regularite']);
    final b0 = cb.nouveauBloc(_lignes.length, FormatCardio.fractionne, Machine.velo, n);
    final c = await reglerBloc(context, _compte, ChoixCardio(b0.f, b0.m, b0.n, b0.r));
    if (c == null || !mounted) return;
    setState(() => _brouillon.blocs = [..._brouillon.blocs, b0.copie(f: c.f, m: c.m, n: c.n, r: c.r)]);
  }

  Future<void> _reglerBloc(cb.BlocCardio b) async {
    final c = await reglerBloc(context, _compte, ChoixCardio(b.f, b.m, b.n, b.r), nouveau: false);
    if (c == null || !mounted) return;
    setState(() => _brouillon.blocs = [for (final x in _brouillon.blocs) x.id == b.id ? x.copie(f: c.f, m: c.m, n: c.n, r: c.r) : x]);
  }

  void _deplacer(int de, int vers) {
    final r = cb.deplacer(_lignes, _brouillon.blocs, de, vers);
    setState(() {
      _brouillon.ex = r.ex;
      _brouillon.blocs = r.blocs;
    });
  }

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  void _dire(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  Future<void> _ajouter() async {
    FocusScope.of(context).unfocus();
    final ids = await Navigator.of(context).push<List<String>>(MaterialPageRoute(
      builder: (_) => EcranChoixExercices(compte: _compte, dejaPris: {for (final l in _lignes) l.id}),
    ));
    if (ids == null || ids.isEmpty || !mounted) return;
    final avant = _lignes.length;
    setState(() {
      _lignes.addAll(ids.map(_nouvelle_));
      /* un bloc qui terminait la séance la termine encore */
      _brouillon.blocs = [for (final b in _brouillon.blocs) b.apres >= avant ? b.copie(apres: _lignes.length) : b];
    });
  }

  Future<void> _enregistrer() async {
    FocusScope.of(context).unfocus();
    if (_nom.text.trim().isEmpty) return _dire('Donne un nom à ta séance.');
    if (_lignes.isEmpty) return _dire('Ajoute au moins un exercice.');
    setState(() => _occupe = true);
    Map<String, dynamic>? reg(ExGen l) => l is _Ligne && l.intacte ? null : {'s': l.s, 'r': l.r, 'p': l.p};
    final blocs = [for (final b in _brouillon.blocs) b.versJson()];
    final err = _nouvelle
        ? await _compte.creerSeance(_nom.text, [for (final l in _lignes) l.id], reglages: [for (final l in _lignes) reg(l)], blocs: blocs)
        : await _compte.modifierSeance(
            widget.i!, _signature!, _nom.text, [for (final l in _lignes) ExModifie(l.id, l is _Ligne ? l.o : null, reg(l))], blocs: blocs);
    if (!mounted) return;
    setState(() => _occupe = false);
    if (err != null) return _dire(err);
    _dire(_nouvelle ? 'Séance créée : ${nomOuDefaut(_nom.text)}' : 'Séance modifiée.');
    Navigator.pop(context, true);
  }

  Future<void> _supprimer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Supprimer « ${_compte.etat?.seances[widget.i!]?.nom ?? _nom.text} » ?'),
        content: const Text(
            "Les charges enregistrées sur cette séance seront effacées aussi. Ce que tu as déjà fait reste dans Progrès."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(c).colorScheme.error),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _occupe = true);
    final err = await _compte.supprimerSeance(widget.i!, _signature!);
    if (!mounted) return;
    setState(() => _occupe = false);
    if (err != null) return _dire(err);
    _dire('Séance supprimée.');
    Navigator.pop(context, true);
  }

  /// Retire l'élément `k` de la liste affichée (exercice ou bloc).
  void _retirer(int k) {
    final L = cb.ordre(_lignes, _brouillon.blocs)..removeAt(k);
    final r = cb.recomposer(L);
    setState(() {
      _brouillon.ex = r.ex;
      _brouillon.blocs = r.blocs;
    });
  }

  Widget _ligneBloc(cb.BlocCardio b, int k) {
    final c = Theme.of(context).colorScheme, gris = c.onSurfaceVariant;
    return Padding(
      key: ValueKey('bloc-${b.id}'),
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: c.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _occupe ? null : () => _reglerBloc(b),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 0, 8),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(12)),
                child: Icon(iconeFormat[b.f], color: c.onPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Bloc cardio · ${formats[b.f]!.nom}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  Text('${machines[b.m]!.nom} · ${cb.minutesBloc(b)} min · toucher pour régler',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: gris)),
                ]),
              ),
              IconButton(
                tooltip: 'Retirer le bloc',
                icon: Icon(Icons.remove_circle_outline, color: gris),
                onPressed: _occupe ? null : () => _retirer(k),
              ),
              ReorderableDragStartListener(
                index: k,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
                  child: Icon(Icons.drag_handle, color: gris, semanticLabel: 'Déplacer'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final gris = t.colorScheme.onSurfaceVariant;
    final elements = cb.ordre(_lignes, _brouillon.blocs);
    final blocs = _brouillon.blocs.length;
    return Scaffold(
      appBar: AppBar(
        title: Text(_nouvelle ? 'Nouvelle séance' : 'Modifier la séance', style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          if (!_nouvelle)
            IconButton(
              tooltip: 'Supprimer la séance',
              icon: const Icon(Icons.delete_outline),
              onPressed: _occupe ? null : _supprimer,
            ),
        ],
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ReorderableListView.builder(
          buildDefaultDragHandles: false,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
          header: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _nom,
              autofocus: _nouvelle && _lignes.isEmpty,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              maxLength: 40,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (_nouvelle && _lignes.isEmpty && _nom.text.trim().isNotEmpty) _ajouter();
              },
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: 'Nom de la séance',
                hintText: 'Par exemple : Haut du corps',
                counterText: '',
                filled: true,
                fillColor: t.colorScheme.surfaceContainer,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(_lignes.isEmpty ? 'EXERCICES' : 'EXERCICES · ${_lignes.length}${blocs > 0 ? ' + $blocs CARDIO' : ''}',
                  style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: gris)),
            ),
            if (_guide)
              AvisOxa(compte: _compte, brouillon: _brouillon, auj: jourDe(DateTime.now()), onAppliquer: () => setState(() {})),
            if (_lignes.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text('Choisis les exercices de ta séance dans le catalogue. Tu pourras changer leur ordre ensuite.',
                    style: TextStyle(fontSize: 14, height: 1.35, color: gris)),
              ),
          ]),
          footer: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              OutlinedButton.icon(
                onPressed: _occupe ? null : _ajouter,
                icon: const Icon(Icons.add),
                label: const Text('Ajouter des exercices'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _occupe ? null : _ajouterBloc,
                icon: const Icon(Icons.monitor_heart_outlined),
                label: const Text('Ajouter un bloc cardio'),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
              ),
            ]),
          ),
          itemCount: elements.length,
          onReorderItem: _deplacer,
          proxyDecorator: (child, _, _) => Material(color: Colors.transparent, elevation: 4, borderRadius: BorderRadius.circular(16), child: child),
          itemBuilder: (context, k) {
            final el = elements[k];
            if (el.estBloc) return _ligneBloc(el.b!, k);
            final l = el.e!, x = _compte.catalogue[l.id];
            final reglage = '${l.s} × ${nb(l.r)}${x?.ch == 'temps' ? ' s' : ''} · repos ${l.p}';
            return Padding(
              key: ObjectKey(l),
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                decoration: BoxDecoration(color: t.colorScheme.surfaceContainer, borderRadius: BorderRadius.circular(16)),
                padding: const EdgeInsets.fromLTRB(10, 8, 0, 8),
                child: Row(children: [
                  Vignette(photo: _compte.photos[l.id], taille: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(x?.n ?? l.id, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      if (_guide)
                        Text(reglage, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: gris))
                      else if ((x?.m ?? '').isNotEmpty)
                        Text(x!.m, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: gris)),
                    ]),
                  ),
                  IconButton(
                    tooltip: 'Retirer',
                    icon: Icon(Icons.remove_circle_outline, color: gris),
                    onPressed: _occupe ? null : () => _retirer(k),
                  ),
                  ReorderableDragStartListener(
                    index: k,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
                      child: Icon(Icons.drag_handle, color: gris, semanticLabel: 'Déplacer'),
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: _occupe ? null : _enregistrer,
            child: _occupe
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(_nouvelle ? 'Créer la séance' : 'Enregistrer',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}
