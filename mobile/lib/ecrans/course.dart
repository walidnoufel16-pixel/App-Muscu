/* Oxa Run, comme sur le site : la rubrique (web/components/repere/course.tsx, VueCourse), le questionnaire
   (QuestionnaireCourse), le plan et ses séances (web/app/entrainement/course/page.tsx) et la saisie d'une sortie
   (SaisieSortie). Logique : lib/logique/course.dart.
   Une seule porte : la rubrique « Oxa Run » de « Plus d'entraînements » (deux modes). Le questionnaire s'ouvre
   depuis la rubrique (créer) ou depuis le plan (modifier). Une sortie se note dans le plan : « Sortie libre », ou
   « Noter » sur une séance du plan (après le minuteur, la durée est proposée). Rien d'autre dans l'appli ne
   saisit de sortie ; elles comptent ensuite dans l'accueil, la récupération, l'agenda et les défis. */
import 'package:flutter/services.dart' show FilteringTextInputFormatter, HapticFeedback, LengthLimitingTextInputFormatter, TextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../donnees/compte.dart';
import '../logique/cardio.dart' show Phase, TypePhase, dureeTotale, mmss;
import '../logique/course.dart';
import '../logique/mode.dart' show dateDe, decaler, jourDe;
import '../logique/variantes.dart' show dispoDeclare;
import 'cardio.dart' show EcranMinuteur;
import 'plus_entrainements.dart' show ouvrirSeance;

const _mois = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
const _moisCourts = ['janv', 'févr', 'mars', 'avr', 'mai', 'juin', 'juil', 'août', 'sept', 'oct', 'nov', 'déc'];
const _joursLongs = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
const _joursCourts = ['lun', 'mar', 'mer', 'jeu', 'ven', 'sam', 'dim'];

/// « 7 mars ».
String _court(String j) => '${dateDe(j).day} ${_moisCourts[dateDe(j).month - 1]}';

/// « dimanche 7 mars ».
String _long(String j) {
  final d = dateDe(j);
  return '${_joursLongs[d.weekday - 1]} ${d.day} ${_mois[d.month - 1]}';
}

/// « 12,5 ».
String _km(num km) => js(jr(km * 10) / 10).replaceFirst('.', ',');

String _jJ(int J) => J > 0 ? (J == 1 ? 'J-1' : 'J-$J') : (J == 0 ? "C'est aujourd'hui" : 'Course passée');

const _run = Color(0xFF9A4A1C);

IconData _icone(String type) => switch (type) {
      'seuil' || 'vma' || 'allure' => Icons.timer_outlined,
      'course' => Icons.sports_score,
      'renfo' => Icons.fitness_center,
      'hyrox' => Icons.bolt,
      _ => Icons.directions_run,
    };

/// Le plan en cours (null : aucun), avec ses semaines calculées sur la forme du moment.
({PlanCourse c, List<SemaineCourse> P, List<Sortie> S, num V})? _plan(Compte compte, String auj) {
  final e = compte.etat;
  final c = PlanCourse.depuis(e?.course);
  if (e == null || c == null) return null;
  final S = sortiesDe(e.sorties);
  final V = vdotActuel(c, S, auj);
  return (c: c, P: genererPlan(c, V), S: S, V: V);
}

bool Function(String id) _dispo(Compte compte) => (id) => dispoDeclare(compte.etat?.a ?? const {}, id, compte.catalogue);

void _snack(BuildContext context, String texte) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(texte), duration: const Duration(seconds: 6)));

Widget _eyebrow(BuildContext context, String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(t.toUpperCase(),
          style: TextStyle(fontSize: 12, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
    );

/* ---------------- la rubrique ---------------- */

const _sortiesPlan = [
  ('Footing', 'En endurance, à une allure où tu peux parler. La base de 80 % de ton plan.'),
  ('Lignes droites', 'Quelques accélérations de 20 s après un footing, pour courir vite sans te fatiguer.'),
  ('Seuil', 'Des blocs de quelques minutes à une allure soutenue mais tenable.'),
  ('Fractionné', 'Des efforts courts et rapides, pour faire monter ta vitesse.'),
  ('Sortie longue', "La plus longue de la semaine, en douceur. Elle augmente de 10 % au plus d'une semaine à l'autre."),
  ('Allure spécifique', 'Des blocs à ton allure du jour J, pour qu\'elle devienne naturelle.'),
  ('Renfo du coureur', '25 minutes de renforcement pour courir mieux et éviter les blessures.'),
  ('Course + ateliers', 'Hyrox : des tours de course suivis d\'un atelier (SkiErg, traîneau, burpees, wall balls…), jusqu\'à la simulation complète.'),
];

/// La rubrique Oxa Run : ton plan s'il y en a un, sinon de quoi en préparer un ; les séances qu'il contient.
class EcranCourse extends StatelessWidget {
  const EcranCourse({super.key, required this.compte});
  final Compte compte;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Oxa Run', style: TextStyle(fontWeight: FontWeight.w700))),
      body: ListenableBuilder(
        listenable: compte,
        builder: (context, _) {
          final auj = aujourdhui();
          final x = _plan(compte, auj);
          final enCours = x != null && joursAvantCourse(x.c, auj) >= -7;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
            if (enCours) ...[
              _eyebrow(context, 'Ton plan'),
              _CartePlan(compte: compte, x: x!, auj: auj),
            ] else
              Container(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_run, Color(0xFF0A0A0C)]),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.directions_run, color: Colors.white, size: 36),
                  const SizedBox(height: 28),
                  const Text('Prépare une course', style: TextStyle(fontSize: 22, height: 1.15, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 6),
                  Text("10 km, semi-marathon, marathon ou Hyrox : un plan jusqu'au jour J, avec tes allures calculées sur ton niveau.",
                      style: TextStyle(fontSize: 14, height: 1.45, color: Colors.white.withValues(alpha: 0.9))),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF0A0A0C)),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EcranQuestionnaireCourse(compte: compte))),
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: const Text('Créer mon plan'),
                  ),
                ]),
              ),
            const SizedBox(height: 16),
            /* les types de séances d'un plan : à déplier */
            Container(
              decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(20)),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                title: const Text("Les séances d'un plan", style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                shape: const Border(),
                collapsedShape: const Border(),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(color: c.primaryContainer.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(14)),
                    child: const Text("Les séances qu'un plan enchaîne jusqu'au jour J.", style: TextStyle(fontSize: 13, height: 1.4)),
                  ),
                  for (final (n, d) in _sortiesPlan)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(11)),
                          child: Icon(Icons.directions_run, size: 20, color: c.onPrimaryContainer),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(n, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                            Text(d, style: TextStyle(fontSize: 12.5, height: 1.35, color: c.onSurfaceVariant)),
                          ]),
                        ),
                      ]),
                    ),
                ],
              ),
            ),
          ]);
        },
      ),
    );
  }
}

