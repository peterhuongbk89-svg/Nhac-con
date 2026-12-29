import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NhacConApp());
}

class NhacConApp extends StatelessWidget {
  const NhacConApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NHẮC CON',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2864D8)),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
      ),
      home: const ParentHomePage(),
    );
  }
}

class ChildProfile {
  ChildProfile({
    required this.id,
    required this.name,
    required this.birthDate,
    required this.gender,
  });

  final String id;
  final String name;
  final DateTime birthDate;
  final String gender;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'birthDate': birthDate.toIso8601String(),
        'gender': gender,
      };

  factory ChildProfile.fromJson(Map<String, dynamic> json) => ChildProfile(
        id: json['id'] as String,
        name: json['name'] as String,
        birthDate: DateTime.parse(json['birthDate'] as String),
        gender: json['gender'] as String? ?? 'Chưa chọn',
      );
}

class TaskItem {
  TaskItem({
    required this.id,
    required this.title,
    required this.dateTime,
    required this.childId,
    this.done = false,
  });

  final String id;
  final String title;
  final DateTime dateTime;
  // childId == null nghĩa là nhiệm vụ dành cho cả gia đình.
  final String? childId;
  bool done;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'dateTime': dateTime.toIso8601String(),
        'childId': childId,
        'done': done,
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        id: json['id'] as String,
        title: json['title'] as String,
        dateTime: DateTime.parse(json['dateTime'] as String),
        childId: json['childId'] as String?,
        done: json['done'] as bool? ?? false,
      );
}

class ParentHomePage extends StatefulWidget {
  const ParentHomePage({super.key});

  @override
  State<ParentHomePage> createState() => _ParentHomePageState();
}

class _ParentHomePageState extends State<ParentHomePage> {
  static const String _childrenKey = 'nhac_con_children';
  static const String _tasksKey = 'nhac_con_tasks';

  final List<ChildProfile> _children = [];
  final List<TaskItem> _tasks = [];
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _loading = true;
  bool _saving = false;
  bool _notificationsReady = false;
  String? _notificationWarning;

  static const int _reminderLeadMinutes = 10;
  static const String _notificationChannelId = 'nhac_con_task_reminders';

  int get _completed => _tasks.where((task) => task.done).length;

  @override
  void initState() {
    super.initState();
    _startUp();
  }

