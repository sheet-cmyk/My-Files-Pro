import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/alarm_service.dart';
import '../services/app_files_service.dart';
import '../l10n/strings.dart';

// ── Time formatting helper ────────────────────────────────────────────────────
String _fmtTime(int hour, int minute, bool use24h) {
  final mm = minute.toString().padLeft(2, '0');
  if (use24h) {
    return '${hour.toString().padLeft(2, '0')}:$mm';
  }
  final h    = hour % 12 == 0 ? 12 : hour % 12;
  final ampm = S.isAr
      ? (hour < 12 ? 'ص' : 'م')
      : (hour < 12 ? 'AM' : 'PM');
  return '${h.toString().padLeft(2, '0')}:$mm $ampm';
}

// ── Entry point ───────────────────────────────────────────────────────────────

class AlarmScreen extends StatefulWidget {
  const AlarmScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AlarmScreen()));

  /// Opens the alarm editor directly with a pre-attached image (from the camera).
  static Future<void> newAlarmWithImage(
      BuildContext context, String imagePath) async {
    final prefs = await SharedPreferences.getInstance();
    final use24h = prefs.getBool('alarm_use24h') ?? true;
    if (!context.mounted) return;
    final result = await showModalBottomSheet<AlarmModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _AlarmEditor(use24h: use24h, initialImagePath: imagePath),
    );
    if (result == null) return;
    await AlarmService.add(
      label: result.label,
      hour: result.hour,
      minute: result.minute,
      imagePath: result.imagePath,
      reminderMins: result.reminderMins,
      ringtonePath: result.ringtonePath,
      vibrate: result.vibrate,
    );
  }

  @override
  State<AlarmScreen> createState() => _AlarmScreenState();
}

class _AlarmScreenState extends State<AlarmScreen> with LocaleAware<AlarmScreen> {
  List<AlarmModel> _alarms = [];
  bool _use24h = true;

  static const _prefKey24h = 'alarm_use24h';

  @override
  void initState() {
    super.initState();
    _reload();
    _loadPref();
  }

