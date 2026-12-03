/* Mes séances (accueil du mode Suivi, comme web/components/repere/accueil-suivi.tsx) : la semaine et la
   récupération (ecrans/accueil_suivi.dart, sauf pour un compte qui n'a encore rien fait), en mode Guidé la
   séance du jour proposée par Oxa (ecrans/seance_du_jour.dart), la prochaine
   séance en grand avec « Commencer », puis les autres avec leur « Dernière fois ».
   Dessous, le corps pour composer une séance par muscles (ecrans/corps_du_jour.dart).
   Toucher une séance l'ouvre (ecrans/seance.dart) ; « Nouvelle séance » en crée une (ecrans/editer_seance.dart).
   Dessous, les séances cardio enregistrées (SEANCES_CARDIO) et « Séance cardio » (le cardio guidé, ecrans/cardio.dart).
   Le calendrier de la barre du haut ouvre l'agenda (ecrans/agenda.dart), l'avatar le Profil (avatar_profil.dart).
   Partager une séance (son code, ecrans/partage.dart) et importer une séance avec un code : ici seulement. */
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/cardio.dart';
import '../logique/mode.dart';
import '../logique/modele.dart';
import '../logique/partage.dart' show Import;
import 'accueil_suivi.dart';
import 'avatar_profil.dart';
import 'agenda.dart';
import 'cardio.dart';
import 'corps_du_jour.dart';
import 'editer_seance.dart';
import 'partage.dart';
import 'seance.dart';
import 'seance_du_jour.dart';
import 'vignette.dart';

class EcranMesSeances extends StatelessWidget {
  const EcranMesSeances({super.key, required this.compte});
  final Compte compte;

  List<Photo?> _photos(Etat e, int i) => [for (final x in e.seances[i]!.ex.take(3)) compte.photos[x.id]];

  Future<void> _ouvrir(BuildContext context, int i) async {
    final fait = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EcranSeance(compte: compte, i: i)));
    if (fait == true && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Séance enregistrée. Bravo !')));
    }
  }

  static void _dire(BuildContext context, String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

  /// Partage la séance `i` (ou la séance cardio `i`) : son code, créé une fois.
  static Future<void> partager(BuildContext context, Compte compte, int i, {bool cardio = false}) async {
    final nom = cardio ? (SeanceCardio.depuis(compte.etat?.seancesCardio[i])?.nom ?? '') : (compte.etat?.seances[i]?.nom ?? '');
    String? code, erreur, avertissement;
    if (cardio) {
      final r = await compte.partagerCardio(i);
      code = r.code;
      erreur = r.erreur;
    } else {
      final r = await compte.partager(i);
      code = r.code;
      erreur = r.erreur;
      avertissement = r.avertissement;
    }
    if (!context.mounted) return;
    if (code == null) return _dire(context, erreur ?? 'Partage impossible.');
    if (avertissement != null) _dire(context, avertissement);
    await montrerPartage(context, nom: nom, code: code);
  }

  /// Importer une séance avec un code (la seule porte de l'import).
  Future<void> _importer(BuildContext context) async {
    String? nom;
    var cardio = false;
    final code = await saisirCode(
      context,
      titre: 'Importer une séance',
      texte: 'Le code que t\'a transmis la personne qui partage la séance : cinq caractères.',
      bouton: 'Importer',
      valider: (code) async {
        final r = await compte.importer(code);
        if (r is String) return r;
        nom = (r as Import).nom;
        cardio = r.cardio;
        return null;
      },
    );
    if (code != null && nom != null && context.mounted) _dire(context, '« $nom » ajoutée à tes séances${cardio ? ' cardio' : ''}');
  }

  void _nouvelle(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => EcranEditerSeance(compte: compte)));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return ListenableBuilder(
      listenable: compte,
      builder: (context, _) {
        final e = compte.etat;
        final auj = jourDe(DateTime.now());
        final liste = e == null ? const <int>[] : seancesSuivies(e);
        final p = e == null ? null : prochaineSeance(e, liste);
        final autres = liste.where((i) => i != p).toList();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Séances', style: TextStyle(fontWeight: FontWeight.w700)),
            actions: [
              if (e != null)
                IconButton(
                  tooltip: 'Mon agenda',
                  icon: const Icon(Icons.calendar_month_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EcranAgenda(compte: compte))),
                ),
              AvatarProfil(compte: compte),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: compte.recharger,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                if (compte.charge && e == null)
                  const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator()))
                else if (compte.erreur != null && e == null)
                  _Erreur(texte: compte.erreur!, reessayer: compte.recharger)
                else ...[
                  if (e != null) AccueilSuivi(compte: compte, etat: e, auj: auj),
                  /* mode Guidé : la séance du jour proposée par Oxa */
                  if (e != null && modeDe(e.a) == Mode.guide) CarteDuJour(compte: compte, etat: e, auj: auj),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                    child: Text('MES SÉANCES',
                        style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: t.colorScheme.onSurfaceVariant)),
                  ),
                  if (p == null)
                    _Carte(
                      bordure: true,
                      enfant: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Écris ta première séance', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text('Choisis tes exercices : Oxa te proposera ta charge à chaque séance.',
                            style: TextStyle(fontSize: 14, height: 1.35, color: t.colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => _nouvelle(context),
                            icon: const Icon(Icons.add),
                            label: const Text('Nouvelle séance'),
                          ),
                        ),
                      ]),
                    )
                  else
                    _Carte(
                      bordure: true,
                      enfant: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Row(children: [
                          VignettesSeance(photos: _photos(e!, p), taille: 44),
                          const SizedBox(width: 12),
                          Expanded(child: _Titre(nom: e.seances[p]!.nom, sous: texteDerniere(e, p, auj, compte.catalogue, detail: true), grand: true)),
                          _BoutonPartager(onTap: () => partager(context, compte, p), fait: e.seances[p]!.code != null),
                        ]),
                        const SizedBox(height: 10),
                        FilledButton(onPressed: () => _ouvrir(context, p), child: const Text('Commencer')),
                      ]),
                    ),
                  for (final i in autres) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _ouvrir(context, i),
                      child: _Carte(
                        enfant: Row(children: [
                          VignettesSeance(photos: _photos(e!, i)),
                          const SizedBox(width: 12),
                          Expanded(child: _Titre(nom: e.seances[i]!.nom, sous: texteDerniere(e, i, auj, compte.catalogue))),
                          _BoutonPartager(onTap: () => partager(context, compte, i), fait: e.seances[i]!.code != null),
                        ]),
                      ),
                    ),
                  ],
                  if (p != null) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => _nouvelle(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Nouvelle séance'),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    ),
                  ],
                  if (e != null) ...[
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: () => _importer(context),
                      icon: const Icon(Icons.download_outlined, size: 20),
                      label: const Text('Importer une séance avec un code'),
                      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                    ),
                    const SizedBox(height: 20),
                    _Cardio(compte: compte, etat: e),
                    const SizedBox(height: 24),
                    CorpsDuJour(
                      compte: compte,
                      etat: e,
                      auj: auj,
                      titre: liste.isEmpty ? "Qu'est-ce que tu travailles aujourd'hui ?" : "Envie d'autre chose ? Choisis tes muscles du jour",
                    ),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Les séances cardio enregistrées, et « Séance cardio » pour en créer une.
