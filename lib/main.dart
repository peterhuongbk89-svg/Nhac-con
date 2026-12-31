import 'dart:async';

import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NhacConApp());
}

// =====================================================
// APP
// =====================================================

class NhacConApp extends StatelessWidget {
  const NhacConApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NHẮC CON',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2864D8),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
      ),
      home: const ParentHomePage(),
    );
  }
}

// =====================================================
// CHILD MODEL
// =====================================================

class ChildProfile {
  ChildProfile({
    required this.name,
    required this.birthDate,
    required this.gender,
    String? id,
    this.imagePath,
    this.avatarEmoji,
  }) : id = id ?? name;

  final String id;
  final String name;
  final DateTime birthDate;
  final String gender;
  final String? imagePath;
  final String? avatarEmoji;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'birthDate': birthDate.toIso8601String(),
    'gender': gender,
    'imagePath': imagePath,
    'avatarEmoji': avatarEmoji,
  };

  factory ChildProfile.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String;

    return ChildProfile(
      id: json['id'] as String? ?? name,
      name: name,
      birthDate: DateTime.parse(json['birthDate'] as String),
      gender: json['gender'] as String? ?? 'Nam',
      imagePath: json['imagePath'] as String?,
      avatarEmoji: json['avatarEmoji'] as String?,
    );
  }
}

// =====================================================
// FAMILY PROFILE + AVATAR HELPERS
// =====================================================

class FamilyProfile {
  const FamilyProfile({this.name = 'Gia đình của bạn', this.imagePath, this.avatarEmoji = '🏡'});
  final String name;
  final String? imagePath;
  final String? avatarEmoji;
  Map<String, dynamic> toJson() => {'name': name, 'imagePath': imagePath, 'avatarEmoji': avatarEmoji};
  factory FamilyProfile.fromJson(Map<String, dynamic> json) => FamilyProfile(
    name: json['name'] as String? ?? 'Gia đình của bạn',
    imagePath: json['imagePath'] as String?,
    avatarEmoji: json['avatarEmoji'] as String? ?? '🏡',
  );
}

const List<String> _cartoonAvatars = ['🐻','🐼','🦊','🐰','🦁','🐸','🐱','🐶','🦄','🐣','🚀','🌈','🐨','🐯','🐵','🦋'];

Future<String> _savePickedImage(XFile picked) async {
  final directory = await getApplicationDocumentsDirectory();
  final avatarDirectory = Directory('${directory.path}/nhac_con_avatars');
  if (!await avatarDirectory.exists()) await avatarDirectory.create(recursive: true);
  final extension = picked.name.contains('.') ? picked.name.split('.').last : 'jpg';
  final destination = '${avatarDirectory.path}/${DateTime.now().microsecondsSinceEpoch}.$extension';
  return (await File(picked.path).copy(destination)).path;
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, this.imagePath, this.emoji, this.size = 56, this.background = const Color(0xFFE5EEFF)});
  final String? imagePath;
  final String? emoji;
  final double size;
  final Color background;
  @override
  Widget build(BuildContext context) {
    final hasImage = imagePath != null && File(imagePath!).existsSync();
    return Container(width: size, height: size, decoration: BoxDecoration(color: background, shape: BoxShape.circle), clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: hasImage ? Image.file(File(imagePath!), width: size, height: size, fit: BoxFit.cover)
        : Text(emoji ?? '👧', style: TextStyle(fontSize: size * .52)),
    );
  }
}

// =====================================================
// TASK MODEL
// =====================================================

class TaskExtensionRecord {
  const TaskExtensionRecord({
    required this.minutes,
    required this.extendedAt,
    required this.previousDeadline,
    required this.newDeadline,
  });

  final int minutes;
  final DateTime extendedAt;
  final DateTime previousDeadline;
  final DateTime newDeadline;

  Map<String, dynamic> toJson() => {
        'minutes': minutes,
        'extendedAt': extendedAt.toIso8601String(),
        'previousDeadline': previousDeadline.toIso8601String(),
        'newDeadline': newDeadline.toIso8601String(),
      };

  factory TaskExtensionRecord.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return TaskExtensionRecord(
      minutes: (json['minutes'] as num?)?.toInt() ?? 0,
      extendedAt: DateTime.tryParse(json['extendedAt'] as String? ?? '') ?? now,
      previousDeadline:
          DateTime.tryParse(json['previousDeadline'] as String? ?? '') ?? now,
      newDeadline: DateTime.tryParse(json['newDeadline'] as String? ?? '') ?? now,
    );
  }
}

class TaskItem {
  TaskItem({
    required this.id,
    required this.title,
    required this.date,
    required this.time,
    this.childId,
    bool done = false,
    String? completionStatus,
    required this.durationMinutes,
    List<TaskExtensionRecord>? extensionHistory,
    this.submittedAt,
    this.approvedAt,
    this.rejectedAt,
    this.rejectionNote,
    this.overdueReminderIntervalMinutes = 15,
    this.overdueReminderLimit = 3,
    this.overdueVoiceMessage =
        'Nhiệm vụ {task} của {child} đã quá hạn. Vui lòng hoàn thành hoặc báo với bố mẹ nhé!',
    Map<String, String>? reminderVoiceIds,
  })  : completionStatus = completionStatus ?? (done ? 'completed' : 'assigned'),
        extensionHistory = extensionHistory ?? <TaskExtensionRecord>[],
        reminderVoiceIds = reminderVoiceIds ?? <String, String>{};

  final String id;
  final String title;
  final DateTime date;
  final String time;
  // null means a task shared by the whole family.
  final String? childId;
  String completionStatus; // assigned | awaitingApproval | completed | notCompleted
  int durationMinutes;
  final List<TaskExtensionRecord> extensionHistory;
  DateTime? submittedAt;
  DateTime? approvedAt;
  DateTime? rejectedAt;
  String? rejectionNote;
  int overdueReminderIntervalMinutes;
  int overdueReminderLimit;
  String overdueVoiceMessage;
  // Voice record IDs selected for each reminder event. Empty means system/default sound.
  Map<String, String> reminderVoiceIds;

  bool get isCommon => childId == null;
  bool get done => completionStatus == 'completed';
  bool get awaitingApproval => completionStatus == 'awaitingApproval';
  bool get notCompleted => completionStatus == 'notCompleted';
  bool get remindersActive => completionStatus == 'assigned';

  String phaseAt([DateTime? clock]) {
    final now = clock ?? DateTime.now();
    if (done) return 'Đã hoàn thành';
    if (awaitingApproval) return 'Chờ phụ huynh duyệt';
    if (notCompleted) return 'Không hoàn thành';
    if (!deadlineAt.isAfter(now)) return 'Quá hạn';
    if (!dateTime.isAfter(now)) return 'Đang thực hiện';
    return 'Sắp tới';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'date': date.toIso8601String(),
        'time': time,
        'childId': childId,
        // Keep legacy key for safe migration from older app builds.
        'done': done,
        'completionStatus': completionStatus,
        'durationMinutes': durationMinutes,
        'extensionHistory': extensionHistory.map((item) => item.toJson()).toList(),
        'submittedAt': submittedAt?.toIso8601String(),
        'approvedAt': approvedAt?.toIso8601String(),
        'rejectedAt': rejectedAt?.toIso8601String(),
        'rejectionNote': rejectionNote,
        'overdueReminderIntervalMinutes': overdueReminderIntervalMinutes,
        'overdueReminderLimit': overdueReminderLimit,
        'overdueVoiceMessage': overdueVoiceMessage,
        'reminderVoiceIds': reminderVoiceIds,
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    // Hỗ trợ dữ liệu cũ dùng dateTime và date/time.
    final legacyDateTime = json['dateTime'] is String
        ? DateTime.tryParse(json['dateTime'] as String)
        : null;
    final dateValue = json['date'] is String
        ? DateTime.tryParse(json['date'] as String)
        : legacyDateTime;
    final legacyTime = legacyDateTime == null
        ? null
        : '${legacyDateTime.hour.toString().padLeft(2, '0')}:${legacyDateTime.minute.toString().padLeft(2, '0')}';
    final historyJson = json['extensionHistory'];
    final history = historyJson is List
        ? historyJson.whereType<Map>().map((item) => TaskExtensionRecord.fromJson(Map<String, dynamic>.from(item))).toList()
        : <TaskExtensionRecord>[];

    return TaskItem(
      id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Nhiệm vụ',
      date: DateUtils.dateOnly(dateValue ?? DateTime.now()),
      time: json['time'] as String? ?? legacyTime ?? '09:00',
      childId: json['childId'] as String?,
      done: json['done'] as bool? ?? false,
      completionStatus: json['completionStatus'] as String?,
      durationMinutes: ((json['durationMinutes'] as num?)?.toInt() ?? 120).clamp(5, 43200).toInt(),
      extensionHistory: history,
      submittedAt: DateTime.tryParse(json['submittedAt'] as String? ?? ''),
      approvedAt: DateTime.tryParse(json['approvedAt'] as String? ?? ''),
      rejectedAt: DateTime.tryParse(json['rejectedAt'] as String? ?? ''),
      rejectionNote: json['rejectionNote'] as String?,
      overdueReminderIntervalMinutes: ((json['overdueReminderIntervalMinutes'] as num?)?.toInt() ?? 15).clamp(5, 1440).toInt(),
      overdueReminderLimit: ((json['overdueReminderLimit'] as num?)?.toInt() ?? 3).clamp(1, 10).toInt(),
      overdueVoiceMessage: json['overdueVoiceMessage'] as String? ?? 'Nhiệm vụ {task} của {child} đã quá hạn. Vui lòng hoàn thành hoặc báo với bố mẹ nhé!',
      reminderVoiceIds: (json['reminderVoiceIds'] is Map)
          ? Map<String, String>.from((json['reminderVoiceIds'] as Map).map((key, value) => MapEntry(key.toString(), value.toString())))
          : <String, String>{},
    );
  }

  // Start time remains compatible with the original date/time storage.
  DateTime get dateTime {
    final parts = time.split(':');
    final hour = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 9) : 9;
    final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  DateTime get deadlineAt => dateTime.add(Duration(minutes: durationMinutes));
}

// =====================================================
// HOME PAGE
// =====================================================

class ParentHomePage extends StatefulWidget {
  const ParentHomePage({super.key});

  @override
  State<ParentHomePage> createState() => _ParentHomePageState();
}

class _ParentHomePageState extends State<ParentHomePage> with WidgetsBindingObserver {
  static const String childKey = 'nhac_con_children';
  static const String taskKey = 'nhac_con_tasks';
  static const String familyKey = 'nhac_con_family_profile';
  static const String sectionStateKey = 'nhac_con_task_section_states';
  final Map<String, bool> _sectionExpanded = {};
  FamilyProfile familyProfile = const FamilyProfile();

  final List<ChildProfile> children = [];
  final List<TaskItem> tasks = [];

  bool isLoading = true;
  String? storageError;

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  static const MethodChannel _voiceChannel = MethodChannel('nhac_con/voice_reminders');
  // Native iOS/Android channel dedicated to the family voice library.
  static const MethodChannel _familyVoiceChannel = MethodChannel('nhac_con/family_voice');
  bool _exactAlarmAllowed = false;
  String? _notificationWarning;