  Future<void> _loadPref() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _use24h = prefs.getBool(_prefKey24h) ?? true);
  }

  Future<void> _toggleFormat() async {
    final v = !_use24h;
    setState(() => _use24h = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey24h, v);
  }

  void _reload() => setState(() => _alarms = AlarmService.all.toList());

  // ── Add / Edit ─────────────────────────────────────────────────────────────

  Future<void> _showEditor({AlarmModel? alarm}) async {
    final result = await showModalBottomSheet<AlarmModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AlarmEditor(existing: alarm, use24h: _use24h),
    );
    if (result == null) return;
    if (alarm == null) {
      await AlarmService.add(
        label:        result.label,
        hour:         result.hour,
        minute:       result.minute,
        imagePath:    result.imagePath,
        reminderMins: result.reminderMins,
        ringtonePath: result.ringtonePath,
        vibrate:      result.vibrate,
      );
    } else {
      await AlarmService.update(result);
    }
    _reload();
  }

  Future<void> _delete(AlarmModel alarm) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(S.deleteAlarm, style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
        content: Text(S.deleteAlarmConfirm(alarm.label), style: GoogleFonts.cairo()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
              child: Text(S.cancel, style: GoogleFonts.cairo())),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: Text(S.delete, style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await AlarmService.remove(alarm.id);
    _reload();
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        appBar: _buildAppBar(),
        body: _alarms.isEmpty ? _buildEmpty() : _buildList(),
        floatingActionButton: AlarmService.count < AlarmService.maxAlarms
            ? FloatingActionButton.extended(
                backgroundColor: const Color(0xFFE8904A),
                foregroundColor: Colors.white,
                icon: const Icon(Icons.add_alarm_rounded),
                label: Text(S.newAlarmBtn, style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
                onPressed: () => _showEditor(),
              )
            : null,
      ),
    );
  }

  AppBar _buildAppBar() {
    final count = _alarms.length;
    final pct   = (count / AlarmService.maxAlarms).clamp(0.0, 1.0);
    final color = count >= AlarmService.maxAlarms ? Colors.red : const Color(0xFFE8904A);

    return AppBar(
      backgroundColor: const Color(0xFFE8904A),
      foregroundColor: Colors.white,
      title: Text(S.smartAlarms,
          style: GoogleFonts.cairo(fontWeight: FontWeight.w800, color: Colors.white)),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(6),
        child: Container(
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(3),
              color: Colors.white.withValues(alpha: 0.3)),
          child: FractionallySizedBox(
            widthFactor: pct,
            alignment: Alignment.centerRight,
            child: Container(
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3), color: color),
            ),
          ),
        ),
      ),
      actions: [
        // 12h / 24h flip toggle
        GestureDetector(
          onTap: _toggleFormat,
          child: Container(
            margin: const EdgeInsets.only(left: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(12),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              transitionBuilder: (child, anim) {
                final flip = Tween<double>(begin: math.pi / 2, end: 0.0)
                    .animate(CurvedAnimation(parent: anim, curve: Curves.easeOutBack));
                return AnimatedBuilder(
                  animation: flip,
                  child: child,
                  builder: (_, c) => Transform(
                    transform: Matrix4.rotationY(flip.value),
                    alignment: Alignment.center,
                    child: c,
                  ),
                );
              },
              child: Text(
                _use24h ? '24h' : '12h',
                key: ValueKey(_use24h),
                style: GoogleFonts.cairo(
                    fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$count/${AlarmService.maxAlarms}',
                style: GoogleFonts.cairo(
                    fontSize: 13, fontWeight: FontWeight.w700,
                    color: count >= AlarmService.maxAlarms ? Colors.yellow : Colors.white)),
            Text(S.alarmUnit, style: GoogleFonts.cairo(fontSize: 10, color: Colors.white70)),
          ]),
        ),
      ],
    );
  }

  Widget _buildEmpty() => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.alarm_off_rounded, size: 72, color: Color(0xFFE8904A)),
          const SizedBox(height: 12),
          Text(S.noAlarms,
              style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.black54)),
          const SizedBox(height: 6),
          Text(S.addAlarmHint,
              style: GoogleFonts.cairo(fontSize: 13, color: Colors.black38)),
        ]),
      );

  Widget _buildList() {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
      itemCount: _alarms.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _buildAlarmTile(_alarms[i]),
    );
  }

  Widget _buildAlarmTile(AlarmModel alarm) {
    return Dismissible(
      key: ValueKey(alarm.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
            color: Colors.red, borderRadius: BorderRadius.circular(20)),
        child: const Icon(Icons.delete_rounded, color: Colors.white, size: 28),
      ),
      confirmDismiss: (_) async {
        await _delete(alarm);
        return false;
      },
      child: GestureDetector(
        onTap: () => _showEditor(alarm: alarm),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: alarm.isActive
                  ? const Color(0xFFE8904A).withValues(alpha: 0.5)
                  : Colors.grey.withValues(alpha: 0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.orange.withValues(alpha: alarm.isActive ? 0.12 : 0.04),
                blurRadius: 10, offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(children: [
            // Image thumbnail
            if (alarm.imagePath != null)
              alarm.imagePath!.toLowerCase().endsWith('.pdf')
                  ? Container(
                      width: 52, height: 52,
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.picture_as_pdf_rounded,
                          color: Colors.red, size: 28),
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(File(alarm.imagePath!),
                          width: 52, height: 52, fit: BoxFit.cover),
                    )
            else
              Container(
                width: 52, height: 52,
                decoration: BoxDecoration(
                  color: alarm.isActive
                      ? const Color(0xFFE8904A).withValues(alpha: 0.15)
                      : Colors.grey.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.alarm_rounded,
                    color: alarm.isActive ? const Color(0xFFE8904A) : Colors.grey,
                    size: 28),
              ),
            const SizedBox(width: 12),

            // ── FIX 1: Expanded يمنع الطفحان ──────────────────────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alarm.label,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: GoogleFonts.cairo(
                        fontSize: 15, fontWeight: FontWeight.w700,
                        color: alarm.isActive ? Colors.black87 : Colors.grey),
                  ),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(Icons.schedule_rounded, size: 13,
                        color: alarm.isActive ? const Color(0xFFE8904A) : Colors.grey),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        _fmtTime(alarm.hour, alarm.minute, _use24h),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: GoogleFonts.cairo(
                            fontSize: 20, fontWeight: FontWeight.w900,
                            color: alarm.isActive ? const Color(0xFFE8904A) : Colors.grey),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (alarm.reminderMins > 0)
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            alarm.reminderLabel,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cairo(fontSize: 10, color: Colors.blue.shade700),
                          ),
                        ),
                      ),
                  ]),
                ],
              ),
            ),

            // Delete
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded,
                  color: Colors.red, size: 22),
              tooltip: S.delete,
              onPressed: () => _delete(alarm),
            ),

            // Toggle
            Switch.adaptive(
              value: alarm.isActive,
              activeThumbColor: const Color(0xFFE8904A),
              activeTrackColor: const Color(0xFFE8904A).withValues(alpha: 0.4),
              onChanged: (_) async {
                await AlarmService.toggle(alarm.id);
                _reload();
              },
            ),
          ]),
        ),
      ),
    );
  }
}

