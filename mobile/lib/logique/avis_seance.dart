/* « L'avis d'Oxa » : ce qu'un coach dirait d'une séance qu'on compose ou qu'on modifie, comme
   web/lib/logic/avis-seance.ts (avisSeance, avisMuscles, appliquerAvis, candidat), avec les mêmes cas de test.
   Cinq familles, de la plus importante à la moins importante :
   - corps : un muscle qui récupère encore, un exercice qui touche une zone à ménager ;
   - volume : trop sur un muscle, un muscle prévu oublié, séance trop longue ou trop légère ;
   - équilibre : poussée sans tirage sur la semaine, quadriceps sans ischios, haut du corps sans
     lombaires ni gainage, que de l'isolation ;
   - ordre : isolation avant le polyarticulaire du même mouvement, gainage avant un squat, cardio intense
     avant les jambes ;
   - réglages : répétitions et repos selon l'objectif, trop de séries sur un exercice.
   Chaque avis peut porter une action qu'`appliquerAvis` exécute sur le brouillon, blocs cardio des séances
   combinées compris (lib/logique/combinee.dart : la durée les compte, « Mettre le cardio à la fin »). Logique pure. */
import 'assistant.dart' show ExGen, triStable, zonesDe;
import 'cardio.dart' show FormatCardio;
import 'charge.dart' show secondesDe;
import 'combinee.dart';
import 'materiel.dart' show exoFiltre;
import 'modele.dart';
import 'progres.dart' show pat2musc;
import 'recommandation.dart' show nombre, phrase;
import 'recuperation.dart' show Endurance, etatGroupes, nomRecup;
import 'roles.dart' show estPoly, estSoin;

/// Ce que l'avis lit d'une séance : ses exercices (modifiés sur place par appliquerAvis), son objectif,
/// les muscles choisis quand Oxa l'a construite (gen.m), les avis refusés au choix des muscles
/// (avisIgnores), si elle est déjà rangée dans le compte (idx du site) et ses blocs cardio (séance combinée).
class BrouillonAvis {
  List<ExGen> ex;
  List<BlocCardio> blocs;
  int? obj;
  List<String>? genM;
  List<String> avisIgnores;
  bool enregistree;
  BrouillonAvis(this.ex, {this.obj, this.genM, this.avisIgnores = const [], this.enregistree = false, List<BlocCardio>? blocs}) : blocs = blocs ?? [];
}

/// L'action d'un avis : retirer, ajouter (en tête avec `debut`), placer `id` devant `devant`, mettre à la
/// fin (`ids`), régler séries, répétitions et repos (`r`), remplacer `id` par `par`.
class ActionAvis {
  final String t;
  final String? id, devant, par;
  final bool debut;
  final List<String> ids;
  final List<({String id, int? s, int? r, String? p})> r;
  const ActionAvis(this.t, {this.id, this.devant, this.par, this.debut = false, this.ids = const [], this.r = const []});
  @override
  bool operator ==(Object other) =>
      other is ActionAvis && other.t == t && other.id == id && other.devant == devant && other.par == par && other.debut == debut;
  @override
  int get hashCode => Object.hash(t, id, devant, par, debut);
  @override
  String toString() => 'ActionAvis($t, $id)';
}

class Avis {
  final String id, f, titre, texte;
  final String? bouton;
  final ActionAvis? action;
  const Avis(this.id, this.f, this.titre, this.texte, {this.bouton, this.action});
  @override
  String toString() => '$id : $titre $texte';
}

/// Le contexte : réponses du compte (A), historique, matériel, zones à ménager, jour, efforts d'endurance.
class ContexteAvis {
  final Map<String, dynamic> a;
  final List<LigneHist> h;
  final List<String> sel;
  final List<int> zones;
  final String auj;
  final List<Endurance> efforts;
  const ContexteAvis({this.a = const {}, this.h = const [], required this.sel, this.zones = const [], required this.auj, this.efforts = const []});
}