/// La carte du plan en cours : distance, compte à rebours, semaine et prochaine séance.
class _CartePlan extends StatelessWidget {
  const _CartePlan({required this.compte, required this.x, required this.auj});
  final Compte compte;
  final ({PlanCourse c, List<SemaineCourse> P, List<Sortie> S, num V}) x;
  final String auj;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final p = x.c, J = joursAvantCourse(p, auj), k = semaineDe(p, auj, x.P.length), W = x.P[k];
    final prochaine = [for (final (j, s) in W.seances.indexed) if (s.type != 'renfo' && !faite(x.S, k, j)) s].firstOrNull;
    final pause = enPause(p), avant = auj.compareTo(p.debut) < 0;
    final quand = J > 0 ? (J == 1 ? 'J-1' : 'J-$J') : (J == 0 ? "c'est aujourd'hui" : 'terminé');
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EcranPlanCourse(compte: compte))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(20)),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(16)),
            child: Icon(pause ? Icons.pause_circle : Icons.directions_run, size: 28, color: c.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${distances[p.obj]!.nom} · $quand', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              Text(
                pause
                    ? 'Plan en pause'
                    : avant
                        ? 'Le plan démarre lundi'
                        : 'Semaine ${k + 1}/${x.P.length} · ${nomsPhase[W.phase]}${prochaine != null ? ' · prochaine : ${prochaine.titre.toLowerCase()}' : ' · semaine bouclée'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant),
              ),
            ]),
          ),
          Icon(Icons.chevron_right, color: c.onSurfaceVariant),
        ]),
      ),
    );
  }
}

/* ---------------- le questionnaire ---------------- */

/// Créer un plan (ou, avec `modif`, changer les réglages du plan en cours : sorties notées, pauses et allègements
/// sont gardés).
class EcranQuestionnaireCourse extends StatefulWidget {
  const EcranQuestionnaireCourse({super.key, required this.compte, this.modif = false, this.auj});
  final Compte compte;
  final bool modif;

  /// Aujourd'hui (pour les tests) ; par défaut, la date du téléphone.
  final String? auj;

  @override
  State<EcranQuestionnaireCourse> createState() => _EcranQuestionnaireCourseState();
}

class _EcranQuestionnaireCourseState extends State<EcranQuestionnaireCourse> {
  late final String auj = widget.auj ?? aujourdhui();
  late final PlanCourse? ex = widget.modif ? PlanCourse.depuis(widget.compte.etat?.course) : null;
  late String obj = ex?.obj ?? 'semi';
  late String cat = ex?.cat ?? 'h';
  late bool salle = ex?.salle ?? (((widget.compte.etat?.a['materiel'] as num?) ?? 0) == 0);
  late String date = ex?.date ?? decaler(auj, 7 * 14);
  late bool debutant = ex != null && ex!.ref == null;
  late bool marche = ex?.marche ?? false;
  late num refKm = ex?.ref?.km ?? 10;
  late final h = TextEditingController(text: (ex?.ref?.sec ?? 0) >= 3600 ? '${(ex!.ref!.sec / 3600).floor()}' : '');
  late final m = TextEditingController(text: ex?.ref != null ? '${((ex!.ref!.sec % 3600) / 60).floor()}' : '');
  late final s = TextEditingController(text: ex?.ref != null ? jr(ex!.ref!.sec % 60).toString().padLeft(2, '0') : '');
  late int jours = ex?.jours ?? 4;
  late List<int> jsem = ex?.jsem != null && ex!.jsem!.length == jours ? [...ex!.jsem!] : joursParDefaut(jours);
  late int renfo = ex?.renfo ?? 1;
  bool _envoi = false;

  bool get hyrox => obj == 'hyrox';

  @override
  void dispose() {
    h.dispose();
    m.dispose();
    s.dispose();
    super.dispose();
  }

  int get _sec => (refKm > 10 ? (int.tryParse(h.text) ?? 0) * 3600 : 0) + (int.tryParse(m.text) ?? 0) * 60 + (int.tryParse(s.text) ?? 0);
  Chrono? get _ref => debutant || _sec < 600 ? null : (km: refKm, sec: _sec);

