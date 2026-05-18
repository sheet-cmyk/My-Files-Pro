import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz_data;

// ── Model ─────────────────────────────────────────────────────────────────────

/// ringtonePath values:
///   'default'       → device default alarm sound
///   'asset:a1'…'asset:a5' → built-in tones from assets/audio/
///   '/storage/…'    → absolute path to user-picked file on device
class AlarmModel {
  final int    id;
  final String label;
  final int    hour;
  final int    minute;
  final bool   isActive;
  final String? imagePath;
  final int    reminderMins;
  final String ringtonePath; // see above
  final bool   vibrate;

  const AlarmModel({
    required this.id,
    required this.label,
    required this.hour,
    required this.minute,
    this.isActive    = true,
    this.imagePath,
    this.reminderMins = 0,
    this.ringtonePath = 'default',
    this.vibrate     = true,
  });

  AlarmModel copyWith({
    String? label,
    int? hour,
    int? minute,
    bool? isActive,
    String? imagePath,
    int? reminderMins,
    String? ringtonePath,
    bool? vibrate,
    bool clearImage = false,
  }) =>
      AlarmModel(
        id:           id,
        label:        label        ?? this.label,
        hour:         hour         ?? this.hour,
        minute:       minute       ?? this.minute,
        isActive:     isActive     ?? this.isActive,
        imagePath:    clearImage   ? null : (imagePath ?? this.imagePath),
        reminderMins: reminderMins ?? this.reminderMins,
        ringtonePath: ringtonePath ?? this.ringtonePath,
        vibrate:      vibrate      ?? this.vibrate,
      );

  Map<String, dynamic> toJson() => {
        'id':           id,
        'label':        label,
        'hour':         hour,
        'minute':       minute,
        'isActive':     isActive,
        'imagePath':    imagePath,
        'reminderMins': reminderMins,
        'ringtonePath': ringtonePath,
        'vibrate':      vibrate,
      };

  factory AlarmModel.fromJson(Map<String, dynamic> j) => AlarmModel(
        id:           j['id']           as int,
        label:        j['label']        as String,
        hour:         j['hour']         as int,
        minute:       j['minute']       as int,
        isActive:     j['isActive']     as bool? ?? true,
        imagePath:    j['imagePath']    as String?,
        reminderMins: j['reminderMins'] as int? ?? 0,
        ringtonePath: j['ringtonePath'] as String? ?? 'default',
        vibrate:      j['vibrate']      as bool? ?? true,
      );

  String get ringtoneLabel {
    if (ringtonePath == 'default') return 'نغمة الجهاز';
    if (ringtonePath.startsWith('asset:')) {
      final n = ringtonePath.replaceFirst('asset:', '');
      return 'نغمة ${n.toUpperCase()}';
    }
    return ringtonePath.split('/').last;
  }

  TimeOfDay get timeOfDay => TimeOfDay(hour: hour, minute: minute);

  String get displayTime {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get reminderLabel {
    if (reminderMins == 0)   return 'عند الموعد';
    if (reminderMins == 180) return 'قبل 3 ساعات';
    if (reminderMins == 240) return 'قبل 4 ساعات';
    return 'قبل $reminderMins دقيقة';
  }
}

// ── Service ───────────────────────────────────────────────────────────────────

class AlarmService {
  static const _prefsKey = 'smart_alarms_v1';
  static const int maxAlarms = 35;

  static final _fln = FlutterLocalNotificationsPlugin();
  static List<AlarmModel> _cache = [];

  // Called when the user taps an alarm notification; set from main.dart.
  static void Function(AlarmModel alarm)? onAlarmTapped;

  // ── Init ───────────────────────────────────────────────────────────────────

  static Future<void> init() async {
    tz_data.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    await _fln.initialize(
      const InitializationSettings(android: androidSettings),
      onDidReceiveNotificationResponse: _handleTap,
    );

    await _fln
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    // Explicit alarm channel — bypasses silent/DND mode on Android
    await _fln
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(const AndroidNotificationChannel(
          'smart_alarms_v3',
          'المنبهات الذكية',
          description: 'تنبيهات المنبهات المجدولة',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          showBadge: false,
          sound: RawResourceAndroidNotificationSound('a1'),
        ));

    await _loadCache();
  }

  // Called in main() BEFORE runApp — returns the alarm if app was launched
  // directly by an alarm notification (so we can skip HomeScreen entirely).
  static Future<AlarmModel?> checkLaunchNotification() async {
    final launch = await _fln.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp != true) return null;
    final response = launch?.notificationResponse;
    if (response == null) return null;
    return _resolveAndCancel(response);
  }

  static void _handleTap(NotificationResponse details) {
    final alarm = _resolveAndCancel(details);
    if (alarm != null) onAlarmTapped?.call(alarm);
  }

  static AlarmModel? _resolveAndCancel(NotificationResponse details) {
    final id = int.tryParse(details.payload ?? '');
    if (id == null) return null;
    final idx = _cache.indexWhere((a) => a.id == id);
    if (idx == -1) return null;
    _fln.cancel(id);
    _fln.cancel(200000 + id);
    return _cache[idx];
  }

  // ── CRUD ──────────────────────────────────────────────────────────────────

  static List<AlarmModel> get all => List.unmodifiable(_cache);
  static int get count => _cache.length;

