/* Défis entre amis, en lecture seule dans Progrès : types, score calculé depuis l'historique, jours restants.
   Reprise de web/lib/logic/defis.ts avec les mêmes cas de test (web/tests/defis.test.ts). Les défis suivis sont
   dans A.defis (leurs codes) ; le classement se lit sur le serveur (fonction lire_defi). L'appli ne crée,
   ne rejoint ni ne quitte de défi et n'envoie pas de score : le site s'en charge. Logique pure. */
import 'dart:math' show Random;

import 'mode.dart';
import 'modele.dart';

enum TypeDefi { seances, tonnage, cardio, km }

class InfoDefi {
  final String nom, unite, aide;
  const InfoDefi(this.nom, this.unite, this.aide);
}

const typesDefi = {
  TypeDefi.seances: InfoDefi('Séances', 'séances', 'Chaque séance de muscu ou de cardio compte pour 1.'),
  TypeDefi.tonnage: InfoDefi('Poids soulevé', 'kg',
      'Charge × répétitions de chaque série, additionnées. Exemple : 3 séries de 10 à 60 kg = 1 800 kg.'),
  TypeDefi.km: InfoDefi('Kilomètres', 'km', 'Kilomètres courus, notés après chaque sortie (montre, Strava ou minuteur).'),
  TypeDefi.cardio: InfoDefi('Cardio', 'min', 'Minutes de cardio guidé.'),
};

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