// ── Alarm Editor Bottom Sheet ──────────────────────────────────────────────────

class _AlarmEditor extends StatefulWidget {
  final AlarmModel? existing;
  final bool use24h;
  final String? initialImagePath;
  const _AlarmEditor({this.existing, this.use24h = true, this.initialImagePath});

  @override
  State<_AlarmEditor> createState() => _AlarmEditorState();
}

class _AlarmEditorState extends State<_AlarmEditor>
    with LocaleAware<_AlarmEditor> {
  late TextEditingController _labelCtrl;
  late int    _hour;
  late int    _minute;
  late int    _reminderMins;
  String?     _imagePath;
  late String _ringtonePath;
  // ── FIX 2: حالة 12h/24h داخل الـ editor ──────────────────────────────────
  late bool   _use24h;

  final AudioPlayer _player = AudioPlayer();
  String? _playingTone;

  List<(String, String, IconData)> get _builtinTones => [
    ('default',                              S.deviceTone,   Icons.phone_android_rounded),
    ('asset:iphone',                         'آيفون',        Icons.music_note_rounded),
    ('asset:nokia3310',                      'نوكيا 3310',   Icons.music_note_rounded),
    ('asset:samsung_galaxy_s22',             'سامسونج S22',  Icons.music_note_rounded),
    ('asset:Classic Ringtone (6)',           'كلاسيك',       Icons.music_note_rounded),
    ('asset:chardonneret 2',                 'طبيعة',        Icons.music_note_rounded),
    ('asset:a very sweet ringtone for mobile', 'عذب',        Icons.music_note_rounded),
    ('asset:Riaswgtone (4)',                 'رنة خاصة',     Icons.music_note_rounded),
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _labelCtrl    = TextEditingController(text: e?.label ?? '');
    _hour         = e?.hour         ?? TimeOfDay.now().hour;
    _minute       = e?.minute       ?? TimeOfDay.now().minute;
    _reminderMins = e?.reminderMins ?? 0;
    _imagePath    = e?.imagePath ?? widget.initialImagePath;
    _ringtonePath = e?.ringtonePath ?? 'default';
    _use24h       = widget.use24h; // ← ابدأ بقيمة الـ parent ثم اتركها تتغير
  }

  @override
  void dispose() {
    _player.dispose();
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _previewTone(String path) async {
    await _player.stop();
    if (_playingTone == path) {
      setState(() => _playingTone = null);
      return;
    }
    setState(() => _playingTone = path);
    try {
      if (path == 'default') {
        setState(() => _playingTone = null);
        return;
      }
      if (path.startsWith('asset:')) {
        final name = path.replaceFirst('asset:', '');
        await _player.play(AssetSource('audio/$name.mp3'));
      } else {
        await _player.play(DeviceFileSource(path));
      }
      _player.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playingTone = null);
      });
    } catch (_) {
      setState(() => _playingTone = null);
    }
  }

  Future<void> _pickDeviceTone() async {
    await _player.stop();
    setState(() => _playingTone = null);
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
    );
    if (result?.files.single.path != null) {
      setState(() => _ringtonePath = result!.files.single.path!);
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
      builder: (ctx, child) => Directionality(
        textDirection: S.textDir,
        child: MediaQuery(
          data: MediaQuery.of(ctx).copyWith(
            alwaysUse24HourFormat: _use24h, // ← استخدم الحالة المحلية
          ),
          child: child!,
        ),
      ),
    );
    if (t != null) setState(() { _hour = t.hour; _minute = t.minute; });
  }

  void _save() {
    final label = _labelCtrl.text.trim();
    if (label.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(S.enterAlarmName, style: GoogleFonts.cairo()),
            backgroundColor: Colors.red),
      );
      return;
    }
    final result = (widget.existing ?? AlarmModel(
      id: 0, label: '', hour: 0, minute: 0,
    )).copyWith(
      label:        label,
      hour:         _hour,
      minute:       _minute,
      imagePath:    _imagePath,
      reminderMins: _reminderMins,
      ringtonePath: _ringtonePath,
      isActive:     widget.existing?.isActive ?? true,
    );
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = _fmtTime(_hour, _minute, _use24h); // ← استخدم الحالة المحلية

    return Directionality(
      textDirection: S.textDir,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Handle
            Center(child: Container(width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),

            Text(widget.existing == null ? S.newAlarm : S.editAlarm,
                style: GoogleFonts.cairo(fontSize: 20, fontWeight: FontWeight.w800),
                textAlign: TextAlign.center),
            const SizedBox(height: 20),

            // Time picker button
            GestureDetector(
              onTap: _pickTime,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5C88A).withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE8904A).withValues(alpha: 0.4)),
                ),
                child: Column(children: [
                  Text(timeStr,
                      style: GoogleFonts.cairo(
                          fontSize: 52, fontWeight: FontWeight.w900,
                          color: const Color(0xFFE8904A), height: 1.0)),
                  Text(S.tapChangeTime,
                      style: GoogleFonts.cairo(fontSize: 12, color: Colors.black45)),
                ]),
              ),
            ),

            // ── FIX 2: زر 12h/24h تحت الساعة مباشرة ────────────────────────
            const SizedBox(height: 10),
            Align(
              alignment: S.textDir == TextDirection.rtl
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: GestureDetector(
                onTap: () => setState(() => _use24h = !_use24h),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: _use24h
                        ? const Color(0xFFE8904A).withValues(alpha: 0.12)
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _use24h
                          ? const Color(0xFFE8904A)
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.access_time_rounded,
                        size: 14,
                        color: _use24h ? const Color(0xFFE8904A) : Colors.black45),
                    const SizedBox(width: 6),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim, child: child),
                      child: Text(
                        _use24h ? '24h' : '12h',
                        key: ValueKey(_use24h),
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _use24h
                              ? const Color(0xFFE8904A)
                              : Colors.black45,
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Label
            TextField(
              controller: _labelCtrl,
              style: GoogleFonts.cairo(),
              decoration: InputDecoration(
                labelText: S.alarmNameLabel,
                labelStyle: GoogleFonts.cairo(),
                prefixIcon: const Icon(Icons.label_rounded, color: Color(0xFFE8904A)),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE8904A), width: 2)),
              ),
            ),
            const SizedBox(height: 14),

            // Reminder selector
            Text(S.earlyReminder, style: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _reminderChip(S.atTime, 0),
                const SizedBox(width: 8),
                _reminderChip(S.before3Hours, 180),
                const SizedBox(width: 8),
                _reminderChip(S.before4Hours, 240),
              ]),
            ),
            const SizedBox(height: 14),

            // Ringtone picker
            Text(S.alarmTone, style: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                ..._builtinTones.map((tone) {
                  final selected = _ringtonePath == tone.$1;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _ringtonePath = tone.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFE8904A)
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFFE8904A)
                                : Colors.grey.shade300,
                          ),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(tone.$3, size: 15,
                              color: selected ? Colors.white : Colors.black54),
                          const SizedBox(width: 5),
                          Text(tone.$2,
                              style: GoogleFonts.cairo(
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: selected
                                      ? Colors.white
                                      : Colors.black54)),
                          if (tone.$1 != 'default') ...[
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () => _previewTone(tone.$1),
                              child: Icon(
                                _playingTone == tone.$1
                                    ? Icons.stop_circle_rounded
                                    : Icons.play_circle_rounded,
                                size: 18,
                                color: selected
                                    ? Colors.white
                                    : const Color(0xFFE8904A),
                              ),
                            ),
                          ],
                        ]),
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: _pickDeviceTone,
                  icon: const Icon(Icons.folder_open_rounded,
                      size: 15, color: Color(0xFFE8904A)),
                  label: Text(S.fromDevice,
                      style: GoogleFonts.cairo(
                          fontSize: 12, color: const Color(0xFFE8904A))),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFE8904A)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                ),
              ]),
            ),
            if (!_builtinTones.any((t) => t.$1 == _ringtonePath))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(children: [
                  const Icon(Icons.audio_file_rounded,
                      size: 14, color: Color(0xFFE8904A)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(_ringtonePath.split('/').last,
                        style: GoogleFonts.cairo(
                            fontSize: 11, color: Colors.black54),
                        overflow: TextOverflow.ellipsis),
                  ),
                ]),
              ),
            const SizedBox(height: 14),

            // File attachment — categories + camera
            Text(S.attachedFile, style: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 8),
            if (_imagePath != null) ...[
              Row(children: [
                _filePreview(_imagePath!, 64),
                const SizedBox(width: 10),
                IconButton(
                  onPressed: () => setState(() => _imagePath = null),
                  icon: const Icon(Icons.close_rounded, color: Colors.red),
                ),
              ]),
              const SizedBox(height: 10),
            ],
            SizedBox(
              height: 82,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.zero,
                children: [
                  // صور tile
                  GestureDetector(
                    onTap: () async {
                      final picked = await showModalBottomSheet<String>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const _AllAppImagesPicker(),
                      );
                      if (picked != null && mounted) setState(() => _imagePath = picked);
                    },
                    child: Container(
                      width: 72,
                      margin: const EdgeInsets.only(left: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF2563EB).withValues(alpha: 0.4)),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.photo_library_rounded,
                            color: Color(0xFF2563EB), size: 26),
                        const SizedBox(height: 5),
                        Text(S.photosLabel,
                            style: GoogleFonts.cairo(
                                fontSize: 9, color: const Color(0xFF2563EB),
                                fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center),
                      ]),
                    ),
                  ),
                  // مستندات tile
                  GestureDetector(
                    onTap: () async {
                      final picked = await showModalBottomSheet<String>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const _AllAppDocsPicker(),
                      );
                      if (picked != null && mounted) setState(() => _imagePath = picked);
                    },
                    child: Container(
                      width: 72,
                      margin: const EdgeInsets.only(left: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFF7C3AED).withValues(alpha: 0.4)),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.folder_copy_rounded,
                            color: Color(0xFF7C3AED), size: 26),
                        const SizedBox(height: 5),
                        Text(S.documentsLabel,
                            style: GoogleFonts.cairo(
                                fontSize: 9, color: const Color(0xFF7C3AED),
                                fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center),
                      ]),
                    ),
                  ),
                  // Camera tile
                  GestureDetector(
                    onTap: () async {
                      final img = await ImagePicker()
                          .pickImage(source: ImageSource.camera, imageQuality: 80);
                      if (img != null && mounted) setState(() => _imagePath = img.path);
                    },
                    child: Container(
                      width: 72,
                      margin: const EdgeInsets.only(left: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8904A).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: const Color(0xFFE8904A).withValues(alpha: 0.4)),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.camera_alt_rounded,
                            color: Color(0xFFE8904A), size: 26),
                        const SizedBox(height: 5),
                        Text(S.takePhoto,
                            style: GoogleFonts.cairo(
                                fontSize: 9, color: const Color(0xFFE8904A),
                                fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Save button
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(S.saveAlarm, style: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 16)),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE8904A),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _reminderChip(String label, int mins) {
    final selected = _reminderMins == mins;
    return GestureDetector(
      onTap: () => setState(() => _reminderMins = mins),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE8904A) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: selected ? const Color(0xFFE8904A) : Colors.grey.shade300),
        ),
        child: Text(label,
            style: GoogleFonts.cairo(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Colors.white : Colors.black54)),
      ),
    );
  }

  Widget _filePreview(String path, double size) {
    final isPdf = path.toLowerCase().endsWith('.pdf');
    if (isPdf) {
      return Container(
        width: size, height: size,
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.picture_as_pdf_rounded, color: Colors.red, size: 32),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.file(File(path), width: size, height: size, fit: BoxFit.cover),
    );
  }
}