  Map<String, dynamic> _reglages(String debut) => {
        'obj': obj,
        'date': date,
        'debut': debut,
        'jours': jours,
        'renfo': renfo,
        'ref': _ref == null ? null : {'km': _ref!.km, 'sec': _ref!.sec},
        'marche': debutant && marche,
        'jsem': jsem,
        if (hyrox) ...{'cat': cat, 'salle': salle},
      };

  Future<void> _valider() async {
    final compte = widget.compte, cal = calendrier(obj, date, auj);
    if (ex == null && compte.etat?.course != null) {
      final ancien = PlanCourse.depuis(compte.etat!.course);
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Remplacer ta préparation en cours ?'),
          content: Text('Ton plan ${(distances[ancien?.obj]?.nom ?? '').toLowerCase()} sera remplacé. Tes sorties déjà notées restent dans ton historique.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remplacer')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _envoi = true);
    HapticFeedback.mediumImpact();
    final dispo = _dispo(compte);
    final String? err;
    if (ex != null) {
      err = await compte.changer((doc) => modifierPlanDoc(doc, _reglages(cal.debut), auj, dispo));
    } else {
      final plan = PlanCourse.depuis({..._reglages(cal.debut), 'pauses': [], 'ajust': {}, 'cree': auj})!;
      if (plan.marche != true) plan.marche = null;
      err = await compte.changer((doc) => creerPlanDoc(doc, plan, auj, dispo));
    }
    if (!mounted) return;
    setState(() => _envoi = false);
    if (err != null) return _snack(context, err);
    final nav = Navigator.of(context);
    _snack(context, ex != null ? 'Plan modifié : ${cal.semaines} semaines jusqu\'au jour J.' : 'Plan ${hyrox ? 'Hyrox' : distances[obj]!.nom.toLowerCase()} créé : ${cal.semaines} semaines');
    if (ex != null) {
      nav.pop();
    } else {
      nav.pushReplacement(MaterialPageRoute(builder: (_) => EcranPlanCourse(compte: compte)));
    }
  }

