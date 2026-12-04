/* « Créer une séance pour moi » (mode Guidé), comme web/app/entrainement/assistant (onglet Muscu) : les muscles
   (raccourcis, sur le corps ou en liste, avec les muscles travaillés au passage), la suggestion d'Oxa sur ce
   choix (avisMuscles de lib/logique/avis_seance.dart : « Non merci » suit la séance, avisIgnores), le matériel
   du Profil, la durée et l'objectif. « Créer une séance pour moi » construit la séance (seancePour de
   lib/logique/assistant.dart, le même hasard que le site) et ouvre l'aperçu (Commencer, Garder, Programmer un
   jour). Ouvert depuis « Je choisis mes muscles » de la mise en route et depuis le corps de Mes séances.
   Version street (le ?street=1 du site), ouverte seulement par « Une séance street sur mesure » d'Oxa Street :
   le matériel du street (poids du corps et barre cochés, élastiques et TRX en plus) au lieu de celui du Profil,
   sans suggestion d'Oxa sur les muscles. */
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/assistant.dart';
import '../logique/avis_seance.dart' show avisMuscles;
import '../logique/materiel.dart';
import '../logique/mode.dart' show jourDe;
import '../logique/progres.dart' show nomMuscle;
import '../logique/recuperation.dart' show effortsEndurance;
import '../logique/street.dart' show materielStreet, outilsStreet;
import 'apercu_seance.dart';
import 'corps_du_jour.dart' show CorpsTactile;
import 'materiel.dart';

/// Ce que les exercices d'un muscle font travailler au passage (muscles secondaires des mouvements de base).
const _indirects = {
  'pec': ['tri', 'epa'],
  'dos': ['bic', 'avb', 'tra', 'lom'],
  'epa': ['tri', 'tra'],
  'qua': ['add', 'mol'],
  'isc': ['lom', 'add'],
  'abd': ['lom'],
  'bic': ['avb'],
};
const _objectifs = ['Prendre du muscle', 'Gagner en force', "M'affiner", 'Rester en forme'];
const _effets = [
  'Prendre du muscle : 8 à 12 répétitions, des repos de 1 min 30 à 2 min 30.',
  'Gagner en force : peu de répétitions (3 à 6) et de longs repos sur les mouvements de base.',
  "M'affiner : 10 à 15 répétitions, des repos courts, des supersets.",
  'Rester en forme : 10 à 12 répétitions, des repos moyens.',
];

class EcranCreerSeance extends StatefulWidget {
  const EcranCreerSeance({super.key, required this.compte, this.muscles = const [], this.street = false});
  final Compte compte;

  /// Séance street sur mesure : le matériel du street seulement.
  final bool street;

  /// Muscles déjà cochés (touchés sur le corps de Mes séances).
  final List<String> muscles;

  @override
  State<EcranCreerSeance> createState() => _EcranCreerSeanceState();
}

class _EcranCreerSeanceState extends State<EcranCreerSeance> {
  late final List<String> _m = [for (final k in widget.muscles) if (musc.any((g) => g.k == k)) k];
  late int _d = dureeProfil(compte.etat?.a ?? const {});
  late int? _obj = (compte.etat?.a ?? const {})['objectif'] is num ? ((compte.etat!.a['objectif']) as num).toInt() : null;
  final _refus = <String>[];
  final _selStreet = [...materielStreet];
  var _vue = 'corps';
  var _cote = 'front';
  final _auj = jourDe(DateTime.now());

  Compte get compte => widget.compte;

  void _basculer(String k) {
    HapticFeedback.selectionClick();
    setState(() => _m.contains(k) ? _m.remove(k) : _m.add(k));
  }