const _petits = {'bic', 'tri', 'epa', 'mol', 'abd', 'avb', 'tra', 'add', 'lom'};
const objs = ['Prendre du muscle', 'Gagner en force', "M'affiner", 'Rester en forme'];

/// Zones de répétitions et de repos par objectif : [bas, haut, visé].
const _zoneReps = [
  [6, 12, 10],
  [3, 6, 5],
  [10, 20, 12],
  [8, 15, 10],
];

String _nomG(String g) => nomRecup(g);

/// La prescription d'un exercice ajouté selon l'objectif (prescription du site).
ExGen prescription(String id, bool poly, int obj, Map<String, Exercice> cat) {
  final x = cat[id]!, abdo = x.pat == 'ae' || x.pat == 'ft';
  var s = obj == 1 ? 4 : 3;
  var r = obj >= 0 && obj < 4 ? [10, poly ? 6 : 8, 12, 10][obj] : 10;
  final p = abdo
      ? '60 s'
      : obj == 1
      ? (poly ? '3 min' : '2 min')
      : obj == 0
      ? (poly ? '2 min' : '90 s')
      : poly
      ? '90 s'
      : '60 s';
  if (x.ch == 'temps') {
    r = obj == 1 ? 30 : 45;
  } else if (x.ch == 'aucune') {
    r = r > 12 ? r : 12;
  }
  if (obj == 1 && !poly) s = 3;
  return ExGen(id, s, r, p);
}

/// La prescription par défaut d'un exercice ajouté à la main (exParDefaut du site).
ExGen exParDefautGen(String id, Map<String, Exercice> cat) {
  final x = cat[id];
  return ExGen(id, 3, x?.ch == 'temps' ? 45 : (x?.ch == 'dist' ? 250 : 10), x?.pat == 'eg' || x?.pat == 'fh' ? '2 min 30' : '90 s');
}

/// Un exercice à ajouter : bon schéma, disponible avec le matériel, pas déjà dans la séance, sans zone à ménager si possible.
String? candidat(List<String> pats, List<String> sel, Set<String> pris, Map<String, Exercice> cat, {List<int> zones = const [], bool? poly}) {
  final l = [
    for (final e in cat.entries)
      if (pats.contains(e.value.pat) && exoFiltre(e.key, sel, cat) && !pris.contains(e.key) && e.value.ch != 'dist' && !estSoin(e.value)) e.key,
  ];
  double note(String o) {
    final x = cat[o]!;
    return (zonesDe(o, zones, cat).isNotEmpty ? 8 : 0) +
        (x.horsIA ? 2 : 0) +
        (poly != null && estPoly(o, cat) != poly ? 4 : 0) +
        (x.ch == 'kg' ? 0 : 1) +
        pats.indexOf(x.pat) * 0.5;
  }

  final t = triStable(l, (a, b) => note(a).compareTo(note(b)));
  return t.isEmpty ? null : t.first;
}

List<String> _patsDe(String g) => [for (final e in pat2musc.entries) if (e.value == g) e.key];