  Future<void> _choisirDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: dateDe(date),
      firstDate: dateDe(decaler(auj, 7)),
      lastDate: dateDe(decaler(auj, 7 * 60)),
      helpText: 'Date de la course',
    );
    if (d != null && mounted) setState(() => date = jourDe(d));
  }

  Widget _segments<T>(List<(T, String)> o, T v, void Function(T) changer) => SizedBox(
        width: double.infinity,
        child: SegmentedButton<T>(
          segments: [for (final (x, n) in o) ButtonSegment(value: x, label: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis))],
          selected: {v},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => changer(s.first)),
        ),
      );

  Widget _note(BuildContext context, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(t, style: TextStyle(fontSize: 12.5, height: 1.35, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );

  Widget _champ(TextEditingController t, String cle, String unite, String indice, int max) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: TextField(
            key: ValueKey('chrono-$cle'),
            controller: t,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(max)],
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            decoration: InputDecoration(hintText: indice, suffixText: unite, border: const OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final cal = calendrier(obj, date, auj);
    final alerte = date.compareTo(auj) > 0 ? avertissement(obj, _ref, cal.dispo) : 'Choisis une date de course à venir.';
    final V = vdotDe(_ref), A = allures(V), prevu = chronoPrevu(obj, V);
    final peut = date.compareTo(decaler(auj, 6)) > 0 && (debutant || _sec >= 600) && jsem.length == jours && !_envoi;
    Widget tuile(String n, String v) => Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
            Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ]),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(ex != null ? 'Modifier mon plan' : (hyrox ? 'Prépare ton Hyrox' : 'Prépare ta course'), style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          child: Text(
            ex != null
                ? 'Change tes réglages : tes sorties notées, tes pauses et ta progression sont gardées.'
                : hyrox
                    ? '8 × 1 km de course, chaque km suivi d\'un atelier.'
                    : 'Allures calculées sur ton niveau, montée progressive, affûtage avant le jour J.',
            style: TextStyle(fontSize: 14, height: 1.35, color: c.onSurfaceVariant),
          ),
        ),
        _eyebrow(context, 'Ta course'),
        _segments([for (final o in objectifs) (o, o == 'semi' ? 'Semi' : distances[o]!.nom)], obj, (v) => obj = v),
        if (hyrox) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final a in ateliers)
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text('${a.nom} ${a.unite == 'reps' ? '× ${a.dose}' : '${a.dose} m'}', style: const TextStyle(fontSize: 12.5)),
              ),
          ]),
        ],
        const SizedBox(height: 10),
        ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: c.outlineVariant)),
          title: const Text('Date de la course'),
          trailing: Text(_long(date), style: const TextStyle(fontWeight: FontWeight.w600)),
          onTap: _choisirDate,
        ),
        if (hyrox) ...[
          const SizedBox(height: 20),
          _eyebrow(context, 'Catégorie'),
          _segments([('h', 'Open hommes'), ('f', 'Open femmes')], cat, (v) => cat = v),
          _note(context, cat == 'h' ? "Charges des consignes : wall ball 6 kg, farmer's carry 2 × 24 kg, sac 20 kg." : "Charges des consignes : wall ball 4 kg, farmer's carry 2 × 16 kg, sac 10 kg."),
          const SizedBox(height: 16),
          _eyebrow(context, 'Machines'),
          _segments([(true, 'En salle'), (false, 'Sans machines')], salle, (v) => salle = v),
          _note(context, salle ? 'SkiErg, traîneau et rameur dans les séances, comme le jour J.' : 'Chaque machine (SkiErg, traîneau, rameur) est remplacée par un exercice sans matériel de salle.'),
        ],
        const SizedBox(height: 20),
        _eyebrow(context, hyrox ? 'Ton niveau en course' : 'Ton niveau'),
        _segments([(0, 'Chrono récent'), (1, 'Je débute'), (2, 'Pas encore 30 min')], marche ? 2 : (debutant ? 1 : 0), (v) {
          debutant = v >= 1;
          marche = v == 2;
        }),
        if (!debutant) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Ton meilleur temps des 3 derniers mois, sur :', style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
              const SizedBox(height: 8),
              _segments<num>([(5, '5 km'), (10, '10 km'), (21.0975, 'Semi')], refKm, (v) => refKm = v),
              const SizedBox(height: 10),
              Row(children: [
                if (refKm > 10) _champ(h, 'h', 'h', '1', 1),
                _champ(m, 'min', 'min', '50', 3),
                _champ(s, 's', 's', '00', 2),
              ]),
            ]),
          ),
        ] else
          _note(context, marche
              ? 'Les premières semaines alternent course et marche (1 min / 1 min au départ) ; tu cours 30 min d\'affilée vers la 7e semaine.'
              : 'Le plan part de footings courts et monte doucement. Tes allures se préciseront dès tes premières sorties.'),
        const SizedBox(height: 20),
        _eyebrow(context, hyrox ? 'Séances par semaine' : 'Sorties par semaine'),
        _segments([for (final j in [3, 4, 5]) (j, hyrox ? '$j' : '$j sorties')], jours, (v) {
          jours = v;
          jsem = joursParDefaut(v);
        }),
        const SizedBox(height: 14),
        _eyebrow(context, 'Tes jours'),
        Row(children: [
          for (var j = 0; j < 7; j++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Semantics(
                  label: _joursLongs[j],
                  selected: jsem.contains(j),
                  button: true,
                  child: InkWell(
                    key: ValueKey('jour-$j'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() {
                      HapticFeedback.selectionClick();
                      if (jsem.contains(j)) {
                        jsem = [...jsem]..remove(j);
                      } else if (jsem.length < jours) {
                        jsem = [...jsem, j]..sort();
                      }
                    }),
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: jsem.contains(j) ? c.onSurface : c.surfaceContainer,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: jsem.contains(j) ? c.onSurface : c.outlineVariant),
                      ),
                      child: Text(_joursCourts[j],
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: jsem.contains(j) ? c.surface : c.onSurfaceVariant)),
                    ),
                  ),
                ),
              ),
            ),
        ]),
        _note(
          context,
          jsem.length < jours
              ? 'Choisis encore ${jours - jsem.length} jour${jours - jsem.length > 1 ? 's' : ''}.'
              : "Tes sorties arrivent dans ton agenda, la plus longue le ${_joursLongs[jsem.last]}. Oxa n'y met pas de séance de jambes la veille d'une sortie dure.",
        ),
        const SizedBox(height: 20),
        _eyebrow(context, hyrox ? 'Renfo Hyrox' : 'Renforcement du coureur'),
        _segments([(0, 'Aucun'), (1, '1 par semaine'), (2, '2 par semaine')], renfo, (v) => renfo = v),
        _note(
          context,
          hyrox
              ? '35 min de force pour les ateliers : fentes, port de charges, thrusters, squat, rowing. Elles arrivent dans Mes séances.'
              : "25 min de mollets, fessiers, ischios et gainage : c'est ce qui protège le plus des blessures quand on le fait régulièrement.",
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.primaryContainer.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.primary.withValues(alpha: 0.4)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(child: Text('Ton plan', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
              Text('${cal.semaines} semaines', style: TextStyle(fontSize: 14, color: c.onSurfaceVariant)),
            ]),
            if (cal.debut.compareTo(auj) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text("Il démarre le lundi ${dateDe(cal.debut).day} ${_mois[dateDe(cal.debut).month - 1]}. D'ici là, 2 ou 3 footings faciles par semaine.",
                    style: TextStyle(fontSize: 13, color: c.onSurfaceVariant)),
              ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 2.4,
              children: [
                tuile('Niveau actuel', chronoTxt(prevu)),
                tuile('Objectif fin de plan', chronoTxt(objectifChrono(obj, _ref, cal.semaines))),
                if (hyrox) ...[
                  tuile('Allure Hyrox', allureTxt(allureHyrox(A))),
                  tuile('Ateliers', '≈ ${jr(tempsAteliers(V) / 60)} min'),
                ] else ...[
                  tuile('Seuil', allureTxt(A.seuil)),
                  tuile('Fractionné', allureTxt(A.vma)),
                ],
              ],
            ),
            const SizedBox(height: 8),
            tuile("Footing, plage d'endurance", '${plageFacile(A)} /km'),
            if (alerte != null)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFD97706)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(alerte, style: const TextStyle(fontSize: 12.5, height: 1.35))),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
          onPressed: peut ? _valider : null,
          icon: Icon(ex != null ? Icons.check : Icons.arrow_forward),
          label: Text(ex != null ? 'Enregistrer les modifications' : 'Créer mon plan'),
        ),
      ]),
    );
  }
}

/* ---------------- le plan ---------------- */

class EcranPlanCourse extends StatefulWidget {
  const EcranPlanCourse({super.key, required this.compte});
  final Compte compte;

  @override
  State<EcranPlanCourse> createState() => _EcranPlanCourseState();
}

