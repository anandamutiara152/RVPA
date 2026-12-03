import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';
import '../utils/date_utils.dart';
import 'alarm_sound.dart';

/// Notifikasi untuk alarm di layar Reminder.
///
/// - Android / iOS: alarm dijadwalkan ke sistem HP (flutter_local_notifications),
///   jadi tetap berbunyi walaupun aplikasi ditutup.
/// - Web (Chrome): browser tidak bisa menjadwalkan notifikasi, jadi aplikasi
///   mengecek jam setiap 20 detik selama tab RVPA terbuka, lalu menampilkan
///   notifikasi browser (kalau diizinkan) atau pesan di dalam aplikasi.
///
/// Dipanggil oleh AppStore setiap kali daftar alarm berubah ([sync]).
class ReminderNotifications {
  ReminderNotifications._();
  static final ReminderNotifications instance = ReminderNotifications._();

  /// Dipasang di MaterialApp supaya pesan alarm bisa tampil di web.
  final GlobalKey<ScaffoldMessengerState> messengerKey = GlobalKey<ScaffoldMessengerState>();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initializing;
  bool _available = false;

  List<Reminder> _reminders = const [];
  Timer? _webTicker;
  final Set<String> _firedThisMinute = {};
  Timer? _bannerTimer;

  static const _channel = AndroidNotificationDetails(
    'rvpa_reminder',
    'Pengingat skincare',
    channelDescription: 'Alarm rutinitas pagi dan malam dari RVPA',
    importance: Importance.max,
    priority: Priority.high,
    category: AndroidNotificationCategory.alarm,
  );
  static const _details = NotificationDetails(
    android: _channel,
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
  );