  int get completedTasks =>
      tasks.where((task) => task.done).length;

  int get pendingTasks =>
      tasks.where((task) => !task.done && !task.notCompleted && !task.awaitingApproval).length;

  int get tasksAwaitingApproval => tasks.where((task) => task.awaitingApproval).length;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startUp();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && Platform.isAndroid) {
      final hadExactAlarmPermission = _exactAlarmAllowed;
      _refreshExactAlarmPermission().then((_) {
        if (hadExactAlarmPermission != _exactAlarmAllowed) {
          _rebuildAllReminders();
        }
      });
    }
  }

  Future<void> _startUp() async {
    await _initializeNotifications();
    await loadData();
    await _refreshExactAlarmPermission();
    if (!mounted) return;
    await _rebuildAllReminders();
    if (_notificationWarning != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _notificationWarning != null) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_notificationWarning!)));
        }
      });
    }
  }

  Future<void> _initializeNotifications() async {
    try {
      // Local notifications must use the iPhone's actual time zone.
      tzdata.initializeTimeZones();
      final timeZoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneInfo.identifier));

      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          defaultPresentAlert: true,
          defaultPresentBadge: true,
          defaultPresentSound: true,
        ),
      );
      await _notifications.initialize(settings);

      if (Platform.isIOS) {
        final ios = _notifications.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        final granted = await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        if (granted != true) {
          _notificationWarning =
              'iPhone chưa cấp quyền thông báo cho NHẮC CON. Vào Cài đặt > Thông báo > NHẮC CON và bật Cho phép thông báo.';
        }
      } else if (Platform.isAndroid) {
        final android = _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted = await android?.requestNotificationsPermission();
        if (granted == false) {
          _notificationWarning =
              'Hãy bật quyền thông báo cho NHẮC CON trong Cài đặt Android.';
        }
      }
    } catch (error) {
      _notificationWarning = 'Không khởi tạo được thông báo: $error';
      debugPrint('Notification initialization error: $error');
    }
  }

  Future<void> _refreshExactAlarmPermission() async {
    if (!Platform.isAndroid) {
      _exactAlarmAllowed = true;
      return;
    }
    try {
      _exactAlarmAllowed = await _voiceChannel.invokeMethod<bool>('hasExactAlarmPermission') ?? false;
      if (mounted) setState(() {});
    } catch (error) {
      debugPrint('Không kiểm tra được quyền báo thức chính xác: $error');
    }
  }

  Future<void> _requestExactAlarmPermission() async {
    if (!Platform.isAndroid) return;
    try {
      await _voiceChannel.invokeMethod<void>('requestExactAlarmPermission');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Hãy bật quyền “Báo thức và lời nhắc” trong Cài đặt Android, sau đó quay lại ứng dụng.'),
      ));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không mở được cài đặt quyền: $error')));
    }
  }

  Future<void> _testVoice() async {
    if (Platform.isIOS) {
      try {
        await _notifications.show(
          2147483000,
          'NHẮC CON',
          'Thông báo thử trên iPhone đang hoạt động.',
          const NotificationDetails(
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: true,
              presentSound: true,
            ),
          ),
        );
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Không gửi được thông báo thử: $error')),
          );
        }
      }
      return;
    }
    try {
      await _voiceChannel.invokeMethod<void>('speakNow', <String, dynamic>{
        'title': 'NHẮC CON',
        'message': 'Xin chào! Đây là giọng nói nhắc việc của ứng dụng NHẮC CON.',
      });
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không phát thử được giọng nói: $error')));
    }
  }

  int _iosReminderId(String eventId) {
    // Stable, positive notification ID for each task event.
    var hash = 0x811c9dc5;
    for (final unit in eventId.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  Future<void> _scheduleReminder(TaskItem task) async {
    try {
      if (Platform.isIOS) {
        await _cancelIosTaskReminders(task.id);
      } else {
        await _voiceChannel.invokeMethod<void>(
          'cancelTaskReminders',
          <String, dynamic>{'taskId': task.id},
        );
      }
      if (!task.remindersActive) return;

      final now = DateTime.now();
      final startAt = task.dateTime;
      final endAt = task.deadlineAt;
      final reminders = <({String key, DateTime at, String message})>[];
      // Use wording that addresses the actual assignee; family tasks address everyone.
      final reminderAddressee = task.isCommon
          ? 'Cả nhà ơi'
          : '${childName(task.childId)} ơi';
      void add(String key, DateTime at, String message) {
        if (at.isAfter(now)) {
          reminders.add((key: key, at: at, message: message));
        }
      }

      add(
        'before_start',
        startAt.subtract(const Duration(minutes: 10)),
        '$reminderAddressee, sắp đến giờ ${task.title}. Hãy chuẩn bị những thứ cần thiết nhé!',
      );
      add(
        'start',
        startAt,
        '$reminderAddressee, đã đến giờ ${task.title}. Hãy bắt đầu nhiệm vụ nhé!',
      );
      if (task.durationMinutes > 5) {
        add(
          'before_end',
          endAt.subtract(const Duration(minutes: 5)),
          '$reminderAddressee, chỉ còn 5 phút nữa là hết thời gian ${task.title}. Hãy cố gắng hoàn thành nhé!',
        );
      }
      add(
        'end',
        endAt,
        '$reminderAddressee, đã hết thời gian dành cho ${task.title}. Hãy cập nhật kết quả nhé!',
      );

      final overdueBase = endAt.isAfter(now)
          ? endAt.add(Duration(minutes: task.overdueReminderIntervalMinutes))
          : now.add(Duration(minutes: task.overdueReminderIntervalMinutes));
      for (var i = 1; i <= task.overdueReminderLimit; i++) {
        final at = overdueBase.add(
          Duration(minutes: task.overdueReminderIntervalMinutes * (i - 1)),
        );
        final storedOverdueTemplate = task.overdueVoiceMessage ==
                'Nhiệm vụ {task} đã quá hạn. Con hãy hoàn thành hoặc báo với bố mẹ nhé!'
            ? 'Nhiệm vụ {task} của {child} đã quá hạn. Vui lòng hoàn thành hoặc báo với bố mẹ nhé!'
            : task.overdueVoiceMessage;
        final message = storedOverdueTemplate
            .replaceAll('{task}', task.title)
            .replaceAll('{child}', task.isCommon ? 'cả gia đình' : childName(task.childId))
            .replaceAll('{count}', '$i');
        add('overdue_$i', at, message);
      }

      // Resolve the selected family recording for each reminder without
      // modifying the voice-library files or metadata.
      final voicePrefs = await SharedPreferences.getInstance();
      final rawVoiceRecords = voicePrefs.getString('nhac_con_family_voice_records_v1');
      List<dynamic> voiceRecords = <dynamic>[];
      if (rawVoiceRecords != null) {
        try { voiceRecords = jsonDecode(rawVoiceRecords) as List<dynamic>; } catch (_) {}
      }

      for (final reminder in reminders) {
        final eventId = '${task.id}:${reminder.key}';
        final selectedVoiceId = task.reminderVoiceIds[reminder.key];
        String? selectedVoicePath;
        if (selectedVoiceId != null && selectedVoiceId.isNotEmpty) {
          for (final item in voiceRecords) {
            if (item is Map && item['id']?.toString() == selectedVoiceId) {
              final candidate = item['path']?.toString();
              if (candidate != null && await File(candidate).exists()) selectedVoicePath = candidate;
              break;
            }
          }
        }
        if (Platform.isIOS) {
          String? iosSoundName;
          if (selectedVoicePath != null) {
            try {
              iosSoundName = await _familyVoiceChannel.invokeMethod<String>(
                'prepareNotificationSound',
                <String, dynamic>{'path': selectedVoicePath, 'voiceId': selectedVoiceId},
              );
            } catch (error) {
              debugPrint('Không chuẩn bị được âm thanh thông báo iOS: $error');
            }
          }
          await _notifications.zonedSchedule(
            _iosReminderId(eventId),
            'NHẮC CON: ${task.title}',
            reminder.message,
            tz.TZDateTime.from(reminder.at, tz.local),
            NotificationDetails(
              iOS: DarwinNotificationDetails(
                presentAlert: true,
                presentBadge: true,
                presentSound: true,
                sound: iosSoundName,
              ),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: eventId,
          );
        } else {
          await _voiceChannel.invokeMethod<void>(
            'scheduleReminder',
            <String, dynamic>{
              'eventId': eventId,
              'taskId': task.id,
              'triggerAtMillis': reminder.at.millisecondsSinceEpoch,
              'title': task.title,
              'message': reminder.message,
              'voicePath': selectedVoicePath,
            },
          );
        }
      }
    } catch (error) {
      debugPrint('Không thể lên lịch nhắc việc: $error');
      if (Platform.isIOS) {
        _notificationWarning = 'Không thể đặt lịch thông báo trên iPhone: $error';
      }
    }
  }

  Future<void> _cancelIosTaskReminders(String taskId) async {
    const keys = <String>[
      'before_start', 'start', 'before_end', 'end',
      'overdue_1', 'overdue_2', 'overdue_3', 'overdue_4', 'overdue_5',
      'overdue_6', 'overdue_7', 'overdue_8', 'overdue_9', 'overdue_10',
    ];
    for (final key in keys) {
      await _notifications.cancel(_iosReminderId('$taskId:$key'));
    }
  }

  Future<void> _cancelReminder(TaskItem task) async {
    try {
      if (Platform.isIOS) {
        await _cancelIosTaskReminders(task.id);
      } else {
        await _voiceChannel.invokeMethod<void>(
          'cancelTaskReminders',
          <String, dynamic>{'taskId': task.id},
        );
      }
    } catch (error) {
      debugPrint('Không thể hủy lịch nhắc việc: $error');
    }
  }

  Future<void> _rebuildAllReminders() async {
    try {
      if (Platform.isIOS) {
        await _notifications.cancelAll();
      } else {
        await _voiceChannel.invokeMethod<void>('cancelAllReminders');
      }
      for (final task in tasks) {
        await _scheduleReminder(task);
      }
    } catch (error) {
      debugPrint('Không thể đồng bộ lịch nhắc việc: $error');
    }
  }

  Future<void> _speak(String message) async {
    try {
      await _voiceChannel.invokeMethod<void>('speakNow', <String, dynamic>{'title': 'NHẮC CON', 'message': message});
    } catch (error) {
      debugPrint('Không phát được câu thoại: $error');
    }
  }

  // =====================================================
  // LOAD DATA
  // =====================================================

Future<void> loadData() async {
  try {
    final prefs = await SharedPreferences.getInstance();

    final savedChildren = prefs.getString(childKey);
    final savedTasks = prefs.getString(taskKey);
    final savedFamily = prefs.getString(familyKey);
    final savedSectionStates = prefs.getString(sectionStateKey);
    final loadedSectionStates = savedSectionStates == null
        ? <String, bool>{}
        : Map<String, bool>.from(jsonDecode(savedSectionStates) as Map);
    final loadedFamily = savedFamily == null ? const FamilyProfile() : FamilyProfile.fromJson(Map<String, dynamic>.from(jsonDecode(savedFamily) as Map));

    final loadedChildren = savedChildren == null
        ? <ChildProfile>[]
        : (jsonDecode(savedChildren) as List)
            .map((item) => ChildProfile.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ))
            .toList();

    final loadedTasks = savedTasks == null
        ? <TaskItem>[]
        : (jsonDecode(savedTasks) as List)
            .map((item) => TaskItem.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ))
            .toList();

    // Chỉ tạo dữ liệu mẫu khi chưa có dữ liệu lưu
    if (savedChildren == null) {
      loadedChildren.addAll([
        ChildProfile(
          id: 'demo_child_1',
          name: 'Bé 1',
          birthDate: DateTime(2015, 5, 10),
          gender: 'Nam',
        ),
        ChildProfile(
          id: 'demo_child_2',
          name: 'Bé 2',
          birthDate: DateTime(2018, 8, 20),
          gender: 'Nữ',
        ),
      ]);
    }

    if (savedTasks == null) {
      loadedTasks.addAll([
        TaskItem(
          id: 'demo_task_1',
          title: 'Hoàn thành bài tập',
          date: DateUtils.dateOnly(DateTime.now()),
          time: '17:00',
          childId: null,
          done: true,
          durationMinutes: 60,
        ),
        TaskItem(
          id: 'demo_task_2',
          title: 'Đọc sách 30 phút',
          date: DateUtils.dateOnly(DateTime.now()),
          time: '19:00',
          durationMinutes: 30,
        ),
      ]);
    }

    if (!mounted) return;

    setState(() {
      children
        ..clear()
        ..addAll(loadedChildren);

      tasks
        ..clear()
        ..addAll(loadedTasks);
      familyProfile = loadedFamily;
      _sectionExpanded
        ..clear()
        ..addAll(loadedSectionStates);

      isLoading = false;
      storageError = null;
    });

    if (savedChildren == null || savedTasks == null) {
      await saveData();
    }
  } catch (e) {
    if (!mounted) return;

    setState(() {
      isLoading = false;
      storageError = 'Không thể đọc dữ liệu: $e';
    });

    debugPrint('LOAD DATA ERROR: $e');
  }
}

  // =====================================================
  // SAVE DATA
  // =====================================================

  Future<void> saveData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString(
        childKey,
        jsonEncode(children.map((child) => child.toJson()).toList()),
      );

      await prefs.setString(
        taskKey,
        jsonEncode(tasks.map((task) => task.toJson()).toList()),
      );
      await prefs.setString(familyKey, jsonEncode(familyProfile.toJson()));
      await prefs.setString(sectionStateKey, jsonEncode(_sectionExpanded));

      // Do not rebuild the page unnecessarily after every save.
      // In particular, never trigger a parent rebuild while a dialog is open.
      if (mounted && storageError != null) {
        setState(() => storageError = null);
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        storageError = 'Lưu dữ liệu thất bại: $error';
      });
    }
  }

  Future<void> editFamilyProfile() async {
    final updated = await showDialog<FamilyProfile>(context: context, builder: (_) => _FamilyProfileDialog(initial: familyProfile));
    if (!mounted || updated == null) return;
    setState(() => familyProfile = updated);
    await saveData();
  }

  // =====================================================
  // ADD CHILD
  // =====================================================

  Future<void> addChild() async {
    final newChild = await showDialog<ChildProfile>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const _ChildProfileDialog(),
    );

    if (!mounted || newChild == null) return;

    setState(() => children.add(newChild));
    await saveData();
  }

  // =====================================================
  // EDIT CHILD
  // =====================================================

  Future<void> editChild(ChildProfile child) async {
    final updatedChild = await showDialog<ChildProfile>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _ChildProfileDialog(initialChild: child),
    );

    if (!mounted || updatedChild == null) return;

    final index = children.indexWhere((item) => item.id == child.id);
    if (index == -1) return;

    setState(() => children[index] = updatedChild);
    await saveData();
  }

  // =====================================================
  // DELETE CHILD
  // =====================================================

  Future<void> deleteChild(ChildProfile child) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Xóa hồ sơ?'),
          content: Text(
            'Bạn có chắc muốn xóa hồ sơ ${child.name} không? '
            'Nhiệm vụ riêng của bé sẽ được chuyển thành nhiệm vụ chung.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Xóa'),
            ),
          ],
        );
      },
    );

    if (confirm != true || !mounted) return;

    setState(() {
      children.removeWhere((item) => item.id == child.id);

      for (var i = 0; i < tasks.length; i++) {
        final current = tasks[i];
        if (current.childId == child.id) {
          tasks[i] = TaskItem(
            id: current.id,
            title: current.title,
            date: current.date,
            time: current.time,
            childId: null,
            done: current.done,
            durationMinutes: current.durationMinutes,
            completionStatus: current.completionStatus,
            extensionHistory: List<TaskExtensionRecord>.of(current.extensionHistory),
            submittedAt: current.submittedAt,
            approvedAt: current.approvedAt,
            rejectedAt: current.rejectedAt,
            rejectionNote: current.rejectionNote,
            overdueReminderIntervalMinutes: current.overdueReminderIntervalMinutes,
            overdueReminderLimit: current.overdueReminderLimit,
            overdueVoiceMessage: current.overdueVoiceMessage,
          );
        }
      }
    });

    await saveData();
  }

  // =====================================================
  // ADD / EDIT TASK
  // =====================================================

  Future<void> showTaskDialog({TaskItem? task}) async {
    final result = await showDialog<TaskItem>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _TaskDialog(
        children: List<ChildProfile>.of(children),
        initialTask: task,
        formatDate: formatDate,
      ),
    );

    // Hủy hộp thoại trả về null: không cập nhật dữ liệu hoặc lịch nhắc.
    if (!mounted || result == null) return;

    if (task == null) {
      setState(() => tasks.add(result));
    } else {
      final index = tasks.indexWhere((item) => item.id == task.id);
      if (index == -1) return;
      setState(() => tasks[index] = result);
    }

    await saveData();
    await _scheduleReminder(result);
  }

  Future<void> extendTask(TaskItem task, int minutes) async {
    if (!mounted || !task.remindersActive || minutes < 5) return;
    if (task.durationMinutes + minutes > 43200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tổng thời lượng nhiệm vụ không được vượt quá 30 ngày.')),
      );
      return;
    }

    final previousDeadline = task.deadlineAt;
    final extendedAt = DateTime.now();
    setState(() {
      task.durationMinutes += minutes;
      task.extensionHistory.add(
        TaskExtensionRecord(
          minutes: minutes,
          extendedAt: extendedAt,
          previousDeadline: previousDeadline,
          newDeadline: task.deadlineAt,
        ),
      );
    });

    await saveData();
    await _scheduleReminder(task);
    await _speak('Bố mẹ đã gia hạn thời gian ${task.title} cho con đến ${formatClock(task.deadlineAt)} nhé!');

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã gia hạn ${_formatDuration(minutes)}. Hạn mới: ${formatDate(task.deadlineAt)} ${formatClock(task.deadlineAt)}.',
        ),
      ),
    );
  }

  Future<void> _extendTaskCustom(TaskItem task) async {
    // Dùng StatefulWidget riêng cho hộp thoại để tránh lỗi vòng đời
    // Animation/Listenable khi TextField được rebuild trong StatefulBuilder.
    final minutes = await showDialog<int>(
      context: context,
      builder: (_) => const _CustomExtensionDialog(),
    );
    if (!mounted || minutes == null) return;
    await extendTask(task, minutes);
  }

  String _formatDuration(int minutes) {
    if (minutes % 60 == 0) return '${minutes ~/ 60} giờ';
    if (minutes > 60) {
      return '${minutes ~/ 60} giờ ${minutes % 60} phút';
    }
    return '$minutes phút';
  }

  Future<void> _showExtensionHistory(TaskItem task) async {
    if (task.extensionHistory.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Lịch sử gia hạn'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: task.extensionHistory.length,
            separatorBuilder: (_, __) => const Divider(height: 18),
            itemBuilder: (context, index) {
              final record = task.extensionHistory[index];
              final dateLabel =
                  '${formatDate(record.extendedAt)} ${formatClock(record.extendedAt)}';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lần ${index + 1}: +${_formatDuration(record.minutes)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text('Thời điểm gia hạn: $dateLabel'),
                  Text(
                    'Hạn cũ: ${formatDate(record.previousDeadline)} ${formatClock(record.previousDeadline)}',
                  ),
                  Text(
                    'Hạn mới: ${formatDate(record.newDeadline)} ${formatClock(record.newDeadline)}',
                  ),
                ],
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  String formatClock(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  // =====================================================
  // DELETE TASK
  // =====================================================

  Future<void> deleteTask(TaskItem task) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Xóa nhiệm vụ?'),
          content: Text('Bạn muốn xóa "${task.title}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Xóa'),
            ),
          ],
        );
      },
    );

    if (confirm == true && mounted) {
      await _cancelReminder(task);
      setState(() {
        tasks.removeWhere((e) => e.id == task.id);
      });

      await saveData();
    }
  }

  // =====================================================
  // CHILD SUBMISSION / PARENT APPROVAL
  // =====================================================

  Future<void> submitTaskForApproval(TaskItem task) async {
    if (!mounted || !task.remindersActive) return;
    setState(() {
      task.completionStatus = 'awaitingApproval';
      task.submittedAt = DateTime.now();
      task.rejectionNote = null;
    });
    await saveData();
    await _cancelReminder(task);
    await _speak('Con đã gửi nhiệm vụ ${task.title} để bố mẹ kiểm tra. Con hãy chờ bố mẹ duyệt nhé!');
  }

  Future<void> approveTask(TaskItem task) async {
    if (!mounted || !task.awaitingApproval) return;
    setState(() {
      task.completionStatus = 'completed';
      task.approvedAt = DateTime.now();
    });
    await saveData();
    await _cancelReminder(task);
    await _speak('Bố mẹ đã duyệt nhiệm vụ ${task.title}. Con làm tốt lắm!');
  }

  Future<void> rejectTask(TaskItem task) async {
    if (!mounted || !task.awaitingApproval) return;
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Yêu cầu bé làm lại?'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Lời nhắn cho bé (không bắt buộc)',
            hintText: 'Ví dụ: Con kiểm tra lại câu 3 nhé.',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Hủy')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Gửi lại')),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || note == null) return;
    setState(() {
      task.completionStatus = 'assigned';
      task.rejectedAt = DateTime.now();
      task.rejectionNote = note.isEmpty ? null : note;
    });
    await saveData();
    await _scheduleReminder(task);
    await _speak(note.isEmpty
        ? 'Bố mẹ chưa duyệt nhiệm vụ ${task.title}. Con hãy kiểm tra và làm lại nhé!'
        : 'Bố mẹ chưa duyệt nhiệm vụ ${task.title}. ${note}');
  }

  Future<void> markTaskNotCompleted(TaskItem task) async {
    if (!mounted || task.done) return;
    setState(() => task.completionStatus = 'notCompleted');
    await saveData();
    await _cancelReminder(task);
  }

  // =====================================================
  // HELPER FUNCTIONS
  // =====================================================

  String formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  TimeOfDay parseTime(String value) {
    final parts = value.split(':');

    if (parts.length != 2) {
      return const TimeOfDay(hour: 19, minute: 0);
    }

    return TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 19,
      minute: int.tryParse(parts[1]) ?? 0,
    );
  }

  String childName(String? id) {
    if (id == null) return 'Cả gia đình';

    for (final child in children) {
      if (child.id == id) return child.name;
    }

    return 'Chưa xác định';
  }

  List<TaskItem> tasksFor(String? childId) {
    return tasks.where((task) {
      return task.childId == childId;
    }).toList()
      ..sort((a, b) {
        final dateCompare = a.date.compareTo(b.date);
        if (dateCompare != 0) return dateCompare;
        return a.time.compareTo(b.time);
      });
  }

  // =====================================================
  // CHILD CARD
  // =====================================================

  Widget childCard(ChildProfile child) {
    final isBoy = child.gender == 'Nam';

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChildProgressPage(
                child: child,
                tasks: tasks,
                onSubmitTaskForApproval: (task) => submitTaskForApproval(task),
              ),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE8EDF5)),
          ),
          child: Row(
            children: [
              ProfileAvatar(imagePath: child.imagePath, emoji: child.avatarEmoji ?? (isBoy ? '👦' : '👧'), size: 52, background: isBoy ? const Color(0xFFE5EEFF) : const Color(0xFFFFE9E7)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(child.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 5),
                    Text('${child.gender} • ${formatDate(child.birthDate)}',
                        style: const TextStyle(color: Colors.black54, fontSize: 12)),
                    const SizedBox(height: 5),
                    const Text('Nhấn để xem tiến độ nhiệm vụ',
                        style: TextStyle(color: Color(0xFF2864D8), fontSize: 11)),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    editChild(child);
                  } else if (value == 'delete') {
                    deleteChild(child);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa hồ sơ')),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Xóa hồ sơ', style: TextStyle(color: Colors.red)),
                  ),
                ],
              ),
              const Icon(Icons.chevron_right, color: Colors.black38),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // TASK CARD
  // =====================================================

  Widget taskCard(TaskItem task) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(color: task.done ? const Color(0xFFE5F7EC) : task.awaitingApproval ? const Color(0xFFFFF2D9) : const Color(0xFFE5EEFF), borderRadius: BorderRadius.circular(12)),
            child: Icon(task.done ? Icons.check_circle : task.awaitingApproval ? Icons.hourglass_top : task.notCompleted ? Icons.cancel_outlined : Icons.assignment_outlined, color: task.done ? Colors.green : task.awaitingApproval ? Colors.orange : task.notCompleted ? Colors.red : const Color(0xFF2864D8)),
          ),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFE5EEFF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              task.isCommon ? Icons.groups : Icons.person,
              color: const Color(0xFF2864D8),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    decoration: task.done
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                    color: task.done
                        ? Colors.grey
                        : const Color(0xFF18345F),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${childName(task.childId)} • ${formatDate(task.date)} • Bắt đầu ${task.time}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Kết thúc: ${formatDate(task.deadlineAt)} ${formatClock(task.deadlineAt)} • ${_formatDuration(task.durationMinutes)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF2864D8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  task.phaseAt(),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
                    color: task.done ? Colors.green : task.awaitingApproval ? Colors.orange : task.notCompleted || task.phaseAt() == 'Quá hạn' ? Colors.red : const Color(0xFF2864D8)),
                ),
                if (task.extensionHistory.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Đã gia hạn ${task.extensionHistory.length} lần',
                    style: const TextStyle(fontSize: 10, color: Colors.green),
                  ),
                ],
              ],
            ),
          ),
          if (task.awaitingApproval)
            Column(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Phê duyệt', onPressed: () => approveTask(task), icon: const Icon(Icons.check_circle, color: Colors.green)),
              IconButton(tooltip: 'Yêu cầu làm lại', onPressed: () => rejectTask(task), icon: const Icon(Icons.replay, color: Colors.orange)),
            ]),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                showTaskDialog(task: task);
              } else if (value == 'extend_30') {
                extendTask(task, 30);
              } else if (value == 'extend_60') {
                extendTask(task, 60);
              } else if (value == 'extend_custom') {
                _extendTaskCustom(task);
              } else if (value == 'history') {
                _showExtensionHistory(task);
              } else if (value == 'not_completed') {
                markTaskNotCompleted(task);
              } else if (value == 'delete') {
                deleteTask(task);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Text('Chỉnh sửa'),
              ),
              if (task.remindersActive) ...[
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'extend_30',
                  child: Text('Gia hạn thêm 30 phút'),
                ),
                const PopupMenuItem(
                  value: 'extend_60',
                  child: Text('Gia hạn thêm 1 giờ'),
                ),
                const PopupMenuItem(
                  value: 'extend_custom',
                  child: Text('Gia hạn tùy chỉnh…'),
                ),
              ],
              if (!task.done && !task.notCompleted)
                const PopupMenuItem(value: 'not_completed', child: Text('Đánh dấu không hoàn thành', style: TextStyle(color: Colors.red))),
              if (task.extensionHistory.isNotEmpty)
                const PopupMenuItem(
                  value: 'history',
                  child: Text('Xem lịch sử gia hạn'),
                ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'delete',
                child: Text(
                  'Xóa nhiệm vụ',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================
  // TASK SECTION
  // =====================================================

  bool _isSectionExpanded(String sectionId) =>
      _sectionExpanded[sectionId] ?? true;

  Future<void> _toggleTaskSection(String sectionId) async {
    final nextValue = !_isSectionExpanded(sectionId);
    setState(() => _sectionExpanded[sectionId] = nextValue);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(sectionStateKey, jsonEncode(_sectionExpanded));
    } catch (error) {
      debugPrint('Không thể lưu trạng thái thu gọn nhiệm vụ: $error');
    }
  }

  Widget taskSection(
    String title,
    List<TaskItem> list,
    IconData icon, {
    required String sectionId,
    Widget? leadingAvatar,
    VoidCallback? onOpenProgress,
  }) {
    final expanded = _isSectionExpanded(sectionId);
    final completed = list.where((task) => task.done).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE8EDF5)),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: () => _toggleTaskSection(sectionId),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              child: Row(
                children: [
                  leadingAvatar ??
                      Icon(icon, color: const Color(0xFF2864D8), size: 25),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF18345F),
                      ),
                    ),
                  ),
                  Text(
                    '$completed/${list.length}',
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (onOpenProgress != null)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Xem tiến độ',
                      onPressed: onOpenProgress,
                      icon: const Icon(Icons.insights_outlined, size: 19),
                    ),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    color: const Color(0xFF2864D8),
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1, color: Color(0xFFE8EDF5)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
              child: list.isEmpty
                  ? const Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Chưa có nhiệm vụ nào.',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ),
                    )
                  : Column(children: list.map(taskCard).toList()),
            ),
          ],
        ],
      ),
    );
  }

  // =====================================================
  // MAIN SCREEN
  // =====================================================

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final commonTasks = tasksFor(null);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // HEADER

                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5EEFF),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(
                          Icons.family_restroom,
                          color: Color(0xFF2864D8),
                          size: 29,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'NHẮC CON',
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF18345F),
                              ),
                            ),
                            Text(
                              'Trợ lý thông minh dành cho gia đình',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 28),

                  const Text(
                    'Xin chào, phụ huynh! 👋',
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF18345F),
                    ),
                  ),

                  const SizedBox(height: 7),

                  const Text(
                    'Cùng con xây dựng những thói quen tốt mỗi ngày.',
                    style: TextStyle(color: Colors.black54),
                  ),

                  const SizedBox(height: 22),

                  // FAMILY BANNER

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF2864D8), Color(0xFF5797F2)]), borderRadius: BorderRadius.circular(22)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        ProfileAvatar(imagePath: familyProfile.imagePath, emoji: familyProfile.avatarEmoji, size: 54, background: Colors.white),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(familyProfile.name.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4), const Text('HỒ SƠ GIA ĐÌNH', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        ])),
                        IconButton(onPressed: editFamilyProfile, icon: const Icon(Icons.edit, color: Colors.white), tooltip: 'Chỉnh sửa gia đình'),
                      ]),
                      const SizedBox(height: 15),
                      const Text('Đồng hành cùng con mỗi ngày', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      const Text('Quản lý thời gian, lịch sinh hoạt và nhiệm vụ của trẻ.', style: TextStyle(color: Colors.white70, fontSize: 13)),
                    ]),
                  ),

                  const SizedBox(height: 26),

                  // CHILD PROFILES

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Hồ sơ của con',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF18345F),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: addChild,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Thêm'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth >= 720
                          ? (constraints.maxWidth - 12) / 2
                          : constraints.maxWidth;

                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: children.map((child) {
                          return SizedBox(
                            width: width,
                            child: childCard(child),
                          );
                        }).toList(),
                      );
                    },
                  ),

                  const SizedBox(height: 28),

                  // SCREEN TIME DEMO

                  const Text(
                    'Thời gian sử dụng hôm nay',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF18345F),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tổng thời gian sử dụng',
                          style: TextStyle(color: Colors.black54),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          '2 giờ 15 phút / 3 giờ',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF18345F),
                          ),
                        ),
                        const SizedBox(height: 14),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: const LinearProgressIndicator(
                            value: 0.75,
                            minHeight: 10,
                            backgroundColor: Color(0xFFE8EDF5),
                            valueColor:
                                AlwaysStoppedAnimation<Color>(
                              Color(0xFF2864D8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Dữ liệu minh họa – chưa kết nối thiết bị thật.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  // TASK OVERVIEW

                  const Text(
                    'Nhiệm vụ hôm nay',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF18345F),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(
                        child: summaryCard(
                          'Tổng nhiệm vụ',
                          tasks.length.toString(),
                          Icons.assignment_outlined,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: summaryCard(
                          'Đã hoàn thành',
                          completedTasks.toString(),
                          Icons.check_circle_outline,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: summaryCard(
                          'Chưa xong / Chờ duyệt',
                          '$pendingTasks / $tasksAwaitingApproval',
                          Icons.pending_actions,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE8EDF5))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Row(children: [Icon(Icons.record_voice_over, color: Color(0xFF2864D8)), SizedBox(width: 8), Text('Nhắc việc bằng giọng nói', style: TextStyle(fontWeight: FontWeight.bold))]),
                      const SizedBox(height: 6),
                      Text(_exactAlarmAllowed ? 'Đã cấp quyền báo thức chính xác. Android có thể phát lời nhắc sát thời điểm đã đặt.' : 'Chưa có quyền báo thức chính xác. Android có thể trì hoãn lời nhắc khi tiết kiệm pin hoặc khóa màn hình.', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 4, children: [
                        if (Platform.isAndroid) OutlinedButton.icon(onPressed: _requestExactAlarmPermission, icon: const Icon(Icons.alarm), label: const Text('Cấp quyền nhắc đúng giờ')),
                        TextButton.icon(onPressed: _testVoice, icon: const Icon(Icons.volume_up), label: Text(Platform.isIOS ? 'Thử thông báo' : 'Thử giọng nói')),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamilyVoicePage())),
                          icon: const Icon(Icons.mic),
                          label: const Text('Thư viện giọng nói gia đình'),
                        ),
                      ]),
                    ]),
                  ),

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => showTaskDialog(),
                      icon: const Icon(Icons.add),
                      label: const Text('Tạo nhiệm vụ mới'),
                    ),
                  ),

                  const SizedBox(height: 24),

                  taskSection(
                    'Nhiệm vụ chung gia đình',
                    commonTasks,
                    Icons.groups,
                    sectionId: 'family',
                    leadingAvatar: ProfileAvatar(
                      imagePath: familyProfile.imagePath,
                      emoji: familyProfile.avatarEmoji ?? '🏡',
                      size: 42,
                      background: const Color(0xFFE5EEFF),
                    ),
                    onOpenProgress: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChildProgressPage(
                            child: ChildProfile(
                              id: '__nhac_con_family__',
                              name: 'Cả gia đình',
                              birthDate: DateTime(2000),
                              gender: 'Khác',
                            ),
                            tasks: tasks,
                            onSubmitTaskForApproval: (task) => submitTaskForApproval(task),
                            showCommonOnly: true,
                            familyProfile: familyProfile,
                          ),
                        ),
                      );
                    },
                  ),

                  ...children.map((child) {
                    return taskSection(
                      'Nhiệm vụ của ${child.name}',
                      tasksFor(child.id),
                      Icons.person,
                      sectionId: 'child_${child.id}',
                      leadingAvatar: ProfileAvatar(
                        imagePath: child.imagePath,
                        emoji: child.avatarEmoji ??
                            (child.gender == 'Nam' ? '👦' : '👧'),
                        size: 42,
                        background: child.gender == 'Nam'
                            ? const Color(0xFFE5EEFF)
                            : const Color(0xFFFFE9E7),
                      ),
                    );
                  }),

                  if (storageError != null) ...[
                    Text(
                      storageError!,
                      style: const TextStyle(
                        color: Colors.red,
                        fontSize: 12,
                      ),
                    ),
                  ],

                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =====================================================
  // SUMMARY CARD
  // =====================================================

  Widget summaryCard(
    String title,
    String value,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: const Color(0xFF2864D8),
            size: 21,
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
              color: Color(0xFF18345F),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              color: Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}