/// Résumé d'une séance sur une ligne.
String resumeSeance(SeanceCourse x) {
  if (x.type == 'renfo') return x.min > 25 ? '${x.min} min · force pour les ateliers' : '25 min · mollets, fessiers, gainage';
  if (x.type == 'hyrox') return '${x.tours!.length} tours · ${x.tours!.first.km < 1 ? '500 m' : '1 km'} + atelier · ≈ ${x.min} min';
  if (x.type == 'course') return '${_km(x.km!)} km · objectif ${allureTxt(x.allure!)}';
  if (x.type == 'longue') return '${_km(x.km!)} km · environ ${x.min} min';
  return '${x.min} min${x.allure != null ? ' · ${allureTxt(x.allure!)}' : ''}';
}

/// La séance de renfo r faite la semaine W ? (historique de la séance « Renfo coureur » ou « Renfo Hyrox »)
({int idx, bool faite}) _renfo(Compte compte, PlanCourse p, SemaineCourse W, int r) {
  final e = compte.etat;
  if (e == null) return (idx: -1, faite: false);
  final noms = nomsRenfo(p.obj, r);
  final idx = e.seances.indexWhere((x) => x != null && noms.contains(x.nom));
  final fin = decaler(W.lundi, 6);
  return (idx: idx, faite: idx >= 0 && e.hist.any((l) => l.s == 'L|$idx' && l.d.compareTo(W.lundi) >= 0 && l.d.compareTo(fin) <= 0));
}

class _EcranPlanCourseState extends State<EcranPlanCourse> {
  int? _ouverte;
  Compte get compte => widget.compte;

  Future<void> _basculerPause() async {
    HapticFeedback.mediumImpact();
    final auj = aujourdhui();
    var r = (doc: <String, dynamic>{}, msg: '');
    final p = PlanCourse.depuis(compte.etat?.course);
    if (p == null) return;
    final pause = enPause(p);
    final err = await compte.changer((doc) {
      final x = basculerPauseDoc(doc, auj);
      if (x == null) return "Ta préparation n'existe plus.";
      r = x;
      return x.doc;
    });
    if (!mounted) return;
    _snack(context, err ?? (pause ? 'Plan repris. ${r.msg}' : 'Plan en pause. Soigne-toi : à la reprise, le volume sera réduit.'));
  }

  Future<void> _supprimer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Supprimer la préparation ?'),
        content: const Text('Le plan disparaît ; tes sorties notées restent dans ton historique.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final err = await compte.changer((doc) => supprimerPlanDoc(doc, aujourdhui()));
    if (!mounted) return;
    if (err != null) return _snack(context, err);
    Navigator.of(context).pop();
  }

