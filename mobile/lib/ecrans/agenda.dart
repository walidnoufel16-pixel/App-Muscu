/* L'agenda, vue Mois seulement (comme la vue Mois de web/app/entrainement/agenda) : des points sous les jours
   (fait, prévu, manqué, autre activité), un mois après l'autre. Toucher un jour montre ses séances faites ou
   programmées ; « Programmer une séance » y pose une séance de Mes séances (AGENDA, comme le site, avec le
   rappel habituel pour un jour à venir). Pas de vue Semaine ni de réglage des rappels (sur le site).
   Logique : lib/logique/agenda.dart. */
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/agenda.dart';
import '../logique/mode.dart';
import '../logique/modele.dart';

const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
const _jours = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _initiales = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
const _run = Color(0xFFC2622A), _act = Color(0xFFF59E0B);

String _maj(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
String jourLong(String d) {
  final t = dateDe(d);
  return '${_jours[t.weekday - 1]} ${t.day} ${_mois[t.month - 1]}';
}

/// Le premier jour du mois (AAAA-MM-01) décalé de n mois.
String moisDecale(String m, int n) {
  final d = DateTime(int.parse(m.substring(0, 4)), int.parse(m.substring(5, 7)) + n, 1);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-01';
}

String nomPrevu(Prevu p) => p.quoi['t'] == 'reco' && ((p.quoi['m'] as List?)?.isEmpty ?? true) ? "Choix d'Oxa" : p.nom;
String texteRappel(({bool veille, int h}) r) => r.veille ? 'la veille à ${r.h} h' : 'à ${r.h} h';

class EcranAgenda extends StatefulWidget {
  const EcranAgenda({super.key, required this.compte, this.aujourdhui});
  final Compte compte;
  /// Le jour d'aujourd'hui (pour les tests) ; par défaut, celui du téléphone.
  final String? aujourdhui;

  @override
  State<EcranAgenda> createState() => _EcranAgendaState();
}

class _EcranAgendaState extends State<EcranAgenda> {
  late final String _auj = widget.aujourdhui ?? jourDe(DateTime.now());
  late String _sel = _auj;
  late String _moisVu = '${_auj.substring(0, 8)}01';
  bool _occupe = false;

  Compte get _compte => widget.compte;

  void _dire(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  /// Programme une séance de Mes séances le jour `d` (feuille : la liste des séances).
  Future<void> _programmer(String d) async {
    final e = _compte.etat;
    if (e == null) return;
    final libres = [
      for (var i = 0; i < e.seances.length; i++)
        if (e.seances[i] case final s? when s.ex.isNotEmpty && !s.auto) (i: i, s: s),
    ];
    final i = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final c = Theme.of(context).colorScheme;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
              const Text('Programmer une séance', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              Text(_maj(jourLong(d)), style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant)),
              const SizedBox(height: 14),
              if (libres.isEmpty)
                Text('Crée d\'abord une séance dans Mes séances : tu pourras ensuite la programmer.',
                    style: TextStyle(fontSize: 14, height: 1.4, color: c.onSurfaceVariant))
              else ...[
                Text('MES SÉANCES', style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
                const SizedBox(height: 6),
                for (final x in libres)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Material(
                      color: c.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                      child: ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        leading: CircleAvatar(backgroundColor: c.primaryContainer, child: Icon(x.s.blocs.isEmpty ? Icons.fitness_center : Icons.layers, color: c.onPrimaryContainer, size: 20)),
                        title: Text(x.s.nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${x.s.ex.length} exercice${x.s.ex.length > 1 ? 's' : ''}${x.s.blocs.isEmpty ? '' : ' + ${x.s.blocs.length} cardio'}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, x.i),
                      ),
                    ),
                  ),
              ],
            ]),
          ),
        );
      },
    );
    if (i == null || !mounted) return;
    HapticFeedback.mediumImpact();
    setState(() => _occupe = true);
    Map<String, dynamic>? p;
    final err = await _compte.changer((doc) {
      final r = programmerNouvelle(doc, d, i, _auj);
      p = r.p;
      return r.doc;
    }, echec: 'Programmation impossible : vérifie ta connexion et réessaie.');
    if (!mounted) return;
    setState(() => _occupe = false);
    if (err != null) return _dire(err);
    final r = p?['rappel'];
    _dire('Programmée : ${p?['nom']} · ${_maj(jourLong(d))}${r is Map ? ' · rappel ${texteRappel((veille: r['veille'] == true, h: (r['h'] as num).toInt()))}' : ''}');
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: _compte,
      builder: (context, _) {
        final e = _compte.etat ?? const Etat();
        /* six semaines à partir du lundi qui ouvre le mois */
        final debut = debutGrille(_moisVu);
        final M = joursAgenda(e, debut, _auj, 42);
        final semaines = M.skip(35).any((j) => j.d.substring(0, 7) == _moisVu.substring(0, 7)) ? 6 : 5;
        final J = joursAgenda(e, _sel, _auj, 1).first;
        final t = dateDe(_moisVu);
        final nomMois = _maj('${_mois[t.month - 1]} ${t.year}');
        return Scaffold(
          appBar: AppBar(
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('MON AGENDA', style: TextStyle(fontSize: 11.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
              Text(nomMois, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
            actions: [
              IconButton.filled(
                tooltip: 'Programmer une séance',
                onPressed: _occupe ? null : () => _programmer(_sel.compareTo(_auj) >= 0 ? _sel : _auj),
                icon: const Icon(Icons.add),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(22)),
              child: Column(children: [
                Row(children: [
                  IconButton(tooltip: 'Mois précédent', onPressed: () => setState(() => _moisVu = moisDecale(_moisVu, -1)), icon: const Icon(Icons.chevron_left)),
                  Expanded(child: Text(nomMois, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                  IconButton(tooltip: 'Mois suivant', onPressed: () => setState(() => _moisVu = moisDecale(_moisVu, 1)), icon: const Icon(Icons.chevron_right)),
                ]),
                Row(children: [
                  for (final x in _initiales)
                    Expanded(child: Text(x, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.onSurfaceVariant))),
                ]),
                const SizedBox(height: 4),
                for (var s = 0; s < semaines; s++)
                  Row(children: [
                    for (final j in M.sublist(s * 7, s * 7 + 7))
                      Expanded(
                        child: _JourMois(
                          key: ValueKey('jour-${j.d}'),
                          j: j,
                          auj: _auj,
                          choisi: j.d == _sel,
                          dansMois: j.d.substring(0, 7) == _moisVu.substring(0, 7),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _sel = j.d);
                          },
                        ),
                      ),
                  ]),
              ]),
            ),
            const SizedBox(height: 10),
            const _Legende(),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text('${_maj(jourLong(_sel))}${_sel == _auj ? " · aujourd'hui" : ''}'.toUpperCase(),
                  style: TextStyle(fontSize: 12.5, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
            ),
            _ListeJour(j: J),
            if (_sel.compareTo(_auj) >= 0) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _occupe ? null : () => _programmer(_sel),
                icon: const Icon(Icons.event_available_outlined),
                label: Text(_sel == _auj ? "Programmer une séance aujourd'hui" : 'Programmer une séance ce jour-là'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
            ],
          ]),
        );
      },
    );
  }
}