// ── All App Images Picker ─────────────────────────────────────────────────────

class _AllAppImagesPicker extends StatefulWidget {
  const _AllAppImagesPicker();

  @override
  State<_AllAppImagesPicker> createState() => _AllAppImagesPickerState();
}

class _AllAppImagesPickerState extends State<_AllAppImagesPicker>
    with LocaleAware<_AllAppImagesPicker> {
  List<File> _images = [];
  bool _loading = true;
  String? _filterKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all  = await AppFilesService.getAllFiles();
    final imgs = all
        .where((f) => AppFilesService.typeOf(f) == AppFileType.image)
        .toList();
    if (!mounted) return;
    setState(() { _images = imgs; _loading = false; });
  }

  List<File> get _filtered {
    if (_filterKey == null) return _images;
    return _images.where((f) => f.path.contains('/$_filterKey/')).toList();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _filtered;
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(children: [
        const SizedBox(height: 12),
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(height: 10),
        Text(S.appImages,
            style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              _chip(null, S.allLabel, Icons.apps_rounded),
              ...kCategories.entries.map(
                (e) => _chip(e.key, S.isAr ? e.value.nameAr : e.value.nameEn, e.value.icon, color: e.value.color),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Expanded(child: Center(
              child: CircularProgressIndicator(color: Color(0xFFE8904A))))
        else if (shown.isEmpty)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.image_not_supported_rounded,
                  size: 60, color: Colors.grey.shade300),
              const SizedBox(height: 12),
              Text(S.noImagesSection,
                  style: GoogleFonts.cairo(fontSize: 14, color: Colors.black45)),
              const SizedBox(height: 6),
              Text(S.takeNewPhoto,
                  style: GoogleFonts.cairo(fontSize: 12, color: Colors.black38)),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () async {
                  final img = await ImagePicker()
                      .pickImage(source: ImageSource.gallery, imageQuality: 80);
                  if (img != null && mounted) Navigator.pop(context, img.path);
                },
                icon: const Icon(Icons.photo_library_rounded,
                    color: Color(0xFFE8904A)),
                label: Text(S.openGallery,
                    style: GoogleFonts.cairo(
                        color: const Color(0xFFE8904A),
                        fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFE8904A)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 12),
                ),
              ),
            ]),
          )
        else
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: shown.length,
              itemBuilder: (_, i) {
                final file = shown[i];
                return GestureDetector(
                  onTap: () => Navigator.pop(context, file.path),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(file, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.broken_image_rounded,
                                  color: Colors.grey),
                            )),
                  ),
                );
              },
            ),
          ),
      ]),
    );
  }

  Widget _chip(String? key, String label, IconData icon, {Color? color}) {
    final selected = _filterKey == key;
    final c = color ?? const Color(0xFFE8904A);
    return GestureDetector(
      onTap: () => setState(() => _filterKey = key),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(left: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? c : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? c : Colors.grey.shade300),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14,
              color: selected ? Colors.white : Colors.black54),
          const SizedBox(width: 5),
          Text(label,
              style: GoogleFonts.cairo(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.white : Colors.black54)),
        ]),
      ),
    );
  }
}