List<Avis> avisSeance(BrouillonAvis L, ContexteAvis c, Map<String, Exercice> cat) {
  String nom(String id) => cat[id]?.n ?? id;
  String guill(String id) => '« ${nom(id)} »';
  String? groupe(String id) => pat2musc[cat[id]?.pat];
  bool estMuscu(String id) => cat[id] != null && !estSoin(cat[id]) && cat[id]!.pat != 'ca';
  bool poly(String id) => estPoly(id, cat);

  final ex = L.ex.where((e) => estMuscu(e.id)).toList();
  if (ex.length < 3) return [];
  final pris = {for (final e in L.ex) e.id}, zones = c.zones;
  final out = <Avis>[];

  /* séries par groupe : principal 1, secondaire ½ ; et séries « principales » seules */
  final eff = <String, num>{}, prin = <String, num>{}, nEx = <String, int>{};
  for (final e in ex) {
    final g = groupe(e.id), p2 = cat[e.id]!.pat2, g2 = p2 != null ? pat2musc[p2] : null;
    if (g != null) {
      eff[g] = (eff[g] ?? 0) + e.s;
      prin[g] = (prin[g] ?? 0) + e.s;
      nEx[g] = (nEx[g] ?? 0) + 1;
    }
    if (g2 != null && g2 != g) eff[g2] = (eff[g2] ?? 0) + e.s / 2;
  }
  final total = ex.fold<int>(0, (a, e) => a + e.s);
  List<ExGen> de(String g) => ex.where((e) => groupe(e.id) == g).toList();
  Avis ajout(String id, String f, String titre, String texte, String? x, {bool debut = false}) => Avis(id, f, titre, texte,
      bouton: x == null ? null : 'Ajouter ${guill(x)}', action: x == null ? null : ActionAvis('ajouter', id: x, debut: debut));

  /* ---------- corps ---------- */
  if (c.h.isNotEmpty || c.efforts.isNotEmpty) {
    final E = etatGroupes(c.h, c.auj, cat, c.efforts);
    final recup = E.keys.where((g) => (prin[g] ?? 0) >= 3 && !E[g]!.recupere).toList();
    if (recup.isNotEmpty) {
      final avec = recup.where((g) => E[g]!.dernier != null).toList();
      final j = avec.isEmpty ? -1 : avec.map((g) => E[g]!.jours).reduce((a, b) => a < b ? a : b);
      final quand = j == 0
          ? "aujourd'hui"
          : j == 1
          ? 'hier'
          : 'il y a $j jours';
      final un = nombre(recup) == 1, a = phrase(recup.map(nomRecup).toList());
      out.add(Avis('recup', 'corps', un ? '$a récupère encore.' : '$a récupèrent encore.',
          j < 0
              ? "Autre sport, course, cardio ou séance d'avant Oxa : ${un ? 'allège-le, ou garde-le' : 'allège-les, ou garde-les'} pour une prochaine séance."
              : 'Travaillés $quand : allège-les, ou garde-les pour une prochaine séance.'));
    }
  }
  for (final e in ex) {
    if (zonesDe(e.id, zones, cat).isEmpty) continue;
    final par = candidat([cat[e.id]!.pat], c.sel, pris, cat, zones: zones, poly: poly(e.id));
    final sur = par != null && zonesDe(par, zones, cat).isEmpty ? par : null;
    out.add(Avis('zone-${e.id}', 'corps', '${guill(e.id)} sollicite une zone que tu ménages.',
        sur != null ? '${guill(sur)} travaille les mêmes muscles en la préservant.' : 'Allège la charge et arrête au moindre signal de douleur.',
        bouton: sur == null ? null : 'Remplacer par ${guill(sur)}', action: sur == null ? null : ActionAvis('remplacer', id: e.id, par: sur)));
  }

  /* ---------- volume ---------- */
  for (final g in prin.keys) {
    final n = nEx[g]!, petit = _petits.contains(g), trop = petit ? n > 3 : n > 5, series = prin[g]! > (petit ? 10 : 14);
    if (!trop && !series) continue;
    final l = de(g), iso = l.where((e) => !poly(e.id)).toList(), cible = (iso.isNotEmpty ? iso.last : l.last).id;
    out.add(Avis('trop-$g', 'volume', trop ? '$n exercices pour ${_nomG(g).toLowerCase()}.' : '${prin[g]} séries pour ${_nomG(g).toLowerCase()}.',
        trop ? 'Au-delà de ${petit ? 3 : 5}, tu ajoutes de la fatigue sans progresser plus.' : "Au-delà d'une dizaine de séries pour un muscle dans une séance, la qualité baisse.",
        bouton: 'Retirer ${guill(cible)}', action: ActionAvis('retirer', id: cible)));
  }
  for (final g in L.genM ?? const <String>[]) {
    if ((prin[g] ?? 0) > 0 || (eff[g] ?? 0) >= 2) continue;
    final id = candidat(_patsDe(g), c.sel, pris, cat, zones: zones, poly: true);
    out.add(ajout('oubli-$g', 'volume', 'Plus rien pour ${_nomG(g).toLowerCase()}.', "C'était un des muscles que tu voulais travailler.", id));
  }
  final min = dureeSeance(L.ex, L.blocs, cat);
  if (total > 25 || min > 90) {
    out.add(Avis('long', 'volume', 'Séance longue : $total séries, environ $min min.', "Au-delà d'1 h 30, la fatigue prend le dessus. Coupe-la en deux séances."));
  } else if (total < 6) {
    out.add(Avis('court', 'volume', '$total séries au total.', "C'est trop peu pour progresser : 3 séries par exercice, c'est la bonne base.",
        bouton: 'Passer à 3 séries', action: ActionAvis('regler', r: [for (final e in ex) if (e.s < 3) (id: e.id, s: 3, r: null, p: null)])));
  }

  /* ---------- équilibre ---------- */
  final semaine = c.h.isNotEmpty ? etatGroupes(c.h, c.auj, cat) : null;
  /* poussée : pectoraux et développés d'épaules ; tirage : dos et rotation externe d'épaule */
  num parPat(String p) => ex.where((e) => cat[e.id]!.pat == p).fold<num>(0, (a, e) => a + e.s);
  final pousse = (prin['pec'] ?? 0) + parPat('pv'), tire = (prin['dos'] ?? 0) + parPat('re');
  final tireSem = tire + (semaine?['dos']!.semaine ?? 0);
  final pousseSem = pousse + (semaine == null ? 0 : semaine['pec']!.semaine + semaine['epa']!.semaine);
  if (pousse >= 6 && tireSem * 2 < pousse) {
    out.add(ajout('tirage', 'equilibre', tire > 0 ? '$pousse séries de poussée, $tire de tirage.' : '$pousse séries de poussée, et pas de dos cette semaine.',
        'Pour des épaules solides et une bonne posture, équilibre avec un exercice de dos.', candidat(['th', 'tv'], c.sel, pris, cat, zones: zones)));
  } else if (tire >= 6 && pousseSem * 2 < tire) {
    out.add(ajout('poussee', 'equilibre', '$tire séries de tirage, et pas de poussée cette semaine.',
        "Pour garder l'équilibre du haut du corps, ajoute un exercice de pectoraux.", candidat(['ph'], c.sel, pris, cat, zones: zones)));
  }
  if ((prin['qua'] ?? 0) >= 4 && (prin['isc'] ?? 0) == 0) {
    out.add(ajout('ischios', 'equilibre', "Des quadriceps, mais pas d'ischios.", "L'arrière de la cuisse protège tes genoux : ajoute un exercice d'ischios.",
        candidat(['fh'], c.sel, pris, cat, zones: zones)));
  } else if ((prin['isc'] ?? 0) >= 4 && (prin['qua'] ?? 0) == 0 && (eff['qua'] ?? 0) < 2) {
    out.add(ajout('quadris', 'equilibre', 'Des ischios, mais pas de quadriceps.', "Équilibre l'avant et l'arrière de la cuisse avec un exercice de quadriceps.",
        candidat(['eg'], c.sel, pris, cat, zones: zones)));
  }
  if ((prin['pec'] ?? 0) > 0 && (prin['dos'] ?? 0) > 0 && ex.length >= 4 && (eff['lom'] ?? 0) == 0 && (eff['abd'] ?? 0) == 0) {
    /* une extension lombaire, légère, plutôt qu'un soulevé partiel en fin de séance */
    final id = ['lom', 'revhyp', 'lomsol', 'sup'].where((o) => cat[o] != null && exoFiltre(o, c.sel, cat) && !pris.contains(o) && zonesDe(o, zones, cat).isEmpty).firstOrNull ??
        candidat(['ft', 'ae'], c.sel, pris, cat, zones: zones);
    out.add(ajout('gainage', 'equilibre', 'Pas de lombaires ni de gainage.', 'Un exercice pour le bas du dos protège ta colonne sur les tirages et les développés.', id));
  }
  final grands = triStable(['pec', 'dos', 'qua', 'isc'].where((g) => (prin[g] ?? 0) > 0).toList(), (a, b) => prin[b]!.compareTo(prin[a]!));
  if (grands.isNotEmpty && !ex.any((e) => poly(e.id))) {
    final id = candidat(_patsDe(grands.first), c.sel, pris, cat, zones: zones, poly: true);
    if (id != null && poly(id)) {
      out.add(ajout('poly', 'equilibre', "Que des exercices d'isolation.", 'Un mouvement polyarticulaire fait travailler plus de muscle, avec plus de charge : commence par lui.', id,
          debut: true));
    }
  }

  /* ---------- ordre ---------- */
  ordreIso:
  for (var i = 0; i < ex.length; i++) {
    if (poly(ex[i].id)) continue;
    for (var j = i + 1; j < ex.length; j++) {
      if (poly(ex[j].id) && cat[ex[j].id]!.pat == cat[ex[i].id]!.pat) {
        out.add(Avis('ordre-${ex[j].id}', 'ordre', '${guill(ex[i].id)} avant ${guill(ex[j].id)}.', 'Commence par le mouvement le plus lourd, quand tu es frais.',
            bouton: 'Mettre ${guill(ex[j].id)} en premier', action: ActionAvis('avant', id: ex[j].id, devant: ex[i].id)));
        break ordreIso;
      }
    }
  }
  final lourd = ex.indexWhere((e) => poly(e.id) && (groupe(e.id) == 'qua' || groupe(e.id) == 'isc'));
  if (lourd > 0) {
    final avant = ex.sublist(0, lourd).where((e) => ['ae', 'ft', 'lo'].contains(cat[e.id]!.pat)).toList();
    if (avant.isNotEmpty) {
      out.add(Avis('gainage-fin', 'ordre', 'Du gainage avant ${guill(ex[lourd].id)}.',
          'Des abdos et des lombaires fatigués protègent moins ton dos sous la charge : garde-les pour la fin.',
          bouton: 'Les mettre à la fin', action: ActionAvis('fin', ids: [for (final e in avant) e.id])));
    }
  }
  final parties = partiesDe(L.ex, L.blocs, cat), kc = parties.indexOf(Partie.cardio);
  final jambes = ex.any((e) => groupe(e.id) == 'qua' || groupe(e.id) == 'isc');
  if (jambes && kc >= 0 && kc < parties.indexOf(Partie.muscu) && L.blocs.any((b) => b.f != FormatCardio.endurance)) {
    out.add(const Avis('cardio', 'ordre', 'Du cardio intense avant les jambes.',
        "Il vide les jambes avant les exercices lourds : place-le à la fin, ou garde un cardio doux pour t'échauffer.",
        bouton: 'Mettre le cardio à la fin', action: ActionAvis('cardioFin')));
  }

  /* ---------- réglages ---------- */
  final obj = L.obj ?? (c.a['objectif'] is num ? (c.a['objectif'] as num).toInt() : null);
  if (obj != null && obj >= 0 && obj < _zoneReps.length) {
    final bas = _zoneReps[obj][0], haut = _zoneReps[obj][1], vise = _zoneReps[obj][2];
    final r = <({String id, int? s, int? r, String? p})>[];
    for (final e in ex) {
      if (cat[e.id]!.ch != 'kg') continue;
      final pl = poly(e.id);
      int? xr;
      String? xp;
      /* l'isolation se travaille plus haut en répétitions (élévations latérales à 15, c'est bien) */
      final h = pl ? haut : haut + 5;
      if ((obj != 1 || pl) && (e.r < bas || e.r > h)) {
        xr = obj == 1
            ? vise
            : e.r < bas
            ? bas
            : h;
      }
      final sec = secondesDe(e.p);
      if (obj == 1 && pl && sec < 120) {
        xp = '3 min';
      } else if ((obj == 2 || obj == 3) && sec > 120) {
        xp = pl ? '90 s' : '60 s';
      } else if (obj != 1 && !pl && sec > 150) {
        xp = '90 s';
      }
      if (xr != null || xp != null) r.add((id: e.id, s: null, r: xr, p: xp));
    }
    if (r.isNotEmpty) {
      String detail(({String id, int? s, int? r, String? p}) x) =>
          [if (x.r != null) '${x.r} répétitions', if (x.p != null) '${x.p} de repos'].join(', ');
      final liste = r.take(2).map((x) => '${guill(x.id)} : ${detail(x)}').join(' ; ') + (r.length > 2 ? ' (+ ${r.length - 2} autres)' : '');
      out.add(Avis('reglages', 'reglages', 'Réglages pour « ${objs[obj].toLowerCase()} ».', '$liste.',
          bouton: r.length > 1 ? 'Ajuster les ${r.length} exercices' : 'Ajuster', action: ActionAvis('regler', r: r)));
    }
  }
  final lourds = ex.where((e) => e.s > 5).toList();
  if (lourds.isNotEmpty) {
    out.add(Avis('series', 'reglages', '${lourds.first.s} séries sur ${guill(lourds.first.id)}.',
        "Au-delà de 4 ou 5 séries, un même exercice n'apporte plus grand-chose : change plutôt d'angle.",
        bouton: 'Garder 4 séries', action: ActionAvis('regler', r: [for (final e in lourds) (id: e.id, s: 4, r: null, p: null)])));
  }

  /* refusés au choix des muscles (« Non merci ») : on n'y revient pas. Séance construite par Oxa sur les
     muscles choisis (pas encore rangée) : l'équilibre de la semaine est déjà pensé par la recommandation ;
     dès qu'un exercice d'un autre muscle y entre, les conseils d'équilibre reviennent. */
  final oxa = L.genM != null && !L.enregistree && ex.every((e) => groupe(e.id) == null || L.genM!.contains(groupe(e.id)));
  return out.where((a) => !L.avisIgnores.contains(a.id) && !(oxa && a.f == 'equilibre')).toList();
}

