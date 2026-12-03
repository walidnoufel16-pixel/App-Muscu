/* La séance construite par Oxa à partir des muscles choisis, comme le site : construireCases, prescrire,
   dureeEstimee, hasardDe, chargeLombaires de web/lib/logic/assistant.ts, seancePour de generer-seance.ts
   et les zones à ménager de forme.ts (zonesActives, zonesDe). Tout se calcule ici, sans IA. Le même
   hasard que le site (hasardDe) : la même clé (jour, muscles, durée, objectif, matériel) donne la même
   séance sur le site et dans l'appli. Mêmes cas de test que le site. Logique pure.

   Comme un coach l'écrit (NSCA, Essentials, chap. 17 ; ACSM 2009) : chaque muscle se travaille par
   fonctions, dans l'ordre. Case 1 : le mouvement principal (polyarticulaire), case 2 : l'autre
   fonction ou un second polyarticulaire, case 3 : l'isolation. Le niveau dit combien de cases on
   remplit ; la durée choisie dit jusqu'où (séries, repos, mise en place, échauffement). Jamais dans
   une séance générée : la pliométrie, les mouvements balistiques, les exercices de soin, les
   élévations frontales. */
import 'charge.dart' show secondesDe;
import 'materiel.dart' show exoFiltre, selDeclare;
import 'modele.dart';
import 'profil_sportif.dart' show groupesDe, prioDe;
import 'progres.dart' show nomMuscle;
import 'recuperation.dart' show effortsEndurance, etatGroupes;
import 'roles.dart';

/// Un exercice d'une séance construite : séries, répétitions (ou secondes), repos, rôle (b, c, i, g),
/// muscle de sa case (k, pas enregistré) et `sup` : enchaîné sans repos avec le suivant (superset).
class ExGen {
  String id;
  int s;
  int r;
  String p;
  String? ro;
  String k;
  bool sup;
  ExGen(this.id, this.s, this.r, this.p, {this.ro, this.k = '', this.sup = false});

  /// Ce qui s'enregistre dans la séance du compte, comme le site (sans la case).
  Map<String, dynamic> versJson() => {'id': id, 's': s, 'r': r, 'p': p, if (ro != null) 'ro': ro, if (sup) 'sup': 1};

  ExGen copie() => ExGen(id, s, r, p, ro: ro, k: k, sup: sup);
  @override
  String toString() => '$id $s×$r ($p) $ro';
}

/// Les muscles de l'assistant (MUSC du site) : clé, mouvements, taille (grand muscle à partir de 0,8).
const musc = [
  (k: 'pec', pats: ['ph'], g: 1.0),
  (k: 'dos', pats: ['tv', 'th'], g: 1.0),
  (k: 'epa', pats: ['pv', 'ep', 're'], g: 0.8),
  (k: 'bic', pats: ['fc'], g: 0.5),
  (k: 'tri', pats: ['ec'], g: 0.5),
  (k: 'qua', pats: ['eg'], g: 1.0),
  (k: 'isc', pats: ['fh'], g: 1.0),
  (k: 'mol', pats: ['mol'], g: 0.4),
  (k: 'abd', pats: ['ae', 'ft'], g: 0.5),
  (k: 'tra', pats: ['tra'], g: 0.4),
  (k: 'avb', pats: ['avb'], g: 0.4),
  (k: 'add', pats: ['add'], g: 0.4),
  (k: 'lom', pats: ['lo'], g: 0.4),
];

/* ---------------- hasard reproductible (hasardDe du site, en entiers 32 bits) ---------------- */
int _s32(int x) => x.toSigned(32);
int _u32(int x) => x & 0xFFFFFFFF;
int _imul(int a, int b) => _s32(_s32(a) * _s32(b));

/// Un hasard reproductible : la même clé donne la même suite, ici comme sur le site.
double Function() hasardDe(String cle) {
  var h = _s32(2166136261);
  for (final c in cle.codeUnits) {
    h = _imul(h ^ c, 16777619);
  }
  return () {
    h = _s32(h + 0x6d2b79f5);
    var t = _imul(h ^ (_u32(h) >> 15), 1 | h);
    t = _s32(t ^ _s32(t + _imul(t ^ (_u32(t) >> 7), 61 | t)));
    return _u32(t ^ (_u32(t) >> 14)) / 4294967296;
  };
}