// =====================================================
// CHILD PROGRESS PAGE
// =====================================================

enum ProgressPeriod { day, week, month, year }

class ChildProgressPage extends StatefulWidget {
  const ChildProgressPage({
    super.key,
    required this.child,
    required this.tasks,
    required this.onSubmitTaskForApproval,
    this.showCommonOnly = false,
    this.familyProfile,
  });

  final ChildProfile child;
  final List<TaskItem> tasks;
  final Future<void> Function(TaskItem task) onSubmitTaskForApproval;
  final bool showCommonOnly;
  final FamilyProfile? familyProfile;

  @override
  State<ChildProgressPage> createState() => _ChildProgressPageState();
}

class _ChildProgressPageState extends State<ChildProgressPage> {
  ProgressPeriod period = ProgressPeriod.day;
  String status = 'Tất cả';
  DateTime selectedDate = DateUtils.dateOnly(DateTime.now());

  DateTime get rangeStart {
    switch (period) {
      case ProgressPeriod.day:
        return DateUtils.dateOnly(selectedDate);
      case ProgressPeriod.week:
        final day = DateUtils.dateOnly(selectedDate);
        return day.subtract(Duration(days: day.weekday - 1));
      case ProgressPeriod.month:
        return DateTime(selectedDate.year, selectedDate.month);
      case ProgressPeriod.year:
        return DateTime(selectedDate.year);
    }
  }

