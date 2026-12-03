/* Le compte Oxa : connexion par code reçu par mail et lecture de l'état rangé par le site
   (table « etats »). Même projet Supabase que le site : mêmes comptes, mêmes données.
   Pour écrire (une séance faite), on relit le document sur le serveur juste avant, on y range la
   séance (logique/enregistrer.dart) et on le renvoie : rien de ce qu'un autre appareil a écrit
   entre-temps ne se perd, et le site fusionne de son côté. */
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../logique/cardio.dart' show SeanceCardio, encoderCardio;
import '../logique/defis.dart';
import '../logique/enregistrer.dart';
import '../logique/partage.dart' as partage;
import '../logique/partage.dart' show sansBalise;
import '../logique/inscription.dart';
import '../logique/materiel.dart' as materiel;
import '../logique/mode.dart';
import '../logique/modele.dart';
import '../logique/poids.dart' as poids;
import '../logique/progres.dart' as progres;
import '../logique/repas.dart' show chargerDonneesRepas;
import '../logique/retirer.dart' as retirer;
import '../logique/salle.dart' show Salle;
import '../logique/seances.dart' as seances;
import '../logique/soin.dart' show chargerSoin;
import '../logique/street.dart' show chargerStreet;
import '../ecrans/vignette.dart' show Photo;
import 'brouillon.dart';

/* La clé publishable est publique par nature (la sécurité repose sur les règles RLS).
   Surchargeable à la construction : --dart-define=SUPABASE_URL=… --dart-define=SUPABASE_KEY=… */
const sbUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://iyjiwfzrmyvcnmzwlgxe.supabase.co');
const sbKey = String.fromEnvironment('SUPABASE_KEY', defaultValue: 'sb_publishable_lZmQsTMMyzcaY9A80Zr26Q_V_zHmf3R');

bool valideMail(String m) => RegExp(r'^[^\s@]+@[^\s@]+\.[a-z]{2,}$', caseSensitive: false).hasMatch(m.trim());

/// Messages d'erreur Supabase dits simplement (repris de web/lib/supabase.ts).
String messageErreur(Object? e, {String contexte = 'envoi'}) {
  final t = e is AuthException ? e.message : (e?.toString() ?? '');
  if (RegExp(r'rate limit|429|too many|for security', caseSensitive: false).hasMatch(t)) {
    return 'Trop de demandes. Réessaie dans quelques minutes.';
  }
  if (contexte == 'recup' && RegExp(r'signups not allowed|not found|disabled', caseSensitive: false).hasMatch(t)) {
    return "Aucun compte n'est rattaché à cette adresse.";
  }
  if (contexte == 'code' && RegExp(r'expired|invalid', caseSensitive: false).hasMatch(t)) {
    return 'Code incorrect ou expiré. Demande-en un nouveau.';
  }
  if (e is AuthRetryableFetchException || RegExp(r'SocketException|Failed host lookup').hasMatch(t)) {
    return 'Pas de connexion internet. Réessaie dès que le réseau revient.';
  }
  return (contexte == 'code' ? 'Vérification impossible' : 'Envoi impossible') + (t.isNotEmpty ? ' : $t' : '.');
}

class Compte extends ChangeNotifier {
  Compte(this._c);
  final SupabaseClient _c;

  Etat? etat;
  String pseudo = '';
  String? get idUtilisateur => _c.auth.currentUser?.id;
  String? get mail => _c.auth.currentUser?.email;
  /// Compte sans adresse confirmée : il ne vit que sur ce téléphone (créé sans adresse, ou adresse pas encore confirmée).
  bool get sansAdresse => _c.auth.currentUser != null && (mail == null || mail!.isEmpty);
  String? _adresseDemandee;
  /// L'adresse en attente de son code (rattachée à la création ou depuis Profil).
  String? get adresseAConfirmer {
    final n = _c.auth.currentUser?.newEmail;
    return (n != null && n.isNotEmpty) ? n : _adresseDemandee;
  }
  /// Inscription en cours dans l'écran de connexion : le compte existe déjà, mais on reste sur l'écran
  /// tant que l'adresse n'est pas confirmée ou remise à plus tard.
  bool enInscription = false;
  /// Le mode Guidé ouvert par l'admin pour ce compte (ou compte admin), lu sur le serveur.
  bool guideOuvert = false;
  /// Compte limité au mode Suivi : arrivé après le verrou du site (A.suiviSeul) et mode Guidé pas
  /// ouvert pour lui (comme useSuiviSeul de web/lib/fonctionnalites.ts). Pas de choix de mode à montrer.
  bool get suiviSeul => etat?.a['suiviSeul'] == true && !guideOuvert;
  bool charge = false;
  String? erreur;
  /// La mise en route du mode Guidé à ouvrir (passage en Guidé depuis Profil), et si elle a déjà été
  /// montrée depuis l'ouverture de l'appli (elle ne s'ouvre d'elle-même qu'une fois).
  bool miseEnRouteDemandee = false;
  bool miseEnRouteVue = false;