class _JourMois extends StatelessWidget {
  const _JourMois({super.key, required this.j, required this.auj, required this.choisi, required this.dansMois, required this.onTap});
  final JourAgenda j;
  final String auj;
  final bool choisi, dansMois;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    /* jusqu'à trois points : fait, prévu (cerclé), manqué, autre activité */
    final points = <Widget>[
      for (final f in j.fait) _point(f.famille == Famille.course ? _run : c.primary, plein: true),
      for (final p in j.prevus) _point(p.famille == Famille.course ? _run : c.primary, plein: false),
      for (final _ in j.manques) _point(c.onSurface.withValues(alpha: 0.25), plein: true),
      for (final _ in j.act) _point(_act, plein: true),
    ].take(3).toList();
    final estAuj = j.d == auj, passe = j.d.compareTo(auj) < 0;
    return Semantics(
      button: true,
      selected: choisi,
      label: _maj(jourLong(j.d)),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Opacity(
          opacity: dansMois ? 1 : 0.35,
          child: SizedBox(
            height: 50,
            child: Column(children: [
              const SizedBox(height: 4),
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: estAuj
                      ? c.primary
                      : choisi
                      ? c.onSurface
                      : Colors.transparent,
                ),
                child: Text('${int.parse(j.d.substring(8))}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: estAuj
                          ? c.onPrimary
                          : choisi
                          ? c.surface
                          : passe
                          ? c.onSurfaceVariant
                          : c.onSurface,
                    )),
              ),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final p in points) Padding(padding: const EdgeInsets.symmetric(horizontal: 1.5), child: p),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _point(Color k, {required bool plein}) => Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(shape: BoxShape.circle, color: plein ? k : null, border: plein ? null : Border.all(color: k, width: 1.5)),
      );
}