  DateTime get rangeEnd {
    switch (period) {
      case ProgressPeriod.day:
        return rangeStart.add(const Duration(days: 1));
      case ProgressPeriod.week:
        return rangeStart.add(const Duration(days: 7));
      case ProgressPeriod.month:
        return DateTime(rangeStart.year, rangeStart.month + 1);
      case ProgressPeriod.year:
        return DateTime(rangeStart.year + 1);
    }
  }

  List<TaskItem> get periodTasks => widget.tasks.where((task) {
    // Hồ sơ bé chỉ tính nhiệm vụ giao riêng cho bé.
    // Màn hình gia đình chỉ tính nhiệm vụ có childId == null.
    final belongsToSelection = widget.showCommonOnly
        ? task.childId == null
        : task.childId == widget.child.id;
    return belongsToSelection &&
        !task.date.isBefore(rangeStart) &&
        task.date.isBefore(rangeEnd);
  }).toList()..sort((a, b) {
    final dateCompare = a.date.compareTo(b.date);
    return dateCompare != 0 ? dateCompare : a.time.compareTo(b.time);
  });

  List<TaskItem> get visibleTasks => periodTasks.where((task) {
    if (status == 'Đã xong') return task.done;
    if (status == 'Chờ duyệt') return task.awaitingApproval;
    if (status == 'Quá hạn') return task.phaseAt() == 'Quá hạn';
    if (status == 'Chưa xong') return !task.done && !task.awaitingApproval && !task.notCompleted;
    if (status == 'Không hoàn thành') return task.notCompleted;
    return true;
  }).toList();