  void _modifier() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EcranQuestionnaireCourse(compte: compte, modif: true)));

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: compte,
      builder: (context, _) {
        final auj = aujourdhui();
        final x = _plan(compte, auj);
        if (x == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Préparation course')),
            body: ListView(padding: const EdgeInsets.all(16), children: [
              Text('Aucune préparation en cours.', style: TextStyle(fontSize: 15, color: c.onSurfaceVariant)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => EcranQuestionnaireCourse(compte: compte))),
                child: const Text('Préparer une course'),
              ),
            ]),
          );
        }
        final p = x.c, P = x.P, S = x.S;
        final k = semaineDe(p, auj, P.length), J = joursAvantCourse(p, auj), A = allures(x.V), pause = enPause(p), W = P[k];
        Widget chiffre(String n, String v, double t) => Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n, style: TextStyle(fontSize: 12, color: c.onSurfaceVariant)),
                Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: t, fontWeight: FontWeight.w700)),
              ]),
            );
        return Scaffold(
          appBar: AppBar(title: const Text('Oxa Run', style: TextStyle(fontWeight: FontWeight.w700))),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
            /* l'en-tête : la course, le compte à rebours, la semaine */
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_run, Color(0xFF0A0A0C)]),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${distances[p.obj]!.nom} · ${_long(p.date)}'.toUpperCase(),
                    style: TextStyle(fontSize: 11.5, letterSpacing: 1, fontWeight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.85))),
                const SizedBox(height: 4),
                Text(_jJ(J), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Colors.white)),
                Text('Semaine ${k + 1} sur ${P.length} · ${nomsPhase[W.phase]}', style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.9))),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: chiffre('Niveau actuel', chronoTxt(estimation(p, S, auj).sec), 22)),
              const SizedBox(width: 8),
              Expanded(child: chiffre('Objectif fin de plan', chronoTxt(objectifChrono(p.obj, p.ref, P.length, x.V)), 22)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: chiffre(p.obj == 'hyrox' ? 'Allure Hyrox' : 'Allure course', allureTxt(allureCourse(p.obj, A)).replaceFirst(' /km', ''), 16)),
              const SizedBox(width: 8),
              Expanded(child: chiffre('Footing', plageFacile(A), 16)),
              const SizedBox(width: 8),
              Expanded(child: chiffre('Seuil', allureTxt(A.seuil).replaceFirst(' /km', ''), 16)),
            ]),
            if (pause) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Plan en pause depuis le ${_court(p.pauses.last.de)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  const Text('Prends le temps de guérir. À la reprise, le volume repart plus bas pendant deux semaines.', style: TextStyle(fontSize: 13, height: 1.35)),
                  const SizedBox(height: 10),
                  FilledButton.icon(onPressed: _basculerPause, icon: const Icon(Icons.play_arrow), label: const Text('Reprendre le plan')),
                ]),
              ),
            ],
            const SizedBox(height: 20),
            if (auj.compareTo(p.debut) < 0)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: c.primaryContainer.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(16)),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: 'Avant le ${_court(p.debut)} : ', style: const TextStyle(fontWeight: FontWeight.w700)),
                  const TextSpan(text: '2 ou 3 footings faciles par semaine, pour arriver prêt à la semaine 1.'),
                ]), style: const TextStyle(fontSize: 13.5, height: 1.35)),
              ),
            Row(children: [
              Expanded(child: _eyebrow(context, 'Semaine ${k + 1} sur ${P.length} · du ${_court(W.lundi)} au ${_court(decaler(W.lundi, 6))}')),
              if (W.allegee)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('semaine allégée', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF15803D))),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                '${W.seances.length} séances dans la semaine, les jours de ton choix : laisse un jour de repos entre deux, et la sortie longue plutôt le week-end.',
                style: TextStyle(fontSize: 12.5, height: 1.35, color: c.onSurfaceVariant),
              ),
            ),
            Container(
              decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(20)),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (final (j, s) in W.seances.indexed)
                  if ((s.type == 'renfo' ? _renfo(compte, p, W, s.renfo!).faite : faite(S, k, j)) case final f)
                    InkWell(
                      onTap: pause ? null : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EcranSeanceCourse(compte: compte, cle: '$k|$j'))),
                      child: Opacity(
                        opacity: pause ? 0.5 : 1,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(border: j > 0 ? Border(top: BorderSide(color: c.outlineVariant.withValues(alpha: 0.6))) : null),
                          child: Row(children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(color: f || s.type == 'hyrox' ? c.primary : c.surfaceContainerHighest, borderRadius: BorderRadius.circular(11)),
                              child: Icon(f ? Icons.check : _icone(s.type), size: 18, color: f || s.type == 'hyrox' ? c.onPrimary : c.onSurfaceVariant),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(s.titre, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                Text(resumeSeance(s), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
                              ]),
                            ),
                            Icon(Icons.chevron_right, size: 20, color: c.onSurfaceVariant),
                          ]),
                        ),
                      ),
                    ),
              ]),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => saisirSortie(context, compte),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Sortie libre'),
                ),
              ),
              if (!pause) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(onPressed: _basculerPause, icon: const Icon(Icons.pause, size: 18), label: const Text('Mettre en pause')),
                ),
              ],
            ]),
            OutlinedButton.icon(onPressed: _modifier, icon: const Icon(Icons.tune, size: 18), label: const Text('Modifier mon plan')),
            /* plan créé avant le calendrier commun : ses sorties ne sont pas encore dans l'agenda */
            if ((p.jsem?.isEmpty ?? true) && J > 0)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: c.primaryContainer.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(20)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Mets tes sorties dans ton agenda', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    "Choisis tes jours de course : tes sorties s'ajoutent à ton agenda, à côté de tes séances, et Oxa évite les jambes la veille d'une sortie dure.",
                    style: TextStyle(fontSize: 13, height: 1.35, color: c.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(onPressed: _modifier, child: const Text('Choisir mes jours')),
                ]),
              ),
            const SizedBox(height: 24),
            _eyebrow(context, 'Tout le plan'),
            Container(
              decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(20)),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (final V in P) ..._semaine(context, V, k, S),
              ]),
            ),
            const SizedBox(height: 16),
            Text(
              "80 % de ton entraînement est facile : c'est voulu. Les séances sont numérotées, fais-les dans l'ordre aux jours qui t'arrangent, en évitant deux séances dures d'affilée.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.4, color: c.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: c.error),
              onPressed: _supprimer,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Supprimer la préparation'),
            ),
          ]),
        );
      },
    );
  }

  List<Widget> _semaine(BuildContext context, SemaineCourse W, int k, List<Sortie> S) {
    final c = Theme.of(context).colorScheme;
    final ouv = _ouverte == W.k;
    final fait = [for (final (j, x) in W.seances.indexed) if (x.type != 'renfo' && faite(S, W.k, j)) j].length;
    final total = W.seances.where((x) => x.type != 'renfo').length;
    return [
      InkWell(
        onTap: () => setState(() => _ouverte = ouv ? null : W.k),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: W.k == k ? c.primaryContainer.withValues(alpha: 0.35) : null,
            border: W.k > 0 ? Border(top: BorderSide(color: c.outlineVariant.withValues(alpha: 0.6))) : null,
          ),
          child: Row(children: [
            SizedBox(width: 28, child: Text('${W.k + 1}', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.onSurfaceVariant))),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${nomsPhase[W.phase]}${W.allegee ? ' · allégée' : ''}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                Text(
                  'semaine du ${_court(W.lundi)} · ${W.long != 0 ? 'sortie longue ${_km(W.long)} km' : 'course'}${W.k <= k ? ' · $fait/$total faites' : ''}',
                  style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
                ),
              ]),
            ),
            Icon(ouv ? Icons.expand_less : Icons.expand_more, size: 20, color: c.onSurfaceVariant),
          ]),
        ),
      ),
      if (ouv)
        Padding(
          padding: const EdgeInsets.fromLTRB(50, 0, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final x in W.seances)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: x.titre, style: const TextStyle(fontWeight: FontWeight.w600)),
                  TextSpan(text: ' · ${resumeSeance(x)}', style: TextStyle(color: c.onSurfaceVariant)),
                ]), style: const TextStyle(fontSize: 13)),
              ),
          ]),
        ),
    ];
  }
}

/* ---------------- une séance ---------------- */

