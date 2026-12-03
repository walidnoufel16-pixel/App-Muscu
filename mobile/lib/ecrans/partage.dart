/* Les feuilles de partage par code, comme web/components/repere/feuille-partage.tsx et la feuille « Importer
   une séance » de mes-seances.tsx :
   - montrerPartage : le code en très grand (à lire ou à dicter), le lien, « Copier le code », « Copier le lien »
     et « Envoyer… » (la feuille de partage du téléphone) ;
   - saisirCode : le code de cinq caractères à saisir (importer une séance, rejoindre un défi). */
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../logique/partage.dart';

Future<void> montrerPartage(BuildContext context, {required String nom, required String code, bool defi = false}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _Partage(nom: nom, code: code, defi: defi),
    );

class _Partage extends StatelessWidget {
  const _Partage({required this.nom, required this.code, required this.defi});
  final String nom, code;
  final bool defi;

  String get lien => '$siteOxa/${defi ? '?d=' : '?s='}$code';

  Future<void> _copier(BuildContext context, String quoi, String texte) async {
    HapticFeedback.lightImpact();
    await Clipboard.setData(ClipboardData(text: texte));
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(quoi == 'code' ? 'Code copié' : 'Lien copié')));
    }
  }

  Future<void> _envoyer() async {
    try {
      await SharePlus.instance.share(ShareParams(
        subject: nom,
        text: '${defi ? 'Rejoins mon défi « $nom » sur Oxa. Code : $code' : 'Ma séance « $nom » sur Oxa. Code : $code'} $lien',
      ));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Partager « $nom »', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.2)),
          const SizedBox(height: 4),
          Text('${defi ? 'Code du défi' : 'Code de la séance'}, à lire ou à dicter',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant)),
          const SizedBox(height: 16),
          Semantics(
            label: 'Code : ${code.split('').join(' ')}',
            excludeSemantics: true,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final x in code.split(''))
                Container(
                  width: 52,
                  height: 64,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: c.primaryContainer, borderRadius: BorderRadius.circular(16)),
                  child: Text(x, style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800, color: c.onPrimaryContainer)),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(onPressed: () => _copier(context, 'code', code), icon: const Icon(Icons.copy, size: 18), label: const Text('Copier le code')),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('LIEN', style: TextStyle(fontSize: 11.5, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: c.onSurfaceVariant)),
              const SizedBox(height: 2),
              SelectableText(lien, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
              TextButton.icon(
                onPressed: () => _copier(context, 'lien', lien),
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copier le lien'),
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: _envoyer, icon: const Icon(Icons.send), label: const Text('Envoyer…')),
          const SizedBox(height: 10),
          Text(
            defi
                ? 'Ton ami ouvre le lien, ou saisit le code dans Progrès › Défis entre amis › Rejoindre.'
                : 'Ton ami ouvre le lien, ou saisit le code dans Séances › Mes séances › Importer une séance avec un code.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, height: 1.4, color: c.onSurfaceVariant),
          ),
        ]),
      ),
    );
  }
}

/// Le code de cinq caractères à saisir ; renvoie le code (nettoyé), ou null si on referme la feuille.
/// `valider` : ce qu'on fait du code ; il renvoie un message d'erreur à montrer, ou null pour refermer.
Future<String?> saisirCode(BuildContext context,
        {required String titre, required String texte, required String bouton, required Future<String?> Function(String code) valider}) =>
    showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _Saisie(titre: titre, texte: texte, bouton: bouton, valider: valider),
    );

class _Saisie extends StatefulWidget {
  const _Saisie({required this.titre, required this.texte, required this.bouton, required this.valider});
  final String titre, texte, bouton;
  final Future<String?> Function(String code) valider;
  @override
  State<_Saisie> createState() => _SaisieState();
}

class _SaisieState extends State<_Saisie> {
  final _ctl = TextEditingController();
  bool _occupe = false;
  String? _erreur;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _valider() async {
    final code = codeSaisi(_ctl.text);
    if (code.length != 5 || _occupe) return;
    setState(() {
      _occupe = true;
      _erreur = null;
    });
    final err = await widget.valider(code);
    if (!mounted) return;
    if (err == null) return Navigator.pop(context, code);
    setState(() {
      _occupe = false;
      _erreur = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.titre, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(widget.texte, textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: c.onSurfaceVariant)),
          const SizedBox(height: 16),
          TextField(
            controller: _ctl,
            autofocus: true,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            maxLength: 5,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')), _Majuscules()],
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _valider(),
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 8),
            decoration: InputDecoration(hintText: 'AB12C', counterText: '', errorText: _erreur, errorMaxLines: 3),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _occupe || codeSaisi(_ctl.text).length != 5 ? null : _valider,
            child: _occupe ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(widget.bouton),
          ),
        ]),
      ),
    );
  }
}

class _Majuscules extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue ancien, TextEditingValue nouveau) => nouveau.copyWith(text: nouveau.text.toUpperCase());
}