  void changePeriod(ProgressPeriod value) => setState(() {
    period = value;
    status = 'Tất cả';
  });

  void movePeriod(int amount) {
    setState(() {
      switch (period) {
        case ProgressPeriod.day:
          selectedDate = selectedDate.add(Duration(days: amount));
          break;
        case ProgressPeriod.week:
          selectedDate = selectedDate.add(Duration(days: 7 * amount));
          break;
        case ProgressPeriod.month:
          selectedDate = DateTime(selectedDate.year, selectedDate.month + amount, 1);
          break;
        case ProgressPeriod.year:
          selectedDate = DateTime(selectedDate.year + amount, selectedDate.month, selectedDate.day);
          break;
      }
    });
  }

  String get rangeLabel {
    final start = rangeStart;
    switch (period) {
      case ProgressPeriod.day:
        return '${start.day.toString().padLeft(2, '0')}/${start.month.toString().padLeft(2, '0')}/${start.year}';
      case ProgressPeriod.week:
        final end = rangeEnd.subtract(const Duration(days: 1));
        return '${start.day}/${start.month} – ${end.day}/${end.month}/${end.year}';
      case ProgressPeriod.month:
        return 'Tháng ${start.month}/${start.year}';
      case ProgressPeriod.year:
        return 'Năm ${start.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = periodTasks;
    final done = all.where((task) => task.done).length;
    final pending = all.where((task) => !task.done && !task.awaitingApproval && !task.notCompleted).length;
    final rate = all.isEmpty ? 0.0 : done / all.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.showCommonOnly
            ? 'Nhiệm vụ chung gia đình'
            : 'Tiến độ – ${widget.child.name}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF2864D8), Color(0xFF5797F2)]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(children: [
              ProfileAvatar(
                imagePath: widget.showCommonOnly
                    ? widget.familyProfile?.imagePath
                    : widget.child.imagePath,
                emoji: widget.showCommonOnly
                    ? (widget.familyProfile?.avatarEmoji ?? '🏡')
                    : (widget.child.avatarEmoji ??
                        (widget.child.gender == 'Nam' ? '👦' : '👧')),
                size: 56,
                background: Colors.white,
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  widget.showCommonOnly
                      ? (widget.familyProfile?.name ?? 'Cả gia đình')
                      : widget.child.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                ),
                Text(
                  widget.showCommonOnly
                      ? 'Theo dõi nhiệm vụ chung của gia đình'
                      : 'Theo dõi nhiệm vụ riêng của bé',
                  style: TextStyle(color: Colors.white.withOpacity(0.85)),
                ),
              ])),
            ]),
          ),
          const SizedBox(height: 18),
          SegmentedButton<ProgressPeriod>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ProgressPeriod.day, label: Text('Ngày')),
              ButtonSegment(value: ProgressPeriod.week, label: Text('Tuần')),
              ButtonSegment(value: ProgressPeriod.month, label: Text('Tháng')),
              ButtonSegment(value: ProgressPeriod.year, label: Text('Năm')),
            ],
            selected: {period},
            onSelectionChanged: (value) => changePeriod(value.first),
          ),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            IconButton(onPressed: () => movePeriod(-1), icon: const Icon(Icons.chevron_left)),
            Text(rangeLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            IconButton(onPressed: () => movePeriod(1), icon: const Icon(Icons.chevron_right)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            _progressStat('Tổng nhiệm vụ', all.length.toString(), Icons.assignment_outlined, const Color(0xFF2864D8)),
            const SizedBox(width: 8),
            _progressStat('Đã hoàn thành', done.toString(), Icons.check_circle_outline, Colors.green),
            const SizedBox(width: 8),
            _progressStat('Chưa hoàn thành', pending.toString(), Icons.pending_actions, Colors.orange),
          ]),
          const SizedBox(height: 18),
          Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Tỷ lệ hoàn thành', style: TextStyle(fontWeight: FontWeight.bold)), Text('${(rate * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green, fontSize: 18))]),
            const SizedBox(height: 10),
            ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: rate, minHeight: 10, backgroundColor: const Color(0xFFE8EDF5), color: Colors.green)),
          ])),
          const SizedBox(height: 22),
          const Text('Danh sách nhiệm vụ', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF18345F))),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: ['Tất cả', 'Đã xong', 'Chờ duyệt', 'Quá hạn', 'Chưa xong', 'Không hoàn thành'].map((value) => ChoiceChip(label: Text(value), selected: status == value, onSelected: (_) => setState(() => status = value))).toList()),
          const SizedBox(height: 10),
          if (visibleTasks.isEmpty)
            Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: const Text('Không có nhiệm vụ trong khoảng thời gian này.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)))
          else
            ...visibleTasks.map((task) => Container(
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Icon(task.done ? Icons.check_circle : task.awaitingApproval ? Icons.hourglass_top : task.phaseAt() == 'Quá hạn' ? Icons.warning_amber_rounded : Icons.radio_button_unchecked,
                  color: task.done ? Colors.green : task.awaitingApproval ? Colors.orange : task.phaseAt() == 'Quá hạn' ? Colors.red : Colors.blueGrey),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(task.title, style: TextStyle(fontWeight: FontWeight.w600, decoration: task.done ? TextDecoration.lineThrough : TextDecoration.none, color: task.done ? Colors.grey : const Color(0xFF18345F))),
                  const SizedBox(height: 3),
                  Text(
                    '${task.date.day}/${task.date.month}/${task.date.year} • Bắt đầu ${task.time} • Kết thúc ${task.deadlineAt.hour.toString().padLeft(2, '0')}:${task.deadlineAt.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                  Text(
                    task.childId == null ? 'Nhiệm vụ chung' : 'Riêng của bé',
                    style: const TextStyle(fontSize: 10, color: Colors.black45),
                  ),
                  if (task.extensionHistory.isNotEmpty)
                    Text(
                      'Đã được gia hạn ${task.extensionHistory.length} lần',
                      style: const TextStyle(fontSize: 10, color: Colors.green),
                    ),
                  const SizedBox(height: 4),
                  Text(task.phaseAt(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                    color: task.done ? Colors.green : task.awaitingApproval ? Colors.orange : task.phaseAt() == 'Quá hạn' || task.notCompleted ? Colors.red : Colors.blue)),
                  if (task.rejectionNote != null && task.rejectionNote!.isNotEmpty)
                    Text('Lời nhắn của bố mẹ: ${task.rejectionNote}', style: const TextStyle(fontSize: 11, color: Colors.red)),
                  if (!task.done && !task.awaitingApproval && !task.notCompleted)
                    Align(alignment: Alignment.centerLeft, child: TextButton.icon(
                      onPressed: () async { await widget.onSubmitTaskForApproval(task); if (mounted) setState(() {}); },
                      icon: const Icon(Icons.send, size: 16), label: const Text('Gửi bố mẹ duyệt'),
                    )),
                ])),
              ]),
            )),
          const SizedBox(height: 20),
          Text(
              widget.showCommonOnly
                  ? 'Thống kê chỉ bao gồm nhiệm vụ chung gia đình.'
                  : 'Thống kê chỉ bao gồm nhiệm vụ được giao riêng cho bé. Nhiệm vụ chung gia đình không được tính vào đây.',
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
        ],
      ),
    );
  }

  Widget _progressStat(String title, String value, IconData icon, Color color) {
    return Expanded(child: Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: color, size: 19),
      const SizedBox(height: 8),
      Text(value, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
      Text(title, style: const TextStyle(fontSize: 10, color: Colors.black54)),
    ])));
  }
}