/// « 6 × 3 min à 4:05 /km · récup 2 min » plutôt que 11 lignes ; Hyrox : un tour par ligne.
List<(String, String)> regrouper(List<Phase> P) {
  final out = <(String, String)>[];
  if (P.any((p) => p.libre != null)) {
    for (var i = 0; i < P.length; i++) {
      final p = P[i];
      if (p.type == TypePhase.echauf) {
        out.add(('Échauffement', mmss(p.duree)));
      } else if (p.type == TypePhase.calme) {
        out.add(('Retour au calme', mmss(p.duree)));
      } else if (p.libre != null && i + 1 < P.length && P[i + 1].libre != null) {
        out.add(('Tour ${p.tour ?? 0} · ${(p.titre ?? '').replaceFirst(RegExp(r'^.*· '), '')} → ${P[i + 1].titre ?? ''}', P[i + 1].rpe));
        i++;
      }
    }
    return out;
  }
  final efforts = P.where((p) => p.type == TypePhase.effort).toList(), recup = P.where((p) => p.type == TypePhase.recup).firstOrNull;
  for (final p in P) {
    if (p.type == TypePhase.echauf) out.add(('Échauffement', mmss(p.duree)));
    if (p.type == TypePhase.continu) out.add((p.titre ?? 'Footing', '${mmss(p.duree)} · ${p.rpe}'));
  }
  if (efforts.isNotEmpty) {
    out.add(('${efforts.length} × ${efforts.first.titre ?? 'effort'}${recup != null ? ', récup ${mmss(recup.duree)}' : ''}', '${mmss(efforts.first.duree)} · ${efforts.first.rpe}'));
  }
  final calme = P.where((p) => p.type == TypePhase.calme).firstOrNull;
  if (calme != null) out.add(('Retour au calme', mmss(calme.duree)));
  return out;
}

class EcranSeanceCourse extends StatelessWidget {
  const EcranSeanceCourse({super.key, required this.compte, required this.cle});
  final Compte compte;
  final String cle;

  Future<void> _minuteur(BuildContext context, SeanceCourse x) async {
    final e = await Navigator.of(context).push<num>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => EcranMinuteur(phases: x.phases!, titre: x.titre)));
    if (e == null || !context.mounted) return;
    await saisirSortie(context, compte, seance: x, cle: cle, dureeMin: x.test ? null : (e / 60).round().clamp(1, 999).toInt());
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: compte,
      builder: (context, _) {
        final auj = aujourdhui();
        final y = _plan(compte, auj);
        final kj = cle.split('|').map(int.parse).toList();
        final k = kj[0], j = kj[1];
        final W = y != null && k < y.P.length ? y.P[k] : null;
        final x = W != null && j < W.seances.length ? W.seances[j] : null;
        if (y == null || W == null || x == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Séance introuvable')),
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: Text("Cette séance n'existe plus dans ton plan.", style: TextStyle(fontSize: 15, color: c.onSurfaceVariant)),
            ),
          );
        }
        final fait = y.S.where((o) => o.s == cle).firstOrNull;
        final r = x.type == 'renfo' ? _renfo(compte, y.c, W, x.renfo!) : null;
        final groupes = x.phases != null && x.phases!.length > 1 ? regrouper(x.phases!) : const <(String, String)>[];
        return Scaffold(
          appBar: AppBar(
            title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Semaine ${k + 1} · ${nomsPhase[W.phase]}', style: TextStyle(fontSize: 12.5, color: c.onSurfaceVariant)),
              Text(x.titre, style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(20)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(16)),
                  child: Icon(_icone(x.type), color: c.onPrimaryContainer),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(x.detail, style: const TextStyle(fontSize: 15, height: 1.45))),
              ]),
            ),
            if (fait != null)
              _bandeau(context, 'Faite le ${_court(fait.d)} : ${_km(fait.km)} km en ${mmss(fait.sec)} · ${allureTxt(allureDe(fait))}'),
            if (r?.faite ?? false) _bandeau(context, 'Faite cette semaine.'),
            if (groupes.isNotEmpty) ...[
              const SizedBox(height: 16),
              _eyebrow(context, 'Déroulé · ${jr(dureeTotale(x.phases!) / 60)} min'),
              Container(
                decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(20)),
                child: Column(children: [
                  for (final (i, (n, v)) in groupes.indexed)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(border: i > 0 ? Border(top: BorderSide(color: c.outlineVariant.withValues(alpha: 0.6))) : null),
                      child: Row(children: [
                        Expanded(child: Text(n, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500))),
                        const SizedBox(width: 12),
                        Text(v, style: TextStyle(fontSize: 14.5, color: c.onSurfaceVariant)),
                      ]),
                    ),
                ]),
              ),
            ],
            const SizedBox(height: 16),
            if (x.type != 'renfo')
              Text(
                'Lance le minuteur pour être guidé (signal sonore à chaque changement), ou cours avec ta montre puis note ta sortie.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, height: 1.4, color: c.onSurfaceVariant),
              ),
          ]),
          bottomNavigationBar: SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: x.type == 'renfo'
                ? FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: r == null || r.idx < 0 ? null : () => ouvrirSeance(context, compte, r.idx),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text('Ouvrir la séance de renfo'),
                  )
                : Row(children: [
                    Expanded(
                      flex: 10,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: () => saisirSortie(context, compte, seance: x, cle: cle),
                        child: const Text('Noter'),
                      ),
                    ),
                    if (x.phases != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 16,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                          onPressed: () => _minuteur(context, x),
                          icon: const Icon(Icons.play_arrow),
                          label: Text('Minuteur · ${jr(dureeTotale(x.phases!) / 60)} min'),
                        ),
                      ),
                    ],
                  ]),
          ),
        );
      },
    );
  }

  Widget _bandeau(BuildContext context, String t) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: const Color(0xFF15803D).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          const Icon(Icons.check, color: Color(0xFF15803D)),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 14))),
        ]),
      );
}

