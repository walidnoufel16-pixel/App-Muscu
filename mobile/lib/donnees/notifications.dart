/* Les rappels sur le téléphone (Profil › Rappels), comme ReglageRappels du site : activés ou coupés, réglage
   gardé sur ce téléphone. Activés, l'appli demande l'autorisation des notifications puis pose d'avance les
   rappels calculés par lib/logique/rappels.dart (jours sans séance, séances programmées dans l'agenda), et les
   repose à chaque changement du compte. Le site, lui, reçoit les siens du serveur (Web Push). */
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logique/modele.dart';
import '../logique/rappels.dart';

enum EtatRappels { actifs, coupes, refuses }

class Rappels {
  Rappels._();
  static final instance = Rappels._();

  static const _cle = 'rappels.actifs';
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _pret = false;
  /// Le dernier état du compte vu, pour reposer les rappels sans rien poser deux fois.
  String _signature = '';

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('rappels', 'Rappels', channelDescription: 'Séances programmées et reprise après quelques jours sans séance'),
    iOS: DarwinNotificationDetails(),
  );

  Future<bool> _initialiser() async {
    if (_pret) return true;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ),
      );
      _pret = true;
    } catch (e) {
      debugPrint('rappels : $e');
    }
    return _pret;
  }

  Future<bool> actifs() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_cle) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Demande l'autorisation, garde le réglage et pose les rappels.
  Future<EtatRappels> activer(Etat? e) async {
    if (!await _initialiser()) return EtatRappels.refuses;
    bool? ok;
    try {
      ok = await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, badge: true, sound: true) ??
          await _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('rappels : $e');
    }
    if (ok == false) return EtatRappels.refuses;
    await (await SharedPreferences.getInstance()).setBool(_cle, true);
    _signature = '';
    await planifier(e);
    return EtatRappels.actifs;
  }

  /// Coupe les rappels : plus rien de posé.
  Future<EtatRappels> couper() async {
    await (await SharedPreferences.getInstance()).setBool(_cle, false);
    _signature = '';
    if (await _initialiser()) {
      try {
        await _plugin.cancelAll();
      } catch (_) {}
    }
    return EtatRappels.coupes;
  }

  /// Repose les rappels d'après l'état du compte (si activés). Appelé à chaque changement du compte.
  Future<void> planifier(Etat? e) async {
    if (e == null || !await actifs() || !await _initialiser()) return;
    final l = rappelsAPlanifier(e, DateTime.now());
    final sig = l.map((r) => '${r.cle}@${r.quand.millisecondsSinceEpoch}').join('|');
    if (sig == _signature) return;
    _signature = sig;
    try {
      await _plugin.cancelAll();
      for (var k = 0; k < l.length && k < 40; k++) {
        await _plugin.zonedSchedule(
          id: k,
          title: l[k].titre,
          body: l[k].corps,
          scheduledDate: tz.TZDateTime.from(l[k].quand, tz.UTC),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (err) {
      debugPrint('rappels : $err');
    }
  }
}
