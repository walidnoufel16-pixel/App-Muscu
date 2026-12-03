/* Séances combinées : des exercices de musculation (SEANCES[i].ex, inchangés) et des blocs cardio placés
   librement entre eux (SEANCES[i].blocs, `apres` = nombre d'exercices placés avant le bloc). Reprise de
   web/lib/logic/combinee.ts avec les mêmes cas de test (web/tests/combinee.test.ts). Logique pure. */
import 'dart:math' show Random;

import 'assistant.dart' show ExGen, dureeEstimee;
import 'cardio.dart';
import 'modele.dart' show Exercice;
import 'roles.dart' show estSoin;

/// Un bloc cardio d'une séance combinée.
class BlocCardio {
  final String id;
  final int apres;
  final FormatCardio f;
  final Machine m;
  final int n;
  final Reglages r;
  const BlocCardio(this.id, this.apres, this.f, this.m, this.n, this.r);

  BlocCardio copie({int? apres, FormatCardio? f, Machine? m, int? n, Reglages? r}) =>
      BlocCardio(id, apres ?? this.apres, f ?? this.f, m ?? this.m, n ?? this.n, r ?? this.r);

  Map<String, dynamic> versJson() => {'id': id, 'apres': apres, 'f': f.name, 'm': m.name, 'n': n, 'r': r.versJson()};

  /// Lu dans le compte ; null si le format ou la machine sont inconnus.
  static BlocCardio? depuis(Object? j) {
    if (j is! Map) return null;
    final f = formatDe(j['f']), m = machineDe(j['m']);
    if (f == null || m == null) return null;
    final n = j['n'] is num ? (j['n'] as num).toInt().clamp(0, 2) : 1;
    return BlocCardio(j['id']?.toString() ?? nouvelId(), j['apres'] is num ? (j['apres'] as num).toInt() : 0, f, m, n, Reglages.depuis(j['r'], reglagesDe(f, n)));
  }

  @override
  String toString() => 'Bloc($id après $apres)';
}

/// Un élément de la séance dans l'ordre affiché : un exercice (avec son index) ou un bloc.
class Element<E> {
  final E? e;
  final int i;
  final BlocCardio? b;
  const Element.ex(this.i, E this.e) : b = null;
  const Element.bloc(BlocCardio this.b)
      : e = null,
        i = -1;
  bool get estBloc => b != null;
}

bool estCombinee(List<BlocCardio>? blocs) => blocs != null && blocs.isNotEmpty;

final _rnd = Random();
String nouvelId() => List.generate(8, (_) => '0123456789abcdefghijklmnopqrstuvwxyz'[_rnd.nextInt(36)]).join();

/// Liste unifiée, dans l'ordre affiché.
List<Element<E>> ordre<E>(List<E> ex, List<BlocCardio> blocs) {
  final L = <Element<E>>[];
  void poser(int k) {
    for (final b in blocs) {
      if ((b.apres < ex.length ? b.apres : ex.length) == k) L.add(Element.bloc(b));
    }
  }

  for (var i = 0; i < ex.length; i++) {
    poser(i);
    L.add(Element.ex(i, ex[i]));
  }
  poser(ex.length);
  return L;
}

/// Recompose exercices et blocs à partir d'une liste unifiée.
({List<E> ex, List<BlocCardio> blocs}) recomposer<E>(List<Element<E>> L) {
  final ex = <E>[], blocs = <BlocCardio>[];
  for (final x in L) {
    if (x.estBloc) {
      blocs.add(x.b!.copie(apres: ex.length));
    } else {
      ex.add(x.e as E);
    }
  }
  return (ex: ex, blocs: blocs);
}

/// Déplace l'élément de la position `de` à la position `vers` (indices de la liste unifiée).
({List<E> ex, List<BlocCardio> blocs}) deplacer<E>(List<E> ex, List<BlocCardio> blocs, int de, int vers) {
  final L = ordre(ex, blocs);
  final x = L.removeAt(de);
  L.insert(vers.clamp(0, L.length), x);
  return recomposer(L);
}

/* Parties d'une séance libre : soin & mobilité, musculation, cardio. Leur ordre est celui que
   l'utilisateur choisit (la première apparition, puis les flèches). */
enum Partie { soin, muscu, cardio }

Partie partieDe(Element<ExGen> x, Map<String, Exercice> cat) {
  if (x.estBloc) return Partie.cardio;
  final e = cat[x.e!.id];
  if (estSoin(e)) return Partie.soin;
  return e?.pat == 'ca' ? Partie.cardio : Partie.muscu;
}

