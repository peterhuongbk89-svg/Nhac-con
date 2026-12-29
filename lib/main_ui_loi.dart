
import 'dart:convert';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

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
          primary: const Color(0xFF2864D8),
          secondary: const Color(0xFF16A6A0),
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F7FC),
        visualDensity: VisualDensity.standard,
        splashFactory: InkSparkle.splashFactory,
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 50),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF6F8FC),
          contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFE6ECF5))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2864D8), width: 1.5)),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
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

class TaskItem {
  TaskItem({
    required this.id,
    required this.title,
    required this.date,
    required this.time,
    this.childId,
    this.done = false,
  });

  final String id;
  final String title;
  final DateTime date;
  final String time;

  // null means a task shared by the whole family.
  final String? childId;

  bool done;

  bool get isCommon => childId == null;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'date': date.toIso8601String(),
    'time': time,
    'childId': childId,
    'done': done,
  };

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    // Hỗ trợ cả các phiên bản trước dùng dateTime và phiên bản hiện tại dùng date/time.
    final legacyDateTime = json['dateTime'] is String
        ? DateTime.tryParse(json['dateTime'] as String)
        : null;
    final dateValue = json['date'] is String
        ? DateTime.tryParse(json['date'] as String)
        : legacyDateTime;
    final legacyTime = legacyDateTime == null
        ? null
        : '${legacyDateTime.hour.toString().padLeft(2, '0')}:'
            '${legacyDateTime.minute.toString().padLeft(2, '0')}';

    return TaskItem(
      id: json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Nhiệm vụ',
      date: DateUtils.dateOnly(dateValue ?? DateTime.now()),
      time: json['time'] as String? ?? legacyTime ?? '09:00',
      childId: json['childId'] as String?,
      done: json['done'] as bool? ?? false,
    );
  }

  // Dùng để tính thời điểm nhắc việc từ hai trường date và time.
  DateTime get dateTime {
    final parts = time.split(':');
    final hour = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 9) : 9;
    final minute = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return DateTime(date.year, date.month, date.day, hour, minute);
  }
}

// =====================================================
// HOME PAGE
// =====================================================

class ParentHomePage extends StatefulWidget {
  const ParentHomePage({super.key});

  @override
  State<ParentHomePage> createState() => _ParentHomePageState();
}

class _ParentHomePageState extends State<ParentHomePage> {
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
  bool _notificationsReady = false;
  String? _notificationWarning;

  static const int _reminderLeadMinutes = 10;
  static const String _notificationChannelId = 'nhac_con_task_reminders';

  int get completedTasks =>
      tasks.where((task) => task.done).length;

  int get pendingTasks =>
      tasks.where((task) => !task.done).length;

  @override
  void initState() {
    super.initState();
    _startUp();
  }

