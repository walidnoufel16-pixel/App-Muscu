/* L'agenda, logique pure : la semaine en anneaux de l'accueil et la vue Mois (ecrans/agenda.dart). Reprise de
   web/lib/logic/agenda.ts (joursAgenda, faitsParJour, seancesEnCours, tombeLe, programmer, programmerNouvelle,
   retirer, deplacer, remplacerLe, rappelsDus, nomCourt) avec les mêmes cas de test. Le fait vient de
   l'historique (musculation, cardio seul, sorties de course) ; le prévu vient d'AGENDA, les séances
   programmées sur le site ou dans l'appli. Une séance en cours n'est pas encore faite. Pour écrire, on part
   de la liste brute du compte (AGENDA) : les champs que l'appli ne connaît pas restent tels quels. */
import 'dart:math' show Random;

import 'charge.dart' show okDe;
import 'enregistrer.dart' show ecartSeance;
import 'mode.dart';
import 'modele.dart';

enum Famille { muscu, cardio, course }

/// Une séance programmée (AGENDA du site), réduite à ce que lit la semaine.
class Prevu {
  final String id;
  final String d;
  final String nom;
  final Famille famille;
  final bool hebdo;
  final List<String> sauf;
  /// Ce qui est programmé, tel que le site le range : { t: libre, i }, { t: reco, m }, { t: course, cle }…
  final Map<String, dynamic> quoi;
  /// Le rappel : la veille ou le jour même, à l'heure `h` (envoyé par le serveur).
  final ({bool veille, int h})? rappel;
  const Prevu(this.d, this.nom,
      {this.id = '', this.famille = Famille.muscu, this.hebdo = false, this.sauf = const [], this.quoi = const {}, this.rappel});

  factory Prevu.depuis(Map<String, dynamic> j) {
    final t = (j['quoi'] as Map?)?['t'];
    final r = j['rappel'];
    return Prevu(
      j['d']?.toString() ?? '',
      j['nom']?.toString() ?? '',
      id: j['id']?.toString() ?? '',
      rappel: r is Map && r['h'] is num ? (veille: r['veille'] == true, h: (r['h'] as num).toInt()) : null,
      famille: t == 'cardio'
          ? Famille.cardio
          : t == 'course'
          ? Famille.course
          : Famille.muscu,
      hebdo: j['hebdo'] == true,
      sauf: [for (final x in (j['sauf'] as List?) ?? const []) x.toString()],
      quoi: Map<String, dynamic>.from((j['quoi'] as Map?) ?? const {}),
    );
  }
}

/// Le prévu tombe-t-il ce jour-là ?
bool tombeLe(Prevu p, String d) {
  if (p.sauf.contains(d)) return false;
  if (!p.hebdo) return p.d == d;
  if (d.compareTo(p.d) < 0) return false;
  return (dateDe(d).difference(dateDe(p.d)).inHours / 24).round() % 7 == 0;
}

class Fait {
  final String nom;
  final Famille famille;
  final String? s;
  const Fait(this.nom, this.famille, [this.s]);
}

class EnCours {
  final int i;
  final String s, d, nom;
  int ts = 0, series = 0;
  EnCours(this.i, this.s, this.d, this.nom);
}

String _jourTs(int ts) => jourDe(DateTime.fromMillisecondsSinceEpoch(ts));

/// Séances commencées et pas encore rangées : des séries validées il y a moins de 6 heures dans
/// leur journal (LOG « L|i|k »). Elles ne comptent pas encore comme faites.
List<EnCours> seancesEnCours(Etat e, [int? maintenant]) {
  final t = maintenant ?? DateTime.now().millisecondsSinceEpoch;
  final m = <int, EnCours>{};
  final cle = RegExp(r'^L\|(\d+)\|\d+$');
  for (final x in e.log.entries) {
    final r = cle.firstMatch(x.key), l = x.value;
    if (r == null || l.ts == 0 || t - l.ts > ecartSeance) continue;
    final n = l.series.where((s) => okDe(l, s)).length;
    if (n == 0) continue;
    final i = int.parse(r.group(1)!);
    final s = i < e.seances.length ? e.seances[i] : null;
    if (s == null) continue;
    final c = m.putIfAbsent(i, () => EnCours(i, 'L|$i', _jourTs(l.ts), s.nom));
    c.series += n;
    if (l.ts > c.ts) c.ts = l.ts;
  }
  return m.values.toList()..sort((a, b) => b.ts - a.ts);
}