  /// Ouvre la mise en route du mode Guidé (EcranAccueil s'en charge).
  void demanderMiseEnRoute() {
    miseEnRouteDemandee = true;
    notifyListeners();
  }
  Map<String, Exercice> catalogue = const {};
  Map<String, Photo> photos = const {};
  /// Les machines et postes de « Ma salle » (assets/salle.json).
  Salle salle = Salle.vide;
  /// Les textes des fiches, par exercice : exécution (e), erreurs fréquentes (err), comment progresser (p).
  Map<String, dynamic> fiches = const {};

  Session? get session => _c.auth.currentSession;
  Stream<AuthState> get changements => _c.auth.onAuthStateChange;

  Future<void> chargerCatalogue() async {
    final j = jsonDecode(await rootBundle.loadString('assets/exercices.json')) as Map<String, dynamic>;
    catalogue = {for (final e in j.entries) e.key: Exercice.depuis(Map<String, dynamic>.from(e.value as Map))};
    final ph = jsonDecode(await rootBundle.loadString('assets/photos.json')) as Map<String, dynamic>;
    photos = {for (final e in ph.entries) e.key: Photo.depuis(Map<String, dynamic>.from(e.value as Map))};
    fiches = jsonDecode(await rootBundle.loadString('assets/fiches.json')) as Map<String, dynamic>;
    salle = Salle.depuis(jsonDecode(await rootBundle.loadString('assets/salle.json')) as Map<String, dynamic>);
    /* aliments, recettes et prix de l'onglet Repas (outils/exporter-repas.mjs) */
    chargerDonneesRepas(jsonDecode(await rootBundle.loadString('assets/repas.json')) as Map<String, dynamic>);
    /* Soin & mobilité et Oxa Street de « Plus d'entraînements » (outils/exporter-entrainements.mjs) */
    final en = jsonDecode(await rootBundle.loadString('assets/entrainements.json')) as Map<String, dynamic>;
    chargerSoin(en);
    chargerStreet(en);
  }

  /// Envoie le code à six chiffres. Pas de création de compte ici : on retrouve celui du site.
  Future<String?> demanderCode(String mail) async {
    final m = mail.trim().toLowerCase();
    if (!valideMail(m)) return "Cette adresse n'a pas l'air valide.";
    try {
      await _c.auth.signInWithOtp(email: m, shouldCreateUser: false);
      return null;
    } catch (e) {
      return messageErreur(e, contexte: 'recup');
    }
  }

  Future<String?> validerCode(String mail, String code) async {
    final k = code.replaceAll(RegExp(r'\D'), '');
    if (k.length != 6) return 'Le code fait six chiffres.';
    try {
      final r = await _c.auth.verifyOTP(email: mail.trim().toLowerCase(), token: k, type: OtpType.email);
      if (r.user == null) return messageErreur(null, contexte: 'code');
      await recharger();
      return null;
    } catch (e) {
      return messageErreur(e, contexte: 'code');
    }
  }

