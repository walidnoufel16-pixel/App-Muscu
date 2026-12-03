/* Les rappels, calculés sur le téléphone (notifications locales, donnees/notifications.dart). Reprise de
   supabase/functions/rappels/logique.ts, la logique des rappels envoyés par le serveur au site, avec les mêmes
   cas de test (web/tests/rappels.test.ts) :
   - après quelques jours sans séance : le seuil suit ton rythme (écart habituel + 2 jours, au moins 4), trois
     rappels au plus (seuil, seuil + 4, seuil + 11 jours), à 18 h, puis plus rien jusqu'à la prochaine séance ;
     rien si une séance est programmée ce jour-là ou le lendemain ;
   - « Mon agenda » : la veille ou le jour même, à l'heure choisie pour la séance programmée.
   Le serveur décide chaque jour ; l'appli, elle, pose d'avance les rappels des prochains jours, et les repose
   à chaque changement du compte (une séance faite efface ceux qui ne servent plus). Logique pure. */
import 'agenda.dart' show Prevu, faitsParJour, tombeLe;
import 'mode.dart' show dateDe, decaler, jourDe;
import 'modele.dart';

int _ecart(String a, String b) => (dateDe(b).difference(dateDe(a)).inHours / 24).round();

/// Les jours d'activité (séances, cardio, sorties), triés et sans doublon.
List<String> joursActifs(Etat e) => {
      for (final h in e.hist)
        if (h.d.isNotEmpty) h.d,
      for (final c in e.cardio)
        if (c['ts'] is num) jourDe(DateTime.fromMillisecondsSinceEpoch((c['ts'] as num).toInt())),
      for (final o in e.sorties)
        if (o['d'] is String) o['d'] as String,
    }.toList()
      ..sort();

/// Seuil en jours : écart habituel (médiane des 60 derniers jours) + 2, au moins 4.
int seuil(List<String> jours, String auj) {
  final recents = jours.where((d) => _ecart(d, auj) <= 60).toList();
  if (recents.length < 3) return 4;
  final e = [for (var i = 1; i < recents.length; i++) _ecart(recents[i - 1], recents[i])]..sort();
  final m = e[e.length ~/ 2] + 2;
  return m < 4 ? 4 : m;
}

/// Le niveau de rappel dû aujourd'hui (0 : rien) et le nombre de jours sans séance.
({int niveau, int sans}) niveauDu(List<String> jours, String auj) {
  if (jours.isEmpty) return (niveau: 0, sans: 0);
  final sans = _ecart(jours.last, auj), s = seuil(jours, auj);
  return (niveau: sans >= s + 11 ? 3 : sans >= s + 4 ? 2 : sans >= s ? 1 : 0, sans: sans);
}

/// La séance libre à proposer : jamais faite d'abord, sinon la plus ancienne.
({int i, String nom})? seanceAProposer(Etat e) {
  final der = <int, String>{};
  for (final h in e.hist) {
    final m = RegExp(r'^L\|(\d+)$').firstMatch(h.s);
    if (m == null) continue;
    final i = int.parse(m[1]!);
    if ((der[i] ?? '').compareTo(h.d) < 0) der[i] = h.d;
  }
  final c = [
    for (var i = 0; i < e.seances.length; i++)
      if (e.seances[i] case final s? when s.soin == null && s.ex.isNotEmpty && s.nom.isNotEmpty) i,
  ];
  if (c.isEmpty) return null;
  c.sort((a, b) => (der[a] ?? '').compareTo(der[b] ?? ''));
  return (i: c.first, nom: e.seances[c.first]!.nom);
}

/// Le texte d'un rappel après `sans` jours sans séance, au niveau donné.
({String titre, String corps}) texteRappel(int niveau, int sans, ({int i, String nom})? p) => switch (niveau) {
      1 => (titre: '$sans jours de repos, tes muscles sont prêts', corps: p != null ? 'Ta séance ${p.nom} t\'attend.' : 'Une séance aujourd\'hui ?'),
      2 => (titre: 'Ça fait $sans jours', corps: 'Une séance courte de 20 minutes suffit pour reprendre le fil.'),
      _ => (titre: 'On reprend quand tu veux', corps: 'Ta progression t\'attend : on repart en douceur, à ton rythme.'),
    };

/// Une séance est-elle programmée ce jour-là ou le lendemain ? (le rappel « quelques jours sans séance » se tait alors)
bool seancePrevueBientot(Etat e, String d) =>
    e.agenda.map(Prevu.depuis).any((p) => tombeLe(p, d) || tombeLe(p, decaler(d, 1)));

/// Un rappel à poser : quand, quoi. `cle` : stable d'une fois sur l'autre, pour l'identifier.
class RappelPlanifie {
  final DateTime quand;
  final String titre, corps, cle;
  const RappelPlanifie(this.quand, this.titre, this.corps, this.cle);
  @override
  String toString() => '$quand · $titre';
}

DateTime _a(String d, int h) {
  final t = dateDe(d);
  return DateTime(t.year, t.month, t.day, h);
}

/// Les rappels à poser à partir de `maintenant` : ceux des jours sans séance, puis ceux de l'agenda sur
/// `jours` jours. Rien de passé.
List<RappelPlanifie> rappelsAPlanifier(Etat e, DateTime maintenant, {int jours = 21}) {
  final auj = jourDe(maintenant), out = <RappelPlanifie>[];
  final actifs = joursActifs(e);
  if (actifs.isNotEmpty) {
    final s = seuil(actifs, auj), p = seanceAProposer(e);
    for (final (niveau, n) in [(1, s), (2, s + 4), (3, s + 11)]) {
      final d = decaler(actifs.last, n), quand = _a(d, 18);
      if (!quand.isAfter(maintenant) || seancePrevueBientot(e, d)) continue;
      final t = texteRappel(niveau, n, p);
      out.add(RappelPlanifie(quand, t.titre, t.corps, 'repos-$niveau'));
    }
  }
  final faits = faitsParJour(e, maintenant.millisecondsSinceEpoch);
  for (final p in e.agenda.map(Prevu.depuis)) {
    final r = p.rappel;
    if (r == null) continue;
    for (var k = 0; k <= jours; k++) {
      final d = decaler(auj, k);
      if (!tombeLe(p, d)) continue;
      /* le jour même, rien si une séance de la même famille est déjà faite */
      if (!r.veille && (faits[d] ?? const []).any((f) => f.famille == p.famille)) continue;
      final quand = _a(r.veille ? decaler(d, -1) : d, r.h);
      if (!quand.isAfter(maintenant)) continue;
      out.add(RappelPlanifie(quand, r.veille ? 'Demain : ${p.nom}' : 'Aujourd\'hui : ${p.nom}',
          r.veille ? 'Prépare tes affaires de sport.' : 'Ta séance t\'attend.', 'agenda-${p.id}-$d'));
    }
  }
  out.sort((a, b) => a.quand.compareTo(b.quand));
  return out;
}