  bool get _isMobile =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _ensureInitialized() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    if (!kIsWeb && !_isMobile) return; // desktop: tidak dipakai
    try {
      tzdata.initializeTimeZones();
      final ok = await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _available = ok != false;
    } catch (e) {
      debugPrint('[RVPA] Notifikasi tidak bisa disiapkan: $e');
    }
  }

  /// Minta izin notifikasi. Panggil dari aksi pengguna (misalnya saat menekan
  /// "Simpan alarm"), karena browser menolak permintaan izin otomatis.
  Future<bool> requestPermission() async {
    await _ensureInitialized();
    if (!_available) return false;
    try {
      if (kIsWeb) {
        final web = _plugin.resolvePlatformSpecificImplementation<WebFlutterLocalNotificationsPlugin>();
        return await web?.requestNotificationsPermission() ?? false;
      }
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        // Izin alarm tepat waktu sudah dari manifest (USE_EXACT_ALARM), jadi
        // tidak perlu membuka halaman pengaturan Android. Kalau tidak diizinkan,
        // alarm tetap dijadwalkan tapi bisa terlambat beberapa menit.
        return await android.requestNotificationsPermission() ?? true;
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, sound: true, badge: true) ?? false;
    } catch (e) {
      debugPrint('[RVPA] Izin notifikasi gagal diminta: $e');
      return false;
    }
  }

  /// Samakan notifikasi dengan daftar alarm terbaru.
  Future<void> sync(List<Reminder> reminders) async {
    _reminders = List.unmodifiable(reminders);
    await _ensureInitialized();
    if (kIsWeb) {
      _startWebTicker();
      return;
    }
    if (!_available) return;
    try {
      await _plugin.cancelAll();
      final mode = await _scheduleMode();
      var id = 1;
      for (final r in _reminders.where((r) => r.isActive)) {
        final location = _location(r.timezone);
        if (r.isOneTime) {
          final date = r.remindDate;
          if (date == null) continue;
          final when = tz.TZDateTime(location, date.year, date.month, date.day, r.hour, r.minute);
          if (when.isBefore(tz.TZDateTime.now(location))) continue; // sudah lewat
          await _schedule(id++, r, when, mode, null);
        } else {
          for (final weekday in r.repeatDays) {
            await _schedule(id++, r, _nextWeekday(location, weekday, r.hour, r.minute), mode,
                DateTimeComponents.dayOfWeekAndTime);
          }
        }
      }
    } catch (e) {
      debugPrint('[RVPA] Alarm gagal dijadwalkan: $e');
    }
  }

  /// Hapus semua alarm (misalnya saat keluar akun).
  Future<void> clear() async {
    _reminders = const [];
    _webTicker?.cancel();
    _webTicker = null;
    if (!_available || kIsWeb) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  Future<void> _schedule(
    int id,
    Reminder r,
    tz.TZDateTime when,
    AndroidScheduleMode mode,
    DateTimeComponents? repeat,
  ) {
    return _plugin.zonedSchedule(
      id: id,
      title: _title(r),
      body: _body(r),
      scheduledDate: when,
      notificationDetails: _details,
      androidScheduleMode: mode,
      matchDateTimeComponents: repeat,
    );
  }

  Future<AndroidScheduleMode> _scheduleMode() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return AndroidScheduleMode.exactAllowWhileIdle;
    final exact = await android.canScheduleExactNotifications() ?? false;
    return exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  static tz.Location _location(String name) {
    try {
      return tz.getLocation(name);
    } catch (_) {
      return tz.getLocation('Asia/Jakarta');
    }
  }

  /// Waktu terdekat (mulai sekarang) pada [weekday] (1 = Senin) jam [hour]:[minute].
  static tz.TZDateTime _nextWeekday(tz.Location location, int weekday, int hour, int minute) {
    final now = tz.TZDateTime.now(location);
    var when = tz.TZDateTime(location, now.year, now.month, now.day, hour, minute);
    while (when.weekday != weekday || !when.isAfter(now)) {
      when = when.add(const Duration(days: 1));
    }
    return when;
  }

  static String _title(Reminder r) => '${r.name} · ${formatTime(r.hour, r.minute)}';
  static String _body(Reminder r) =>
      r.note.isNotEmpty ? r.note : 'Saatnya rutinitas skincare-mu. Jangan lupa centang di RVPA ya!';

  // ------------------------------------------------------------- web
  void _startWebTicker() {
    _webTicker ??= Timer.periodic(const Duration(seconds: 20), (_) => _checkWeb());
    _checkWeb();
  }

  Future<void> _checkWeb() async {
    final now = DateTime.now();
    final minuteKey = '${dateKey(now)} ${now.hour}:${now.minute}';
    _firedThisMinute.removeWhere((k) => !k.startsWith(minuteKey));
    for (final r in _reminders.where((r) => r.isActive)) {
      if (r.hour != now.hour || r.minute != now.minute) continue;
      final due = r.isOneTime
          ? (r.remindDate != null && isSameDay(r.remindDate!, now))
          : r.repeatDays.contains(now.weekday);
      if (!due) continue;
      final key = '$minuteKey ${r.id ?? r.name}';
      if (!_firedThisMinute.add(key)) continue;
      await _showWeb(r);
    }
  }

  Future<void> _showWeb(Reminder r) async {
    var shown = false;
    if (_available) {
      try {
        final web = _plugin.resolvePlatformSpecificImplementation<WebFlutterLocalNotificationsPlugin>();
        if (web != null && web.permissionStatus == WebNotificationPermission.granted) {
          await _plugin.show(id: r.hashCode & 0x7fffffff, title: _title(r), body: _body(r));
          shown = true;
        }
      } catch (e) {
        debugPrint('[RVPA] Notifikasi browser gagal: $e');
      }
    }
    playAlarmBeep();
    // Selalu tampilkan juga di dalam aplikasi, sebagai banner di bagian atas.
    final messenger = messengerKey.currentState;
    if (messenger != null) {
      messenger.clearMaterialBanners();
      messenger.showMaterialBanner(
        MaterialBanner(
          backgroundColor: const Color(0xFFFCE4EC),
          leading: const Icon(Icons.alarm_rounded, color: Color(0xFFE5508A)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_title(r), style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF2B2B2B))),
              const SizedBox(height: 2),
              Text(_body(r), style: const TextStyle(fontSize: 12.5, color: Color(0xFF2B2B2B))),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => messengerKey.currentState?.hideCurrentMaterialBanner(),
              child: const Text('Tutup', style: TextStyle(color: Color(0xFFE5508A))),
            ),
          ],
        ),
      );
      _bannerTimer?.cancel();
      _bannerTimer = Timer(const Duration(seconds: 15), () {
        messengerKey.currentState?.hideCurrentMaterialBanner();
      });
    }
    if (!shown) debugPrint('[RVPA] Alarm "${r.name}" ditampilkan di aplikasi.');
  }
}
