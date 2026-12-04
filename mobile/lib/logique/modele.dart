/* Les données du compte, telles que le site les range dans Supabase (table « etats », colonne
   « etat », un seul document JSON par compte). Reprise de web/lib/logic/types.ts et historique.ts :
   on ne lit ici que ce dont le mode Suivi a besoin. Pour écrire, l'appli part toujours du document
   brut (voir enregistrer.dart) : les champs qu'elle ne connaît pas restent tels quels. */
import 'combinee.dart' show BlocCardio;

num _n(Object? x) => x is num ? x : 0;

String _jour(int ts) {
  final d = DateTime.fromMillisecondsSinceEpoch(ts);
  String z(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${z(d.month)}-${z(d.day)}';
}

/// Un exercice d'une séance : identifiant du catalogue, séries, répétitions, repos.
class ExLibre {
  final String id;
  final int s;
  final int r;
  final String p;
  const ExLibre({required this.id, this.s = 0, this.r = 0, this.p = ''});

  factory ExLibre.depuis(Map<String, dynamic> j) => ExLibre(
        id: j['id'] as String? ?? '',
        s: (j['s'] as num?)?.toInt() ?? 0,
        r: (j['r'] as num?)?.toInt() ?? 0,
        p: j['p']?.toString() ?? '',
      );
}

/// Une séance de « Mes séances ».
class SeanceLibre {
  final String nom;
  final List<ExLibre> ex;
  final String? soin;
  final String? street;
  final bool auto;
  final num? obj;
  /// Les muscles choisis quand Oxa l'a construite (gen.m) et les avis d'Oxa refusés (avisIgnores).
  final List<String>? genM;
  final List<String> avisIgnores;
  /// Les blocs cardio d'une séance combinée, placés entre les exercices (lib/logique/combinee.dart).
  final List<BlocCardio> blocs;
  /// Le code de partage déjà créé pour cette séance (comme le site : on le réutilise).
  final String? code;
  const SeanceLibre({required this.nom, this.ex = const [], this.soin, this.street, this.auto = false, this.obj, this.genM, this.avisIgnores = const [],
      this.blocs = const [], this.code});

  /// Ce qui identifie la séance : son nom et ses exercices. Sert à vérifier, au moment
  /// d'enregistrer, que la séance n'a pas été modifiée ou déplacée sur le site entre-temps.
  String get signature => '$nom|${ex.map((e) => e.id).join(',')}';

  factory SeanceLibre.depuis(Map<String, dynamic> j) => SeanceLibre(
        nom: j['nom']?.toString() ?? '',
        ex: ((j['ex'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => ExLibre.depuis(Map<String, dynamic>.from(e)))
            .toList(),
        soin: j['soin'] as String?,
        street: j['street'] as String?,
        auto: j['auto'] == true,
        obj: (j['obj'] as num?) ?? ((j['gen'] as Map?)?['obj'] as num?),
        genM: (j['gen'] as Map?)?['m'] is List ? [for (final k in (j['gen'] as Map)['m'] as List) if (k is String) k] : null,
        avisIgnores: [for (final k in (j['avisIgnores'] as List?) ?? const []) if (k is String) k],
        blocs: [for (final b in (j['blocs'] as List?) ?? const []) ?BlocCardio.depuis(b)],
        code: j['code'] is String ? j['code'] as String : null,
      );
}

/// Une série : charge (kg), répétitions (poids du corps), secondes ou mètres dans `v`.
class Serie {
  num v;
  num reps;
  bool? ok;
  num? lest;
  Serie({required this.v, required this.reps, this.ok, this.lest});

  factory Serie.depuis(Map<String, dynamic> j) =>
      Serie(v: _n(j['v']), reps: _n(j['reps']), ok: j['ok'] as bool?, lest: j['lest'] is num ? j['lest'] as num : null);

  Map<String, dynamic> versJson() => {'v': v, 'reps': reps, if (ok != null) 'ok': ok, if (lest != null) 'lest': lest};
}

/// Le journal d'un exercice (une entrée de LOG).
class Journal {
  bool done;
  num? v;
  num? reps;
  int? nb;
  int? feel;
  String ex;
  int ts;
  String? why;
  List<Serie> series;
  bool lest;
  Journal({
    required this.ex,
    required this.series,
    this.done = false,
    this.v,
    this.reps,
    this.nb,
    this.feel,
    this.ts = 0,
    this.why,
    this.lest = false,
  });

  factory Journal.depuis(Map<String, dynamic> j) => Journal(
        ex: j['ex']?.toString() ?? '',
        done: j['done'] == true,
        v: j['v'] as num?,
        reps: j['reps'] as num?,
        nb: (j['nb'] as num?)?.toInt(),
        feel: (j['feel'] as num?)?.toInt(),
        ts: (j['ts'] as num?)?.toInt() ?? 0,
        why: j['why'] as String?,
        lest: j['lest'] == true,
        series: ((j['series'] as List?) ?? const [])
            .whereType<Map>()
            .map((s) => Serie.depuis(Map<String, dynamic>.from(s)))
            .toList(),
      );

  Map<String, dynamic> versJson() => {
        'done': done,
        if (v != null) 'v': v,
        if (reps != null) 'reps': reps,
        if (nb != null) 'nb': nb,
        'feel': feel,
        'ex': ex,
        'ts': ts,
        if (why != null) 'why': why,
        'series': series.map((s) => s.versJson()).toList(),
        if (lest) 'lest': true,
      };
}

/// Le détail d'un exercice dans une ligne d'historique : séries validées [valeur, répétitions, lest].
class DetailEx {
  final String id;
  final List<List<num>> s;
  final int? f;
  const DetailEx(this.id, this.s, [this.f]);
}

/// Une ligne de l'historique : une séance faite, un jour.
/// `ex` : par exercice, [1RM estimé, volume, meilleure charge, répétitions à cette charge, séries].
class LigneHist {
  final String d;
  final String s;
  final String nom;
  final int? ts;
  final num ser;
  /// Tonnage de la séance (charge × répétitions), pour les défis.
  final num vol;
  /// Durée de la séance en minutes, si elle a été chronométrée.
  final num? min;
  final Map<String, List<num>> ex;
  final List<DetailEx> det;
  const LigneHist({required this.d, required this.s, this.nom = '', this.ts, this.ser = 0, this.vol = 0, this.min, this.ex = const {}, this.det = const []});

  factory LigneHist.depuis(Map<String, dynamic> j) => LigneHist(
        d: j['d']?.toString() ?? '',
        s: j['s']?.toString() ?? '',
        nom: j['nom']?.toString() ?? '',
        ts: (j['ts'] as num?)?.toInt(),
        ser: _n(j['ser']),
        vol: _n(j['vol']),
        min: j['min'] is num ? j['min'] as num : null,
        ex: {
          for (final e in ((j['ex'] as Map?) ?? const {}).entries)
            if (e.value is List) e.key.toString(): (e.value as List).map(_n).toList(),
        },
        det: [
          for (final x in ((j['det'] as List?) ?? const []).whereType<Map>())
            DetailEx(
              x['id']?.toString() ?? '',
              [for (final s in ((x['s'] as List?) ?? const []).whereType<List>()) s.map(_n).toList()],
              (x['f'] as num?)?.toInt(),
            ),
        ],
      );
}

List<Map<String, dynamic>> _cartes(Object? l) =>
    [for (final x in (l is List ? l : const []).whereType<Map>()) Map<String, dynamic>.from(x)];

/// L'état du compte, réduit à ce que lit l'appli.
class Etat {
  final Map<String, dynamic> a;
  /// null : une case vide ou illisible dans la liste du compte (les index restent ceux du site).
  final List<SeanceLibre?> seances;
  final List<LigneHist> hist;
  final Map<String, Journal> log;
  /// Un cycle du mode Guidé existe (FINI ou PLAN du site).
  final bool cycle;
  /// Les jours des séances de cardio seules et des sorties de course (CARDIO sans « ref », SORTIES) :
  /// elles comptent dans les séances de la semaine, comme sur le site.
  final List<String> joursCardio;
  /// Lus tels quels pour l'accueil (anneaux de la semaine, récupération) : CARDIO, SORTIES,
  /// ACTIVITES (foot, padel…) et AGENDA (séances programmées sur le site).
  final List<Map<String, dynamic>> cardio, sorties, activites, agenda;
  /// Les séances cardio enregistrées (SEANCES_CARDIO), lues telles quelles (lib/logique/cardio.dart).
  final List<Map<String, dynamic>> seancesCardio;
  /// La préparation Oxa Run en cours (COURSE), lue telle quelle (lib/logique/course.dart).
  final Map<String, dynamic>? course;
  const Etat({
    this.course,
    this.seancesCardio = const [],
    this.a = const {},
    this.seances = const [],
    this.hist = const [],
    this.log = const {},
    this.cycle = false,
    this.joursCardio = const [],
    this.cardio = const [],
    this.sorties = const [],
    this.activites = const [],
    this.agenda = const [],
  });

  factory Etat.depuis(Map<String, dynamic>? j) {
    if (j == null) return const Etat();
    return Etat(
      cycle: j['PLAN'] != null || j['FINI'] == true,
      a: Map<String, dynamic>.from((j['A'] as Map?) ?? const {}),
      seances: ((j['SEANCES'] as List?) ?? const [])
          .map<SeanceLibre?>((s) => s is Map ? SeanceLibre.depuis(Map<String, dynamic>.from(s)) : null)
          .toList(),
      hist: ((j['HIST'] as List?) ?? const [])
          .whereType<Map>()
          .map((l) => LigneHist.depuis(Map<String, dynamic>.from(l)))
          .toList(),
      log: {
        for (final e in ((j['LOG'] as Map?) ?? const {}).entries)
          if (e.value is Map) e.key.toString(): Journal.depuis(Map<String, dynamic>.from(e.value as Map)),
      },
      joursCardio: [
        for (final c in ((j['CARDIO'] as List?) ?? const []).whereType<Map>())
          if (c['ts'] is num && c['ref'] == null) _jour((c['ts'] as num).toInt()),
        for (final x in ((j['SORTIES'] as List?) ?? const []).whereType<Map>())
          if (x['d'] is String) x['d'] as String,
      ],
      cardio: _cartes(j['CARDIO']),
      sorties: _cartes(j['SORTIES']),
      activites: _cartes(j['ACTIVITES']),
      agenda: _cartes(j['AGENDA']),
      seancesCardio: _cartes(j['SEANCES_CARDIO']),
      course: j['COURSE'] is Map ? Map<String, dynamic>.from(j['COURSE'] as Map) : null,
    );
  }
}

/// Une entrée du catalogue des exercices (assets/exercices.json).
/// ch : kg, lest, aucune (poids du corps), temps, dist. eq : 0 machine · 1 barre · 2 haltères · 3 corps.
class Exercice {
  final String n;
  final String m; // muscles, texte libre
  final String ch;
  final String pat;
  final String? pat2;
  final int eq;
  final num d;
  /// Exercice de Soin & mobilité (le champ soin du site).
  final bool soin;
  /// Matériel, comme le site : accessoire exigé (kb, el, trx), accessoire qui remplace le matériel
  /// (ou), barre de traction (bt), poste de « Ma salle » (POSTE_DE de web/lib/data/salle.ts).
  final String? acc;
  final String? ou;
  final bool bt;
  final String? poste;
  /// Jamais dans une séance construite par Oxa (horsIA du site) ; côté par côté (cote).
  final bool horsIA;
  final bool cote;
  const Exercice(this.n, this.ch,
      {this.m = '', this.pat = '', this.pat2, this.eq = 0, this.d = 0, this.soin = false, this.acc, this.ou, this.bt = false, this.poste,
      this.horsIA = false, this.cote = false});

  factory Exercice.depuis(Map<String, dynamic> j) => Exercice(
        j['n'] as String? ?? '',
        j['ch'] as String? ?? 'kg',
        m: j['m'] as String? ?? '',
        pat: j['pat'] as String? ?? '',
        pat2: j['pat2'] as String?,
        eq: (j['eq'] as num?)?.toInt() ?? 0,
        d: _n(j['d']),
        soin: j['soin'] != null && j['soin'] != false && j['soin'] != 0,
        acc: j['acc'] as String?,
        ou: j['ou'] as String?,
        bt: j['bt'] != null && j['bt'] != false && j['bt'] != 0,
        poste: j['poste'] as String?,
        horsIA: j['horsIA'] != null && j['horsIA'] != false && j['horsIA'] != 0,
        cote: j['cote'] != null && j['cote'] != false && j['cote'] != 0,
      );
}