// =====================================================
// CHILD PROFILE DIALOG
// Controller và trạng thái thuộc về chính hộp thoại.
// Điều này tránh dispose controller khi TextField vẫn đang rời khỏi route.
// =====================================================

class _ChildProfileDialog extends StatefulWidget {
  const _ChildProfileDialog({this.initialChild});

  final ChildProfile? initialChild;

  @override
  State<_ChildProfileDialog> createState() => _ChildProfileDialogState();
}

class _ChildProfileDialogState extends State<_ChildProfileDialog> {
  late final TextEditingController _nameController;
  DateTime? _birthDate;
  String _gender = 'Nam';
  String? _imagePath;
  String? _avatarEmoji;
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    final child = widget.initialChild;
    _nameController = TextEditingController(text: child?.name ?? '');
    _birthDate = child?.birthDate;
    _gender = child?.gender ?? 'Nam';
    _imagePath = child?.imagePath;
    _avatarEmoji = child?.avatarEmoji;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final initial = _birthDate ?? DateTime(now.year - 8, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _birthDate = picked;
      _validationMessage = null;
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source, imageQuality: 85, maxWidth: 1200);
      if (!mounted || picked == null) return;
      final savedPath = await _savePickedImage(picked);
      if (mounted) setState(() { _imagePath = savedPath; _avatarEmoji = null; });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không thể chọn ảnh: $e')));
    }
  }

  Future<void> _chooseAvatar() async {
    final selected = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Chọn avatar hoạt hình'),
      content: SizedBox(width: 300, child: Wrap(spacing: 12, runSpacing: 12, children: _cartoonAvatars.map((emoji) => InkWell(onTap: () => Navigator.pop(ctx, emoji), child: Container(width: 54, height: 54, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFFF0F4FA), borderRadius: BorderRadius.circular(14)), child: Text(emoji, style: const TextStyle(fontSize: 30))))).toList())),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng'))],
    ));
    if (mounted && selected != null) setState(() { _avatarEmoji = selected; _imagePath = null; });
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty || _birthDate == null) {
      setState(() {
        _validationMessage = 'Vui lòng nhập tên và chọn ngày sinh.';
      });
      return;
    }

    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(
      ChildProfile(
        id: widget.initialChild?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        birthDate: _birthDate!,
        gender: _gender,
        imagePath: _imagePath,
        avatarEmoji: _avatarEmoji,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialChild != null;
    return AlertDialog(
      title: Text(isEditing ? 'Chỉnh sửa hồ sơ' : 'Thêm hồ sơ của con'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProfileAvatar(imagePath: _imagePath, emoji: _avatarEmoji ?? (_gender == 'Nam' ? '👦' : '👧'), size: 86),
            const SizedBox(height: 10),
            Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
              TextButton.icon(onPressed: () => _pickPhoto(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: const Text('Thư viện ảnh')),
              TextButton.icon(onPressed: () => _pickPhoto(ImageSource.camera), icon: const Icon(Icons.camera_alt_outlined), label: const Text('Chụp ảnh')),
              TextButton.icon(onPressed: _chooseAvatar, icon: const Icon(Icons.face_retouching_natural), label: const Text('Avatar')),
            ]),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Họ và tên',
                hintText: 'Nhập tên của bé',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (_validationMessage != null) {
                  setState(() => _validationMessage = null);
                }
              },
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _gender,
              decoration: const InputDecoration(
                labelText: 'Giới tính',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'Nam', child: Text('Nam')),
                DropdownMenuItem(value: 'Nữ', child: Text('Nữ')),
                DropdownMenuItem(value: 'Khác', child: Text('Khác / Không muốn ghi')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _gender = value);
              },
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _pickBirthDate,
              icon: const Icon(Icons.calendar_month),
              label: Text(
                _birthDate == null
                    ? 'Chọn ngày sinh'
                    : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}',
              ),
            ),
            if (_validationMessage != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _validationMessage!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(isEditing ? 'Lưu thay đổi' : 'Lưu hồ sơ'),
        ),
      ],
    );
  }
}

// =====================================================
// FAMILY PROFILE DIALOG
// =====================================================

class _FamilyProfileDialog extends StatefulWidget {
  const _FamilyProfileDialog({required this.initial});
  final FamilyProfile initial;
  @override
  State<_FamilyProfileDialog> createState() => _FamilyProfileDialogState();
}

class _FamilyProfileDialogState extends State<_FamilyProfileDialog> {
  late final TextEditingController _name;
  String? _imagePath;
  String? _emoji;
  @override
  void initState() { super.initState(); _name = TextEditingController(text: widget.initial.name); _imagePath = widget.initial.imagePath; _emoji = widget.initial.avatarEmoji; }
  @override
  void dispose() { _name.dispose(); super.dispose(); }
  Future<void> _photo(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(source: source, imageQuality: 85, maxWidth: 1200);
      if (picked == null || !mounted) return;
      final path = await _savePickedImage(picked);
      if (mounted) setState(() { _imagePath = path; _emoji = null; });
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không thể chọn ảnh: $e'))); }
  }
  Future<void> _avatar() async {
    const choices = ['🏡', '👨‍👩‍👧', '👨‍👩‍👧‍👦', '❤️', '🌳', '🐻', '🌈', '⭐'];
    final selected = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chọn avatar gia đình'),
        content: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: choices.map((emoji) => InkWell(
            onTap: () => Navigator.pop(ctx, emoji),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(emoji, style: const TextStyle(fontSize: 32)),
            ),
          )).toList(),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Đóng'))],
      ),
    );
    if (mounted && selected != null) {
      setState(() { _emoji = selected; _imagePath = null; });
    }
  }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Hồ sơ gia đình'),
    content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      ProfileAvatar(imagePath: _imagePath, emoji: _emoji, size: 90, background: const Color(0xFFE5EEFF)),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.center, children: [
        TextButton.icon(onPressed: () => _photo(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: const Text('Thư viện')),
        TextButton.icon(onPressed: () => _photo(ImageSource.camera), icon: const Icon(Icons.camera_alt_outlined), label: const Text('Camera')),
        TextButton.icon(onPressed: _avatar, icon: const Icon(Icons.emoji_emotions_outlined), label: const Text('Avatar')),
      ]),
      TextField(controller: _name, decoration: const InputDecoration(labelText: 'Tên gia đình', hintText: 'Ví dụ: Gia đình nhỏ của tôi', border: OutlineInputBorder())),
    ])),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Hủy')), FilledButton(onPressed: () { final name = _name.text.trim(); if (name.isEmpty) return; Navigator.pop(context, FamilyProfile(name: name, imagePath: _imagePath, avatarEmoji: _emoji)); }, child: const Text('Lưu'))],
  );
}

// =====================================================
// TASK DIALOG
// =====================================================

class _TaskDialog extends StatefulWidget {
  const _TaskDialog({
    required this.children,
    required this.formatDate,
    this.initialTask,
  });

  final List<ChildProfile> children;
  final String Function(DateTime date) formatDate;
  final TaskItem? initialTask;

  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  static const String _familyTaskValue = '__nhac_con_family__';
  static const String _voiceStorageKey = 'nhac_con_family_voice_records_v1';
  static const Map<String, String> _voiceEvents = {
    'before_start': 'Trước giờ bắt đầu (10 phút)',
    'start': 'Đến giờ bắt đầu',
    'before_end': 'Trước hạn hoàn thành (5 phút)',
    'end': 'Đến hạn hoàn thành',
    'overdue_1': 'Nhắc quá hạn lần 1',
    'overdue_2': 'Nhắc quá hạn lần 2',
    'overdue_3': 'Nhắc quá hạn lần 3',
  };
  final Map<String, String> _selectedVoiceIds = <String, String>{};
  List<Map<String, dynamic>> _voiceRecords = <Map<String, dynamic>>[];

  late final TextEditingController _titleController;
  late final TextEditingController _overdueMessageController;
  late int _overdueIntervalMinutes;
  late int _overdueRepeatLimit;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  int? _selectedDurationMinutes;
  late String _selectedChildValue;
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    final task = widget.initialTask;
    _selectedVoiceIds.addAll(task?.reminderVoiceIds ?? const <String, String>{});
    _loadVoiceRecords();
    _titleController = TextEditingController(text: task?.title ?? '');
    _overdueMessageController = TextEditingController(text: task?.overdueVoiceMessage ?? 'Nhiệm vụ {task} của {child} đã quá hạn. Vui lòng hoàn thành hoặc báo với bố mẹ nhé!');
    _overdueIntervalMinutes = task?.overdueReminderIntervalMinutes ?? 15;
    _overdueRepeatLimit = task?.overdueReminderLimit ?? 3;
    _selectedDate = task?.date ?? DateUtils.dateOnly(DateTime.now());
    _selectedTime = task == null ? const TimeOfDay(hour: 19, minute: 0) : _parseTime(task.time);
    // Nhiệm vụ mới không tự chọn sẵn thời lượng; phụ huynh quyết định theo từng việc.
    _selectedDurationMinutes = task?.durationMinutes;

