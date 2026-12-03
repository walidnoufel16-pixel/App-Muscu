/* Rôle d'un exercice : Base, Complément, Isolation ou Gainage, comme web/lib/logic/roles.ts (audit coach du
   13 novembre 2026), avec les mêmes cas de test. Une seule source pour « polyarticulaire » : le générateur
   de séance (assistant.dart) et les exercices rangés par rôle (muscles_du_jour.dart). Logique pure. */
import 'modele.dart';
import 'progres.dart' show pat2musc;

/// Exercice de la bibliothèque Soin & mobilité (estSoin de web/lib/data/soin.ts).
bool estSoin(Exercice? x) => x != null && (x.soin || x.pat == 'soin');

const _polyOui = {'sdts', 'sql', 'rwm', 'tbarp', 'rkp'};
const _polyNon = {'scap', 'elf', 'scappu', 'trxy', 'trxt', 'curlpc', 'pull'};
const explosifs = {'pp', 'pompp', 'jsq', 'ktj', 'fsaut', 'bondl', 'grenou', 'sautl', 'burpsl', 'kbsw', 'kbthr'};
const portes = {'ferm', 'trpush', 'trpull'};
const _sansRole = {'kbtgu', 'kbwm', 'mclimb', 'trxmc', 'corde'};
const _complements = {
  'fe', 'fb', 'bul', 'ferh', 'bulsm', 'mont', 'montb', 'fepc',
  'dci', 'dhi', 'dcism', 'chpi', 'pompe',
  'rw', 'rh', 'tps', 'rw2', 'rwapp', 'rwm', 'tbarp', 'seal', 'tps1', 'landr', 'rwsu', 'rwhm', 'tbar', 'kbrw', 'kbrw2',
};
const _tronc = ['ae', 'ft', 'lo'];

/// Plusieurs articulations et plusieurs muscles qui comptent, hors gainage (estPoly du site).
bool estPoly(String id, Map<String, Exercice> cat) {
  if (_polyOui.contains(id)) return true;
  if (_polyNon.contains(id)) return false;
  final x = cat[id];
  return x?.pat2 != null && !_tronc.contains(x!.pat) && !['avb', 'tra', 'add', 'mol'].contains(pat2musc[x.pat2]);
}

/// Rôle d'un exercice : 'b' base, 'c' complément, 'i' isolation, 'g' gainage, ou null (cardio, soin,
/// explosif, porté). Avec `muscle` : une base qui ne le travaille qu'en second y compte comme complément.
String? roleDe(String id, Map<String, Exercice> cat, [String? muscle]) {
  final x = cat[id];
  if (x == null || estSoin(x) || x.pat == 'ca' || x.ch == 'dist' || explosifs.contains(id) || portes.contains(id) || _sansRole.contains(id)) {
    return null;
  }
  if (_tronc.contains(x.pat) && !_polyOui.contains(id)) return 'g';
  if (!estPoly(id, cat)) return 'i';
  final base = _complements.contains(id) ? 'c' : 'b';
  if (muscle != null && pat2musc[x.pat] != muscle && x.pat2 != null && pat2musc[x.pat2] == muscle) return 'c';
  return base;
}


/// Une case du gabarit accepte-t-elle cet exercice ? Base ← Base ou Complément ;
/// Complément ← Complément ou Base ; Isolation ← Isolation ; Gainage ← Gainage.
bool convientA(String caseRole, String id, Map<String, Exercice> cat, [String? muscle]) {
  final r = roleDe(id, cat, muscle);
  if (r == null) return false;
  if (caseRole == 'b' || caseRole == 'c') return r == 'b' || r == 'c';
  return r == caseRole;
}

/// Rang dans la musculation : explosifs (à faire frais), Base, Complément, Isolation, Gainage, portés.
int rang(String id, Map<String, Exercice> cat, [String? ro]) {
  if (explosifs.contains(id)) return 0;
  if (portes.contains(id)) return 5;
  final r = ro ?? roleDe(id, cat);
  return r == 'b'
      ? 1
      : r == 'c'
      ? 2
      : r == 'g'
      ? 4
      : 3;
}