T _tirer<T>(List<T> l, double Function() rnd) => l[(rnd() * l.length).floor()];

/// Un tri stable (comme Array.prototype.sort) : à égalité, l'ordre d'origine reste.
List<T> triStable<T>(List<T> l, int Function(T a, T b) cmp) {
  final i = [for (var k = 0; k < l.length; k++) k];
  i.sort((a, b) {
    final c = cmp(l[a], l[b]);
    return c != 0 ? c : a - b;
  });
  return [for (final k in i) l[k]];
}

/* ---------------- les cases par muscle ---------------- */
const _cases = {
  'qua': [
    ['sq', 'sqf', 'pr', 'hack', 'smith', 'gob', 'sqh', 'kbfs', 'sqpc', 'elsq'],
    ['fe', 'fb', 'bul', 'ferh', 'bulsm', 'mont', 'montb', 'fepc'],
    ['lext', 'lext1'],
  ],
  'isc': [
    ['rm', 'rmh', 'ht', 'trap', 'sdt', 'gm', 'sdts', 'kbsdt1', 'pth', 'elgm', 'pont'],
    ['lc', 'lcas', 'lcd', 'nord'],
    ['ht', 'pont', 'pont1', 'kick', 'kickpc', 'pth', 'elpt'],
  ],
  'pec': [
    ['dc', 'dh', 'chpm', 'dcsm', 'dhn', 'kbfp', 'pomp', 'pompl', 'eldc', 'dip'],
    ['dci', 'dhi', 'dcism', 'chpi', 'pompe'],
    ['ecart', 'pecdk', 'ecah', 'ecai', 'ecab', 'ecpb', 'ecpi', 'elec'],
  ],
  'dos': [
    ['tp', 'tr', 'trs', 'tpn', 'tpsu', 'tp1', 'eltr'],
    ['rw', 'rh', 'tps', 'rw2', 'rwapp', 'rwm', 'tbarp', 'seal', 'tps1', 'landr', 'rwsu', 'rwhm', 'tbar', 'kbrw', 'kbrw2', 'ra'],
    ['tbt', 'tbtc', 'pull'],
  ],
  'epa': [
    ['dmh', 'dm', 'dmm', 'arn', 'dmsm', 'dmhd', 'kbdm', 'kbdma', 'eldm'],
    ['el', 'elp', 'eli', 'elel'],
    ['ois', 'rmf', 'oisp', 'oisc', 'oisi', 'eloi'],
  ],
  'bic': [
    ['curlh', 'cu', 'curlb', 'curlez', 'curlp', 'pup', 'pupp', 'pupm', 'spid', 'drag', 'curlc'],
    ['mart', 'martc', 'martx', 'zott'],
  ],
  'tri': [
    ['dcs', 'dipt', 'bfront', 'skull', 'dipm', 'bfronth', 'pompt', 'bdips'],
    ['tri', 'tricor', 'nuq', 'extnh', 'extdb', 'trim', 'kickt', 'trinv', 'elskull'],
  ],
  'mol': [
    ['mol', 'molh', 'molp', 'mol1', 'elmol'],
    ['molA', 'molah', 'molab'],
  ],
  'abd': [
    ['gai', 'pal', 'roue', 'dbug', 'plat'],
    ['crp', 'crm', 'rj', 'crinv', 'crinvp', 'buch', 'rjb', 'rgen', 'cr', 'crd', 'velocr', 'crx'],
  ],
  'lom': [
    ['lom', 'revhyp', 'lomsol', 'sup'],
  ],
};
/* objectif force, régulier ou confirmé : le mouvement principal à la barre, à la presse ou à la machine guidée */
const _force = {
  'qua': ['sq', 'sqf', 'pr', 'hack', 'smith'],
  'isc': ['sdt', 'trap', 'rm', 'ht', 'sdts'],
  'pec': ['dc', 'dcsm', 'chpm', 'dci'],
  'dos': ['tr', 'trs', 'tp', 'tpsu'],
  'epa': ['dm', 'dmm', 'dmsm'],
};
/* exercices au poids du corps exigeants : peu de répétitions */
const _durs = {'pv3', 'dip', 'dipt', 'pompe', 'pompl', 'pompk', 'roue', 'nord', 'rj', 'mol1'};
/* régulier et confirmé : le mouvement principal des jambes se charge vraiment */
const _lourd = {
  'qua': ['sq', 'sqf', 'pr', 'hack', 'smith'],
  'isc': ['rm', 'sdt', 'trap', 'ht'],
};
/* débutant au poids du corps : la variante d'entrée */
const _entree = {
  'pec': ['pompi', 'pomp'],
  'qua': ['splsq', 'fepc', 'sqpc'],
};
const _jamais = {'pp', 'elf', 'elfp', 'mclimb', 'kbtgu', 'kbwm', 'trpush', 'trpull', 'kbsw', 'kbthr', 'abd'};