  /// Crée le compte, comme « Créer mon compte » sur le site : connexion sans mot de passe, document du
  /// compte rangé dans « etats » (mode Suivi, Mes séances vide), puis l'adresse rattachée si elle est
  /// donnée (un code part tout de suite). Renvoie un message d'erreur, ou null. Un avertissement
  /// éventuel (adresse pas rattachée) est dans [avertissement].
  Future<String?> creerCompte(String pseudoSaisi, String mailSaisi) async {
    final p = pseudoPropre(pseudoSaisi);
    final m = mailSaisi.trim().toLowerCase();
    final err = erreurInscription(p, m, valideMail);
    if (err != null) return err;
    avertissement = null;
    enInscription = true;
    try {
      final r = await _c.auth.signInAnonymously();
      if (r.user == null) throw const AuthException('anonyme');
    } catch (e) {
      enInscription = false;
      final t = messageErreur(e, contexte: 'connexion');
      return t.startsWith('Envoi impossible') ? "Le serveur n'accepte pas de nouveau compte pour l'instant. Réessaie un peu plus tard." : t;
    }
    final doc = documentNouveauCompte();
    try {
      await _c.from('etats').upsert({
        'user_id': _c.auth.currentUser!.id,
        'pseudo': p,
        'etat': doc,
        'maj': DateTime.now().toUtc().toIso8601String(),
        'source': 'appli',
      });
    } catch (e) {
      /* Sans document, le compte serait vide partout : on referme la session pour repartir proprement. */
      enInscription = false;
      try {
        await _c.auth.signOut();
      } catch (_) {}
      return 'Création impossible : vérifie ta connexion et réessaie.';
    }
    etat = Etat.depuis(doc);
    pseudo = p;
    guideOuvert = false;
    if (m.isNotEmpty) avertissement = await rattacherAdresse(m);
    if (adresseAConfirmer == null) enInscription = false;
    notifyListeners();
    return null;
  }

  /// Message à montrer une fois le compte créé (adresse pas rattachée), ou null.
  String? avertissement;

  /// Rattache une adresse au compte : un code à six chiffres y est envoyé. Renvoie un message d'erreur, ou null.
  Future<String?> rattacherAdresse(String mailSaisi) async {
    final m = mailSaisi.trim().toLowerCase();
    if (!valideMail(m)) return "Cette adresse n'a pas l'air valide.";
    try {
      await _c.auth.updateUser(UserAttributes(email: m));
      _adresseDemandee = m;
      notifyListeners();
      return null;
    } catch (e) {
      if (RegExp(r'already|registered|exists', caseSensitive: false).hasMatch(e is AuthException ? e.message : '$e')) {
        return 'Cette adresse est déjà celle d\'un autre compte Oxa. Pour l\'ouvrir, déconnecte-toi puis « J\'ai déjà un compte ».';
      }
      return "Ton compte est créé, mais l'adresse n'a pas pu y être rattachée. Tu peux réessayer depuis Profil.";
    }
  }

  /// Confirme l'adresse avec le code reçu (comme SaisieCodeMail du site). Renvoie un message d'erreur, ou null.
  Future<String?> confirmerAdresse(String code) async {
    final m = adresseAConfirmer;
    final k = code.replaceAll(RegExp(r'\D'), '');
    if (m == null) return 'Aucune adresse à confirmer.';
    if (k.length != 6) return 'Le code fait six chiffres.';
    try {
      await _c.auth.verifyOTP(email: m, token: k, type: OtpType.emailChange);
      try {
        await _c.auth.refreshSession();
      } catch (_) {}
      _adresseDemandee = null;
      enInscription = false;
      notifyListeners();
      return null;
    } catch (e) {
      return messageErreur(e, contexte: 'code');
    }
  }

  /// Fin de l'inscription sans confirmer l'adresse : le code reste à saisir dans Profil.
  void finirInscription() {
    enInscription = false;
    notifyListeners();
  }

  /// Relit l'état du compte sur le serveur.
  Future<void> recharger() async {
    final u = _c.auth.currentUser;
    if (u == null) return;
    charge = true;
    erreur = null;
    notifyListeners();
    try {
      final d = await _c.from('etats').select('etat,pseudo').eq('user_id', u.id).maybeSingle();
      etat = Etat.depuis(d?['etat'] is Map ? Map<String, dynamic>.from(d!['etat'] as Map) : null);
      pseudo = (d?['pseudo'] as String?) ?? '';
      try {
        guideOuvert = await _c.rpc('guide_autorise') == true;
      } catch (_) {}
    } catch (e) {
      erreur = 'Impossible de lire ton compte. Vérifie ta connexion et réessaie.';
    }
    charge = false;
    notifyListeners();
  }

