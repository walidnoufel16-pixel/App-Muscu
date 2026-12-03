/* Les badges, en lecture seule dans Progrès. Reprise de la partie badges de web/lib/logic/motivation.ts (stats,
   BADGES, obtenu, nouveaux) avec ses cas de test (web/tests/motivation.test.ts). Tout se calcule depuis
   l'historique ; la date d'obtention est celle que le site a notée (A.badges), l'appli n'écrit rien. Logique pure. */
import 'defis.dart' show avecSorties;
import 'mode.dart';
import 'modele.dart';
import 'progres.dart' show objectifHebdo, records, serieSemaines;

class Stats {
  final int seances, muscu, cardio, combinees, records, tabata, norvegien, serie, defis, sorties, courses;
  final num heuresCardio, km;
  final Map<String, num> max;
  final bool poidsCorps;
  const Stats({
    this.seances = 0,
    this.muscu = 0,
    this.cardio = 0,
    this.combinees = 0,
    this.records = 0,
    this.heuresCardio = 0,
    this.tabata = 0,
    this.norvegien = 0,
    this.serie = 0,
    this.max = const {},
    this.poidsCorps = false,
    this.defis = 0,
    this.km = 0,
    this.sorties = 0,
    this.courses = 0,
  });
}

Stats stats(Etat e, String auj, Map<String, Exercice> cat) {
  final h = e.hist, c = avecSorties(e);
  final max = <String, num>{};
  for (final l in h) {
    for (final x in l.ex.entries) {
      if (cat[x.key]?.ch == 'kg' && x.value.length > 2 && x.value[2] > (max[x.key] ?? 0)) max[x.key] = x.value[2];
    }
  }
  final pesees = e.a['poids'];
  num? poids;
  if (pesees is List && pesees.isNotEmpty && pesees.last is List && (pesees.last as List).length > 1 && (pesees.last as List)[1] is num) {
    poids = (pesees.last as List)[1] as num;
  }
  final profil = e.a['profil'];
  poids ??= profil is Map && profil['Poids'] is num ? profil['Poids'] as num : null;
  final seul = c.where((x) => !x.ref).length;
  final combinees = {
    for (final x in e.cardio)
      if (x['ref'] != null && x['ts'] is num) '${jourDe(DateTime.fromMillisecondsSinceEpoch((x['ts'] as num).toInt()))}${'${x['ref']}'.split('|').first}',
  };
  final defisOk = e.a['defisOk'];
  return Stats(
    seances: h.length + seul,
    muscu: h.length,
    cardio: seul,
    combinees: combinees.length,
    records: records(h, cat).length,
    heuresCardio: c.fold<num>(0, (n, x) => n + x.min) / 60,
    tabata: c.where((x) => x.f == 'tabata').length,
    norvegien: c.where((x) => x.f == 'norvegien').length,
    serie: serieSemaines(h, e.joursCardio, objectifHebdo(e.a), auj).record,
    max: max,
    poidsCorps: poids != null && poids > 0 && max.values.any((v) => v >= poids!),
    defis: defisOk is Map ? defisOk.length : 0,
    km: e.sorties.fold<num>(0, (n, s) => n + ((s['km'] as num?) ?? 0)),
    sorties: e.sorties.length,
    courses: e.sorties.where((s) => s['course'] == true).length,
  );
}

/// Familles et icônes des badges (étoile, flamme, haltère, cœur, course).
class Badge {
  final String id, nom, texte, icone, famille;
  final num cible;
  final num Function(Stats s) valeur;
  const Badge(this.famille, this.icone, this.id, this.nom, this.texte, this.cible, this.valeur);
}

