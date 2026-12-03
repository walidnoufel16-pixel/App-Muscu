/* Défis entre amis, en bas de Progrès : types, score calculé depuis l'historique, jours restants, défis suivis.
   Reprise de web/lib/logic/defis.ts et web/lib/defis.ts avec les mêmes cas de test (web/tests/defis.test.ts). Les
   défis suivis sont dans A.defis (leurs codes, 20 au plus) ; créer, rejoindre, quitter et envoyer mon score passent
   par les fonctions du serveur (creer_defi, rejoindre_defi, quitter_defi, maj_score, lire_defi : donnees/compte.dart).
   Un défi réussi est noté une fois dans A.defisOk (badge « Défi relevé »). Logique pure. */
import 'dart:math' show Random;

import 'mode.dart';
import 'modele.dart';

enum TypeDefi { seances, tonnage, cardio, km }

class InfoDefi {
  final String nom, unite, aide;
  /// Les objectifs proposés à la création (le troisième est choisi d'office).
  final List<int> cibles;
  const InfoDefi(this.nom, this.unite, this.aide, this.cibles);
}

const typesDefi = {
  TypeDefi.seances: InfoDefi('Séances', 'séances', 'Chaque séance de muscu ou de cardio compte pour 1.', [4, 8, 12, 16, 20]),
  TypeDefi.tonnage: InfoDefi('Poids soulevé', 'kg',
      'Charge × répétitions de chaque série, additionnées. Exemple : 3 séries de 10 à 60 kg = 1 800 kg.', [5000, 10000, 20000, 40000, 80000]),
  TypeDefi.km: InfoDefi('Kilomètres', 'km', 'Kilomètres courus, notés après chaque sortie (montre, Strava ou minuteur).', [20, 50, 100, 150, 250]),
  TypeDefi.cardio: InfoDefi('Cardio', 'min', 'Minutes de cardio guidé.', [60, 120, 200, 300, 500]),
};

/// Les types proposés à la création, comme le site (le poids soulevé n'y est plus).
const typesACreer = [TypeDefi.seances, TypeDefi.km, TypeDefi.cardio];

/// Le nom proposé d'office : « 12 séances en 4 semaines ».
String exempleDefi(TypeDefi t, int c, int sem) {
  final s = '$sem semaine${sem > 1 ? 's' : ''}';
  return switch (t) {
    TypeDefi.seances => '$c séances en $s',
    TypeDefi.tonnage => '${nbFr(c / 1000)} t soulevées en $s',
    TypeDefi.km => '$c km courus en $s',
    TypeDefi.cardio => '$c min de cardio en $s',
  };
}

String nbFr(num v) => (v == v.roundToDouble() ? v.toInt().toString() : v.toString()).replaceAll('.', ',');

List<String> codesSuivis(Map<String, dynamic> a) => [for (final c in (a['defis'] as List?) ?? const []) if (c is String) c];

Map<String, dynamic> _avecA(Map<String, dynamic> doc, void Function(Map<String, dynamic> a) f) {
  final a = Map<String, dynamic>.from((doc['A'] as Map?) ?? const {});
  f(a);
  return {...doc, 'A': a};
}

/// Suit un défi (A.defis), 20 au plus : les plus anciens partent.
Map<String, dynamic> suivreDefi(Map<String, dynamic> doc, String code) => _avecA(doc, (a) {
      final l = codesSuivis(a);
      if (l.contains(code)) return;
      final n = [...l, code];
      a['defis'] = n.length > 20 ? n.sublist(n.length - 20) : n;
    });

/// Ne suit plus le défi.
Map<String, dynamic> oublierDefi(Map<String, dynamic> doc, String code) =>
    _avecA(doc, (a) => a['defis'] = codesSuivis(a).where((c) => c != code).toList());

/// Défi réussi (mon score atteint l'objectif) : noté une fois dans A.defisOk, avec le jour. null si rien ne change.
Map<String, dynamic>? noterReussite(Map<String, dynamic> doc, Defi d, String auj) {
  final moi = d.participants.where((p) => p.moi).firstOrNull;
  final ok = ((doc['A'] as Map?)?['defisOk'] as Map?) ?? const {};
  if (moi == null || moi.score < d.cible || ok.containsKey(d.code)) return null;
  return _avecA(doc, (a) => a['defisOk'] = {...Map<String, dynamic>.from(ok), d.code: auj});
}

/// Le défi avec mon score à jour, le classement retrié.
Defi avecMonScore(Defi d, num score) => Defi(d.code, d.nom, d.type, d.cible, d.debut, d.fin, [
      for (final p in d.participants) p.moi ? Participant(p.pseudo, score, true) : p,
    ]..sort((a, b) => b.score.compareTo(a.score)));

