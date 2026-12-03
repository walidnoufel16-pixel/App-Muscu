/* Défis entre amis et badges, en lecture seule en bas de Progrès, comme web/components/repere/defis.tsx et
   motivation.tsx (GrilleBadges), sans partage ni animations :
   - les défis suivis par le compte (A.defis), lus sur le serveur avec leur classement : jours restants, ma
     progression vers l'objectif, mon rang ; toucher un défi montre le classement. On les crée, les rejoint et
     les quitte sur le site ;
   - les badges, obtenus d'abord ; toucher un badge montre sa progression ou sa date d'obtention (A.badges).
   Logique : lib/logique/defis.dart et lib/logique/badges.dart. */
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/badges.dart' as bd;
import '../logique/defis.dart';
import '../logique/modele.dart';

const _succes = Color(0xFF16A34A);
const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];

Widget _eyebrow(BuildContext context, String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(t.toUpperCase(),
          style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
    );

BoxDecoration _carte(BuildContext context) {
  final s = Theme.of(context).colorScheme;
  return BoxDecoration(color: s.surfaceContainer, borderRadius: BorderRadius.circular(20), border: Border.all(color: s.outline.withValues(alpha: 0.8)));
}

String _rang(int r) => r == 1 ? '1er' : '${r}e';

/// Les défis suivis, lus sur le serveur. `lire` : la lecture d'un défi (pour les tests), par défaut celle du compte.
class SectionDefis extends StatefulWidget {
  const SectionDefis({super.key, required this.compte, required this.e, required this.auj, this.lire});
  final Compte compte;
  final Etat e;
  final String auj;
  final Future<Defi?> Function(String code)? lire;

  @override
  State<SectionDefis> createState() => _SectionDefisState();
}

class _SectionDefisState extends State<SectionDefis> {
  late Future<List<Defi>> _defis;
  List<String> _codes = const [];

  List<String> _codesDe(Etat e) => [for (final c in (e.a['defis'] as List?) ?? const []) if (c is String) c];

  Future<List<Defi>> _charger() async {
    final lire = widget.lire ?? widget.compte.lireDefi;
    final l = await Future.wait(_codes.map(lire));
    return trierDefis([for (final d in l) ?d], widget.auj);
  }

  @override
  void initState() {
    super.initState();
    _codes = _codesDe(widget.e);
    _defis = _charger();
  }

  @override
  void didUpdateWidget(SectionDefis old) {
    super.didUpdateWidget(old);
    final codes = _codesDe(widget.e);
    if (codes.join(',') != _codes.join(',')) {
      _codes = codes;
      _defis = _charger();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _eyebrow(context, 'Défis entre amis'),
        if (_codes.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _carte(context),
            child: Row(children: [
              Icon(Icons.groups_outlined, size: 28, color: c.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Défie tes amis : crée un défi ou rejoins-en un sur le site Oxa, il apparaîtra ici.',
                    style: TextStyle(fontSize: 13.5, height: 1.35, color: c.onSurfaceVariant)),
              ),
            ]),
          )
        else
          FutureBuilder<List<Defi>>(
            future: _defis,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
              }
              final l = s.data ?? const <Defi>[];
              if (l.isEmpty) {
                return Text("Chargement des défis impossible pour l'instant (hors ligne ?).", style: TextStyle(fontSize: 13, color: c.onSurfaceVariant));
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final d in l) ...[_CarteDefi(d: d, auj: widget.auj), const SizedBox(height: 8)],
              ]);
            },
          ),
      ]),
    );
  }
}