/// L'historique sans les séances en cours (la série de semaines ne les compte pas).
List<LigneHist> histSansEnCours(Etat e, [int? maintenant]) {
  final k = {for (final c in seancesEnCours(e, maintenant)) '${c.d}|${c.s}'};
  return e.hist.where((l) => !k.contains('${l.d}|${l.s}')).toList();
}

/// Ce qui a été fait, jour par jour (une séance en cours n'y est pas encore).
Map<String, List<Fait>> faitsParJour(Etat e, [int? maintenant]) {
  final m = <String, List<Fait>>{};
  void ajouter(String d, Fait f) => (m[d] ??= []).add(f);
  for (final l in histSansEnCours(e, maintenant)) {
    ajouter(l.d, Fait(l.nom, Famille.muscu, l.s));
  }
  /* un bloc cardio d'une séance combinée (ref) est déjà dans sa séance */
  for (final c in e.cardio) {
    if (c['ref'] == null && c['run'] != true && c['ts'] is num) {
      ajouter(_jourTs((c['ts'] as num).toInt()), Fait(c['nom']?.toString() ?? '', Famille.cardio));
    }
  }
  for (final s in e.sorties) {
    if (s['d'] is String) ajouter(s['d'] as String, Fait(s['course'] == true ? 'Course' : 'Course à pied', Famille.course));
  }
  return m;
}

class JourAgenda {
  final String d;
  final List<Fait> fait;
  final List<Prevu> prevus, manques;
  /// Les autres activités déclarées ce jour-là sur le site (foot, padel…), telles quelles.
  final List<Map<String, dynamic>> act;
  const JourAgenda(this.d, this.fait, this.prevus, this.manques, [this.act = const []]);
}

/// Les jours de l'agenda : n jours à partir du lundi `debut`. Un prévu est « fait » quand une séance
/// de la même famille a été faite ce jour-là ; passé et pas fait, il est « manqué ».
List<JourAgenda> joursAgenda(Etat e, String debut, String auj, [int n = 14, int? maintenant]) {
  final faits = faitsParJour(e, maintenant), A = [for (final p in e.agenda) Prevu.depuis(p)];
  return List.generate(n, (k) {
    final d = decaler(debut, k), fait = faits[d] ?? const <Fait>[];
    final restants = A.where((p) => tombeLe(p, d) && !fait.any((f) => f.famille == p.famille)).toList();
    final avenir = d.compareTo(auj) >= 0;
    return JourAgenda(d, fait, avenir ? restants : const [], avenir ? const [] : restants, [for (final a in e.activites) if (a['d'] == d) a]);
  });
}

/// Lundi de la grille qui contient aujourd'hui (cette semaine et la suivante).
String debutGrille(String auj, [int decalage = 0]) {
  final l = decaler(auj, -((dateDe(auj).weekday + 6) % 7));
  return decaler(l, decalage * 14);
}

/// Les prochains jours (aujourd'hui compris), pour choisir une date.
List<String> prochainsJours(String auj, [int n = 21]) => [for (var k = 0; k < n; k++) decaler(auj, k)];

/// Nom court pour une case : « Pecs et triceps » → « Pecs ».
String nomCourt(String nom) {
  final t = nom.split(RegExp(r' · | et | \+ |,| \(')).first.trim();
  return t.length > 11 ? '${t.substring(0, 10)}…' : t;
}

/* ---------------- modifier l'agenda (sur la liste brute AGENDA du compte) ---------------- */

final _rnd = Random();

/// Un identifiant court, comme nouvelId du site.
String nouvelIdAgenda() => List.generate(8, (_) => '0123456789abcdefghijklmnopqrstuvwxyz'[_rnd.nextInt(36)]).join();

/// Ajoute un prévu ({ d, nom, quoi, hebdo?, rappel? }) et le renvoie, avec son identifiant.
Map<String, dynamic> programmer(List<Map<String, dynamic>> A, Map<String, dynamic> p) {
  final x = {...p, 'id': p['id'] ?? nouvelIdAgenda()};
  A.add(x);
  return x;
}