  /// Relit le document du compte sur le serveur, le modifie avec [changer] et le renvoie : rien de ce
  /// qu'un autre appareil a écrit entre-temps ne se perd. [changer] renvoie le document à écrire, ou
  /// un message d'erreur (String) pour ne rien écrire.
  Future<String?> _modifier(Object Function(Map<String, dynamic> doc) changer) async {
    final u = _c.auth.currentUser;
    if (u == null) return 'Tu as été déconnecté. Reconnecte-toi pour continuer.';
    final d = await _c.from('etats').select('etat,pseudo').eq('user_id', u.id).maybeSingle();
    if (d == null || d['etat'] is! Map) return 'Ton compte est introuvable sur le serveur.';
    final r = changer(Map<String, dynamic>.from(d['etat'] as Map));
    if (r is String) return r;
    final doc = r as Map<String, dynamic>;
    final p = (d['pseudo'] as String?) ?? '';
    await _c.from('etats').upsert({
      'user_id': u.id,
      if (p.isNotEmpty) 'pseudo': p,
      'etat': doc,
      'maj': DateTime.now().toUtc().toIso8601String(),
    });
    etat = Etat.depuis(doc);
    notifyListeners();
    return null;
  }

  /// Range la séance faite dans le compte. Renvoie un message d'erreur, ou null si c'est fait.
  Future<String?> enregistrer(int i, String signature, List<Journal?> journaux, {int? min}) async {
    if (_c.auth.currentUser == null) return 'Tu as été déconnecté. Reconnecte-toi pour enregistrer ta séance.';
    try {
      return await _modifier((doc) {
        final actuel = Etat.depuis(doc);
        if (i >= actuel.seances.length || actuel.seances[i]?.signature != signature) {
          return 'Cette séance a été modifiée sur le site entre-temps : enregistrement impossible.';
        }
        return enregistrerSeance(doc, i, journaux, catalogue, min: min);
      });
    } catch (e) {
      return 'Enregistrement impossible : vérifie ta connexion et réessaie. Ta séance est gardée sur ce téléphone.';
    }
  }

  /// Ajoute une séance à « Mes séances ». Renvoie un message d'erreur, ou null si c'est fait.
  Future<String?> creerSeance(String nom, List<String> ids, {List<Map<String, dynamic>?>? reglages, List<Map<String, dynamic>>? blocs}) async {
    try {
      return await _modifier((doc) => seances.creerSeance(doc, nom, ids, catalogue, reglages: reglages, blocs: blocs));
    } catch (e) {
      return 'Enregistrement impossible : vérifie ta connexion et réessaie.';
    }
  }

  /// Range une séance construite par Oxa (lib/logique/seances.dart, ajouterSeanceOxa) et renvoie son index,
  /// ou un message d'erreur.
  Future<({String? err, int? i})> ajouterSeanceOxa(String nom, List<Map<String, dynamic>> ex,
      {required List<String> m, required int duree, required int obj, bool garder = false, String? pour, String? auj, List<String> avisIgnores = const []}) async {
    int? i;
    try {
      final err = await _modifier((doc) {
        final r = seances.ajouterSeanceOxa(doc, nom, ex, m: m, duree: duree, obj: obj, garder: garder, pour: pour, auj: auj, avisIgnores: avisIgnores);
        i = r.i;
        return r.doc;
      });
      return (err: err, i: err == null ? i : null);
    } catch (e) {
      return (err: 'Enregistrement impossible : vérifie ta connexion et réessaie.', i: null);
    }
  }

  /// Modifie la séance `i`, si elle n'a pas changé sur le site entre-temps (`signature`).
  Future<String?> modifierSeance(int i, String signature, String nom, List<seances.ExModifie> ex, {List<Map<String, dynamic>>? blocs}) async {
    try {
      return await _modifier((doc) {
        final actuel = Etat.depuis(doc);
        if (i >= actuel.seances.length || actuel.seances[i]?.signature != signature) {
          return 'Cette séance a été modifiée sur le site entre-temps. Rouvre-la pour repartir de la dernière version.';
        }
        return seances.modifierSeance(doc, i, nom, ex, catalogue, blocs: blocs);
      });
    } catch (e) {
      return 'Enregistrement impossible : vérifie ta connexion et réessaie.';
    }
  }

  /// Change le document du compte avec [changer] (cardio fait ou enregistré, séance programmée…) : le document
  /// est relu juste avant, seul ce que [changer] touche est modifié. Renvoie un message d'erreur, ou null.
  Future<String?> changer(Object Function(Map<String, dynamic> doc) changer, {String echec = 'Enregistrement impossible : vérifie ta connexion et réessaie.'}) async {
    try {
      return await _modifier(changer);
    } catch (e) {
      return echec;
    }
  }