    final assignedChildExists = task?.childId != null &&
        widget.children.any((child) => child.id == task!.childId);
    _selectedChildValue = assignedChildExists
        ? task!.childId!
        : _familyTaskValue;
  }

  Future<void> _loadVoiceRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_voiceStorageKey);
    if (raw == null || raw.isEmpty || !mounted) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final records = decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e))
            .where((e) => e['id'] is String && e['path'] is String && File(e['path'] as String).existsSync())
            .toList();
        if (mounted) setState(() => _voiceRecords = records);
      }
    } catch (e) { debugPrint('Không đọc được thư viện giọng nói: $e'); }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _overdueMessageController.dispose();
    super.dispose();
  }

  String _durationLabel(int minutes) {
    if (minutes % 60 == 0) return '${minutes ~/ 60} giờ';
    if (minutes > 60) return '${minutes ~/ 60} giờ ${minutes % 60} phút';
    return '$minutes phút';
  }

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return const TimeOfDay(hour: 19, minute: 0);
    return TimeOfDay(
      hour: (int.tryParse(parts[0]) ?? 19).clamp(0, 23).toInt(),
      minute: (int.tryParse(parts[1]) ?? 0).clamp(0, 59).toInt(),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (!mounted || picked == null) return;
    setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (!mounted || picked == null) return;
    setState(() => _selectedTime = picked);
  }

  Future<void> _pickCustomDuration() async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _CustomDurationDialog(
        initialMinutes: _selectedDurationMinutes,
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _selectedDurationMinutes = result;
      _validationMessage = null;
    });
  }

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _validationMessage = 'Vui lòng nhập tên nhiệm vụ.');
      return;
    }
    if (_selectedDurationMinutes == null) {
      setState(() => _validationMessage = 'Vui lòng chọn thời lượng phù hợp cho nhiệm vụ.');
      return;
    }

    final formattedTime =
        '${_selectedTime.hour.toString().padLeft(2, '0')}:'
        '${_selectedTime.minute.toString().padLeft(2, '0')}';

    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(
      TaskItem(
        id: widget.initialTask?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        date: DateUtils.dateOnly(_selectedDate),
        time: formattedTime,
        childId: _selectedChildValue == _familyTaskValue
            ? null
            : _selectedChildValue,
        done: widget.initialTask?.done ?? false,
        completionStatus: widget.initialTask?.completionStatus,
        submittedAt: widget.initialTask?.submittedAt,
        approvedAt: widget.initialTask?.approvedAt,
        rejectedAt: widget.initialTask?.rejectedAt,
        rejectionNote: widget.initialTask?.rejectionNote,
        durationMinutes: _selectedDurationMinutes!,
        overdueReminderIntervalMinutes: _overdueIntervalMinutes,
        overdueReminderLimit: _overdueRepeatLimit,
        overdueVoiceMessage: _overdueMessageController.text.trim().isEmpty ? 'Nhiệm vụ {task} của {child} đã quá hạn. Vui lòng hoàn thành hoặc báo với bố mẹ nhé!' : _overdueMessageController.text.trim(),
        reminderVoiceIds: Map<String, String>.from(_selectedVoiceIds),
        extensionHistory: List<TaskExtensionRecord>.of(
          widget.initialTask?.extensionHistory ?? const <TaskExtensionRecord>[],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialTask != null;
    final durationOptions = <int>{
      5, 10, 15, 20, 30, 45, 60, 90, 120, 180, 240, 300, 360,
      if (_selectedDurationMinutes != null) _selectedDurationMinutes!,
    }.toList()..sort();
    return AlertDialog(
      title: Text(isEditing ? 'Chỉnh sửa nhiệm vụ' : 'Thêm nhiệm vụ'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              autofocus: false,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Tên nhiệm vụ',
                hintText: 'Ví dụ: Học tiếng Anh 30 phút',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) {
                if (_validationMessage != null) {
                  setState(() => _validationMessage = null);
                }
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _selectedChildValue,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Giao nhiệm vụ cho',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String>(
                  value: _familyTaskValue,
                  child: Text('Cả gia đình'),
                ),
                ...widget.children.map(
                  (child) => DropdownMenuItem<String>(
                    value: child.id,
                    child: Text(child.name),
                  ),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedChildValue = value);
                }
              },
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: const Text('Ngày thực hiện'),
              subtitle: Text(widget.formatDate(_selectedDate)),
              onTap: _pickDate,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.access_time),
              title: const Text('Giờ bắt đầu'),
              subtitle: Text(_selectedTime.format(context)),
              onTap: _pickTime,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              value: _selectedDurationMinutes,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Thời lượng hoàn thành',
                helperText: 'Chọn riêng cho từng nhiệm vụ; không có thời lượng mặc định.',
                border: OutlineInputBorder(),
              ),
              hint: const Text('Chọn thời lượng phù hợp'),
              items: durationOptions
                  .map(
                    (minutes) => DropdownMenuItem<int>(
                      value: minutes,
                      child: Text(_durationLabel(minutes)),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _selectedDurationMinutes = value;
                    _validationMessage = null;
                  });
                }
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _pickCustomDuration,
                icon: const Icon(Icons.edit, size: 16),
                label: const Text('Nhập thời lượng khác'),
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _selectedDurationMinutes == null
                    ? 'Chọn thời lượng để xem hạn hoàn thành dự kiến.'
                    : 'Hạn hoàn thành dự kiến: ${widget.formatDate(DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, _selectedTime.hour, _selectedTime.minute).add(Duration(minutes: _selectedDurationMinutes!)))} • ${TimeOfDay.fromDateTime(DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, _selectedTime.hour, _selectedTime.minute).add(Duration(minutes: _selectedDurationMinutes!))).format(context)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF2864D8),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Align(alignment: Alignment.centerLeft, child: Text('Giọng nói cho từng mốc nhắc', style: TextStyle(fontWeight: FontWeight.bold))),
            const SizedBox(height: 6),
            const Text('Chọn bản ghi đã lưu cho từng mốc. Để mặc định nếu muốn dùng âm thanh hệ thống.', style: TextStyle(fontSize: 12, color: Colors.black54)),
            if (_voiceRecords.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Chưa có bản ghi. Hãy tạo trong mục Thư viện giọng nói.', style: TextStyle(fontSize: 12, color: Colors.black54)))
            else
              ..._voiceEvents.entries.map((event) => Padding(
                padding: const EdgeInsets.only(top: 10),
                child: DropdownButtonFormField<String>(
                  value: _voiceRecords.any((r) => r['id'] == _selectedVoiceIds[event.key]) ? _selectedVoiceIds[event.key] : '',
                  isExpanded: true,
                  decoration: InputDecoration(labelText: event.value, border: const OutlineInputBorder(), isDense: true),
                  items: <DropdownMenuItem<String>>[
                    const DropdownMenuItem(value: '', child: Text('Mặc định / không chọn giọng riêng')),
                    ..._voiceRecords.map((r) => DropdownMenuItem<String>(value: r['id'] as String, child: Text('${r['name'] ?? 'Bản ghi'} • ${r['profile'] ?? ''}', overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: (value) => setState(() { if (value == null || value.isEmpty) { _selectedVoiceIds.remove(event.key); } else { _selectedVoiceIds[event.key] = value; } }),
                ),
              )),
            const SizedBox(height: 18),
            const Align(alignment: Alignment.centerLeft, child: Text('Nhắc quá hạn bằng giọng nói', style: TextStyle(fontWeight: FontWeight.bold))),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              value: _overdueIntervalMinutes,
              decoration: const InputDecoration(labelText: 'Nhắc lại sau mỗi', border: OutlineInputBorder()),
              items: [5, 10, 15, 30, 60].map((minutes) => DropdownMenuItem<int>(value: minutes, child: Text('$minutes phút'))).toList(),
              onChanged: (value) { if (value != null) setState(() => _overdueIntervalMinutes = value); },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              value: _overdueRepeatLimit,
              decoration: const InputDecoration(labelText: 'Số lần nhắc lại tối đa', border: OutlineInputBorder()),
              items: [1, 2, 3, 5, 10].map((count) => DropdownMenuItem<int>(value: count, child: Text('$count lần'))).toList(),
              onChanged: (value) { if (value != null) setState(() => _overdueRepeatLimit = value); },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _overdueMessageController,
              minLines: 2,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nội dung nhắc quá hạn', helperText: 'Có thể dùng {task}, {child}, {count}.', border: OutlineInputBorder()),
            ),
            if (_validationMessage != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _validationMessage!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(isEditing ? 'Lưu thay đổi' : 'Lưu nhiệm vụ'),
        ),
      ],
    );
  }
}



/// Hộp thoại nhập số phút gia hạn có state và controller riêng.
class _CustomExtensionDialog extends StatefulWidget {
  const _CustomExtensionDialog({super.key});

  @override
  State<_CustomExtensionDialog> createState() => _CustomExtensionDialogState();
}

class _CustomExtensionDialogState extends State<_CustomExtensionDialog> {
  late final TextEditingController _controller;
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '30');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    final value = int.tryParse(_controller.text.trim());
    if (value == null || value < 5 || value > 1440) {
      setState(() {
        _validationMessage = 'Nhập từ 5 đến 1.440 phút.';
      });
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Gia hạn nhiệm vụ'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Số phút gia hạn',
              hintText: 'Ví dụ: 45',
              suffixText: 'phút',
            ),
            onChanged: (_) {
              if (_validationMessage != null) {
                setState(() => _validationMessage = null);
              }
            },
            onSubmitted: (_) => _confirm(),
          ),
          if (_validationMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _validationMessage!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _confirm,
          child: const Text('Xác nhận'),
        ),
      ],
    );
  }
}


/// Dialog riêng để quản lý vòng đời TextEditingController và trạng thái nhập liệu.
class _CustomDurationDialog extends StatefulWidget {
  const _CustomDurationDialog({super.key, this.initialMinutes});

  final int? initialMinutes;

  @override
  State<_CustomDurationDialog> createState() => _CustomDurationDialogState();
}

class _CustomDurationDialogState extends State<_CustomDurationDialog> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialMinutes?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _apply() {
    final minutes = int.tryParse(_controller.text.trim());
    if (minutes == null || minutes < 5 || minutes > 43200) {
      setState(() {
        _errorText = 'Vui lòng nhập số phút từ 5 đến 43.200.';
      });
      return;
    }
    Navigator.of(context).pop(minutes);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Thời lượng tùy chỉnh'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        onSubmitted: (_) => _apply(),
        decoration: InputDecoration(
          labelText: 'Thời lượng (phút)',
          hintText: 'Ví dụ: 25',
          helperText: 'Nhập từ 5 đến 43.200 phút.',
          errorText: _errorText,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _apply,
          child: const Text('Áp dụng'),
        ),
      ],
    );
  }
}


// =====================================================
// FAMILY VOICE LIBRARY - v1.3
// Human recordings only. Audio files live in app-private storage;
// SharedPreferences stores metadata and paths only.
// =====================================================

class FamilyVoicePage extends StatefulWidget {
  const FamilyVoicePage({super.key});

  @override
  State<FamilyVoicePage> createState() => _FamilyVoicePageState();
}

class _FamilyVoicePageState extends State<FamilyVoicePage> {
  static const String _storageKey = 'nhac_con_family_voice_records_v1';
  static const List<String> _profiles = ['Bố', 'Mẹ', 'Ông', 'Bà', 'Người thân khác'];
  static const List<String> _suggestedPrompts = [
    'Nhắc trước 10 phút', 'Đến giờ bắt đầu', 'Còn 5 phút',
    'Đến giờ kết thúc', 'Nhắc quá hạn', 'Thông báo gia hạn',
    'Khen ngợi / Đã hoàn thành', 'Lời nhắc chung',
  ];