  Future<void> _startUp() async {
    await _initializeNotifications();
    await loadData();

    if (!mounted) return;
    if (_notificationsReady) {
      await _rebuildAllReminders();
    }

    if (_notificationWarning != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _notificationWarning != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_notificationWarning!)),
          );
        }
      });
    }
  }

  Future<void> _initializeNotifications() async {
    try {
      tzdata.initializeTimeZones();
      try {
        final timezoneInfo = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
      } catch (error) {
        // Múi giờ dự phòng cho trường hợp thiết bị không trả về được timezone.
        tz.setLocalLocation(tz.getLocation('Asia/Tokyo'));
        debugPrint('Không đọc được múi giờ thiết bị: $error');
      }

      const initializationSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _notifications.initialize(initializationSettings);

      final androidNotifications = _notifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final permissionGranted =
          await androidNotifications?.requestNotificationsPermission();

      _notificationsReady = true;
      if (permissionGranted == false) {
        _notificationWarning =
            'Ứng dụng chưa được cấp quyền thông báo. Hãy bật quyền NHẮC CON trong Cài đặt điện thoại.';
      }
    } catch (error) {
      _notificationsReady = false;
      _notificationWarning = 'Chưa khởi tạo được thông báo: $error';
      debugPrint('Notification initialization error: $error');
    }
  }

  int _notificationId(TaskItem task) {
    // FNV-1a tạo ID ổn định giữa các lần mở ứng dụng.
    var hash = 2166136261;
    for (final unit in task.id.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  Future<void> _scheduleReminder(TaskItem task) async {
    if (!_notificationsReady) return;

    try {
      final id = _notificationId(task);
      await _notifications.cancel(id);

      final now = DateTime.now();
      if (task.done || !task.dateTime.isAfter(now)) return;

      var reminderTime = task.dateTime.subtract(
        const Duration(minutes: _reminderLeadMinutes),
      );
      final reminderIsImmediate = !reminderTime.isAfter(now);
      if (reminderIsImmediate) {
        // Nếu nhiệm vụ còn dưới 10 phút nữa, nhắc sớm nhất có thể.
        reminderTime = now.add(const Duration(seconds: 5));
      }

      await _notifications.zonedSchedule(
        id,
        'NHẮC CON: ${task.title}',
        reminderIsImmediate
            ? 'Nhiệm vụ sắp đến giờ thực hiện.'
            : 'Còn 10 phút nữa đến giờ thực hiện nhiệm vụ.',
        tz.TZDateTime.from(reminderTime, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            _notificationChannelId,
            'Nhắc việc NHẮC CON',
            channelDescription: 'Thông báo nhắc trước giờ thực hiện nhiệm vụ.',
            importance: Importance.max,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: task.id,
      );
    } catch (error) {
      debugPrint('Không thể lên lịch thông báo: $error');
    }
  }

  Future<void> _cancelReminder(TaskItem task) async {
    if (!_notificationsReady) return;
    try {
      await _notifications.cancel(_notificationId(task));
    } catch (error) {
      debugPrint('Không thể hủy thông báo: $error');
    }
  }

  Future<void> _rebuildAllReminders() async {
    if (!_notificationsReady) return;
    try {
      await _notifications.cancelAll();
      for (final task in tasks) {
        if (!task.done) await _scheduleReminder(task);
      }
    } catch (error) {
      debugPrint('Không thể đồng bộ lịch nhắc: $error');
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
        ),
        TaskItem(
          id: 'demo_task_2',
          title: 'Đọc sách 30 phút',
          date: DateUtils.dateOnly(DateTime.now()),
          time: '19:00',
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
  // TOGGLE TASK
  // =====================================================

  Future<void> toggleTask(TaskItem task, bool? value) async {
    if (!mounted) return;
    setState(() {
      task.done = value ?? false;
    });

    await saveData();
    if (task.done) {
      await _cancelReminder(task);
    } else {
      await _scheduleReminder(task);
    }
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
      elevation: 1,
      shadowColor: const Color(0x14243F70),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChildProgressPage(
                child: child,
                tasks: tasks,
                onToggleTask: (task, value) => toggleTask(task, value),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
      decoration: BoxDecoration(
        color: task.done ? const Color(0xFFF8FAFD) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: task.done ? const Color(0xFFE8EEF5) : const Color(0xFFE5EBF4)),
        boxShadow: const [BoxShadow(color: Color(0x080E2A50), blurRadius: 10, offset: Offset(0, 3))],
      ),
      child: Row(
        children: [
          Checkbox(
            value: task.done,
            onChanged: (value) => toggleTask(task, value),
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
                  '${childName(task.childId)} • ${formatDate(task.date)} • ${task.time}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'edit') {
                showTaskDialog(task: task);
              } else if (value == 'delete') {
                deleteTask(task);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'edit',
                child: Text('Chỉnh sửa'),
              ),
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
    VoidCallback? onOpenProgress,
  }) {
    final expanded = _isSectionExpanded(sectionId);
    final completed = list.where((task) => task.done).length;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFE5EBF4)),
        boxShadow: const [BoxShadow(color: Color(0x080E2A50), blurRadius: 14, offset: Offset(0, 4))],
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
                  Icon(icon, color: const Color(0xFF2864D8)),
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
                  AnimatedRotation(
                    turns: expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF2864D8), size: 25),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Column(children: [
                    const Divider(height: 1, color: Color(0xFFE8EDF5)),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 2),
                      child: list.isEmpty
                          ? Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 18),
                              child: const Column(children: [
                                Icon(Icons.inbox_outlined, size: 28, color: Color(0xFF9AA8BC)),
                                SizedBox(height: 7),
                                Text('Chưa có nhiệm vụ nào.', style: TextStyle(color: Colors.black54, fontSize: 13)),
                              ]),
                            )
                          : Column(children: list.map(taskCard).toList()),
                    ),
                  ])
                : const SizedBox(width: double.infinity),
          ),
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
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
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

                  const SizedBox(height: 24),

                  const Text(
                    'Xin chào, phụ huynh! 👋',
                    style: TextStyle(
                      fontSize: 24,
                      letterSpacing: -0.5,
                      fontWeight: FontWeight.w800,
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
                    decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF245BC6), Color(0xFF4388EA), Color(0xFF65A5F4)]), borderRadius: BorderRadius.circular(23), boxShadow: const [BoxShadow(color: Color(0x302864D8), blurRadius: 20, offset: Offset(0, 9))]),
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
                          'Chưa hoàn thành',
                          pendingTasks.toString(),
                          Icons.pending_actions,
                        ),
                      ),
                    ],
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
                            onToggleTask: (task, value) => toggleTask(task, value),
                            showCommonOnly: true,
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
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE7EDF5)),
        boxShadow: const [BoxShadow(color: Color(0x070E2A50), blurRadius: 12, offset: Offset(0, 3))],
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
              fontSize: 22,
              fontWeight: FontWeight.w800,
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
    required this.onToggleTask,
    this.showCommonOnly = false,
  });

  final ChildProfile child;
  final List<TaskItem> tasks;
  final Future<void> Function(TaskItem task, bool value) onToggleTask;
  final bool showCommonOnly;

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
    if (status == 'Chưa xong') return !task.done;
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
    final pending = all.length - done;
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
              const CircleAvatar(backgroundColor: Colors.white24, child: Icon(Icons.person, color: Colors.white)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  widget.showCommonOnly ? 'Cả gia đình' : widget.child.name,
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
          Wrap(spacing: 8, children: ['Tất cả', 'Đã xong', 'Chưa xong'].map((value) => ChoiceChip(label: Text(value), selected: status == value, onSelected: (_) => setState(() => status = value))).toList()),
          const SizedBox(height: 10),
          if (visibleTasks.isEmpty)
            Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: const Text('Không có nhiệm vụ trong khoảng thời gian này.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)))
          else
            ...visibleTasks.map((task) => Container(
              margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Row(children: [
                Checkbox(value: task.done, onChanged: (value) async {
                  if (value == null) return;
                  setState(() => task.done = value);
                  await widget.onToggleTask(task, value);
                }),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(task.title, style: TextStyle(fontWeight: FontWeight.w600, decoration: task.done ? TextDecoration.lineThrough : TextDecoration.none, color: task.done ? Colors.grey : const Color(0xFF18345F))),
                  const SizedBox(height: 3),
                  Text('${task.date.day}/${task.date.month}/${task.date.year} • ${task.time} • ${task.childId == null ? 'Nhiệm vụ chung' : 'Riêng của bé'}', style: const TextStyle(fontSize: 11, color: Colors.black54)),
                ])),
                Icon(task.done ? Icons.check_circle : Icons.schedule, color: task.done ? Colors.green : Colors.orange, size: 20),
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

  late final TextEditingController _titleController;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late String _selectedChildValue;
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    final task = widget.initialTask;
    _titleController = TextEditingController(text: task?.title ?? '');
    _selectedDate = task?.date ?? DateUtils.dateOnly(DateTime.now());
    _selectedTime = task == null ? const TimeOfDay(hour: 19, minute: 0) : _parseTime(task.time);

    final assignedChildExists = task?.childId != null &&
        widget.children.any((child) => child.id == task!.childId);
    _selectedChildValue = assignedChildExists
        ? task!.childId!
        : _familyTaskValue;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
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

  void _save() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _validationMessage = 'Vui lòng nhập tên nhiệm vụ.');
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.initialTask != null;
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
              title: const Text('Giờ thực hiện'),
              subtitle: Text(_selectedTime.format(context)),
              onTap: _pickTime,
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