enum _Role { principal, accessoire, isolation, tronc }

const _ro = {_Role.principal: 'b', _Role.accessoire: 'c', _Role.isolation: 'i', _Role.tronc: 'g'};
/* Répétitions et repos selon l'objectif (muscle, force, s'affiner, forme) et le rôle (NSCA). */
const _reps = {
  _Role.principal: [8, 5, 10, 10],
  _Role.accessoire: [10, 6, 12, 12],
  _Role.isolation: [12, 10, 15, 12],
};
const _repos = {
  _Role.principal: ['2 min 30', '3 min', '90 s', '2 min'],
  _Role.accessoire: ['90 s', '2 min', '75 s', '90 s'],
  _Role.isolation: ['60 s', '90 s', '45 s', '60 s'],
};

bool _debut(int? niveau) => niveau != null && niveau <= 1;
bool _conf(int? niveau) => niveau != null && niveau >= 3;

ExGen _prescrire(String id, _Role role, int obj, int? niveau, Map<String, Exercice> cat, [bool dense = false]) {
  final x = cat[id]!, debut = _debut(niveau), conf = _conf(niveau);
  if (role == _Role.tronc) {
    final r = x.ch == 'temps' ? (obj == 1 ? 30 : 45) : 12;
    return ExGen(id, debut ? 2 : 3, r, '60 s');
  }
  var r = obj >= 0 && obj < 4 ? _reps[role]![obj] : 10;
  var p = obj >= 0 && obj < 4 ? _repos[role]![obj] : '90 s';
  /* débutant (ACSM 2009) : 8 à 12 répétitions et des repos d'une à deux minutes */
  if (debut && role != _Role.isolation) {
    r = r > (obj == 1 ? 8 : 10) ? r : (obj == 1 ? 8 : 10);
    p = role == _Role.principal ? '2 min' : '90 s';
  }
  final s = role == _Role.principal
      ? (debut
          ? 3
          : conf || obj == 1
          ? 4
          : 3)
      : debut
      ? 2
      : 3;
  if (x.ch == 'temps') {
    r = obj == 1 ? 30 : 45;
  } else if (x.ch == 'aucune') {
    r = _durs.contains(id)
        ? (r < 6 ? 6 : r).clamp(0, 8)
        : debut
        ? 10
        : (r > 12 ? r : 12);
  } else if (x.ch == 'lest') {
    r = debut
        ? 5
        : conf && !_durs.contains(id)
        ? r
        : (r < 8 ? r : 8);
  }
  if (dense && role == _Role.isolation) p = '45 s';
  return ExGen(id, s, r, p);
}

/// Charge lourdement le bas du dos (soulevés de terre, good mornings, rowing T-bar, rack pull) : écarté
/// quand les lombaires récupèrent, au profit d'une variante plus douce s'il y en a une.
bool chargeLombaires(String o, Map<String, Exercice> cat) => cat[o]?.pat2 == 'lo' || o == 'rkp' || o == 'sdts';

/// Durée approximative en minutes (multiple de 5) : 40 s d'effort par série (ou la durée demandée),
/// le repos entre les séries, une minute de mise en place par exercice, et 5 minutes d'échauffement.
int dureeEstimee(List<ExGen> ex, Map<String, Exercice> cat) {
  var sec = ex.isEmpty ? 0 : 300;
  for (final e in ex) {
    final x = cat[e.id];
    final t = x?.ch == 'temps'
        ? (e.r == 0 ? 45 : e.r) * (x!.cote ? 2 : 1)
        : x?.cote == true
        ? 60
        : 40;
    sec += e.s * t + (e.s - 1 > 0 ? e.s - 1 : 0) * secondesDe(e.p) + 60;
  }
  final m = (sec / 300 + 0.5).floor() * 5;
  return m > 5 ? m : 5;
}