  final TextEditingController _nameController = TextEditingController(text: 'Nhắc việc chung');
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  List<Map<String, dynamic>> _records = [];
  String _profile = 'Bố';
  bool _loading = true;
  bool _recording = false;
  bool _busy = false;
  String? _activePath;
  DateTime? _recordStartedAt;
  Timer? _playbackProgressTimer;
  int _playbackPositionMs = 0;
  int _playbackDurationMs = 0;

  @override
  void initState() {
    super.initState();
    _player.onPlayerComplete.listen((_) => _resetPlaybackUi());
    _loadRecords();
  }

  void _startPlaybackProgressTimer() {
    _playbackProgressTimer?.cancel();
    _playbackProgressTimer = Timer.periodic(const Duration(milliseconds: 300), (_) async {
      if (!mounted || _activePath == null) return;
      try {
        final position = await _player.getCurrentPosition();
        final duration = await _player.getDuration();
        if (!mounted) return;
        setState(() {
          _playbackPositionMs = position?.inMilliseconds ?? 0;
          if (duration != null) _playbackDurationMs = duration.inMilliseconds;
        });
      } catch (_) {}
    });
  }

  void _resetPlaybackUi() {
    _playbackProgressTimer?.cancel();
    _playbackProgressTimer = null;
    if (!mounted) return;
    setState(() {
      _activePath = null;
      _playbackPositionMs = 0;
      _playbackDurationMs = 0;
    });
  }

  String _formatPlaybackTime(int milliseconds) {
    final seconds = (milliseconds ~/ 1000).clamp(0, 24 * 60 * 60);
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _loadRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    final loaded = <Map<String, dynamic>>[];
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map) {
            final record = Map<String, dynamic>.from(item);
            final path = record['path'] as String?;
            if (path != null && await File(path).exists()) loaded.add(record);
          }
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() { _records = loaded; _loading = false; });
    if (loaded.length != jsonDecodeSafe(raw).length) await _persistRecords();
  }

  List<dynamic> jsonDecodeSafe(String? raw) {
    if (raw == null) return [];
    try { return jsonDecode(raw) as List<dynamic>; } catch (_) { return []; }
  }

  Future<void> _persistRecords() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_records));
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _startRecording() async {
    if (_busy || _recording) return;
    setState(() => _busy = true);
    try {
      final granted = await _recorder.hasPermission();
      if (!granted) {
        _showMessage('Bạn cần cấp quyền micro để ghi âm giọng nói.');
        return;
      }
      final directory = await getApplicationDocumentsDirectory();
      final voiceDirectory = Directory('${directory.path}/family_voice');
      if (!await voiceDirectory.exists()) await voiceDirectory.create(recursive: true);
      final path = '${voiceDirectory.path}/voice_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await _recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
      if (!mounted) return;
      setState(() { _recording = true; _recordStartedAt = DateTime.now(); });
    } catch (e) {
      _showMessage('Không thể bắt đầu ghi âm: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stopAndSaveRecording() async {
    if (_busy || !_recording) return;
    setState(() => _busy = true);
    try {
      final path = await _recorder.stop();
      if (path == null || !await File(path).exists()) {
        _showMessage('Không tìm thấy tệp ghi âm vừa tạo.');
        return;
      }
      final duration = DateTime.now().difference(_recordStartedAt ?? DateTime.now()).inSeconds;
      if (duration < 1 || await File(path).length() < 500) {
        await File(path).delete();
        _showMessage('Bản ghi quá ngắn hoặc không có âm thanh. Hãy thử ghi lại.');
        return;
      }
      final name = _nameController.text.trim().isEmpty ? 'Lời nhắc mới' : _nameController.text.trim();
      final record = <String, dynamic>{
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'name': name, 'profile': _profile, 'path': path,
        'createdAt': DateTime.now().toIso8601String(), 'durationSeconds': duration,
      };
      setState(() => _records.insert(0, record));
      await _persistRecords();
      _nameController.text = 'Nhắc việc chung';
      _showMessage('Đã lưu bản ghi giọng nói của $_profile.');
    } catch (e) {
      _showMessage('Có lỗi khi lưu bản ghi: $e');
    } finally {
      if (mounted) setState(() { _recording = false; _busy = false; _recordStartedAt = null; });
    }
  }

  Future<void> _playRecord(Map<String, dynamic> record) async {
    final path = record['path'] as String?;
    if (path == null || path.isEmpty || !await File(path).exists()) {
      _showMessage('Không tìm thấy tệp âm thanh của bản ghi này.');
      return;
    }
    if (_recording || _busy) {
      _showMessage('Hãy kết thúc thao tác ghi âm trước khi nghe lại.');
      return;
    }
    try {
      if (_activePath == path) {
        await _player.stop();
        _resetPlaybackUi();
      } else {
        await _player.stop();
        _resetPlaybackUi();
        await _player.setSource(DeviceFileSource(path));
        await _player.resume();
        final duration = await _player.getDuration();
        if (!mounted) return;
        setState(() {
          _activePath = path;
          _playbackPositionMs = 0;
          _playbackDurationMs = duration?.inMilliseconds ?? 0;
        });
        _startPlaybackProgressTimer();
      }
    } catch (e) {
      _resetPlaybackUi();
      _showMessage('Không phát được bản ghi: $e');
    }
  }

  Future<void> _deleteRecord(Map<String, dynamic> record) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa bản ghi?'),
        content: Text('Bạn có chắc muốn xóa “${record['name']}” của ${record['profile']}? Tệp âm thanh sẽ bị xóa khỏi thiết bị.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Giữ lại')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Xóa')),
        ],
      ),
    );
    if (confirm != true) return;
    final path = record['path'] as String;
    try {
      if (_activePath == path) {
        await _player.stop();
        _resetPlaybackUi();
      }
      final audioFile = File(path);
      if (await audioFile.exists()) await audioFile.delete();
      setState(() => _records.removeWhere((item) => item['id'] == record['id']));
      await _persistRecords();
      _showMessage('Đã xóa bản ghi.');
    } catch (e) {
      _showMessage('Không thể xóa bản ghi: $e');
    }
  }

  String _formatDuration(dynamic value) {
    final seconds = (value as num?)?.toInt() ?? 0;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _playbackProgressTimer?.cancel();
    _nameController.dispose();
    if (_recording) _recorder.stop().catchError((_) => null);
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pageChildren = <Widget>[
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE5EAF2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Row(
              children: <Widget>[
                Icon(Icons.favorite, color: Color(0xFF2864D8)),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Lưu lại giọng nói thân quen',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Ghi âm giọng thật của bố, mẹ, ông bà hoặc người thân. '
              'Mỗi bản ghi được lưu riêng, không ghi đè bản cũ.',
              style: TextStyle(color: Colors.black54, height: 1.4),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _profile,
              decoration: const InputDecoration(
                labelText: 'Người ghi âm',
                border: OutlineInputBorder(),
              ),
              items: _profiles
                  .map((profile) => DropdownMenuItem<String>(
                        value: profile,
                        child: Text(profile),
                      ))
                  .toList(),
              onChanged: _recording
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _profile = value);
                      }
                    },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              enabled: !_recording,
              decoration: const InputDecoration(
                labelText: 'Tên lời nhắc / nội dung',
                hintText: 'Ví dụ: Đến giờ học bài',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _suggestedPrompts.map((prompt) {
                return ActionChip(
                  label: Text(prompt, style: const TextStyle(fontSize: 11)),
                  onPressed: _recording
                      ? null
                      : () => setState(() => _nameController.text = prompt),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy
                    ? null
                    : (_recording ? _stopAndSaveRecording : _startRecording),
                style: FilledButton.styleFrom(
                  backgroundColor: _recording
                      ? const Color(0xFFC62828)
                      : const Color(0xFF2864D8),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: Icon(_recording ? Icons.stop_circle : Icons.mic),
                label: Text(
                  _busy
                      ? 'Đang xử lý...'
                      : (_recording
                          ? 'DỪNG VÀ LƯU BẢN GHI'
                          : 'BẮT ĐẦU GHI ÂM'),
                ),
              ),
            ),
            if (_recording)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(Icons.fiber_manual_record,
                        color: Colors.red, size: 14),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Đang ghi âm... Hãy nói rõ ràng, giữ điện thoại cách miệng khoảng 15–20 cm.',
                        style: TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      Row(
        children: <Widget>[
          const Expanded(
            child: Text(
              'Thư viện bản ghi',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
          Text('${_records.length} bản ghi',
              style: const TextStyle(color: Colors.black54)),
        ],
      ),
      const SizedBox(height: 8),
    ];

    if (_records.isEmpty) {
      pageChildren.add(
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Column(
            children: <Widget>[
              Icon(Icons.library_music_outlined,
                  size: 42, color: Colors.black38),
              SizedBox(height: 8),
              Text('Chưa có bản ghi nào.'),
              Text(
                'Hãy tạo bản ghi đầu tiên ở phía trên.',
                style: TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    } else {
      for (final record in _records) {
        final totalDurationMs = _playbackDurationMs > 0
            ? _playbackDurationMs
            : (((record['durationSeconds'] as num?)?.toInt() ?? 0) * 1000);
        final durationLabel = _activePath == record['path']
            ? '${_formatPlaybackTime(_playbackPositionMs)} / ${_formatPlaybackTime(totalDurationMs)}'
            : _formatDuration(record['durationSeconds']);
        pageChildren.add(
          Card(
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: const Color(0xFFE5EEFF),
                child: Icon(
                  _activePath == record['path']
                      ? Icons.volume_up
                      : Icons.record_voice_over,
                  color: const Color(0xFF2864D8),
                ),
              ),
              title: Text(
                record['name'] as String? ?? 'Lời nhắc',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${record['profile']} • $durationLabel • '
                '${DateTime.tryParse(record['createdAt'] as String? ?? '')?.toLocal().toString().substring(0, 16) ?? ''}',
              ),
              trailing: Wrap(
                children: <Widget>[
                  IconButton(
                    tooltip: 'Nghe thử / Dừng',
                    onPressed: () => _playRecord(record),
                    icon: Icon(
                      _activePath == record['path']
                          ? Icons.stop_circle
                          : Icons.play_circle_fill,
                      color: const Color(0xFF2864D8),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Xóa bản ghi',
                    onPressed: () => _deleteRecord(record),
                    icon: const Icon(Icons.delete_outline,
                        color: Colors.redAccent),
                  ),
                ],
              ),
            ),
          ),
        );
      }
    }

    pageChildren.add(const SizedBox(height: 12));
    pageChildren.add(
      const Text(
        'Lưu ý: Bản ghi hiện chỉ lưu trên điện thoại này. Phiên bản này là '
        'thư viện độc lập; chưa gắn vào lịch nhắc nhiệm vụ và chưa đồng bộ '
        'sang điện thoại của trẻ.',
        style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.4),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Giọng nói gia đình'),
        backgroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: pageChildren,
              ),
            ),
    );
  }
}