class _Cardio extends StatelessWidget {
  const _Cardio({required this.compte, required this.etat});
  final Compte compte;
  final Etat etat;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final l = [
      for (var i = 0; i < etat.seancesCardio.length; i++)
        if (SeanceCardio.depuis(etat.seancesCardio[i]) case final s?) (i: i, s: s),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text('CARDIO', style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
      ),
      for (final x in l) ...[
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => ouvrirCardio(context, compte, source: CardioEnregistre(x.i)),
          child: _Carte(
            enfant: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Icon(iconeFormat[x.s.f], color: c.onPrimaryContainer),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Titre(
                  nom: x.s.nom,
                  sous: '${formats[x.s.f]!.nom} · ${machines[x.s.m]!.nom} · ${(dureeTotale(construireSeance(x.s.f, x.s.m, x.s.r)) / 60).round()} min',
                ),
              ),
              _BoutonPartager(onTap: () => EcranMesSeances.partager(context, compte, x.i, cardio: true), fait: x.s.code != null),
            ]),
          ),
        ),
        const SizedBox(height: 8),
      ],
      OutlinedButton.icon(
        onPressed: () => ouvrirCardio(context, compte),
        icon: const Icon(Icons.monitor_heart_outlined),
        label: const Text('Séance cardio'),
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
    ]);
  }
}

/// Le bouton Partager d'une séance (coche une fois le code créé, comme le site).
class _BoutonPartager extends StatelessWidget {
  const _BoutonPartager({required this.onTap, required this.fait});
  final VoidCallback onTap;
  final bool fait;
  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Partager',
        onPressed: onTap,
        icon: Icon(fait ? Icons.check : Icons.ios_share, size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
}

class _Carte extends StatelessWidget {
  const _Carte({required this.enfant, this.bordure = false});
  final Widget enfant;
  final bool bordure;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: bordure ? Border.all(color: c.primary, width: 2) : null,
      ),
      child: enfant,
    );
  }
}

class _Titre extends StatelessWidget {
  const _Titre({required this.nom, required this.sous, this.grand = false});
  final String nom;
  final String sous;
  final bool grand;
  @override
  Widget build(BuildContext context) {
    final gris = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(nom,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: grand ? 17 : 15.5, fontWeight: grand ? FontWeight.w700 : FontWeight.w600)),
      const SizedBox(height: 2),
      Text(sous, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: gris)),
    ]);
  }
}

class _Erreur extends StatelessWidget {
  const _Erreur({required this.texte, required this.reessayer});
  final String texte;
  final Future<void> Function() reessayer;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Column(children: [
          Text(texte, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: reessayer, child: const Text('Réessayer')),
        ]),
      );
}