/* Groupes du Profil (muscles prioritaires) → muscles de l'assistant. */
const _groupeMusc = {
  'Pectoraux': ['pec'],
  'Dos': ['dos'],
  'Épaules': ['epa'],
  'Bras': ['bic', 'tri'],
  'Quadriceps': ['qua'],
  'Fessiers et ischio-jambiers': ['isc'],
  'Abdominaux et lombaires': ['abd', 'lom'],
};
List<String> musclesPrioritaires(List<String> noms) => [for (final n in noms) ...?_groupeMusc[n]];

class _Res {
  final ExGen e;
  final _Role role;
  _Res(this.e, this.role);
}

/// La séance construite pour ces muscles, chaque exercice avec le muscle de sa case (`k`).
/// `sel` : le matériel (selDeclare) ; `eviteZones` : exercices à éviter (zones sensibles, lombaires qui
/// récupèrent), gardés seulement s'il n'y a rien d'autre ; `niveau` : A.regularite ; `prio` : muscles
/// prioritaires (une case de plus) ; `habitudes` : exercices déjà faits, préférés ; `dense` : séance de 30 min.
List<ExGen> construireCases(List<String> muscles, int duree, int obj, List<String> sel, Map<String, Exercice> cat,
    {double Function()? rnd, bool Function(String)? eviteZones, int? niveau, List<String> prio = const [], Set<String> habitudes = const {}, bool dense = false}) {
  final hasard = rnd ?? hasardDe('${DateTime.now().microsecondsSinceEpoch}');
  /* débutant : pas de soulevé de terre ni de good morning à la barre, ni tractions ni dips */
  const dur = ['tr', 'trs', 'dip', 'dipt'];
  bool evite(String x) =>
      (eviteZones?.call(x) ?? false) || (_debut(niveau) && ((cat[x]?.eq == 1 && chargeLombaires(x, cat)) || dur.contains(x)));
  bool genere(String o) {
    final x = cat[o];
    return x != null && !x.horsIA && !x.soin && !_jamais.contains(o) && x.ch != 'dist';
  }

  final g0 = [
    for (final k in muscles)
      for (final m in musc)
        if (m.k == k) m,
  ];
  int max(({String k, List<String> pats, double g}) g) {
    final grand = g.g >= 0.8, tronc = g.k == 'abd' || g.k == 'lom';
    final n = tronc
        ? (_conf(niveau) ? 2 : 1)
        : !grand
        ? (_conf(niveau) ? 2 : 1)
        : _conf(niveau)
        ? 3
        : _debut(niveau)
        ? 1
        : 2;
    final v = n + (prio.contains(g.k) ? 1 : 0), c = (_cases[g.k] ?? const [<String>[]]).length;
    return v < c ? v : c;
  }

  final pris = <String>{};
  final res = <_Res>[];
  List<String> candidats(String k, int c) {
    final ids = _cases[k] != null
        ? (c < _cases[k]!.length ? _cases[k]![c] : const <String>[])
        : [
            for (final e in cat.entries)
              if (musc.any((g) => g.k == k && g.pats.contains(e.value.pat))) e.key,
          ];
    var l = ids.where((x) => genere(x) && exoFiltre(x, sel, cat) && !pris.contains(x)).toList();
    if (c == 0 && obj == 1 && niveau != null && niveau >= 2 && _force[k] != null) {
      final f = l.where((x) => _force[k]!.contains(x)).toList();
      if (f.isNotEmpty) l = f;
    } else if (c == 0 && niveau != null && niveau >= 2 && _lourd[k] != null) {
      final f = l.where((x) => _lourd[k]!.contains(x)).toList();
      if (f.isNotEmpty) l = f;
    }
    if (_debut(niveau)) {
      final facile = l.where((x) => !_durs.contains(x)).toList();
      if (facile.isNotEmpty) l = facile;
      if (c == 0 && _entree[k] != null) {
        final e = l.where((x) => _entree[k]!.contains(x)).toList();
        if (e.isNotEmpty && l.every((x) => cat[x]!.ch == 'aucune')) l = e;
      }
    }
    /* le mouvement principal se fait des deux côtés à la fois quand c'est possible */
    if (c == 0) {
      final b = l.where((x) => !cat[x]!.cote).toList();
      if (b.isNotEmpty) l = b;
    }
    final surs = l.where((x) => !evite(x)).toList();
    return surs.isNotEmpty ? surs : l;
  }

  /* rien dans les cases avec ce matériel : les exercices du muscle, sinon ceux qui le travaillent aussi */
  List<String> secours(String k) {
    final pats = musc.firstWhere((g) => g.k == k).pats;
    bool ok(String x) {
      final e = cat[x]!;
      return exoFiltre(x, sel, cat) && !pris.contains(x) && !e.soin && !_jamais.contains(x) && e.ch != 'dist' && (x != 'pv3' || _conf(niveau));
    }

    final l = [for (final e in cat.entries) if (pats.contains(e.value.pat) && ok(e.key)) e.key];
    final l2 = l.isNotEmpty ? l : [for (final e in cat.entries) if (pats.contains(e.value.pat2 ?? '') && ok(e.key)) e.key];
    final surs = l2.where((x) => !evite(x)).toList();
    final r = surs.isNotEmpty ? surs : l2;
    return _debut(niveau) ? r.where((x) => !_durs.contains(x)).toList() : r;
  }

  /* un exercice déjà fait (une base stable), sinon un qui se charge, sinon un autre */
  String choisir(List<String> l) {
    final connus = l.where(habitudes.contains).toList();
    if (connus.isNotEmpty) return _tirer(connus, hasard);
    final kg = l.where((x) => cat[x]!.ch == 'kg').toList(), c = l.where((x) => cat[x]!.ch != 'aucune').toList();
    return _tirer(
        kg.isNotEmpty
            ? kg
            : c.isNotEmpty
            ? c
            : l,
        hasard);
  }

  bool ajouter(({String k, List<String> pats, double g}) g, int c) {
    final l = c < 0 ? secours(g.k) : candidats(g.k, c);
    if (l.isEmpty) return false;
    final id = choisir(l), tronc = g.k == 'abd' || g.k == 'lom';
    final premier = !res.any((e) => e.e.k == g.k);
    final role = tronc
        ? _Role.tronc
        : premier && estPoly(id, cat)
        ? _Role.principal
        : estPoly(id, cat)
        ? _Role.accessoire
        : _Role.isolation;
    pris.add(id);
    res.add(_Res(_prescrire(id, role, obj, niveau, cat, dense)..k = g.k, role));
    return true;
  }

  bool tient() => dureeEstimee([for (final x in res) x.e], cat) <= duree && res.fold<int>(0, (a, x) => a + x.e.s) <= 24;
  /* à taille égale, le tirage et les jambes passent avant la poussée */
  const pref = ['dos', 'qua', 'isc', 'pec', 'epa'];
  int prefDe(String k) => pref.contains(k) ? pref.indexOf(k) : 9;
  int estPrio(String k) => prio.contains(k) ? 1 : 0;
  final ordre = triStable(g0, (a, b) {
    final p = estPrio(b.k) - estPrio(a.k);
    if (p != 0) return p;
    final t = b.g.compareTo(a.g);
    return t != 0 ? t : prefDe(a.k) - prefDe(b.k);
  });
  /* 1. un exercice par muscle, quoi qu'il arrive */
  for (final g in ordre) {
    var ok = false;
    final n = _cases[g.k]?.length ?? 1;
    for (var c = 0; c < n && !ok; c++) {
      ok = ajouter(g, c);
    }
    if (!ok) ajouter(g, -1);
  }
  /* trop long : 2 séries sur l'isolation et le tronc, puis partout sauf le principal, puis sur le principal
     des petits muscles ; celui des grands muscles en tout dernier recours */
  const grands = ['pec', 'dos', 'qua', 'isc'];
  final gardes = <bool Function(_Res)>[
    (e) => e.role == _Role.principal || e.role == _Role.accessoire,
    (e) => e.role == _Role.principal,
    (e) => e.role == _Role.principal && grands.contains(e.e.k),
    (_) => false,
  ];
  for (final garde in gardes) {
    for (final e in res.reversed.toList()) {
      if (!tient() && !garde(e) && e.e.s > 2) e.e.s = 2;
    }
  }
  /* le second tirage (haut du corps, full body ; régulier et confirmé) seulement s'il reste du temps */
  final dos = g0.where((g) => g.k == 'dos').firstOrNull;
  if (dos != null && g0.any((g) => g.k == 'pec') && niveau != null && niveau >= 2 && res.where((e) => e.e.k == 'dos').length == 1 && ajouter(dos, 1) && !tient()) {
    final t = res.last;
    t.e.s = 2;
    if (!tient()) {
      pris.remove(t.e.id);
      res.removeLast();
    }
  }
  /* 2. les cases suivantes, tour par tour, tant que la durée le permet */
  for (var c = 1; c < 3; c++) {
    for (final g in ordre) {
      if (c >= max(g) || res.where((e) => e.e.k == g.k).length != c) continue;
      if (!ajouter(g, c)) continue;
      if (!tient()) res.removeLast();
    }
  }
  /* M'affiner (pas pour un débutant) : supersets de muscles opposés et de même rôle */
  final duo = <_Res, _Res>{};
  bool pris2(_Res x) => duo.containsKey(x) || duo.values.contains(x);
  if (obj == 2 && !_debut(niveau)) {
    const antag = {'pec': 'dos', 'dos': 'pec', 'bic': 'tri', 'tri': 'bic', 'qua': 'isc', 'isc': 'qua'};
    final l = res.where((e) => e.role == _Role.accessoire || e.role == _Role.isolation).toList();
    for (final a in l) {
      if (pris2(a)) continue;
      final b = l.where((x) => x != a && x.role == a.role && x.e.k == antag[a.e.k] && !pris2(x)).firstOrNull;
      if (b != null) {
        duo[a] = b;
        a.e.p = '15 s';
      }
    }
  }
  /* 3. du temps en trop : une série de plus aux principaux, puis aux accessoires (5 au plus, 3 pour un
     débutant) ; un accessoire ne dépasse jamais le principal du même muscle */
  int plafond(_Res e) {
    final a = _debut(niveau) ? 3 : 5;
    final b = e.role == _Role.accessoire ? (res.where((p) => p.e.k == e.e.k && p.role == _Role.principal).firstOrNull?.e.s ?? 5) : 5;
    return a < b ? a : b;
  }

  for (final role in [_Role.principal, _Role.accessoire]) {
    for (final e in res) {
      if (e.role == role && e.e.s < plafond(e)) {
        e.e.s++;
        if (!tient()) e.e.s--;
      }
    }
  }
  int rangDe(_Res e) => switch (e.role) {
        _Role.tronc => 3,
        _Role.principal => 0,
        _Role.accessoire => 1,
        _Role.isolation => 2,
      };
  final L = triStable(res, (a, b) => rangDe(a) - rangDe(b));
  for (final MapEntry(key: a, value: b) in duo.entries) {
    L.remove(b);
    L.insert(L.indexOf(a) + 1, b);
  }
  return [
    for (final e in L)
      ExGen(e.e.id, e.e.s, e.e.r, e.e.p, ro: _ro[e.role], k: e.e.k, sup: duo.containsKey(e)),
  ];
}

