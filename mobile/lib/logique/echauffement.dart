/* Échauffement construit à partir des exercices de la séance, comme le site (web/lib/logic/echauffement.ts) :
   mise en route, mobilité des zones travaillées, activation des mouvements principaux, puis séries
   d'approche sur le premier exercice chargé. L'effort se dit en clair, sans nombre de répétitions.
   Mêmes cas de test que le site. Logique pure. */
import 'modele.dart';
import 'roles.dart' show estSoin;

/// Une étape : nom, durée, exercice qui l'illustre (ou null), consigne.
typedef Etape = ({String nom, String duree, String? ex, String texte});

const _famille = {
  'ph': 'pousse', 'pv': 'pousse', 'ep': 'pousse', 'ec': 'pousse',
  'tv': 'tire', 'th': 'tire', 're': 'tire', 'fc': 'tire', 'tra': 'tire', 'avb': 'tire',
  'eg': 'cuisses', 'add': 'cuisses', 'mol': 'cuisses',
  'fh': 'hanches', 'lo': 'hanches',
  'ae': 'tronc', 'ft': 'tronc',
};

const _facile = 'Effort facile : arrête-toi bien avant que ça devienne dur.';
const _tresFacile = 'Effort très facile : tu pourrais en faire deux fois plus.';

const _mobilite = <String, (Etape, int)>{
  'pousse': ((nom: 'Étirement du chat', duree: '1 min', ex: 'tho', texte: 'À quatre pattes, arrondis puis creuse lentement le dos en respirant. Ça libère le haut du dos avant les poussées.'), 1),
  'tire': ((nom: 'Cercles de bras', duree: '1 min', ex: 'cbras', texte: "Petits cercles puis de plus en plus grands, vers l'avant puis vers l'arrière."), 1),
  'cuisses': ((nom: 'Fléchisseurs de hanche', duree: '30 s par côté', ex: 'hip', texte: 'Un genou au sol, avance doucement le bassin sans cambrer. Une hanche ouverte laisse le squat descendre.'), 1),
  'hanches': ((nom: 'Cercles de hanche', duree: '1 min', ex: 'chq', texte: 'À quatre pattes, de grands cercles lents avec chaque genou.'), 1),
  'tronc': ((nom: 'Étirement du chat', duree: '1 min', ex: 'tho', texte: 'À quatre pattes, arrondis puis creuse lentement le dos en respirant.'), 1),
};

(Etape, int) _activation(String f, bool pv) => switch (f) {
      'pousse' => pv
          ? ((nom: 'Développé très léger', duree: '2 × 30 s', ex: null, texte: 'Barre à vide, haltères très légers ou simplement les bras, au-dessus de la tête. $_tresFacile'), 2)
          : ((nom: "Pompes d'activation", duree: '2 × 30 s', ex: 'pompi', texte: "Mains sur un banc, ou au sol si c'est facile pour toi, en descendant lentement. $_facile"), 2),
      'tire' => ((nom: 'Face pull léger', duree: '2 × 30 s', ex: 'fp', texte: 'Poulie ou élastique très léger, coudes hauts, omoplates serrées. $_tresFacile'), 2),
      'cuisses' => ((nom: "Squats d'activation", duree: '2 × 30 s', ex: 'sqpc', texte: 'Au poids du corps, à une profondeur confortable ; tiens-toi à un support si besoin. $_facile'), 2),
      'hanches' => ((nom: 'Pont fessier', duree: '2 × 30 s', ex: 'pont', texte: 'Au sol, monte les hanches et serre les fessiers une seconde en haut. $_facile'), 2),
      _ => ((nom: 'Dead bug', duree: '1 min', ex: 'dbug', texte: 'Bas du dos collé au sol, allonge lentement le bras et la jambe opposés. $_facile'), 1),
    };

/// Étapes et durée totale (en minutes) de l'échauffement d'une séance.
({int min, List<Etape> l}) echauffementDe(List<String> ids, Map<String, Exercice> cat) {
  final muscu = ids.where((id) => cat[id] != null && !estSoin(cat[id]) && _famille[cat[id]!.pat] != null).toList();
  final pas = <(Etape, int)>[];
  ({int min, List<Etape> l}) fin() => (min: pas.fold(0, (s, p) => s + p.$2), l: [for (final p in pas) p.$1]);
  if (muscu.isEmpty) {
    pas.add(((nom: 'Mise en route', duree: '3 min', ex: null, texte: 'Marche, vélo ou mouvements amples des bras et des jambes. Effort très facile : juste de quoi te réchauffer.'), 3));
    return fin();
  }
  pas.add(((nom: 'Mise en route', duree: '5 min', ex: null, texte: 'Rameur, vélo, corde à sauter ou marche rapide. Effort facile : tu peux parler sans être essoufflé, et tu commences à avoir chaud.'), 5));
  /* les deux familles de mouvements les plus présentes, à égalité dans l'ordre de la séance */
  final n = <String, int>{};
  for (final id in muscu) {
    final f = _famille[cat[id]!.pat]!;
    n[f] = (n[f] ?? 0) + 1;
  }
  final ordre = n.keys.toList();
  final principales = ([...ordre]..sort((a, b) => n[b]! != n[a]! ? n[b]! - n[a]! : ordre.indexOf(a) - ordre.indexOf(b))).take(2).toList();
  final vus = <String?>{};
  for (final f in principales) {
    final p = _mobilite[f]!;
    if (vus.add(p.$1.ex)) pas.add(p);
  }
  final pv = muscu.any((id) => cat[id]!.pat == 'pv') && !muscu.any((id) => cat[id]!.pat == 'ph');
  for (final f in principales) {
    pas.add(_activation(f, pv));
  }
  /* séries d'approche : sur le premier exercice chargé, sinon une série facile du premier exercice */
  final charge = muscu.where((id) => cat[id]!.ch == 'kg' || cat[id]!.ch == 'lest').firstOrNull;
  if (charge != null) {
    pas.add(((nom: "Séries d'approche", duree: '3 min', ex: charge, texte: 'Sur « ${cat[charge]!.n} » : 2 ou 3 séries de plus en plus lourdes avant ta première vraie série. Toutes restent faciles : peu de répétitions, aucune fatigue.'), 3));
  } else {
    pas.add(((nom: "Série d'approche", duree: '1 min', ex: muscu[0], texte: 'Une série courte de « ${cat[muscu[0]]!.n} », dans une version plus facile si besoin. $_tresFacile'), 1));
  }
  return fin();
}
