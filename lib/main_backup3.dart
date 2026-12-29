
import 'dart:convert';

import 'package:flutter/material.dart';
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
  }) : id = id ?? name;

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

  factory ChildProfile.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String;

    return ChildProfile(
      id: json['id'] as String? ?? name,
      name: name,
      birthDate: DateTime.parse(json['birthDate'] as String),
      gender: json['gender'] as String? ?? 'Nam',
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
    // Compatible with the previous version:
    // old tasks had title, time and done only.
    final oldTime = json['time'] as String? ?? '09:00';

    return TaskItem(
      id: json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Nhiệm vụ',
      date: json['date'] == null
          ? DateUtils.dateOnly(DateTime.now())
          : DateTime.parse(json['date'] as String),
      time: oldTime,
      childId: json['childId'] as String?,
      done: json['done'] as bool? ?? false,
    );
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

  final List<ChildProfile> children = [];
  final List<TaskItem> tasks = [];

  bool isLoading = true;
  String? storageError;

  int get completedTasks =>
      tasks.where((task) => task.done).length;

  int get pendingTasks =>
      tasks.where((task) => !task.done).length;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  // =====================================================
  // LOAD DATA
  // =====================================================

Future<void> loadData() async {
  try {
    final prefs = await SharedPreferences.getInstance();

    final savedChildren = prefs.getString(childKey);
    final savedTasks = prefs.getString(taskKey);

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

  // =====================================================
  // ADD CHILD
  // =====================================================

  Future<void> addChild() async {
    final nameController = TextEditingController();
    DateTime? birthDate;
    String gender = 'Nam';

    final newChild = await showDialog<ChildProfile>(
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
                      decoration: const InputDecoration(
                        labelText: 'Họ và tên',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Giới tính',
                        border: OutlineInputBorder(),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: gender,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(value: 'Nam', child: Text('Nam')),
                            DropdownMenuItem(value: 'Nữ', child: Text('Nữ')),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => gender = value);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: birthDate ?? DateTime(2018, 1, 1),
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now(),
                        );

                        if (picked != null && dialogContext.mounted) {
                          setDialogState(() => birthDate = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        birthDate == null
                            ? 'Chọn ngày sinh'
                            : formatDate(birthDate!),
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
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Vui lòng nhập tên và chọn ngày sinh.',
                          ),
                        ),
                      );
                      return;
                    }

                    final child = ChildProfile(
                      id: DateTime.now().microsecondsSinceEpoch.toString(),
                      name: name,
                      birthDate: birthDate!,
                      gender: gender,
                    );
                    Navigator.pop(dialogContext, child);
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

    // Update the page only after the dialog route has been closed.
    if (newChild == null || !mounted) return;

    setState(() {
      children.add(newChild);
    });
    await saveData();
  }

  // =====================================================
  // EDIT CHILD
  // =====================================================

  Future<void> editChild(ChildProfile child) async {
    final controller = TextEditingController(text: child.name);
    DateTime birthDate = child.birthDate;
    String gender = child.gender;

    final updatedChild = await showDialog<ChildProfile>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Chỉnh sửa hồ sơ'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: controller,
                      decoration: const InputDecoration(
                        labelText: 'Họ và tên',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Giới tính',
                        border: OutlineInputBorder(),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: gender,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(value: 'Nam', child: Text('Nam')),
                            DropdownMenuItem(value: 'Nữ', child: Text('Nữ')),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => gender = value);
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: birthDate,
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now(),
                        );

                        if (picked != null && dialogContext.mounted) {
                          setDialogState(() => birthDate = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_today),
                      label: Text(formatDate(birthDate)),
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
                    final name = controller.text.trim();

                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Vui lòng nhập tên của bé.'),
                        ),
                      );
                      return;
                    }

                    Navigator.pop(
                      dialogContext,
                      ChildProfile(
                        id: child.id,
                        name: name,
                        birthDate: birthDate,
                        gender: gender,
                      ),
                    );
                  },
                  child: const Text('Lưu thay đổi'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();

    if (updatedChild == null || !mounted) return;

    final index = children.indexWhere((item) => item.id == child.id);
    if (index == -1) return;

    setState(() {
      children[index] = updatedChild;
    });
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
    final controller = TextEditingController(text: task?.title ?? '');

    DateTime selectedDate =
        task?.date ?? DateUtils.dateOnly(DateTime.now());
    TimeOfDay selectedTime = task == null
        ? const TimeOfDay(hour: 19, minute: 0)
        : parseTime(task.time);
    String? selectedChildId = task?.childId;

    final result = await showDialog<TaskItem>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(
                task == null ? 'Thêm nhiệm vụ' : 'Chỉnh sửa nhiệm vụ',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Tên nhiệm vụ',
                        hintText: 'Ví dụ: Học tiếng Anh 30 phút',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 18),
                    InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Giao nhiệm vụ cho',
                        border: OutlineInputBorder(),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String?>(
                          value: selectedChildId,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Cả gia đình'),
                            ),
                            ...children.map(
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
                      ),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: selectedDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );

                        if (picked != null && dialogContext.mounted) {
                          setDialogState(() => selectedDate = picked);
                        }
                      },
                      icon: const Icon(Icons.calendar_today),
                      label: Text('Ngày: ${formatDate(selectedDate)}'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showTimePicker(
                          context: dialogContext,
                          initialTime: selectedTime,
                        );

                        if (picked != null && dialogContext.mounted) {
                          setDialogState(() => selectedTime = picked);
                        }
                      },
                      icon: const Icon(Icons.access_time),
                      label: Text('Giờ: ${selectedTime.format(dialogContext)}'),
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
                    final title = controller.text.trim();

                    if (title.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Vui lòng nhập tên nhiệm vụ.'),
                        ),
                      );
                      return;
                    }

                    final formattedTime =
                        '${selectedTime.hour.toString().padLeft(2, '0')}:'
                        '${selectedTime.minute.toString().padLeft(2, '0')}';

                    final savedTask = TaskItem(
                      id: task?.id ??
                          DateTime.now().microsecondsSinceEpoch.toString(),
                      title: title,
                      date: DateUtils.dateOnly(selectedDate),
                      time: formattedTime,
                      childId: selectedChildId,
                      done: task?.done ?? false,
                    );

                    // Return the edited task. The parent page is updated only
                    // after this dialog has completely closed.
                    Navigator.pop(dialogContext, savedTask);
                  },
                  child: Text(task == null ? 'Thêm nhiệm vụ' : 'Lưu thay đổi'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();

    if (result == null || !mounted) return;

    if (task == null) {
      setState(() {
        tasks.add(result);
      });
    } else {
      final index = tasks.indexWhere((item) => item.id == task.id);
      if (index == -1) return;

      setState(() {
        tasks[index] = result;
      });
    }

    await saveData();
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

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isBoy
                  ? const Color(0xFFE5EEFF)
                  : const Color(0xFFFFE9E7),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              isBoy ? Icons.child_care : Icons.face_3,
              color: const Color(0xFF2864D8),
              size: 28,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  child.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${child.gender} • ${formatDate(child.birthDate)}',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 12,
                  ),
                ),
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
              const PopupMenuItem(
                value: 'edit',
                child: Text('Chỉnh sửa hồ sơ'),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Text(
                  'Xóa hồ sơ',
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

  Widget taskSection(String title, List<TaskItem> list, IconData icon) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xFF2864D8)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF18345F),
                ),
              ),
            ),
            Text(
              '${list.where((e) => e.done).length}/${list.length}',
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (list.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Chưa có nhiệm vụ nào.',
              style: TextStyle(color: Colors.black54),
            ),
          )
        else
          ...list.map(taskCard),
        const SizedBox(height: 22),
      ],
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
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF2864D8),
                          Color(0xFF5797F2),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              color: Colors.white,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'GIA ĐÌNH CỦA BẠN',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 15),
                        Text(
                          'Đồng hành cùng con mỗi ngày',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Quản lý thời gian, lịch sinh hoạt và nhiệm vụ của trẻ.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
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
                  ),

                  ...children.map((child) {
                    return taskSection(
                      'Nhiệm vụ của ${child.name}',
                      tasksFor(child.id),
                      Icons.person,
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