  static Future<void> _loadCache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_prefsKey) ?? [];
    _cache = raw
        .map((s) => AlarmModel.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
  }

  static Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _prefsKey,
      _cache.map((a) => jsonEncode(a.toJson())).toList(),
    );
  }

  static Future<AlarmModel> add({
    required String label,
    required int hour,
    required int minute,
    String? imagePath,
    int reminderMins = 0,
    String ringtonePath = 'default',
    bool vibrate = true,
  }) async {
    final id = DateTime.now().millisecondsSinceEpoch % 100000;
    final alarm = AlarmModel(
      id: id,
      label: label,
      hour: hour,
      minute: minute,
      isActive: true,
      imagePath: imagePath,
      reminderMins: reminderMins,
      ringtonePath: ringtonePath,
      vibrate: vibrate,
    );
    _cache.add(alarm);
    await _persist();
    await _scheduleNotification(alarm);
    return alarm;
  }

  static Future<void> update(AlarmModel alarm) async {
    final idx = _cache.indexWhere((a) => a.id == alarm.id);
    if (idx == -1) return;
    await _cancelNotification(alarm.id);
    _cache[idx] = alarm;
    await _persist();
    if (alarm.isActive) await _scheduleNotification(alarm);
  }

  static Future<void> remove(int id) async {
    await _cancelNotification(id);
    _cache.removeWhere((a) => a.id == id);
    await _persist();
  }

  static Future<void> toggle(int id) async {
    final idx = _cache.indexWhere((a) => a.id == id);
    if (idx == -1) return;
    final updated = _cache[idx].copyWith(isActive: !_cache[idx].isActive);
    await update(updated);
  }

  // ── Notifications ─────────────────────────────────────────────────────────

  static AndroidNotificationSound _resolveSound(String ringtonePath) {
    if (ringtonePath.startsWith('asset:')) {
      final name = ringtonePath.replaceFirst('asset:', '');
      return RawResourceAndroidNotificationSound(name);
    }
    if (ringtonePath != 'default') {
      return UriAndroidNotificationSound(ringtonePath);
    }
    // 'default' → use a1 so notification and AlarmRingScreen play the same file.
    return RawResourceAndroidNotificationSound('a1');
  }

  static Future<void> _scheduleNotification(AlarmModel alarm) async {
    if (!alarm.isActive) return;

    final now = DateTime.now();
    var scheduled = DateTime(
      now.year, now.month, now.day,
      alarm.hour, alarm.minute,
    ).subtract(Duration(minutes: alarm.reminderMins));

    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    final tzScheduled = tz.TZDateTime.from(scheduled, tz.local);
    final sound = _resolveSound(alarm.ringtonePath);
    final body = alarm.reminderMins > 0
        ? 'تنبيه: ${alarm.reminderLabel}'
        : 'حان موعد المنبه!';

    // Show alarm image in notification if available
    StyleInformation? styleInfo;
    if (alarm.imagePath != null) {
      try {
        if (File(alarm.imagePath!).existsSync()) {
          styleInfo = BigPictureStyleInformation(
            FilePathAndroidBitmap(alarm.imagePath!),
            largeIcon: FilePathAndroidBitmap(alarm.imagePath!),
            contentTitle: alarm.label,
            summaryText: body,
            hideExpandedLargeIcon: false,
          );
        }
      } catch (_) {}
    }

    final androidDetails = AndroidNotificationDetails(
      'smart_alarms_v3',
      'المنبهات الذكية',
      channelDescription: 'تنبيهات المنبهات المجدولة',
      importance: Importance.max,
      priority: Priority.high,
      enableVibration: alarm.vibrate,
      playSound: true,
      sound: sound,
      fullScreenIntent: true,
      autoCancel: true,
      showWhen: false,
      channelShowBadge: false,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      styleInformation: styleInfo,
    );

    await _fln.zonedSchedule(
      alarm.id,
      alarm.label,
      body,
      tzScheduled,
      NotificationDetails(android: androidDetails),
      payload: '${alarm.id}',
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> _cancelNotification(int id) async {
    await _fln.cancel(id);
  }

  static Future<void> rescheduleAll() async {
    for (final a in _cache) {
      await _cancelNotification(a.id);
      if (a.isActive) await _scheduleNotification(a);
    }
  }

  // ── Snooze (one-shot re-notification) ──────────────────────────────────────

  static Future<void> snooze(int alarmId, {int minutes = 10}) async {
    final idx = _cache.indexWhere((a) => a.id == alarmId);
    if (idx == -1) return;
    final alarm = _cache[idx];

    // Snooze IDs are offset by 200 000 to avoid colliding with normal alarm IDs.
    final snoozeId = 200000 + alarmId;
    await _fln.cancel(snoozeId);

    final snoozed =
        tz.TZDateTime.now(tz.local).add(Duration(minutes: minutes));
    final sound = _resolveSound(alarm.ringtonePath);

    final androidDetails = AndroidNotificationDetails(
      'smart_alarms_v3',
      'المنبهات الذكية',
      channelDescription: 'تنبيهات المنبهات المجدولة',
      importance: Importance.max,
      priority: Priority.high,
      enableVibration: true,
      playSound: true,
      sound: sound,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
    );

    await _fln.zonedSchedule(
      snoozeId,
      alarm.label,
      'تذكير مؤجل ($minutes دقائق)',
      snoozed,
      NotificationDetails(android: androidDetails),
      payload: '$alarmId',
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }
}