class _Legende extends StatelessWidget {
  const _Legende();
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget l(Color k, String t, {bool plein = true}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, color: plein ? k : null, border: plein ? null : Border.all(color: k, width: 1.5)),
          ),
          const SizedBox(width: 4),
          Text(t, style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant)),
        ]);
    return Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 4, children: [
      l(c.primary, 'fait'),
      l(c.primary, 'prévu', plein: false),
      l(_run, 'Oxa Run'),
      l(c.onSurface.withValues(alpha: 0.25), 'manqué'),
      l(_act, 'autre activité'),
    ]);
  }
}

/// Les séances d'un jour, en liste : autres activités, faites, prévues, manquées.
class _ListeJour extends StatelessWidget {
  const _ListeJour({required this.j});
  final JourAgenda j;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final rangs = <Widget>[
      for (final a in j.act) _Rangee(barre: _act, titre: _nomActivite(a), sous: 'Autre activité${a['min'] is num ? ' · ${a['min']} min' : ''}'),
      for (final f in j.fait)
        _Rangee(
          barre: f.famille == Famille.course ? _run : c.primary,
          titre: f.nom.isEmpty ? 'Séance' : f.nom,
          sous: switch (f.famille) {
            Famille.course => 'Faite · Oxa Run',
            Famille.cardio => 'Faite · cardio',
            Famille.muscu => 'Faite',
          },
        ),
      for (final p in j.prevus)
        _Rangee(
          barre: p.famille == Famille.course ? _run : c.primary,
          pointille: true,
          titre: nomPrevu(p),
          sous: p.famille == Famille.course ? 'Prévue · Oxa Run' : 'Prévue',
          droite: p.rappel == null ? null : texteRappel(p.rappel!),
        ),
      for (final p in j.manques) _Rangee(barre: c.onSurface.withValues(alpha: 0.2), titre: nomPrevu(p), sous: 'Manquée', barre2: true),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(18)),
      child: rangs.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text('Rien ce jour-là.', style: TextStyle(fontSize: 14, color: c.onSurfaceVariant)),
            )
          : Column(children: [
              for (var k = 0; k < rangs.length; k++) ...[
                if (k > 0) Divider(height: 1, color: c.outlineVariant.withValues(alpha: 0.6)),
                rangs[k],
              ],
            ]),
    );
  }

  /// Les autres activités du site (web/lib/data/activites.ts).
  static const _activites = {
    'foot': 'Foot',
    'raquette': 'Padel / tennis',
    'combat': 'Boxe / combat',
    'escalade': 'Escalade',
    'velo': 'Vélo',
    'natation': 'Natation',
    'rando': 'Randonnée',
    'danse': 'Danse / cours collectif',
    'autre': 'Autre',
  };
  static String _nomActivite(Map<String, dynamic> a) => _activites[a['sp']] ?? 'Activité';
}

class _Rangee extends StatelessWidget {
  const _Rangee({required this.barre, required this.titre, required this.sous, this.droite, this.pointille = false, this.barre2 = false});
  final Color barre;
  final String titre, sous;
  final String? droite;
  final bool pointille, barre2;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Container(
          width: 4,
          height: 38,
          decoration: BoxDecoration(
            color: pointille ? null : barre,
            borderRadius: BorderRadius.circular(99),
            border: pointille ? Border.all(color: barre, width: 1.5) : null,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: barre2 ? c.onSurfaceVariant : null,
                  decoration: barre2 ? TextDecoration.lineThrough : null,
                )),
            Text(sous, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
          ]),
        ),
        if (droite != null) ...[
          Icon(Icons.notifications, size: 14, color: c.onSurfaceVariant),
          const SizedBox(width: 3),
          Text(droite!, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
        ],
      ]),
    );
  }
}