  Future<void> _startUp() async {
    await _initializeNotifications();
    await _loadData();

    if (!mounted) return;
    if (_notificationsReady) {
      await _rebuildAllReminders();
    }

    if (_notificationWarning != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _notificationWarning != null) {
          _showMessage(_notificationWarning!);
        }
      });
    }
  }

  Future<void> _initializeNotifications() async {
    try {
      tz.initializeTimeZones();
      try {
        final timezoneInfo = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
      } catch (error) {
        // Fallback phù hợp với môi trường phát triển hiện tại tại Nhật Bản.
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
    // FNV-1a: ID số ổn định giữa các lần mở ứng dụng, không dùng String.hashCode.
    var hash = 2166136261;
    for (final unit in task.id.codeUnits) {
      hash = ((hash ^ unit) * 16777619) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  Future<void> _scheduleReminder(TaskItem task) async {
    if (!_notificationsReady) return;

    final id = _notificationId(task);
    await _notifications.cancel(id);

    final now = DateTime.now();
    if (task.done || !task.dateTime.isAfter(now)) return;

    var reminderTime = task.dateTime.subtract(
      const Duration(minutes: _reminderLeadMinutes),
    );
    final bool reminderIsImmediate = !reminderTime.isAfter(now);
    if (reminderIsImmediate) {
      // Nếu nhiệm vụ còn dưới 10 phút nữa, nhắc sớm nhất có thể.
      reminderTime = now.add(const Duration(seconds: 5));
    }

    final scheduledDate = tz.TZDateTime.from(reminderTime, tz.local);
    await _notifications.zonedSchedule(
      id,
      'NHẮC CON: ${task.title}',
      reminderIsImmediate
          ? 'Nhiệm vụ sắp đến giờ thực hiện.'
          : 'Còn 10 phút nữa đến giờ thực hiện nhiệm vụ.',
      scheduledDate,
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
  }

  Future<void> _cancelReminder(TaskItem task) async {
    if (!_notificationsReady) return;
    await _notifications.cancel(_notificationId(task));
  }

  Future<void> _rebuildAllReminders() async {
    if (!_notificationsReady) return;
    // Đồng bộ lịch hẹn trên thiết bị với danh sách nhiệm vụ đang được lưu.
    await _notifications.cancelAll();
    for (final task in _tasks) {
      if (!task.done) await _scheduleReminder(task);
    }
  }

  Future<void> _loadData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final childrenJson = prefs.getString(_childrenKey);
      final tasksJson = prefs.getString(_tasksKey);

      final loadedChildren = <ChildProfile>[];
      final loadedTasks = <TaskItem>[];

      if (childrenJson != null && childrenJson.isNotEmpty) {
        final decoded = jsonDecode(childrenJson) as List<dynamic>;
        for (final item in decoded) {
          loadedChildren.add(
            ChildProfile.fromJson(Map<String, dynamic>.from(item as Map)),
          );
        }
      }

      if (tasksJson != null && tasksJson.isNotEmpty) {
        final decoded = jsonDecode(tasksJson) as List<dynamic>;
        for (final item in decoded) {
          loadedTasks.add(
            TaskItem.fromJson(Map<String, dynamic>.from(item as Map)),
          );
        }
      }

      if (!mounted) return;
      setState(() {
        _children
          ..clear()
          ..addAll(loadedChildren);
        _tasks
          ..clear()
          ..addAll(loadedTasks);
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _showMessage('Không thể đọc dữ liệu đã lưu: $error');
    }
  }

  Future<void> _saveData() async {
    if (_saving) return;
    _saving = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _childrenKey,
        jsonEncode(_children.map((child) => child.toJson()).toList()),
      );
      await prefs.setString(
        _tasksKey,
        jsonEncode(_tasks.map((task) => task.toJson()).toList()),
      );
    } catch (error) {
      _showMessage('Không thể lưu dữ liệu: $error');
    } finally {
      _saving = false;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _addChild() async {
    final result = await showDialog<ChildProfile>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const _AddChildDialog(),
    );

    if (!mounted || result == null) return;

    setState(() => _children.add(result));
    await _saveData();
    _showMessage('Đã thêm hồ sơ.');
  }

  Future<void> _editChild(ChildProfile child) async {
    final result = await showDialog<ChildProfile>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _AddChildDialog(child: child),
    );

    if (!mounted || result == null) return;

    setState(() {
      final index = _children.indexWhere((item) => item.id == child.id);
      if (index != -1) _children[index] = result;
    });
    await _saveData();
    _showMessage('Đã cập nhật hồ sơ.');
  }

  Future<void> _addTask() async {
    if (_children.isEmpty) {
      _showMessage('Hãy thêm hồ sơ của con trước khi giao nhiệm vụ.');
      return;
    }

    final result = await showDialog<TaskItem>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _AddTaskDialog(children: List<ChildProfile>.of(_children)),
    );

    // Hủy hộp thoại trả về null: không thay đổi dữ liệu và không lưu.
    if (!mounted || result == null) return;

    setState(() => _tasks.add(result));
    await _saveData();
    await _scheduleReminder(result);
    _showMessage('Đã thêm nhiệm vụ và lên lịch nhắc trước 10 phút.');
  }

  Future<void> _editTask(TaskItem task) async {
    final result = await showDialog<TaskItem>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _AddTaskDialog(
        children: List<ChildProfile>.of(_children),
        task: task,
      ),
    );

    // Đóng hộp thoại bằng nút Hủy hoặc chạm ra ngoài thì không thay đổi gì.
    if (!mounted || result == null) return;

    setState(() {
      final index = _tasks.indexWhere((item) => item.id == task.id);
      if (index != -1) _tasks[index] = result;
    });
    await _saveData();
    await _scheduleReminder(result);
    _showMessage('Đã cập nhật nhiệm vụ và lịch nhắc.');
  }

  Future<void> _toggleTask(TaskItem task, bool? value) async {
    if (!mounted) return;
    setState(() => task.done = value ?? false);
    await _saveData();
    if (task.done) {
      await _cancelReminder(task);
    } else {
      await _scheduleReminder(task);
    }
  }

  Future<void> _deleteTask(TaskItem task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa nhiệm vụ?'),
        content: Text('Bạn có chắc muốn xóa nhiệm vụ "${task.title}" không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Không'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _cancelReminder(task);
      setState(() => _tasks.removeWhere((item) => item.id == task.id));
      await _saveData();
      _showMessage('Đã xóa nhiệm vụ và hủy lịch nhắc.');
    }
  }

  Future<void> _deleteChild(ChildProfile child) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa hồ sơ?'),
        content: Text('Bạn có chắc muốn xóa hồ sơ "${child.name}" không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Không'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final tasksBeingDeleted =
          _tasks.where((task) => task.childId == child.id).toList();
      for (final task in tasksBeingDeleted) {
        await _cancelReminder(task);
      }
      setState(() {
        _children.removeWhere((item) => item.id == child.id);
        _tasks.removeWhere((task) => task.childId == child.id);
      });
      await _saveData();
    }
  }

  String _assignedName(TaskItem task) {
    if (task.childId == null) return 'Cả gia đình';
    for (final child in _children) {
      if (child.id == task.childId) return child.name;
    }
    return 'Không rõ';
  }

  @override
  Widget build(BuildContext context) {
    final sortedTasks = [..._tasks]
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'NHẮC CON',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'Thông tin',
            onPressed: () => showAboutDialog(
              context: context,
              applicationName: 'NHẮC CON',
              applicationVersion: 'MVP 1.0',
              children: const [
                Text('Bản thử nghiệm lưu hồ sơ và nhiệm vụ trên thiết bị này.'),
                Text('Thông báo nhắc việc được lên lịch trên thiết bị này; đồng bộ nhiều thiết bị chưa có.'),
              ],
            ),
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2864D8), Color(0xFF5797F2)],
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Xin chào, phụ huynh! 👋',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Cùng con xây dựng những thói quen tốt mỗi ngày.',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    _sectionHeader(
                      'Hồ sơ của con',
                      'Thêm hồ sơ',
                      Icons.person_add_alt_1,
                      _addChild,
                    ),
                    if (_children.isEmpty)
                      const _EmptyCard(
                        message: 'Chưa có hồ sơ. Hãy nhấn “Thêm hồ sơ”.',
                      )
                    else
                      ..._children.map(
                        (child) => Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              child: Icon(
                                child.gender == 'Nữ'
                                    ? Icons.face_3
                                    : Icons.child_care,
                              ),
                            ),
                            title: Text(
                              child.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              '${child.gender} • Sinh ngày ${child.birthDate.day}/${child.birthDate.month}/${child.birthDate.year}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Chỉnh sửa hồ sơ',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _editChild(child),
                                ),
                                IconButton(
                                  tooltip: 'Xóa hồ sơ',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _deleteChild(child),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 22),
                    _sectionHeader(
                      'Nhiệm vụ',
                      'Thêm nhiệm vụ',
                      Icons.add_task,
                      _addTask,
                    ),
                    Text(
                      'Đã hoàn thành $_completed/${_tasks.length} nhiệm vụ',
                      style: const TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 8),
                    if (sortedTasks.isEmpty)
                      const _EmptyCard(
                        message: 'Chưa có nhiệm vụ nào được tạo.',
                      )
                    else
                      ...sortedTasks.map(
                        (task) => Card(
                          child: CheckboxListTile(
                            value: task.done,
                            onChanged: (value) => _toggleTask(task, value),
                            controlAffinity: ListTileControlAffinity.leading,
                            secondary: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Sửa nhiệm vụ',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _editTask(task),
                                ),
                                IconButton(
                                  tooltip: 'Xóa nhiệm vụ',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _deleteTask(task),
                                ),
                              ],
                            ),
                            title: Text(
                              task.title,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                decoration: task.done
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: task.done ? Colors.grey : null,
                              ),
                            ),
                            subtitle: Text(
                              '${_assignedName(task)} • ${task.dateTime.day}/${task.dateTime.month}/${task.dateTime.year} lúc ${TimeOfDay.fromDateTime(task.dateTime).format(context)}',
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 22),
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(Icons.phone_android,
                                color: Color(0xFF2864D8)),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Quản lý thời gian sử dụng thiết bị hiện là phần minh họa, chưa kết nối dữ liệu điện thoại thật.',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Center(
                      child: Text(
                        'NHẮC CON • Cùng con trưởng thành mỗi ngày ❤️',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _sectionHeader(
    String title,
    String buttonText,
    IconData icon,
    VoidCallback onPressed,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: Color(0xFF18345F),
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(buttonText),
          ),
        ],
      ),
    );
  }
}