  /// Lit un défi suivi (A.defis) sur le serveur, avec son classement (fonction lire_defi du site).
  Future<Defi?> lireDefi(String code) async {
    try {
      return Defi.depuis(await _c.rpc('lire_defi', params: {'p_code': code}));
    } catch (_) {
      return null;
    }
  }

  /* ---------------- partager et importer une séance (Mes séances), comme web/lib/store.ts ---------------- */

  /// Publie une séance sous un code de cinq caractères (quatre essais en cas de collision).
  Future<({String? code, String? erreur})> _publier(String nom, List<Map<String, dynamic>> ex) async {
    final u = _c.auth.currentUser;
    if (u == null) return (code: null, erreur: 'Le partage demande un compte.');
    var err = '';
    for (var essai = 0; essai < 4; essai++) {
      final x = nouveauCode();
      try {
        await _c.from('seances_partagees').insert({'code': x, 'nom': nom.length > 60 ? nom.substring(0, 60) : nom, 'auteur': u.id, 'ex': ex});
        return (code: x, erreur: null);
      } catch (e) {
        err = e is PostgrestException ? e.message : '$e';
      }
    }
    return (code: null, erreur: 'Partage impossible : ${err.isEmpty ? 'réessaie' : err}');
  }

  /// Le code de partage de la séance `i` (créé s'il n'existe pas encore). `avertissement` : les blocs cardio
  /// n'ont pas pu suivre (séance trop longue).
  Future<({String? code, String? erreur, String? avertissement})> partager(int i) async {
    final s = etat != null && i >= 0 && i < etat!.seances.length ? etat!.seances[i] : null;
    if (s == null) return (code: null, erreur: 'Séance introuvable.', avertissement: null);
    if (s.code != null) return (code: s.code, erreur: null, avertissement: null);
    final enc = partage.encoderSeance(s);
    final r = await _publier(s.nom, enc.ex);
    if (r.code == null) return (code: null, erreur: r.erreur, avertissement: null);
    await changer((doc) => partage.noterCode(doc, i, r.code!));
    return (
      code: r.code,
      erreur: null,
      avertissement: enc.blocsLaisses ? "Séance trop longue : les blocs cardio n'ont pas pu être joints au partage." : null,
    );
  }

  /// Le code de partage de la séance cardio `i` (SEANCES_CARDIO).
  Future<({String? code, String? erreur})> partagerCardio(int i) async {
    final l = etat?.seancesCardio ?? const [];
    final s = i >= 0 && i < l.length ? SeanceCardio.depuis(l[i]) : null;
    if (s == null) return (code: null, erreur: 'Séance introuvable.');
    if (s.code != null) return (code: s.code, erreur: null);
    final r = await _publier(s.nom, encoderCardio(s));
    if (r.code != null) await changer((doc) => partage.noterCode(doc, i, r.code!, cardio: true));
    return r;
  }

  /// Importe la séance partagée sous ce code (lire_seance). Renvoie l'import, ou un message d'erreur (String).
  Future<Object> importer(String brut) async {
    final code = partage.codeSaisi(brut);
    if (code.length < 4) return 'Le code fait cinq caractères.';
    if (_c.auth.currentUser == null) return "L'import demande une connexion.";
    try {
      final r = await _c.rpc('lire_seance', params: {'p_code': code});
      final ligne = r is List ? (r.isEmpty ? null : r.first) : r;
      if (ligne is! Map) return 'Aucune séance ne correspond au code $code.';
      partage.Import? fait;
      final err = await _modifier((doc) {
        final x = partage.importerSeance(doc, ligne['nom'], ligne['ex'], catalogue);
        if (x is String) return x;
        fait = x as partage.Import;
        return x.doc;
      });
      return err ?? fait!;
    } catch (e) {
      return 'Import impossible : ${e is PostgrestException ? e.message : 'vérifie ta connexion et réessaie.'}';
    }
  }

  /* ---------------- défis entre amis (Progrès), comme web/lib/defis.ts ---------------- */

  String get _pseudoDefi {
    final p = sansBalise(pseudo.isEmpty ? 'Moi' : pseudo);
    return p.isEmpty ? 'Moi' : (p.length > 40 ? p.substring(0, 40) : p);
  }