/* ---------------- zones à ménager (forme.ts) ---------------- */
final _risques = [
  RegExp(r'développé (militaire|nuque|assis barre|épaules)|dips|tirage menton|arnold|press barre|push press|snatch|arraché', caseSensitive: false),
  RegExp(r'soulevé de terre|good morning|squat barre|rowing barre|front squat|hip thrust barre|kettlebell swing|swing', caseSensitive: false),
  RegExp(r'fente|squat|sauté|leg extension|pistol|bulgare|step|box jump|burpee|saut', caseSensitive: false),
  RegExp(r'barre au front|skull|curl barre|dips|pompes|front squat|extension nuque|tirage poignet', caseSensitive: false),
];
final _parMouvement = <bool Function(Exercice)>[
  (x) => x.pat == 'pv' || (x.pat == 'ph' && x.ch == 'lest'),
  (x) => (x.pat == 'fh' && x.eq == 1) || (x.pat == 'th' && x.eq == 1) || x.pat2 == 'lo',
  (_) => false,
  (x) => (x.pat == 'ec' || x.pat == 'fc') && x.eq == 1,
];

/// Zones à ménager : déclarées dans le Profil (A.blessure) et douleur du jour (A.forme, saisie sur le site).
List<int> zonesActives(Map<String, dynamic> a, String auj) {
  final z = <int>{
    for (final i in (a['blessure'] as List?) ?? const [])
      if (i is num && i >= 0 && i < _risques.length) i.toInt(),
  };
  final f = a['forme'];
  if (f is Map && f['d'] == auj) {
    for (final i in (f['douleur'] as List?) ?? const []) {
      if (i is num) z.add(i.toInt());
    }
  }
  return z.toList()..sort();
}

