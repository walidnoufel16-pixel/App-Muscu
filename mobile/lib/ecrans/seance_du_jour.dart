/* La séance du jour du mode Guidé, en tête de l'onglet Séances, comme CarteDuJour et CarteReco de
   web/components/repere/accueil-entrainement.tsx (sans Oxa Plan) :
   - une séance d'Oxa commencée sur ce téléphone et pas finie : « Reprendre » ;
   - une séance programmée aujourd'hui sur le site : « Commencer » ;
   - déjà faite aujourd'hui : bravo, et « Programmer demain » ;
   - sinon la proposition d'Oxa (lib/logique/recommandation.dart, recoPour) selon la récupération, le profil
     sportif, les muscles écartés et le matériel : « Voir la séance » (ecrans/apercu_seance.dart), « Autre idée » ;
   - jour de repos (rythme, récupération) : « Cardio doux », « Séance quand même », « Programmer demain ».
   « Ignorer aujourd'hui » masque la carte jusqu'à demain, sur ce téléphone (comme le site). */
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../donnees/brouillon.dart';
import '../donnees/compte.dart';
import '../logique/agenda.dart';
import '../logique/assistant.dart';
import '../logique/mode.dart' show decaler;
import '../logique/modele.dart';
import '../logique/recommandation.dart';
import 'apercu_seance.dart';
import 'seance.dart';

const _cleIgnore = 'repere.reco.ignoree';

void _bravo(BuildContext context) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(const SnackBar(content: Text('Séance enregistrée. Bravo !')));

/// Ouvre l'aperçu de la séance proposée pour aujourd'hui (à commencer) ou demain (à programmer).
/// Renvoie true si la séance a été faite et enregistrée.
Future<bool> ouvrirProposition(BuildContext context, Compte compte, Proposition p, String auj, {bool demain = false, bool bravo = true}) async {
  final e = compte.etat;
  if (e == null) return false;
  final jour = demain ? decaler(auj, 1) : auj;
  final ex = seancePour(e, p.muscles, jour, compte.catalogue);
  final fait = await Navigator.of(context).push<bool>(MaterialPageRoute(
    builder: (_) => EcranApercuSeance(
      compte: compte,
      nom: p.nom,
      muscles: p.muscles,
      ex: ex,
      raison: p.raison,
      pour: demain ? jour : null,
      auj: auj,
    ),
  ));
  if (fait == true && bravo && context.mounted) _bravo(context);
  return fait == true;
}

/// « Cardio doux » un jour de repos : le conseil du site (endurance facile), sans chronomètre dans l'appli.
Future<void> ouvrirCardioDoux(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final c = Theme.of(context).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Cardio doux', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(
                '20 à 30 minutes de vélo, d\'elliptique, de rameur ou de marche rapide, à un effort facile : '
                'tu peux parler sans être essoufflé. Ça entretient le souffle et aide les muscles à récupérer, '
                'sans retarder ta prochaine séance.',
                style: TextStyle(fontSize: 14.5, height: 1.4, color: c.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text("C'est noté"))),
            ]),
          ),
        );
      },
    );

class CarteDuJour extends StatefulWidget {
  const CarteDuJour({super.key, required this.compte, required this.etat, required this.auj});
  final Compte compte;
  final Etat etat;
  final String auj;

  @override
  State<CarteDuJour> createState() => _CarteDuJourState();
}

class _CarteDuJourState extends State<CarteDuJour> {
  int _k = 0;
  bool _ignoree = false;
  ({int i, int series})? _enCours;