// ── All App Docs Picker ───────────────────────────────────────────────────────

class _AllAppDocsPicker extends StatefulWidget {
  const _AllAppDocsPicker();

  @override
  State<_AllAppDocsPicker> createState() => _AllAppDocsPickerState();
}

class _AllAppDocsPickerState extends State<_AllAppDocsPicker>
    with LocaleAware<_AllAppDocsPicker> {
  List<File> _docs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await AppFilesService.getAllFiles();
    final docs = all.where((f) {
      final t = AppFilesService.typeOf(f);
      return t == AppFileType.pdf || t == AppFileType.document || t == AppFileType.txt;
    }).toList();
    if (!mounted) return;
    setState(() { _docs = docs; _loading = false; });
  }

  bool _isPdf(File f) => f.path.toLowerCase().endsWith('.pdf');

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(children: [
        const SizedBox(height: 12),
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(height: 10),
        Text(S.appDocuments,
            style: GoogleFonts.cairo(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        if (_loading)
          const Expanded(child: Center(
              child: CircularProgressIndicator(color: Color(0xFF7C3AED))))
        else if (_docs.isEmpty)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.folder_open_rounded,
                  size: 60, color: Colors.grey.shade300),
              const SizedBox(height: 12),
              Text(S.noDocuments,
                  style: GoogleFonts.cairo(fontSize: 14, color: Colors.black45)),
              const SizedBox(height: 6),
              Text(S.saveDocsFirst,
                  style: GoogleFonts.cairo(fontSize: 12, color: Colors.black38)),
            ]),
          )
        else
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: _docs.length,
              itemBuilder: (_, i) {
                final file = _docs[i];
                final name = file.path.split('/').last;
                return GestureDetector(
                  onTap: () => Navigator.pop(context, file.path),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      color: _isPdf(file)
                          ? Colors.red.shade50
                          : Colors.purple.shade50,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isPdf(file)
                                ? Icons.picture_as_pdf_rounded
                                : Icons.insert_drive_file_rounded,
                            color: _isPdf(file)
                                ? Colors.red
                                : const Color(0xFF7C3AED),
                            size: 36,
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              name,
                              style: GoogleFonts.cairo(
                                  fontSize: 9,
                                  color: _isPdf(file)
                                      ? Colors.red.shade700
                                      : Colors.purple.shade700),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ]),
    );
  }
}