/// Suggestion au moment du choix des muscles (Créer une séance pour moi). Mêmes identifiants que
/// les avis de la séance : refusée ici, elle n'y revient pas.
class Suggestion {
  final String id, titre, texte;
  final List<String>? ajouter;
  final bool alerte;
  const Suggestion(this.id, this.titre, this.texte, {this.ajouter, this.alerte = false});
  @override
  String toString() => '$id $ajouter';
}

List<Suggestion> avisMuscles(List<String> m, {List<LigneHist> h = const [], required String auj, List<Endurance> efforts = const [], required Map<String, Exercice> cat}) {
  if (m.isEmpty) return [];
  bool a(String k) => m.contains(k);
  final out = <Suggestion>[];
  /* efforts : course, cardio et séance déclarée à l'accueil (dernières 48 h) */
  final E = h.isNotEmpty || efforts.isNotEmpty ? etatGroupes(h, auj, cat, efforts) : null;
  /* jamais proposer d'ajouter un muscle qui récupère encore */
  bool pret(String g) => E == null || E[g]!.recupere;
  if (E != null) {
    final recup = E.keys.where((g) => a(g) && !E[g]!.recupere).toList();
    if (recup.isNotEmpty) {
      final avec = recup.where((g) => E[g]!.dernier != null).toList();
      final j = avec.isEmpty ? -1 : avec.map((g) => E[g]!.jours).reduce((x, y) => x < y ? x : y);
      final quand = j < 0
          ? 'encore'
          : j == 0
          ? "de la séance d'aujourd'hui"
          : j == 1
          ? "de la séance d'hier"
          : "de ta séance d'il y a $j jours";
      final p = phrase(recup.map(nomRecup).toList());
      out.add(Suggestion('recup', nombre(recup) == 1 ? '$p récupère $quand.' : '$p récupèrent $quand.', 'Allège-les aujourd\'hui, ou garde-les pour plus tard.',
          alerte: true));
    }
  }
  if (a('pec') && a('dos') && !a('lom') && !a('abd') && (E == null || E['lom']!.recupere)) {
    out.add(const Suggestion('gainage', '+ Lombaires.',
        'Les tirages les sollicitent un peu, mais un exercice direct pour le bas du dos protège mieux ta colonne sur les tirages et les développés.',
        ajouter: ['lom']));
  }
  if (a('qua') && !a('isc') && pret('isc')) {
    out.add(const Suggestion('ischios', '+ Fessiers et ischios.', "L'arrière de la cuisse équilibre les quadriceps et protège tes genoux.", ajouter: ['isc']));
  } else if (a('isc') && !a('qua') && pret('qua')) {
    out.add(const Suggestion('quadris', '+ Quadriceps.', "Équilibre l'avant et l'arrière de la cuisse.", ajouter: ['qua']));
  }
  if ((a('pec') || a('epa')) && !a('dos') && pret('dos') && (E?['dos']!.semaine ?? 0) < 4) {
    out.add(const Suggestion('tirage', '+ Dos.', 'Pas de dos cette semaine : un tirage équilibre la poussée, pour des épaules solides et une bonne posture.',
        ajouter: ['dos']));
  } else if (a('dos') && !a('pec') && !a('epa') && pret('pec') && (E == null ? 0 : E['pec']!.semaine + E['epa']!.semaine) < 4) {
    out.add(const Suggestion('poussee', '+ Pectoraux.', "Pas de poussée cette semaine : un développé garde l'équilibre du haut du corps.", ajouter: ['pec']));
  }
  return out;
}