/// Le rappel habituel pour une séance programmée le jour `d` : celui choisi la dernière fois (A.rappelAgenda),
/// sinon la veille à 20 h ; aucun pour aujourd'hui (il serait déjà passé).
Map<String, dynamic>? rappelHabituel(Map<String, dynamic> a, String d, String auj) {
  if (d.compareTo(auj) <= 0) return null;
  if (!a.containsKey('rappelAgenda')) return {'veille': true, 'h': 20};
  final r = a['rappelAgenda'];
  return r is Map ? Map<String, dynamic>.from(r) : null;
}

/// Programme la séance `i` de Mes séances le jour `d`, avec le rappel habituel (programmerNouvelle du site).
/// On part du document relu sur le serveur ; renvoie le document et le prévu ajouté.
({Map<String, dynamic> doc, Map<String, dynamic> p}) programmerNouvelle(Map<String, dynamic> doc, String d, int i, String auj,
    {String? nom, Map<String, dynamic>? quoi, int? maintenant}) {
  final A = [for (final x in (doc['AGENDA'] as List?) ?? const []) if (x is Map) Map<String, dynamic>.from(x)];
  final seances = (doc['SEANCES'] as List?) ?? const [];
  final s = i < seances.length && seances[i] is Map ? seances[i] as Map : const {};
  final rappel = rappelHabituel(Map<String, dynamic>.from((doc['A'] as Map?) ?? const {}), d, auj);
  final p = programmer(A, {'d': d, 'nom': nom ?? s['nom']?.toString() ?? 'Séance', 'quoi': quoi ?? {'t': 'libre', 'i': i}, 'rappel': ?rappel});
  return (doc: {...doc, 'AGENDA': A, 'ts': maintenant ?? DateTime.now().millisecondsSinceEpoch}, p: p);
}

/// Retire un prévu : ce jour seulement (pour une répétition) ou en entier (`jour` == 'tout').
void retirer(List<Map<String, dynamic>> A, String id, String jour) {
  final i = A.indexWhere((p) => p['id'] == id);
  if (i < 0) return;
  final p = A[i];
  if (jour == 'tout' || p['hebdo'] != true) {
    A.removeAt(i);
    return;
  }
  p['sauf'] = [...((p['sauf'] as List?) ?? const []), jour];
}

/// Déplace un prévu d'un jour à un autre. Pour une répétition : seul ce jour-là bouge.
void deplacer(List<Map<String, dynamic>> A, String id, String de, String vers) {
  final p = A.where((x) => x['id'] == id).firstOrNull;
  if (p == null || de == vers) return;
  p.remove('plan'); // déplacée à la main : le plan ne la repose plus
  if (p['hebdo'] != true) {
    p['d'] = vers;
    return;
  }
  p['sauf'] = [...((p['sauf'] as List?) ?? const []), de];
  final reste = {...p}
    ..remove('sauf')
    ..remove('hebdo')
    ..remove('id');
  programmer(A, {...reste, 'd': vers});
}

/// Change ce qu'il y a à faire pour un jour (variante) : pour une répétition, ce jour-là seulement.
void remplacerLe(List<Map<String, dynamic>> A, String id, String jour, Map<String, dynamic> quoi, String nom) {
  final p = A.where((x) => x['id'] == id).firstOrNull;
  if (p == null) return;
  if (p['hebdo'] != true) {
    p['quoi'] = quoi;
    p['nom'] = nom;
    return;
  }
  p['sauf'] = [...((p['sauf'] as List?) ?? const []), jour];
  programmer(A, {'d': jour, 'quoi': quoi, 'nom': nom, if (p['rappel'] != null) 'rappel': p['rappel']});
}

/// Le rappel tombe-t-il à cette heure-là ? Un rappel « le jour même » ne part pas si une séance de la même
/// famille est déjà faite ce jour-là.
List<({Prevu p, String d, bool veille})> rappelsDus(Etat e, String auj, int heure) {
  final faits = faitsParJour(e), out = <({Prevu p, String d, bool veille})>[];
  for (final p in [for (final x in e.agenda) Prevu.depuis(x)]) {
    final r = p.rappel;
    if (r == null || r.h != heure) continue;
    final d = r.veille ? decaler(auj, 1) : auj;
    if (!tombeLe(p, d)) continue;
    if (!r.veille && (faits[d] ?? const []).any((f) => f.famille == p.famille)) continue;
    out.add((p: p, d: d, veille: r.veille));
  }
  return out;
}
