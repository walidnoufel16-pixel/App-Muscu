/* Partager une séance par un code et en importer une, comme partager, partagerCardio et importer de
   web/lib/store.ts : mêmes formats (table « seances_partagees », une liste d'objets { id, s, r, p }), mêmes
   bornes, mêmes textes. Une séance de musculation voyage sans ses charges ; ses blocs cardio la suivent s'il
   reste de la place (12 éléments au plus). Une séance cardio voyage dans le même format (encoderCardio).
   Logique pure : l'appel au serveur est dans donnees/compte.dart. Écran : Mes séances seulement. */
import 'cardio.dart';
import 'combinee.dart';
import 'modele.dart';

/// Les caractères d'un code (sans I, O, 0, 1, qu'on confond à l'oral) : comme le site.
const alphaCode = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

/// Le lien d'Oxa (invitation, blog, liens de partage).
const siteOxa = 'https://oxafit.app';

String sansBalise(Object? t) => '${t ?? ''}'.replaceAll(RegExp('[<>]'), '');

int _borne(Object? v, int min, int max, int defaut) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  if (n == null || !n.isFinite) return defaut;
  return n.round().clamp(min, max);
}

/// Ce qui part sur le serveur pour la séance de musculation `s` (jamais les charges) : ses exercices,
/// puis ses blocs cardio s'il reste de la place. `blocsLaisses` : des blocs n'ont pas pu suivre.
({List<Map<String, dynamic>> ex, bool blocsLaisses}) encoderSeance(SeanceLibre s) {
  final blocs = encoderBlocs(s.blocs);
  final place = s.ex.length + blocs.length <= 12;
  return (
    ex: [
      for (final e in s.ex) {'id': e.id, 's': e.s, 'r': e.r, 'p': e.p},
      if (place) ...blocs,
    ],
    blocsLaisses: blocs.isNotEmpty && !place,
  );
}

/// Un code saisi, nettoyé : majuscules, lettres et chiffres seulement.
String codeSaisi(String? c) => (c ?? '').trim().toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

/// Note le code de partage sur la séance (`cardio` : dans SEANCES_CARDIO), pour ne pas en recréer un.
Map<String, dynamic> noterCode(Map<String, dynamic> doc, int i, String code, {bool cardio = false}) {
  final cle = cardio ? 'SEANCES_CARDIO' : 'SEANCES';
  final l = [...((doc[cle] as List?) ?? const [])];
  if (i < 0 || i >= l.length || l[i] is! Map) return doc;
  l[i] = {...Map<String, dynamic>.from(l[i] as Map), 'code': code};
  return {...doc, cle: l};
}

/// Le résultat d'un import : le document à ranger et ce qu'on en dit.
class Import {
  final Map<String, dynamic> doc;
  final String nom;
  final bool cardio;
  const Import(this.doc, this.nom, {this.cardio = false});
}

/// Range dans le document la séance lue sur le serveur (nom et liste `ex` de seances_partagees), comme
/// importer du site : une séance cardio dans SEANCES_CARDIO, sinon une séance de Mes séances (exercices
/// connus seulement, 12 au plus, bornés), avec ses blocs cardio. Renvoie un Import, ou un message d'erreur.
Object importerSeance(Map<String, dynamic> doc, Object? nomLu, Object? ex, Map<String, Exercice> cat) {
  final nomPropre = sansBalise(nomLu);
  final nomCardio = nomPropre.length > 60 ? nomPropre.substring(0, 60) : nomPropre;
  final c = decoderCardio(nomCardio.isEmpty ? 'Cardio' : nomCardio, ex);
  if (c != null) {
    final recue = SeanceCardio('${c.nom} (reçue)', c.f, c.m, c.n, c.r);
    return Import({...doc, 'SEANCES_CARDIO': [...((doc['SEANCES_CARDIO'] as List?) ?? const []), recue.versJson()]}, c.nom, cardio: true);
  }
  final liste = [
    for (final e in (ex is List ? ex : const []))
      if (e is Map && e['id'] is String && cat.containsKey(e['id'])) e,
  ].take(12).toList();
  if (liste.isEmpty) return 'Cette séance ne contient aucun exercice reconnu.';
  final exos = [
    for (final e in liste)
      {
        'id': e['id'],
        's': _borne(e['s'], 1, 10, 3),
        'r': _borne(e['r'], 1, 600, 10),
        'p': () {
          final p = sansBalise(e['p']);
          return p.isEmpty ? '90 s' : (p.length > 12 ? p.substring(0, 12) : p);
        }(),
      },
  ];
  final nom = nomCardio.isEmpty ? 'Séance' : nomCardio;
  final blocs = [for (final b in decoderBlocs(ex)) b.copie(apres: b.apres < exos.length ? b.apres : exos.length).versJson()];
  final seance = {'nom': '$nom (reçue)', 'ex': exos, if (blocs.isNotEmpty) 'blocs': blocs};
  return Import({...doc, 'SEANCES': [...((doc['SEANCES'] as List?) ?? const []), seance]}, nom);
}