/// Hộp thoại tự sở hữu TextEditingController.
/// Controller chỉ được dispose khi chính State của hộp thoại bị hủy.
class _AddChildDialog extends StatefulWidget {
  const _AddChildDialog({this.child});

  final ChildProfile? child;

  @override
  State<_AddChildDialog> createState() => _AddChildDialogState();
}

class _AddChildDialogState extends State<_AddChildDialog> {
  final TextEditingController _nameController = TextEditingController();
  DateTime? _birthDate;
  String _gender = 'Nam';
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    final child = widget.child;
    if (child != null) {
      _nameController.text = child.name;
      _birthDate = child.birthDate;
      _gender = child.gender;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 8, now.month, now.day),
      firstDate: DateTime(1990),
      lastDate: now,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _birthDate = picked;
      _validationMessage = null;
    });
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty || _birthDate == null) {
      setState(() {
        _validationMessage = 'Vui lòng nhập tên và chọn ngày sinh.';
      });
      return;
    }

    Navigator.of(context).pop(
      ChildProfile(
        // Giữ nguyên ID khi sửa để các nhiệm vụ đã giao vẫn liên kết đúng hồ sơ.
        id: widget.child?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        birthDate: _birthDate!,
        gender: _gender,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.child == null ? 'Thêm hồ sơ của con' : 'Chỉnh sửa hồ sơ'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Họ và tên',
                hintText: 'Nhập tên của bé',
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _gender,
              decoration: const InputDecoration(labelText: 'Giới tính'),
              items: const [
                DropdownMenuItem(value: 'Nam', child: Text('Nam')),
                DropdownMenuItem(value: 'Nữ', child: Text('Nữ')),
                DropdownMenuItem(
                  value: 'Khác',
                  child: Text('Khác / Không muốn ghi'),
                ),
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
              Text(
                _validationMessage!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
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
          child: Text(widget.child == null ? 'Lưu hồ sơ' : 'Lưu thay đổi'),
        ),
      ],
    );
  }
}