  /// Crée un défi (quatre essais si le code existe déjà), le suit et envoie mon score.
  Future<({Defi? defi, String? erreur})> creerDefi(String nom, TypeDefi type, int cible, int semaines) async {
    if (_c.auth.currentUser == null) return (defi: null, erreur: 'Les défis demandent un compte.');
    final debut = jourDe(DateTime.now()), fin = finDe(debut, semaines);
    final n = sansBalise(nom).trim();
    var err = '';
    for (var essai = 0; essai < 4; essai++) {
      final code = nouveauCode();
      try {
        final r = await _c.rpc('creer_defi', params: {
          'p_code': code, 'p_nom': n.isEmpty ? 'Défi' : (n.length > 60 ? n.substring(0, 60) : n), 'p_type': type.name, 'p_cible': cible,
          'p_debut': debut, 'p_fin': fin, 'p_pseudo': _pseudoDefi,
        });
        final d = Defi.depuis(r);
        if (d == null) return (defi: null, erreur: 'Création impossible : réessaie.');
        await changer((doc) => suivreDefi(doc, code));
        return (defi: await envoyerScore(d), erreur: null);
      } catch (e) {
        err = e is PostgrestException ? e.message : '$e';
        if (!RegExp('duplicate|unique', caseSensitive: false).hasMatch(err)) break;
      }
    }
    return (defi: null, erreur: err.contains('trop de défis') ? 'Tu as déjà 10 défis en cours.' : 'Création impossible : ${err.isEmpty ? 'réessaie' : err}');
  }

  /// Rejoint un défi par son code, le suit et envoie mon score.
  Future<({Defi? defi, String? erreur})> rejoindreDefi(String brut) async {
    final code = codePropre(brut);
    if (code.length != 5) return (defi: null, erreur: 'Le code fait cinq caractères.');
    if (_c.auth.currentUser == null) return (defi: null, erreur: 'Les défis demandent un compte.');
    try {
      final d = Defi.depuis(await _c.rpc('rejoindre_defi', params: {'p_code': code, 'p_pseudo': _pseudoDefi}));
      if (d == null) return (defi: null, erreur: 'Aucun défi ne correspond au code $code.');
      await changer((doc) => suivreDefi(doc, code));
      return (defi: await envoyerScore(d), erreur: null);
    } catch (e) {
      final m = e is PostgrestException ? e.message : '$e';
      return (defi: null, erreur: m.contains('complet') ? 'Ce défi est complet (50 participants).' : 'Impossible de rejoindre : $m');
    }
  }

  /// Quitte un défi (sur le serveur, puis A.defis).
  Future<String?> quitterDefi(String code) async {
    try {
      await _c.rpc('quitter_defi', params: {'p_code': code});
    } catch (_) {}
    return changer((doc) => oublierDefi(doc, code), echec: 'Impossible de quitter le défi : vérifie ta connexion et réessaie.');
  }

  /// Mon score, calculé sur l'historique, envoyé s'il a changé (défi en cours ou fini d'hier) ; un défi réussi est
  /// noté une fois (A.defisOk). Renvoie le défi à jour.
  Future<Defi> envoyerScore(Defi d) async {
    final e = etat;
    if (e == null || _c.auth.currentUser == null) return d;
    final auj = jourDe(DateTime.now()), score = scoreDe(e, d.type, d.debut, d.fin);
    var x = d;
    if (scoreAEnvoyer(d, score, auj)) {
      try {
        await _c.rpc('maj_score', params: {'p_code': d.code, 'p_score': score});
        x = avecMonScore(d, score);
      } catch (_) {}
    }
    if (noterReussite({'A': etat?.a ?? const <String, dynamic>{}}, x, auj) != null) {
      await changer((doc) => noterReussite(doc, x, auj) ?? doc);
    }
    return x;
  }

  /// Supprime la séance `i`, si elle n'a pas changé sur le site entre-temps (`signature`).
  Future<String?> supprimerSeance(int i, String signature) async {
    try {
      final err = await _modifier((doc) {
        final actuel = Etat.depuis(doc);
        if (i >= actuel.seances.length || actuel.seances[i]?.signature != signature) {
          return 'Cette séance a été modifiée sur le site entre-temps : suppression annulée.';
        }
        return seances.supprimerSeance(doc, i);
      });
      final uid = idUtilisateur;
      if (err == null && uid != null) await Brouillons.oublier(uid, i);
      return err;
    } catch (e) {
      return 'Suppression impossible : vérifie ta connexion et réessaie.';
    }
  }