/// Faut-il envoyer mon score ? Le défi est en cours (ou fini d'hier) et mon score a changé.
bool scoreAEnvoyer(Defi d, num score, String auj) {
  final moi = d.participants.where((p) => p.moi).firstOrNull;
  return moi != null && moi.score != score && auj.compareTo(d.debut) >= 0 && auj.compareTo(decaler(d.fin, 1)) <= 0;
}

class Participant {
  final String pseudo;
  final num score;
  final bool moi;
  const Participant(this.pseudo, this.score, this.moi);
}

class Defi {
  final String code, nom, debut, fin;
  final TypeDefi type;
  final num cible;
  final List<Participant> participants;
  const Defi(this.code, this.nom, this.type, this.cible, this.debut, this.fin, this.participants);

  /// Lu tel que le serveur le renvoie (lire_defi) ; null s'il est illisible.
  static Defi? depuis(Object? j) {
    if (j is! Map) return null;
    final t = TypeDefi.values.where((x) => x.name == j['type']).firstOrNull;
    if (t == null || j['debut'] is! String || j['fin'] is! String) return null;
    String propre(Object? s) => '${s ?? ''}'.replaceAll(RegExp('<[^>]*>'), '');
    return Defi(
      '${j['code'] ?? ''}',
      propre(j['nom']),
      t,
      j['cible'] is num ? j['cible'] as num : 0,
      j['debut'] as String,
      j['fin'] as String,
      [
        for (final p in (j['participants'] as List?) ?? const [])
          if (p is Map) Participant(propre(p['pseudo']), p['score'] is num ? p['score'] as num : 0, p['moi'] == true),
      ],
    );
  }
}

/// Le cardio fait (CARDIO), avec les sorties de course comptées comme de l'endurance (avecSorties du site).
List<({int min, String f, int ts, bool ref})> avecSorties(Etat e) => [
  for (final c in e.cardio)
    if (c['ts'] is num) (min: (c['min'] as num?)?.round() ?? 0, f: '${c['f']}', ts: (c['ts'] as num).toInt(), ref: c['ref'] != null),
  for (final s in e.sorties)
    if (s['d'] is String)
      (min: (((s['sec'] as num?) ?? 0) / 60).round(), f: 'endurance', ts: DateTime.parse('${s['d']}T12:00:00').millisecondsSinceEpoch, ref: false),
];

/// Mon score sur la période du défi : séances (muscu + cardio seul), kg soulevés, minutes de cardio ou km.
num scoreDe(Etat e, TypeDefi type, String debut, String fin) {
  bool dans(String j) => j.compareTo(debut) >= 0 && j.compareTo(fin) <= 0;
  final h = e.hist.where((l) => dans(l.d)).toList();
  final c = avecSorties(e).where((x) => dans(jourDe(DateTime.fromMillisecondsSinceEpoch(x.ts)))).toList();
  return switch (type) {
    TypeDefi.tonnage => h.fold<num>(0, (n, l) => n + l.vol).round(),
    TypeDefi.cardio => c.fold<num>(0, (n, x) => n + x.min).round(),
    TypeDefi.km => e.sorties.where((s) => s['d'] is String && dans(s['d'] as String)).fold<num>(0, (n, s) => n + ((s['km'] as num?) ?? 0)).round(),
    TypeDefi.seances => h.length + c.where((x) => !x.ref).length,
  };
}

int joursRestants(String fin, String auj) {
  final n = (dateDe(fin).difference(dateDe(auj)).inHours / 24).round() + 1;
  return n < 0 ? 0 : n;
}

bool termine(String fin, String auj) => auj.compareTo(fin) > 0;
String finDe(String debut, int semaines) => decaler(debut, semaines * 7 - 1);

const alpha = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
String nouveauCode([Random? rnd]) {
  final r = rnd ?? Random();
  return List.generate(5, (_) => alpha[r.nextInt(alpha.length)]).join();
}

String codePropre(String? c) => (c ?? '').trim().toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

String _milliers(num v) {
  final s = v.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

/// Une valeur de défi affichée : « 12 séances », « 6,5 t », « 120 min ».
String valeurDefi(TypeDefi t, num v) => switch (t) {
  TypeDefi.tonnage => v >= 1000 ? '${((v / 100).round() / 10).toString().replaceAll('.0', '').replaceAll('.', ',')} t' : '${_milliers(v)} kg',
  TypeDefi.seances => '$v séance${v > 1 ? 's' : ''}',
  _ => '$v ${typesDefi[t]!.unite}',
};

/// Les défis suivis, en cours d'abord, puis par date de fin.
List<Defi> trierDefis(List<Defi> l, String auj) => [...l]
  ..sort((a, b) {
    final t = (termine(a.fin, auj) ? 1 : 0) - (termine(b.fin, auj) ? 1 : 0);
    return t != 0 ? t : a.fin.compareTo(b.fin);
  });