/// Parties présentes, dans l'ordre où elles apparaissent.
List<Partie> partiesDe(List<ExGen> ex, List<BlocCardio> blocs, Map<String, Exercice> cat) {
  final l = <Partie>[];
  for (final x in ordre(ex, blocs)) {
    final p = partieDe(x, cat);
    if (!l.contains(p)) l.add(p);
  }
  return l;
}

/// Remet exercices et blocs dans l'ordre des parties, chacun gardant sa place dans sa partie.
/// `ordreParties` : l'ordre voulu (les parties absentes de cette liste suivent dans leur ordre actuel).
({List<ExGen> ex, List<BlocCardio> blocs}) ranger(List<ExGen> ex, List<BlocCardio> blocs, Map<String, Exercice> cat, [List<Partie>? ordreParties]) {
  final L = ordre(ex, blocs), presentes = partiesDe(ex, blocs, cat), o = ordreParties ?? presentes;
  final rang = [...o.where(presentes.contains), ...presentes.where((p) => !o.contains(p))];
  return recomposer([for (final p in rang) ...L.where((x) => partieDe(x, cat) == p)]);
}

/// Monte (-1) ou descend (+1) une partie entière.
({List<ExGen> ex, List<BlocCardio> blocs}) deplacerPartie(List<ExGen> ex, List<BlocCardio> blocs, Partie p, int sens, Map<String, Exercice> cat) {
  final o = partiesDe(ex, blocs, cat), k = o.indexOf(p), j = k + sens;
  if (k < 0 || j < 0 || j >= o.length) return ranger(ex, blocs, cat, o);
  final t = o[k];
  o[k] = o[j];
  o[j] = t;
  return ranger(ex, blocs, cat, o);
}

/// Liste unifiée découpée en parties consécutives (pour l'affichage).
List<({Partie p, List<Element<ExGen>> el, int debut})> sections(List<ExGen> ex, List<BlocCardio> blocs, Map<String, Exercice> cat) {
  final out = <({Partie p, List<Element<ExGen>> el, int debut})>[];
  final L = ordre(ex, blocs);
  for (var k = 0; k < L.length; k++) {
    final p = partieDe(L[k], cat);
    if (out.isNotEmpty && out.last.p == p) {
      out.last.el.add(L[k]);
    } else {
      out.add((p: p, el: [L[k]], debut: k));
    }
  }
  return out;
}

int minutesBloc(BlocCardio b) => (dureeTotale(construireSeance(b.f, b.m, b.r)) / 60).round();

/// Durée estimée de toute la séance : musculation + cardio.
int dureeSeance(List<ExGen> ex, List<BlocCardio> blocs, Map<String, Exercice> cat) =>
    (ex.isEmpty ? 0 : dureeEstimee(ex, cat)) + blocs.fold<int>(0, (t, b) => t + minutesBloc(b));

/// Bloc ajouté à une séance : sans échauffement s'il vient après de la musculation.
BlocCardio nouveauBloc(int apres, FormatCardio f, Machine m, int n, {String? id}) {
  final r = reglagesDe(f, n);
  return BlocCardio(id ?? nouvelId(), apres, f, m, n, apres > 0 ? r.avec({'echauf': 0}) : r);
}

/* ---------- partage : un bloc = un élément { id: "bloccardio", s, r, p } ---------- */
List<Map<String, dynamic>> encoderBlocs([List<BlocCardio> blocs = const []]) => [
  for (final b in blocs) {'id': 'bloccardio', 's': ordreFormats.indexOf(b.f) + 1, 'r': ordreMachines.indexOf(b.m), 'p': '${b.n},${b.apres}'},
];

List<BlocCardio> decoderBlocs(Object? ex) {
  if (ex is! List) return [];
  final out = <BlocCardio>[];
  for (final e in ex) {
    if (e is! Map || e['id'] != 'bloccardio') continue;
    final s = e['s'] is num ? (e['s'] as num).toInt() : 0, r = e['r'] is num ? (e['r'] as num).toInt() : -1;
    if (s < 1 || s > ordreFormats.length || r < 0 || r >= ordreMachines.length) continue;
    final p = '${e['p'] ?? ''}'.split(',').map((x) => ((num.tryParse(x) ?? 0).round()).clamp(0, 1 << 30)).toList();
    final n = p.isNotEmpty ? p[0] : 0, apres = p.length > 1 ? p[1] : 0;
    out.add(nouveauBloc(apres < 12 ? apres : 12, ordreFormats[s - 1], ordreMachines[r], n < 2 ? n : 2));
  }
  return out;
}
