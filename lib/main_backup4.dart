import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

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
  // null means this task is for the whole family.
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
  bool _loading = true;

  int get _completed => _tasks.where((task) => task.done).length;

  @override
  void initState() {
    super.initState();
    _loadData();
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
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _addChild() async {
    final nameController = TextEditingController();
    DateTime? birthDate;
    String gender = 'Nam';

    final result = await showDialog<ChildProfile>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Thêm hồ sơ của con'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Họ và tên',
                        hintText: 'Nhập tên của bé',
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: gender,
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
                        if (value != null) {
                          setDialogState(() => gender = value);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: DateTime(now.year - 8, now.month, now.day),
                          firstDate: DateTime(1990),
                          lastDate: now,
                        );
                        if (picked != null) {
                          setDialogState(() => birthDate = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_month),
                      label: Text(
                        birthDate == null
                            ? 'Chọn ngày sinh'
                            : '${birthDate!.day}/${birthDate!.month}/${birthDate!.year}',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    if (name.isEmpty || birthDate == null) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(
                          content: Text('Vui lòng nhập tên và chọn ngày sinh.'),
                        ),
                      );
                      return;
                    }
                    Navigator.pop(
                      dialogContext,
                      ChildProfile(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        name: name,
                        birthDate: birthDate!,
                        gender: gender,
                      ),
                    );
                  },
                  child: const Text('Lưu hồ sơ'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();

    if (result != null && mounted) {
      setState(() => _children.add(result));
      await _saveData();
    }
  }

  Future<void> _addTask() async {
    if (_children.isEmpty) {
      _showMessage('Hãy thêm hồ sơ của con trước khi giao nhiệm vụ.');
      return;
    }

    final titleController = TextEditingController();
    DateTime selectedDate = DateTime.now();
    TimeOfDay selectedTime = TimeOfDay.now();
    String? selectedChildId;

    final result = await showDialog<TaskItem>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Thêm nhiệm vụ'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Tên nhiệm vụ',
                        hintText: 'Ví dụ: Đọc sách 20 phút',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      value: selectedChildId,
                      decoration: const InputDecoration(labelText: 'Giao cho'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Cả gia đình'),
                        ),
                        ..._children.map(
                          (child) => DropdownMenuItem<String?>(
                            value: child.id,
                            child: Text(child.name),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setDialogState(() => selectedChildId = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.calendar_today),
                      title: const Text('Ngày thực hiện'),
                      subtitle: Text(
                        '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                      ),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: selectedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setDialogState(() => selectedDate = picked);
                        }
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.access_time),
                      title: const Text('Giờ thực hiện'),
                      subtitle: Text(selectedTime.format(dialogContext)),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: dialogContext,
                          initialTime: selectedTime,
                        );
                        if (picked != null) {
                          setDialogState(() => selectedTime = picked);
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () {
                    final title = titleController.text.trim();
                    if (title.isEmpty) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(
                          content: Text('Vui lòng nhập tên nhiệm vụ.'),
                        ),
                      );
                      return;
                    }
                    final dateTime = DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedTime.hour,
                      selectedTime.minute,
                    );
                    Navigator.pop(
                      dialogContext,
                      TaskItem(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        title: title,
                        dateTime: dateTime,
                        childId: selectedChildId,
                      ),
                    );
                  },
                  child: const Text('Thêm nhiệm vụ'),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();

    if (result != null && mounted) {
      setState(() => _tasks.add(result));
      await _saveData();
    }
  }

  Future<void> _toggleTask(TaskItem task, bool? value) async {
    setState(() => task.done = value ?? false);
    await _saveData();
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
      setState(() {
        _children.removeWhere((item) => item.id == child.id);
        // Tasks assigned to a removed child become family tasks.
        for (final task in _tasks.where((item) => item.childId == child.id)) {
          // TaskItem is immutable for childId; remove those tasks to avoid
          // leaving assignments pointing to a deleted profile.
        }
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
                Text('Thông báo tự động và đồng bộ nhiều thiết bị chưa bật.'),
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
                            trailing: IconButton(
                              tooltip: 'Xóa hồ sơ',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _deleteChild(child),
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
                            Icon(Icons.phone_android, color: Color(0xFF2864D8)),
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