  Future<void> _creer() async {
    final e = compte.etat, obj = _obj;
    if (e == null || obj == null) return;
    HapticFeedback.lightImpact();
    final ex = seancePour(e, _m, _auj, compte.catalogue, duree: _d, obj: obj, sel: widget.street ? _sel(e.a) : null);
    if (ex.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text("Pas d'exercice disponible"),
          content: const Text('Aucun exercice ne correspond à ces muscles avec ton matériel. Ajoute du matériel ou choisis d\'autres muscles.'),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
      return;
    }
    final fait = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => EcranApercuSeance(
        compte: compte,
        nom: nomSeance(_m),
        muscles: List.of(_m),
        ex: ex,
        auj: _auj,
        duree: _d,
        obj: obj,
        avisIgnores: List.of(_refus),
      ),
    ));
    if (fait == true && mounted) Navigator.of(context).pop(true);
  }

  /// Le matériel de la séance : celui du Profil, ou celui coché parmi les outils du street.
  List<String> _sel(Map<String, dynamic> a) => widget.street ? [for (final t in outilsStreet) if (_selStreet.contains(t)) t] : selDeclare(a);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(listenable: compte, builder: (context, _) => _page(context));
  }

  Widget _page(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final e = compte.etat;
    final a = e?.a ?? const <String, dynamic>{};
    final sel = _sel(a);
    final gris = TextStyle(fontSize: 13, height: 1.35, color: c.onSurfaceVariant);
    final avec = [for (final g in musc) if (!_m.contains(g.k) && _m.any((k) => _indirects[k]?.contains(g.k) ?? false)) g.k];
    final sugg = e == null || widget.street
        ? null
        : avisMuscles(_m, h: e.hist, auj: _auj, efforts: effortsEndurance(e), cat: compte.catalogue).where((x) => !_refus.contains(x.id)).firstOrNull;
    final budget = (_d / 3 / 3).round();
    final peut = _m.isNotEmpty && _obj != null && sel.any((t) => !t.startsWith('x:'));
    Widget titre(String t, [Widget? droite]) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Row(children: [
            Expanded(child: Text(t, style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.onSurfaceVariant))),
            ?droite,
          ]),
        );

    return Scaffold(
      appBar: AppBar(
          title: Text(widget.street ? 'Séance street sur mesure' : 'Créer une séance pour moi', style: const TextStyle(fontWeight: FontWeight.w700))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Text(
            widget.street
                ? 'Tu choisis les muscles et la durée, Oxa compose avec le poids du corps et la barre.'
                : 'Choisis ce que tu veux travailler : Oxa construit ta séance, que tu modifies ensuite comme tu veux.',
            style: TextStyle(fontSize: 15, height: 1.4, color: c.onSurfaceVariant)),
        titre(
          _m.isEmpty ? 'MUSCLES' : 'MUSCLES · ${_m.length}',
          _m.isEmpty
              ? null
              : GestureDetector(onTap: () => setState(_m.clear), child: Text('Tout décocher', style: gris.copyWith(fontWeight: FontWeight.w600))),
        ),
        /* raccourcis : tout le corps, le haut ou le bas d'un coup ; on ajuste ensuite */
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final r in raccourcis)
            ChoiceChip(
              label: Text(r.n, style: const TextStyle(fontWeight: FontWeight.w600)),
              tooltip: r.d,
              selected: raccourciDe(_m) == r.k,
              showCheckmark: false,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                setState(() => _m
                  ..clear()
                  ..addAll(r.m));
              },
            ),
        ]),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'corps', label: Text('Sur le corps')), ButtonSegment(value: 'liste', label: Text('Liste'))],
          selected: {_vue},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _vue = s.first),
        ),
        const SizedBox(height: 10),
        if (_vue == 'corps')
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(24)),
            child: Column(children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<String>(
                  segments: const [ButtonSegment(value: 'front', label: Text('De face')), ButtonSegment(value: 'back', label: Text('De dos'))],
                  selected: {_cote},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _cote = s.first),
                ),
              ),
              const SizedBox(height: 8),
              CorpsTactile(cote: _cote, femme: silhouetteFemme(a), hauteur: 360, choisis: _m, onMuscle: _basculer),
              const SizedBox(height: 4),
              Text('Touche un muscle pour le cocher', style: TextStyle(fontSize: 11, color: c.onSurfaceVariant)),
            ]),
          )
        else
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final g in musc)
              FilterChip(
                label: Text(nomMuscle(g.k), style: const TextStyle(fontWeight: FontWeight.w600)),
                selected: _m.contains(g.k),
                showCheckmark: false,
                backgroundColor: avec.contains(g.k) ? c.primaryContainer.withValues(alpha: 0.5) : null,
                onSelected: (_) => _basculer(g.k),
              ),
          ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(_m.isEmpty ? "Aucun muscle choisi pour l'instant." : _m.map(nomMuscle).join(' · '),
              style: _m.isEmpty ? gris.copyWith(fontSize: 14) : const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        ),
        if (avec.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: Text(
                'Travaillés au passage : ${avec.map((k) => nomMuscle(k).toLowerCase()).join(', ')}. Touche-les pour leur donner leurs propres exercices.',
                style: gris.copyWith(fontSize: 12.5)),
          ),
        if (sugg != null)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: sugg.alerte ? Colors.amber.withValues(alpha: 0.16) : c.primaryContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sugg.alerte ? 'À SAVOIR' : 'OXA TE SUGGÈRE',
                  style: TextStyle(fontSize: 11.5, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: sugg.alerte ? Colors.amber.shade800 : c.onPrimaryContainer)),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(children: [TextSpan(text: sugg.titre, style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: ' ${sugg.texte}')]),
                style: TextStyle(fontSize: 14, height: 1.35, color: sugg.alerte ? c.onSurface : c.onPrimaryContainer),
              ),
              const SizedBox(height: 6),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
                if (sugg.ajouter != null)
                  FilledButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      setState(() => _m.addAll(sugg.ajouter!.where((k) => !_m.contains(k))));
                    },
                    style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                    child: Text('+ Ajouter : ${sugg.ajouter!.map((k) => nomMuscle(k).toLowerCase()).join(', ')}'),
                  ),
                TextButton(
                  onPressed: () => setState(() => _refus.add(sugg.id)),
                  style: TextButton.styleFrom(foregroundColor: sugg.alerte ? c.onSurface : c.onPrimaryContainer.withValues(alpha: 0.7)),
                  child: Text(sugg.alerte ? "J'ai compris" : 'Non merci'),
                ),
              ]),
            ]),
          ),
        if (_m.length > budget && !(widget.muscles.isNotEmpty && ([..._m]..sort()).join() == ([...widget.muscles]..sort()).join()))
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
                'Beaucoup de muscles pour $_d minutes : un exercice par muscle, avec moins de séries sur les petits groupes. Tu pourras ajuster ensuite.',
                style: gris.copyWith(fontSize: 12.5)),
          ),
        titre('MATÉRIEL'),
        /* street : les outils du street à cocher sur place ; sinon le matériel du Profil, sur une ligne,
           qui se règle dans Profil › Mon matériel */
        if (widget.street)
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final (t, nom) in typesMateriel)
              if (outilsStreet.contains(t))
                FilterChip(
                  label: Text(nom, style: const TextStyle(fontWeight: FontWeight.w600)),
                  selected: _selStreet.contains(t),
                  onSelected: (_) => setState(() => _selStreet.contains(t) ? _selStreet.remove(t) : _selStreet.add(t)),
                ),
          ])
        else
          Material(
          color: c.surfaceContainer,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.outline)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EcranMateriel(compte: compte))),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Expanded(child: Text(nomsMateriel(sel), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14))),
                Text('Modifier', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.primary)),
              ]),
            ),
          ),
        ),
        titre('DURÉE'),
        SegmentedButton<int>(
          segments: [for (final x in [30, 45, 60]) ButtonSegment(value: x, label: Text('$x min'))],
          selected: {_d},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _d = s.first),
        ),
        titre('OBJECTIF DE LA SÉANCE'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 3.6,
          children: [
            for (var i = 0; i < _objectifs.length; i++)
              _obj == i
                  ? FilledButton(onPressed: () => setState(() => _obj = i), child: Text(_objectifs[i], textAlign: TextAlign.center))
                  : OutlinedButton(onPressed: () => setState(() => _obj = i), child: Text(_objectifs[i], textAlign: TextAlign.center)),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(_obj == null ? 'Choisis un objectif : il règle les répétitions et les repos.' : _effets[_obj!], style: gris.copyWith(fontSize: 12.5)),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: peut ? _creer : null,
            child: const Text('Créer une séance pour moi', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}