/* ---------------- noter une sortie ---------------- */

/// Note une sortie : libre (depuis le plan), ou la séance `cle` du plan. Le message d'adaptation (semaine suivante
/// allégée) et les allures relevées s'affichent ensuite ; au jour J, le bilan de la préparation.
Future<void> saisirSortie(BuildContext context, Compte compte, {SeanceCourse? seance, String? cle, int? dureeMin}) async {
  final r = await showModalBottomSheet<Sortie>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _FeuilleSortie(seance: seance, cle: cle, dureeMin: dureeMin),
  );
  if (r == null || !context.mounted) return;
  HapticFeedback.mediumImpact();
  final auj = r.d;
  final avant = _plan(compte, auj);
  String? msg;
  final err = await compte.changer((doc) {
    final x = noterSortie(doc, r, seance: seance);
    msg = x.msg;
    return x.doc;
  });
  if (!context.mounted) return;
  if (err != null) return _snack(context, err);
  if (seance?.type == 'course') {
    /* jour J : le bilan de toute la préparation */
    final debut = avant?.c.debut ?? '';
    final prepa = sortiesDe(compte.etat?.sorties ?? const []).where((x) => x.d.compareTo(debut) >= 0).toList();
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${seance!.titre.replaceFirst('Jour J : ', '')} bouclé !'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (n, v) in [
            ('minutes de course', jr(r.sec / 60)),
            ('km de course', jr(r.km)),
            ('sorties de préparation', prepa.length),
            ('km de préparation', jr(prepa.fold<num>(0, (t, x) => t + x.km))),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '$v ', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                TextSpan(text: n),
              ])),
            ),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Bravo !'))],
      ),
    );
    return;
  }
  /* une sortie soutenue (ou le test) peut relever les allures du plan */
  final apres = _plan(compte, auj);
  final sa = avant == null ? 0 : allures(avant.V).seuil, sp = apres == null ? 0 : allures(apres.V).seuil;
  final allures2 = sa > 0 && sp > 0 && sp < sa ? ' Tes allures sont mises à jour : seuil ${allureTxt(sa)} → ${allureTxt(sp)}.' : '';
  _snack(context, 'Sortie notée : ${_km(r.km)} km à ${allureTxt(r.sec / r.km)}${msg != null ? '. $msg' : ''}$allures2');
}

class _FeuilleSortie extends StatefulWidget {
  const _FeuilleSortie({this.seance, this.cle, this.dureeMin});
  final SeanceCourse? seance;
  final String? cle;
  final int? dureeMin;

  @override
  State<_FeuilleSortie> createState() => _FeuilleSortieState();
}

class _FeuilleSortieState extends State<_FeuilleSortie> {
  late final _dist = TextEditingController(text: widget.seance?.test == true ? '5' : '');
  late final _min = TextEditingController(text: widget.dureeMin?.toString() ?? '');
  final _sec = TextEditingController();
  int? _rpe;
  bool _douleur = false;

  @override
  void dispose() {
    _dist.dispose();
    _min.dispose();
    _sec.dispose();
    super.dispose();
  }

  num get _d => num.tryParse(_dist.text.replaceAll(',', '.')) ?? 0;
  int get _t => (int.tryParse(_min.text) ?? 0) * 60 + (int.tryParse(_sec.text) ?? 0);

  Widget _champ(TextEditingController t, String cle, String unite, String indice, List<TextInputFormatter> f) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: TextField(
            key: ValueKey('sortie-$cle'),
            controller: t,
            keyboardType: cle == 'km' ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.number,
            inputFormatters: f,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            decoration: InputDecoration(hintText: indice, suffixText: unite, border: const OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final s = widget.seance;
    final ok = _d > 0 && _d < 300 && _t >= 60 && _rpe != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(s?.titre ?? 'Noter une sortie', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 2),
        Text(
          s?.test == true ? "Le temps du test seul, sans l'échauffement : Oxa recale tes allures dessus." : 'Distance et temps de ta montre ou de Strava.',
          style: TextStyle(fontSize: 13, color: c.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        Row(children: [
          _champ(_dist, 'km', 'km', '8,5', [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')), LengthLimitingTextInputFormatter(6)]),
          _champ(_min, 'min', 'min', '45', [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)]),
          _champ(_sec, 's', 's', '00', [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)]),
        ]),
        if (_d > 0 && _t >= 60)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Allure : '),
                TextSpan(text: allureTxt(_t / _d), style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant),
            ),
          ),
        const SizedBox(height: 16),
        Text('Ressenti', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: c.onSurfaceVariant)),
        const SizedBox(height: 6),
        SegmentedButton<int>(
          segments: const [ButtonSegment(value: 4, label: Text('Facile')), ButtonSegment(value: 7, label: Text('Juste')), ButtonSegment(value: 9, label: Text('Trop dur'))],
          selected: {?_rpe},
          emptySelectionAllowed: true,
          showSelectedIcon: false,
          onSelectionChanged: (x) => setState(() => _rpe = x.firstOrNull),
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: const Text('Une douleur pendant ou après ?', style: TextStyle(fontSize: 14)),
          value: _douleur,
          onChanged: (v) => setState(() => _douleur = v),
        ),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: ok
              ? () => Navigator.of(context).pop(Sortie(jourDe(DateTime.now()), jr(_d * 100) / 100, _t, _rpe!,
                  douleur: _douleur, s: widget.cle, course: s?.type == 'course'))
              : null,
          child: const Text('Enregistrer la sortie'),
        ),
      ]),
    );
  }
}
