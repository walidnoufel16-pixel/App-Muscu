/* Bilan de la semaine écoulée, le lundi et le mardi en tête de Progrès, comme
   web/components/repere/bilan-semaine.tsx : un anneau (séances faites sur l'objectif), trois faits au plus, et le
   détail en feuille (séries par muscle, records, protéines seulement si elles ont été notées).
   « Partager ma semaine » copie le texte (pas de feuille de partage dans l'appli pour l'instant).
   Logique : lib/logique/bilan_semaine.dart. */
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/bilan_semaine.dart';
import '../logique/mode.dart' show dateDe, nb;
import '../logique/modele.dart';
import '../logique/progres.dart' show RecordEx;
import '../logique/recuperation.dart' show nomRecup;

const _mois = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
String _court(String d) {
  final x = dateDe(d);
  return '${x.day} ${_mois[x.month - 1]}';
}

/// Noms courts (Pecs, Ischios…), comme la feuille Récupération : rien n'est tronqué.
String _nomM(String k) => nomRecup(k);

class CarteBilanSemaine extends StatelessWidget {
  const CarteBilanSemaine({super.key, required this.compte, required this.e, required this.auj});
  final Compte compte;
  final Etat e;
  final String auj;

  @override
  Widget build(BuildContext context) {
    final b = jourDuBilan(auj) ? bilanSemaine(e.hist, e.a, auj, compte.catalogue, objectifProteines(e.a)) : null;
    if (b == null) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    final titre = b.tenu ? 'Objectif tenu' : '${b.seances} séance${b.seances > 1 ? 's' : ''} sur ${b.objectif}';
    Widget fait(IconData i, Color k, String t, String v) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Icon(i, size: 18, color: k),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(TextSpan(children: [TextSpan(text: t, style: const TextStyle(fontWeight: FontWeight.w600)), TextSpan(text: ' · $v')]),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
            ),
          ]),
        );
    final nomEx = b.records.isEmpty ? '' : compte.catalogue[b.records.first.id]?.n ?? b.records.first.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            _feuille(context, b);
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text('TA SEMAINE · ${_court(b.lundi)} – ${_court(b.dimanche)}'.toUpperCase(),
                      style: TextStyle(fontSize: 11, letterSpacing: 0.9, fontWeight: FontWeight.w600, color: c.onSurfaceVariant)),
                ),
                Icon(Icons.chevron_right, size: 18, color: c.onSurfaceVariant),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Anneau(v: b.seances, max: b.objectif),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(titre, style: const TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w700)),
                    Text(b.tenu ? 'Ta série de semaines continue.' : 'Une nouvelle semaine commence.', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                  ]),
                ),
              ]),
              if (b.records.isNotEmpty || b.plusTravaille != null || b.aTravailler != null) ...[
                const SizedBox(height: 10),
                Divider(height: 1, color: c.outline.withValues(alpha: 0.6)),
                if (b.records.isNotEmpty)
                  fait(Icons.emoji_events, c.primary, 'Record', b.records.length > 1 ? '$nomEx et ${b.records.length - 1} autre${b.records.length > 2 ? 's' : ''}' : nomEx),
                if (b.plusTravaille != null)
                  fait(Icons.bar_chart, c.primary, 'Le plus travaillé', '${_nomM(b.plusTravaille!.k).toLowerCase()}, ${nb(b.plusTravaille!.n.round())} séries'),
                if (b.aTravailler != null) fait(Icons.adjust, const Color(0xFFF08A24), 'Cette semaine', 'un peu de ${_nomM(b.aTravailler!.k).toLowerCase()}'),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  void _feuille(BuildContext context, BilanSemaine b) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) {
          final c = Theme.of(context).colorScheme;
          final petit = TextStyle(fontSize: 12.5, letterSpacing: 0.5, fontWeight: FontWeight.w600, color: c.onSurfaceVariant);
          String valeur(RecordEx r) => r.max > 0 ? '${nb(r.max)} kg' : '${nb(r.reps)} rép.';
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
              child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
                const Text('Ta semaine', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                Text('Du ${_court(b.lundi)} au ${_court(b.dimanche)}', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
                const SizedBox(height: 16),
                Text('SÉRIES PAR MUSCLE · CIBLE ${b.cible}', style: petit),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(18)),
                  child: Column(children: [
                    for (final m in b.parMuscle)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(children: [
                          SizedBox(width: 92, child: Text(_nomM(m.k), style: const TextStyle(fontSize: 14))),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: math.min(1, m.n / b.cible),
                                minHeight: 8,
                                backgroundColor: c.surfaceContainerHighest,
                                color: c.primary.withValues(alpha: m.n >= b.cible ? 1 : 0.55),
                              ),
                            ),
                          ),
                          SizedBox(
                              width: 32,
                              child: Text(nb(m.n.round()), textAlign: TextAlign.right, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                        ]),
                      ),
                  ]),
                ),
                if (b.records.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('RECORDS', style: petit),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(18)),
                    child: Column(children: [
                      for (final r in b.records.take(6))
                        ListTile(
                          dense: true,
                          title: Text(compte.catalogue[r.id]?.n ?? r.id, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5)),
                          trailing: Text(valeur(r), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                        ),
                    ]),
                  ),
                ],
                if (b.protJours != null)
                  Container(
                    margin: const EdgeInsets.only(top: 16),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(18)),
                    child: Text('Protéines : objectif atteint ${b.protJours} jour${b.protJours! > 1 ? 's' : ''} sur 7', style: const TextStyle(fontSize: 14.5)),
                  ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () async {
                    final n = b.records.length;
                    final t = 'Ma semaine sur Oxa : ${b.seances} séance${b.seances > 1 ? 's' : ''} sur ${b.objectif}'
                        '${n > 0 ? ', $n record${n > 1 ? 's' : ''} battu${n > 1 ? 's' : ''}' : ''}.';
                    await Clipboard.setData(ClipboardData(text: t));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copié : colle-le où tu veux.')));
                    }
                  },
                  icon: const Icon(Icons.ios_share, size: 18),
                  label: const Text('Partager ma semaine'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                ),
              ]),
            ),
          );
        },
      );
}

/// L'anneau des séances faites sur l'objectif.
class Anneau extends StatelessWidget {
  const Anneau({super.key, required this.v, required this.max});
  final int v, max;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox(
          width: 56,
          height: 56,
          child: CircularProgressIndicator(
            value: max == 0 ? 0 : math.min(1, v / max),
            strokeWidth: 8,
            strokeCap: StrokeCap.round,
            backgroundColor: c.primary.withValues(alpha: 0.22),
            color: c.primary,
          ),
        ),
        Text('$v/$max', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