/// Applique un avis au brouillon (sur place). `objDefaut` : l'objectif du profil, si la séance n'en a pas.
void appliquerAvis(BrouillonAvis l, ActionAvis a, Map<String, Exercice> cat, [int? objDefaut]) {
  void poser(({List<ExGen> ex, List<BlocCardio> blocs}) r) {
    l.ex = r.ex;
    l.blocs = r.blocs;
  }

  void rangerTout([List<Partie>? o]) => poser(ranger(l.ex, l.blocs, cat, o));
  void unifie(List<Element<ExGen>> Function(List<Element<ExGen>> L) f) => poser(recomposer(f(ordre(l.ex, l.blocs))));
  bool estEx(Element<ExGen> x, String? id) => !x.estBloc && x.e!.id == id;
  switch (a.t) {
    case 'retirer':
      unifie((L) => L.where((x) => !estEx(x, a.id)).toList());
    case 'remplacer':
      for (final e in l.ex) {
        if (e.id == a.id) {
          e.id = a.par!;
          break;
        }
      }
    case 'ajouter':
      final obj = l.obj ?? objDefaut, id = a.id!;
      final e = obj != null ? prescription(id, estPoly(id, cat), obj, cat) : exParDefautGen(id, cat);
      if (a.debut) {
        final k = l.ex.indexWhere((x) => cat[x.id] != null && !estSoin(cat[x.id]) && cat[x.id]!.pat != 'ca');
        unifie((L) {
          final pos = k < 0 ? L.length : L.indexWhere((x) => !x.estBloc && x.i == k);
          return L..insert(pos, Element.ex(-1, e));
        });
      } else {
        l.ex.add(e);
      }
      rangerTout();
    case 'avant':
      unifie((L) {
        final k = L.indexWhere((x) => estEx(x, a.id));
        if (k < 0) return L;
        final x = L.removeAt(k), d = L.indexWhere((y) => estEx(y, a.devant));
        return L..insert(d < 0 ? 0 : d, x);
      });
    case 'fin':
      bool dedans(Element<ExGen> x) => !x.estBloc && a.ids.contains(x.e!.id);
      unifie((L) => [...L.where((x) => !dedans(x)), ...L.where(dedans)]);
      rangerTout();
    case 'cardioFin':
      rangerTout([...partiesDe(l.ex, l.blocs, cat).where((p) => p != Partie.cardio), Partie.cardio]);
    case 'regler':
      for (final x in a.r) {
        for (final e in l.ex) {
          if (e.id != x.id) continue;
          if (x.s != null) e.s = x.s!;
          if (x.r != null) e.r = x.r!;
          if (x.p != null) e.p = x.p!;
          break;
        }
      }
  }
}