class _AddTaskDialog extends StatefulWidget {
  const _AddTaskDialog({required this.children, this.task});

  final List<ChildProfile> children;
  final TaskItem? task;

  @override
  State<_AddTaskDialog> createState() => _AddTaskDialogState();
}

class _AddTaskDialogState extends State<_AddTaskDialog> {
  late final TextEditingController _titleController;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  String? _selectedChildId;
  String? _validationMessage;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _titleController = TextEditingController(text: task?.title ?? '');
    _selectedDate = task == null
        ? DateTime.now()
        : DateTime(task.dateTime.year, task.dateTime.month, task.dateTime.day);
    _selectedTime = task == null
        ? TimeOfDay.now()
        : TimeOfDay.fromDateTime(task.dateTime);
    _selectedChildId = task?.childId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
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
      setState(() {
        _validationMessage = 'Vui lòng nhập tên nhiệm vụ.';
      });
      return;
    }

    final dateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    Navigator.of(context).pop(
      TaskItem(
        id: widget.task?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        dateTime: dateTime,
        childId: _selectedChildId,
        done: widget.task?.done ?? false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.task == null ? 'Thêm nhiệm vụ' : 'Sửa nhiệm vụ'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Tên nhiệm vụ',
                hintText: 'Ví dụ: Đọc sách 20 phút',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              value: _selectedChildId,
              decoration: const InputDecoration(labelText: 'Giao cho'),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Cả gia đình'),
                ),
                ...widget.children.map(
                  (child) => DropdownMenuItem<String?>(
                    value: child.id,
                    child: Text(child.name),
                  ),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _selectedChildId = value),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: const Text('Ngày thực hiện'),
              subtitle: Text(
                '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
              ),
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
              Text(
                _validationMessage!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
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
          child: Text(widget.task == null ? 'Thêm nhiệm vụ' : 'Lưu thay đổi'),
        ),
      ],
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Center(
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54),
          ),
        ),
      ),
    );
  }
}