  Compte get compte => widget.compte;
  Etat get etat => widget.etat;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted && p.getString(_cleIgnore) == widget.auj) setState(() => _ignoree = true);
    }).catchError((_) {});
    _chercherEnCours();
  }

  @override
  void didUpdateWidget(CarteDuJour old) {
    super.didUpdateWidget(old);
    if (old.etat != etat) _chercherEnCours();
  }

  /// Une séance d'Oxa (pas gardée) commencée sur ce téléphone et pas encore finie.
  Future<void> _chercherEnCours() async {
    final uid = compte.idUtilisateur;
    if (uid == null) return;
    ({int i, int series})? r;
    for (var i = etat.seances.length - 1; i >= 0 && i >= etat.seances.length - 5; i--) {
      final s = etat.seances[i];
      if (s == null || !s.auto) continue;
      final b = await Brouillons.lire(uid, i, s.signature);
      if (b == null) continue;
      final n = b.ex.fold<int>(0, (a, e) => a + e.series.where((x) => x.ok == true).length);
      if (n > 0) {
        r = (i: i, series: n);
        break;
      }
    }
    if (mounted && r != _enCours) setState(() => _enCours = r);
  }

  Future<void> _ignorer() async {
    HapticFeedback.selectionClick();
    setState(() => _ignoree = true);
    try {
      (await SharedPreferences.getInstance()).setString(_cleIgnore, widget.auj);
    } catch (_) {}
  }

  Future<void> _ouvrirSeance(int i) async {
    final fait = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EcranSeance(compte: compte, i: i)));
    if (fait == true && mounted) _bravo(context);
    _chercherEnCours();
  }

  @override
  Widget build(BuildContext context) {
    final auj = widget.auj;
    /* une séance d'Oxa commencée et pas finie */
    final c = _enCours;
    if (c != null && c.i < etat.seances.length && etat.seances[c.i] != null) {
      return _Hero(
        tag: 'Séance en cours',
        icone: Icons.timelapse,
        titre: etat.seances[c.i]!.nom,
        sous: '${c.series} série${c.series > 1 ? 's' : ''} validée${c.series > 1 ? 's' : ''} · reprends où tu en étais.',
        principal: ('Reprendre', () => _ouvrirSeance(c.i)),
      );
    }
    final j = joursAgenda(etat, auj, auj, 1).first;
    /* une séance programmée aujourd'hui sur le site */
    for (final p in j.prevus) {
      final i = p.quoi['i'];
      if (p.quoi['t'] == 'libre' && i is num && i < etat.seances.length && etat.seances[i.toInt()] != null) {
        final s = etat.seances[i.toInt()]!;
        return _Hero(
          tag: "Aujourd'hui · prévue",
          icone: Icons.event,
          titre: p.nom.isEmpty ? s.nom : p.nom,
          sous: '${s.ex.length} exercice${s.ex.length > 1 ? 's' : ''}',
          principal: ('Commencer', () => _ouvrirSeance(i.toInt())),
        );
      }
    }
    final r = recoPour(etat, auj, auj, compte.catalogue);
    /* déjà faite aujourd'hui */
    if (j.fait.isNotEmpty) {
      return _Hero(
        tag: "Aujourd'hui · faite",
        icone: Icons.check_circle,
        titre: j.fait.first.nom.isEmpty ? 'Séance faite' : j.fait.first.nom,
        sous: "Bravo. Ton corps récupère : c'est pendant le repos que les muscles se construisent."
            '${r.demain != null ? ' Demain : ${r.demain!.nom.toLowerCase()}.' : ''}',
        principal: r.demain != null ? ('Programmer demain', () => ouvrirProposition(context, compte, r.demain!, auj, demain: true)) : null,
      );
    }
    if (_ignoree) return const SizedBox.shrink();
    final pied = TextButton(
      onPressed: _ignorer,
      style: TextButton.styleFrom(foregroundColor: Colors.white70, minimumSize: const Size.fromHeight(32), padding: EdgeInsets.zero),
      child: const Text("Ignorer aujourd'hui", style: TextStyle(fontSize: 13)),
    );
    if (r.propositions.isNotEmpty) {
      final p = r.propositions[_k % r.propositions.length];
      final ex = seancePour(etat, p.muscles, auj, compte.catalogue);
      return _Hero(
        tag: 'Ta séance du jour',
        icone: Icons.auto_awesome,
        titre: p.nom,
        sous: '${p.raison} · ${ex.length} exercice${ex.length > 1 ? 's' : ''} · environ ${dureeEstimee(ex, compte.catalogue)} min',
        principal: ('Voir la séance', ex.isEmpty ? null : () => ouvrirProposition(context, compte, p, auj)),
        second: r.propositions.length > 1 ? ('Autre idée', () => setState(() => _k++)) : null,
        pied: pied,
      );
    }
    final quandMeme = r.autres.firstOrNull;
    return _Hero(
      tag: "Repos aujourd'hui",
      icone: Icons.bedtime,
      titre: 'Récupère',
      sous: (r.pause ?? 'Tes muscles récupèrent encore de tes dernières séances.') +
          (r.demain != null ? ' Demain : ${r.demain!.nom.toLowerCase()}.' : ''),
      principal: ('Cardio doux', () => ouvrirCardioDoux(context)),
      second: quandMeme != null
          ? ('Séance quand même', () => ouvrirProposition(context, compte, quandMeme, auj))
          : r.demain != null
          ? ('Programmer demain', () => ouvrirProposition(context, compte, r.demain!, auj, demain: true))
          : null,
      bas: quandMeme != null && r.demain != null
          ? TextButton(
              onPressed: () => ouvrirProposition(context, compte, r.demain!, auj, demain: true),
              style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size.fromHeight(36)),
              child: const Text('Programmer demain', style: TextStyle(fontWeight: FontWeight.w600)),
            )
          : null,
      pied: pied,
    );
  }
}

/// La carte en grand : un dégradé à la couleur d'Oxa, le titre, pourquoi, et un ou deux boutons.
class _Hero extends StatelessWidget {
  const _Hero({required this.tag, required this.icone, required this.titre, this.sous, this.principal, this.second, this.bas, this.pied});
  final String tag;
  final IconData icone;
  final String titre;
  final String? sous;
  final (String, VoidCallback?)? principal, second;
  final Widget? bas, pied;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [const Color(0xFF1C1C1E), Color.lerp(const Color(0xFF1C1C1E), c.primary, 0.45)!],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icone, size: 13, color: Colors.white),
            const SizedBox(width: 5),
            Text(tag.toUpperCase(), style: const TextStyle(fontSize: 10.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Colors.white)),
          ]),
        ),
        const SizedBox(height: 8),
        Text(titre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 24, height: 1.1, fontWeight: FontWeight.w800, color: Colors.white)),
        if (sous != null) ...[
          const SizedBox(height: 4),
          Text(sous!, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, height: 1.35, color: Colors.white.withValues(alpha: 0.85))),
        ],
        const SizedBox(height: 12),
        Row(children: [
          if (principal != null)
            Expanded(
              child: FilledButton(
                onPressed: principal!.$2 == null
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        principal!.$2!();
                      },
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0A0A0C),
                    minimumSize: const Size.fromHeight(46),
                    padding: const EdgeInsets.symmetric(horizontal: 12)),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(principal!.$1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
              ),
            ),
          if (second != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: second!.$2,
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                    padding: const EdgeInsets.symmetric(horizontal: 12)),
                child: FittedBox(
                    fit: BoxFit.scaleDown, child: Text(second!.$1, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600))),
              ),
            ),
          ],
        ]),
        ?bas,
        if (pied != null) pied! else const SizedBox(height: 8),
      ]),
    );
  }
}