  /// Retire la séance `s` du jour `d` de l'historique (« Retirer de mon historique » du site).
  /// Le document est relu juste avant : seule cette séance change.
  Future<String?> retirerDeHistorique(String d, String s) async {
    try {
      return await _modifier((doc) => retirer.retirerDeHistorique(doc, d, s));
    } catch (e) {
      return 'Retrait impossible : vérifie ta connexion et réessaie.';
    }
  }

  /// Règle l'objectif de séances par semaine (A.objHebdo, 1 à 6), comme la feuille Objectif du site.
  /// Le document est relu juste avant : seul l'objectif change.
  Future<String?> reglerObjectif(int n) async {
    try {
      return await _modifier((doc) => progres.reglerObjectif(doc, n));
    } catch (e) {
      return 'Changement impossible : vérifie ta connexion et réessaie.';
    }
  }

  /// Note la pesée du jour (A.poids, et le poids du Profil), comme « Noter » dans Progrès sur le site.
  /// Le document est relu juste avant : seul A change.
  Future<String?> noterPoids(num kg) async {
    try {
      return await _modifier((doc) => poids.noterPoids(doc, jourDe(DateTime.now()), kg));
    } catch (e) {
      return 'Pesée non notée : vérifie ta connexion et réessaie.';
    }
  }

  /// Passe le compte en mode Suivi ou Guidé, comme le Profil du site (A.mode, et la carte
  /// d'explication du mode Suivi déjà vue). Changer ne perd rien : les données sont les mêmes.
  Future<String?> changerMode(Mode m) async {
    try {
      return await _modifier((doc) {
        final a = Map<String, dynamic>.from((doc['A'] as Map?) ?? const {});
        a['mode'] = m == Mode.suivi ? 'suivi' : 'guide';
        a['carteSuivi'] = true;
        return {...doc, 'A': a};
      });
    } catch (e) {
      return 'Changement impossible : vérifie ta connexion et réessaie.';
    }
  }

  /// Règle le matériel du Profil (lib/logique/materiel.dart : choisirLieu, basculerBarre…), comme
  /// Profil › Mon matériel du site. Le document est relu juste avant : seul ce réglage change.
  Future<String?> reglerProfil(Map<String, dynamic> Function(Map<String, dynamic> doc) changer) async {
    try {
      return await _modifier(changer);
    } catch (e) {
      return 'Changement impossible : vérifie ta connexion et réessaie.';
    }
  }

  /// Règle le sexe du Profil (A.sexe), qui choisit aussi le corps affiché, comme ChoixSilhouette du site.
  Future<String?> reglerSexe(int v) => reglerProfil((doc) => materiel.reglerSexe(doc, v));

  /// Supprime le compte pour de bon (fonction Edge « oublier », comme « Tout effacer » sur le site) :
  /// le compte et tout ce qu'il contient, sur le serveur, puis ce qui reste sur ce téléphone.
  /// Le compte n'est déclaré supprimé que si le serveur l'a confirmé. Renvoie un message d'erreur, ou null.
  Future<String?> supprimerCompte() async {
    final uid = idUtilisateur;
    if (uid == null || session == null) return 'Tu as été déconnecté. Reconnecte-toi pour supprimer ton compte.';
    try {
      final r = await _c.functions.invoke('oublier', body: const <String, dynamic>{});
      if (r.status != 200) throw Exception('oublier ${r.status}');
    } catch (e) {
      return "La suppression n'a pas pu être confirmée par le serveur : rien n'a été effacé. Vérifie ta connexion et réessaie.";
    }
    await Brouillons.toutOublier(uid);
    await deconnecter();
    return null;
  }

  Future<void> deconnecter() async {
    /* Compte déjà supprimé ou réseau coupé : la session de ce téléphone est fermée quand même. */
    try {
      await _c.auth.signOut();
    } catch (_) {}
    etat = null;
    pseudo = '';
    guideOuvert = false;
    enInscription = false;
    miseEnRouteDemandee = false;
    miseEnRouteVue = false;
    _adresseDemandee = null;
    avertissement = null;
    notifyListeners();
  }
}