/// Zones sensibles qu'un exercice sollicite (les exercices de soin, faits pour elles, jamais).
List<int> zonesDe(String id, List<int> zones, Map<String, Exercice> cat) {
  final x = cat[id];
  if (x == null || x.pat == 'soin') return const [];
  return [
    for (final z in zones)
      if (z >= 0 && z < _risques.length && (_risques[z].hasMatch(x.n) || _parMouvement[z](x))) z,
  ];
}

/* ---------------- la séance pour un profil (generer-seance.ts) ---------------- */

/// Durée et objectif du profil : 30, 45 ou 60 min (45 sinon), objectif 0 à 3 (0 sinon).
int dureeProfil(Map<String, dynamic> a) => a['duree'] is num && [30, 45, 60].contains(a['duree']) ? (a['duree'] as num).toInt() : 45;
int objProfil(Map<String, dynamic> a) => a['objectif'] is num ? (a['objectif'] as num).toInt() : 0;
int? niveauProfil(Map<String, dynamic> a) => a['regularite'] is num ? (a['regularite'] as num).toInt() : null;

/// Les muscles prioritaires du Profil (prioNoms du site), en muscles de l'assistant.
List<String> prioDuProfil(Map<String, dynamic> a) {
  final g = groupesDe(a);
  return musclesPrioritaires([for (final i in prioDe(a)) g[i]]);
}

