/* Soin & mobilité, comme le site (web/lib/data/soin.ts et web/lib/logic/soin.ts) : les zones du corps,
   la routine prête de chaque zone (mobilisation douce, renforcement léger, étirement) et ses exercices,
   la durée d'une routine, la routine lancée (retrouvée dans Mes séances ou ajoutée, groupe Soin) et les
   zones à soigner d'après les gênes déclarées et la douleur du jour. Données dans assets/entrainements.json
   (outils/exporter-entrainements.mjs). Mêmes résultats que le site : test/entrainements_site.json. */
import 'dart:convert';

import 'assistant.dart' show zonesActives;
import 'modele.dart';

/// La routine d'une zone : son nom, ce qu'elle vise et ses exercices dans l'ordre.
class RoutineSoin {
  final String z;
  final String nom;
  final String but;
  final List<ExLibre> ex;
  const RoutineSoin({required this.z, required this.nom, required this.but, required this.ex});

  factory RoutineSoin.depuis(Map<String, dynamic> j) => RoutineSoin(
        z: j['z'] as String,
        nom: j['nom'] as String,
        but: j['but'] as String,
        ex: [for (final e in j['ex'] as List) ExLibre.depuis(Map<String, dynamic>.from(e as Map))],
      );
}

class DonneesSoin {
  /// Les zones dans l'ordre d'affichage : (clé, nom complet).
  final List<({String k, String n})> zones;
  final List<RoutineSoin> routines;
  /// Les exercices de chaque zone, dans l'ordre du catalogue.
  final Map<String, List<String>> exercices;
  /// La zone de soin de chaque gêne du questionnaire (index : épaules, bas du dos, genoux, coudes ou poignets).
  final List<String> deBlessure;
  final String avertissement;
  const DonneesSoin(this.zones, this.routines, this.exercices, this.deBlessure, this.avertissement);

  factory DonneesSoin.depuis(Map<String, dynamic> j) => DonneesSoin(
        [for (final z in j['zones'] as List) (k: (z as List)[0] as String, n: z[1] as String)],
        [for (final r in j['routines'] as List) RoutineSoin.depuis(Map<String, dynamic>.from(r as Map))],
        {for (final e in (j['exercices'] as Map).entries) e.key as String: List<String>.from(e.value as List)},
        List<String>.from(j['deBlessure'] as List),
        j['avertissement'] as String,
      );
}

DonneesSoin? _d;

/// Charge Soin & mobilité depuis assets/entrainements.json (la partie « soin »).
void chargerSoin(Map<String, dynamic> j) => _d = DonneesSoin.depuis(Map<String, dynamic>.from(j['soin'] as Map));

DonneesSoin get donneesSoin => _d ?? (throw StateError('assets/entrainements.json pas encore chargé'));

/// Onglets courts pour les zones (le nom complet est dans la carte de routine), comme le site.
const zonesSoinCourt = {
  'epaules': 'Épaules',
  'hanches': 'Hanches',
  'dos': 'Bas du dos',
  'genoux': 'Genoux',
  'chevilles': 'Chevilles',
  'poignets': 'Poignets',
  'nuque': 'Nuque',
};

RoutineSoin routineDe(String z) => donneesSoin.routines.firstWhere((r) => r.z == z);

/// Le nombre au début d'un texte, comme parseInt du site (« 90 s » → 90, « 2 min » → 2), sinon 0.
int _entier(String s) => int.tryParse(RegExp(r'^\s*[+-]?\d+').stringMatch(s)?.trim() ?? '') ?? 0;

/// Durée d'une routine en minutes : séries × (effort + repos), plus le temps de s'installer.
int minutesRoutine(RoutineSoin r, Map<String, Exercice> cat) {
  var sec = 0;
  for (final e in r.ex) {
    final x = cat[e.id];
    final effort = (x?.ch == 'temps' ? e.r : e.r * 3) * ((x?.cote ?? false) ? 2 : 1);
    final repos = _entier(e.p) * (e.p.contains('min') ? 60 : 1);
    sec += e.s * (effort + repos) + 20;
  }
  final m = (sec / 60).round();
  return m < 5 ? 5 : m;
}

/// La routine d'une zone dans Mes séances (groupe Soin) : retrouvée si elle y est déjà, sinon ajoutée.
/// Renvoie le document (copié s'il change) et l'index de la séance.
({Map<String, dynamic> doc, int i}) lancerRoutine(Map<String, dynamic> brut, String z) {
  final l = brut['SEANCES'] is List ? brut['SEANCES'] as List : const [];
  for (var i = 0; i < l.length; i++) {
    if (l[i] is Map && (l[i] as Map)['soin'] == z) return (doc: brut, i: i);
  }
  final doc = jsonDecode(jsonEncode(brut)) as Map<String, dynamic>;
  final r = routineDe(z);
  final seances = [...(doc['SEANCES'] is List ? doc['SEANCES'] as List : const []),
    {'nom': r.nom, 'ex': [for (final e in r.ex) {'id': e.id, 's': e.s, 'r': e.r, 'p': e.p}], 'soin': z}];
  doc['SEANCES'] = seances;
  return (doc: doc, i: seances.length - 1);
}

/// Zones de soin à proposer : gênes déclarées et douleur du jour (`auj`, AAAA-MM-JJ).
List<String> zonesASoigner(Map<String, dynamic> a, String auj) {
  final b = donneesSoin.deBlessure;
  final z = <String>[];
  for (final i in zonesActives(a, auj)) {
    if (i >= 0 && i < b.length && !z.contains(b[i])) z.add(b[i]);
  }
  return z;
}

/// Une zone de l'échauffement Soin : sa clé, le nom de sa routine et les exercices proposés.
typedef ZoneEchauffement = ({String z, String nom, List<String> ex});

/// Échauffement Soin d'une séance (EchauffementSoin du site) : pour chaque zone à soigner, sa routine et
/// ses trois premiers exercices, à faire en option avant de charger. Vide sans zone sensible, ou tant que
/// assets/entrainements.json n'est pas chargé (l'échauffement Soin n'est qu'une option de la séance).
List<ZoneEchauffement> echauffementSoin(Map<String, dynamic> a, String auj) => _d == null
    ? const []
    : [
      for (final z in zonesASoigner(a, auj))
        (z: z, nom: routineDe(z).nom, ex: [for (final e in routineDe(z).ex.take(3)) e.id]),
    ];