// ── App Category Image Picker ─────────────────────────────────────────────────

class _AppCategoryImagePicker extends StatefulWidget {
  final String categoryKey;
  const _AppCategoryImagePicker({required this.categoryKey});

  @override
  State<_AppCategoryImagePicker> createState() =>
      _AppCategoryImagePickerState();
}

class _AppCategoryImagePickerState extends State<_AppCategoryImagePicker>
    with LocaleAware<_AppCategoryImagePicker> {
  List<File> _files = [];
  bool _loading = true;

  static const _allowedExts = {
    '.jpg', '.jpeg', '.png', '.webp', '.bmp', '.gif', '.heic',
    '.JPG', '.JPEG', '.PNG', '.WEBP', '.BMP', '.GIF', '.HEIC',
    '.pdf', '.PDF',
  };

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration.zero, _load);
  }

  Future<void> _load() async {
    try {
      final dir = await AppFilesService.getCategoryDir(widget.categoryKey);
      final files = dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) {
            final dot = f.path.lastIndexOf('.');
            if (dot < 0) return false;
            return _allowedExts.contains(f.path.substring(dot));
          })
          .toList()
        ..sort((a, b) =>
            b.statSync().modified.compareTo(a.statSync().modified));
      if (!mounted) return;
      setState(() { _files = files; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _files = []; _loading = false; });
    }
  }

  bool _isPdf(File f) => f.path.toLowerCase().endsWith('.pdf');

  @override
  Widget build(BuildContext context) {
    final meta = kCategories[widget.categoryKey]!;
    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(children: [
        const SizedBox(height: 12),
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Icon(meta.icon, color: meta.color, size: 22),
            const SizedBox(width: 8),
            Text(S.isAr ? meta.nameAr : meta.nameEn,
                style: GoogleFonts.cairo(
                    fontSize: 18, fontWeight: FontWeight.w800,
                    color: meta.color)),
          ]),
        ),
        const SizedBox(height: 10),
        if (_loading)
          const Expanded(child: Center(
              child: CircularProgressIndicator(color: Color(0xFFE8904A))))
        else if (_files.isEmpty)
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.folder_open_rounded,
                  size: 60, color: Colors.grey.shade300),
              const SizedBox(height: 12),
              Text(S.noFilesSection,
                  style: GoogleFonts.cairo(fontSize: 14, color: Colors.black45)),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () async {
                  final img = await ImagePicker()
                      .pickImage(source: ImageSource.gallery, imageQuality: 80);
                  if (img != null && mounted) Navigator.pop(context, img.path);
                },
                icon: const Icon(Icons.photo_library_rounded,
                    color: Color(0xFFE8904A)),
                label: Text(S.openGallery,
                    style: GoogleFonts.cairo(
                        color: const Color(0xFFE8904A),
                        fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFE8904A)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 12),
                ),
              ),
            ]),
          )
        else
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 6,
                mainAxisSpacing: 6,
              ),
              itemCount: _files.length,
              itemBuilder: (_, i) {
                final file = _files[i];
                return GestureDetector(
                  onTap: () => Navigator.pop(context, file.path),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _isPdf(file)
                        ? Container(
                            color: Colors.red.shade50,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.picture_as_pdf_rounded,
                                    color: Colors.red, size: 36),
                                const SizedBox(height: 4),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    file.path.split('/').last,
                                    style: GoogleFonts.cairo(
                                        fontSize: 9, color: Colors.red.shade700),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Image.file(file, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                                  color: Colors.grey.shade200,
                                  child: const Icon(Icons.broken_image_rounded,
                                      color: Colors.grey),
                                )),
                  ),
                );
              },
            ),
          ),
      ]),
    );
  }
}

// ── Circular Arc Painter ──────────────────────────────────────────────────────

class AlarmArcPainter extends CustomPainter {
  final double progress;
  final Color  color;

  const AlarmArcPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2 - 3;

    final bg = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, bg);

    if (progress > 0) {
      final fg = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        fg,
      );
    }
  }

  @override
  bool shouldRepaint(covariant AlarmArcPainter old) =>
      old.progress != progress || old.color != color;
}