/// La séance construite pour un profil, comme sur le site : niveau, muscles prioritaires, exercices
/// habituels, zones à ménager, lombaires qui récupèrent (pas de soulevé de terre lourd), séance dense
/// en 30 min. Le même jour, les mêmes muscles et les mêmes réglages donnent la même séance.
List<ExGen> seancePour(Etat e, List<String> m, String jour, Map<String, Exercice> cat, {int? duree, int? obj, List<String>? sel, double Function()? rnd}) {
  final a = e.a, d = duree ?? dureeProfil(a), o = obj ?? objProfil(a), s = sel ?? selDeclare(a);
  final zones = zonesActives(a, jour);
  final h = e.hist.length > 12 ? e.hist.sublist(e.hist.length - 12) : e.hist;
  final habitudes = {for (final l in h) ...l.ex.keys};
  final lombaires = !etatGroupes(e.hist, jour, cat, effortsEndurance(e))['lom']!.recupere;
  return construireCases(m, d, o, s, cat,
      rnd: rnd ?? hasardDe('$jour|${m.join(',')}|$d|$o|${s.join(',')}'),
      eviteZones: (x) => zonesDe(x, zones, cat).isNotEmpty || (lombaires && chargeLombaires(x, cat)),
      niveau: niveauProfil(a),
      prio: prioDuProfil(a),
      habitudes: habitudes,
      dense: d == 30);
}

/* ---------------- raccourcis du choix des muscles (raccourcis.ts) ---------------- */
const raccourcis = [
  (k: 'full', n: 'Full body', d: 'tout le corps', m: ['pec', 'dos', 'qua', 'isc', 'epa', 'abd']),
  (k: 'haut', n: 'Haut du corps', d: 'pecs, dos, épaules, bras', m: ['pec', 'dos', 'epa', 'bic', 'tri']),
  (k: 'bas', n: 'Bas du corps', d: 'jambes et abdos', m: ['qua', 'isc', 'mol', 'abd']),
];

/// Le raccourci dont ces muscles sont exactement la sélection (dans n'importe quel ordre).
String? raccourciDe(List<String> m) =>
    raccourcis.where((x) => x.m.length == m.length && x.m.every(m.contains)).firstOrNull?.k;

/// Le nom d'une séance construite pour ces muscles : celui du raccourci (« Haut du corps »), sinon
/// « Épaules · Dos » ; « Full body » à partir de 5 muscles (nomSeance du site).
String nomSeance(List<String> m) {
  final r = raccourcis.where((x) => x.k == raccourciDe(m)).firstOrNull;
  if (r != null) return r.n;
  return m.length < 5 ? m.map(nomMuscle).join(' · ') : 'Full body';
}