class _CarteDefi extends StatelessWidget {
  const _CarteDefi({required this.d, required this.auj});
  final Defi d;
  final String auj;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final k = d.participants.indexWhere((p) => p.moi), moi = k < 0 ? null : d.participants[k];
    final fini = termine(d.fin, auj), j = joursRestants(d.fin, auj);
    final p = d.cible <= 0 ? 0.0 : ((moi?.score ?? 0) / d.cible).clamp(0, 1).toDouble();
    return Opacity(
      opacity: fini ? 0.7 : 1,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _detail(context),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: _carte(context),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(Icons.flag, size: 20, color: p >= 1 ? _succes : c.secondary),
                const SizedBox(width: 8),
                Expanded(child: Text(d.nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                Text(fini ? 'terminé' : '$j jour${j > 1 ? 's' : ''}', style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
              ]),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: p, minHeight: 8, color: p >= 1 ? _succes : c.primary, backgroundColor: c.surfaceContainerHighest),
              ),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: valeurDefi(d.type, moi?.score ?? 0), style: TextStyle(fontWeight: FontWeight.w700, color: c.onSurface)),
                      TextSpan(text: ' sur ${valeurDefi(d.type, d.cible)}'),
                    ]),
                    style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant),
                  ),
                ),
                if (k >= 0) Text('${_rang(k + 1)} sur ${d.participants.length}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  void _detail(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) {
          final c = Theme.of(context).colorScheme;
          final fini = termine(d.fin, auj), j = joursRestants(d.fin, auj);
          final max = d.participants.fold<num>(d.cible, (m, p) => p.score > m ? p.score : m);
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
                Text('${typesDefi[d.type]!.nom} · ${fini ? 'terminé' : 'encore $j jour${j > 1 ? 's' : ''}'}'.toUpperCase(),
                    style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
                const SizedBox(height: 4),
                Text(d.nom, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.15)),
                const SizedBox(height: 2),
                Text('Objectif : ${valeurDefi(d.type, d.cible)} · code ${d.code}', style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant)),
                const SizedBox(height: 4),
                Text(typesDefi[d.type]!.aide, style: TextStyle(fontSize: 12.5, height: 1.35, color: c.onSurfaceVariant)),
                const SizedBox(height: 14),
                for (var i = 0; i < d.participants.length; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: d.participants[i].moi ? c.primaryContainer : c.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: d.participants[i].moi ? c.primary : c.outlineVariant),
                    ),
                    child: Column(children: [
                      Row(children: [
                        SizedBox(width: 24, child: Text('${i + 1}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.onSurfaceVariant))),
                        Expanded(
                          child: Text.rich(TextSpan(children: [
                            TextSpan(text: d.participants[i].pseudo),
                            if (d.participants[i].moi) TextSpan(text: ' (toi)', style: TextStyle(fontWeight: FontWeight.w400, color: c.onSurfaceVariant)),
                          ]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                        ),
                        if (i == 0 && d.participants[i].score > 0) const Icon(Icons.emoji_events, size: 16, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 4),
                        Text(valeurDefi(d.type, d.participants[i].score), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      ]),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: max <= 0 ? 0 : (d.participants[i].score / max).toDouble(),
                          minHeight: 6,
                          color: d.participants[i].score >= d.cible ? _succes : c.primary,
                          backgroundColor: c.surfaceContainerHighest,
                        ),
                      ),
                    ]),
                  ),
                const SizedBox(height: 4),
                Text('Les scores se mettent à jour sur le site, après chaque séance. Pour inviter des amis ou quitter ce défi, passe par le site Oxa.',
                    style: TextStyle(fontSize: 12, height: 1.35, color: c.onSurfaceVariant)),
              ]),
            ),
          );
        },
      );
}

const _icones = {
  'etoile': Icons.star,
  'flamme': Icons.local_fire_department,
  'haltere': Icons.fitness_center,
  'coeur': Icons.favorite,
  'course': Icons.directions_run,
};

/// L'icône d'un badge : en couleur s'il est obtenu, grisée avec un cadenas sinon.
class IconeBadge extends StatelessWidget {
  const IconeBadge({super.key, required this.b, required this.on, this.taille = 48});
  final bd.Badge b;
  final bool on;
  final double taille;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: taille,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, color: on ? c.primary : c.surfaceContainerHighest),
          alignment: Alignment.center,
          child: Icon(_icones[b.icone] ?? Icons.star, size: taille * 0.46, color: on ? c.onPrimary : c.onSurfaceVariant.withValues(alpha: 0.6)),
        ),
        if (!on)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.surfaceContainer),
              child: Icon(Icons.lock, size: taille * 0.28, color: c.onSurfaceVariant),
            ),
          ),
      ]),
    );
  }
}

/// La grille des badges, obtenus d'abord ; un badge touché montre sa progression.
class GrilleBadges extends StatelessWidget {
  const GrilleBadges({super.key, required this.compte, required this.e, required this.auj});
  final Compte compte;
  final Etat e;
  final String auj;

  @override
  Widget build(BuildContext context) {
    final st = bd.stats(e, auj, compte.catalogue);
    final tries = bd.badgesTries(st);
    final n = bd.badges.where((b) => bd.obtenu(b, st)).length;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _eyebrow(context, 'Badges · $n sur ${bd.badges.length}'),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _carte(context),
          child: GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 8,
            childAspectRatio: 0.78,
            children: [
              for (final b in tries)
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _detail(context, b, st),
                  child: Column(children: [
                    IconeBadge(b: b, on: bd.obtenu(b, st)),
                    const SizedBox(height: 4),
                    Text(b.nom,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          height: 1.15,
                          fontWeight: FontWeight.w500,
                          color: bd.obtenu(b, st) ? null : Theme.of(context).colorScheme.onSurfaceVariant,
                        )),
                  ]),
                ),
            ],
          ),
        ),
      ]),
    );
  }

  void _detail(BuildContext context, bd.Badge b, bd.Stats st) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) {
          final c = Theme.of(context).colorScheme;
          final v = b.valeur(st), on = v >= b.cible;
          final note = (e.a['badges'] as Map?)?[b.id];
          final date = note is String ? DateTime.tryParse(note) : null;
          final txt = (v * 10).floor() / 10;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                IconeBadge(b: b, on: on, taille: 80),
                const SizedBox(height: 14),
                Text(b.famille.toUpperCase(), style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
                const SizedBox(height: 2),
                Text(b.nom, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(b.texte, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: c.onSurfaceVariant)),
                const SizedBox(height: 16),
                if (on)
                  Text(date != null ? 'Obtenu le ${date.day} ${_mois[date.month - 1]} ${date.year}' : 'Obtenu',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _succes))
                else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(value: (v / b.cible).clamp(0, 1).toDouble(), minHeight: 8, backgroundColor: c.surfaceContainerHighest),
                  ),
                  const SizedBox(height: 6),
                  Text('${txt == txt.floor() ? txt.floor() : txt.toString().replaceAll('.', ',')} sur ${b.cible}',
                      style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                ],
              ]),
            ),
          );
        },
      );
}