Badge _premiere(String id, String nom, String texte, num cible, num Function(Stats) v) => Badge('Premières fois', 'etoile', id, nom, texte, cible, v);
Badge _regul(String id, String nom, String texte, num cible, num Function(Stats) v) => Badge('Régularité', 'flamme', id, nom, texte, cible, v);
Badge _force(String id, String nom, String texte, num cible, num Function(Stats) v) => Badge('Force', 'haltere', id, nom, texte, cible, v);
Badge _cardio(String id, String nom, String texte, num cible, num Function(Stats) v) => Badge('Cardio', 'coeur', id, nom, texte, cible, v);
Badge _course(String id, String nom, String texte, num cible, num Function(Stats) v) => Badge('Course à pied', 'course', id, nom, texte, cible, v);

final badges = <Badge>[
  _premiere('s1', 'Premier pas', 'Ta première séance', 1, (s) => s.seances),
  _premiere('c1', 'Souffle', 'Ta première séance cardio', 1, (s) => s.cardio),
  _premiere('m1', 'Deux en un', 'Ta première séance combinée', 1, (s) => s.combinees),
  _premiere('r1', 'Premier record', 'Battre un record pour la première fois', 1, (s) => s.records),
  _premiere('d1', 'Défi relevé', "Atteindre l'objectif d'un défi entre amis", 1, (s) => s.defis),
  _regul('s10', 'Lancé', '10 séances', 10, (s) => s.seances),
  _regul('s50', 'Habitué', '50 séances', 50, (s) => s.seances),
  _regul('s100', 'Pilier', '100 séances', 100, (s) => s.seances),
  _regul('w4', 'Un mois plein', "4 semaines réussies d'affilée", 4, (s) => s.serie),
  _regul('w12', 'Trimestre', "12 semaines réussies d'affilée", 12, (s) => s.serie),
  _regul('w26', 'Six mois', "26 semaines réussies d'affilée", 26, (s) => s.serie),
  _force('r10', 'Collectionneur', '10 records battus', 10, (s) => s.records),
  _force('r50', 'Insatiable', '50 records battus', 50, (s) => s.records),
  _force('dc100', 'Club des 100 · couché', '100 kg au développé couché', 100, (s) => s.max['dc'] ?? 0),
  _force('sq100', 'Club des 100 · squat', '100 kg au squat', 100, (s) => s.max['sq'] ?? 0),
  _force('sdt140', 'Soulevé lourd', '140 kg au soulevé de terre', 140, (s) => s.max['sdt'] ?? 0),
  _force('pdc', 'Ton propre poids', 'Soulever ton poids du corps sur un exercice', 1, (s) => s.poidsCorps ? 1 : 0),
  _cardio('h10', 'Endurant', '10 heures de cardio', 10, (s) => s.heuresCardio),
  _cardio('h50', 'Moteur', '50 heures de cardio', 50, (s) => s.heuresCardio),
  _cardio('tab10', 'Tabata ×10', '10 séances de Tabata', 10, (s) => s.tabata),
  _cardio('nor1', 'Norvégien', 'Un 4×4 norvégien bouclé', 1, (s) => s.norvegien),
  _cardio('c25', 'Cardio régulier', '25 séances de cardio', 25, (s) => s.cardio),
  _course('run1', 'Premiers kilomètres', 'Ta première sortie de course notée', 1, (s) => s.sorties),
  _course('km100', '100 km', '100 km courus au total', 100, (s) => s.km),
  _course('km500', '500 km', '500 km courus au total', 500, (s) => s.km),
  _course('jourj', 'Jour J', 'Ta course préparée avec Oxa, bouclée', 1, (s) => s.courses),
];

bool obtenu(Badge b, Stats s) => b.valeur(s) >= b.cible;

/// Badges nouvellement obtenus par rapport à ceux déjà notés.
List<Badge> nouveaux(Stats s, Map<String, dynamic> notes) => badges.where((b) => obtenu(b, s) && notes[b.id] == null).toList();

/// Les badges, obtenus d'abord (dans l'ordre de la liste).
List<Badge> badgesTries(Stats s) => [...badges.where((b) => obtenu(b, s)), ...badges.where((b) => !obtenu(b, s))];
