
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
// CHILD PROFILE MODEL
// =====================================================

class ChildProfile {
  ChildProfile({
    required this.name,
    required this.birthDate,
    required this.gender,
  });

  final String name;
  final DateTime birthDate;
  final String gender;

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'birthDate': birthDate.toIso8601String(),
      'gender': gender,
    };
  }

  factory ChildProfile.fromJson(Map<String, dynamic> json) {
    return ChildProfile(
      name: json['name'] as String,
      birthDate: DateTime.parse(json['birthDate'] as String),
      gender: json['gender'] as String,
    );
  }
}

// =====================================================
// TASK MODEL
// =====================================================

class TaskItem {
  TaskItem({
    required this.title,
    required this.time,
    this.done = false,
  });

  final String title;
  final String time;
  bool done;

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'time': time,
      'done': done,
    };
  }

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    return TaskItem(
      title: json['title'] as String,
      time: json['time'] as String,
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

  int get completedTasks {
    return tasks.where((task) => task.done).length;
  }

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
              .map(
                (item) => ChildProfile.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
              )
              .toList();

      final loadedTasks = savedTasks == null
          ? <TaskItem>[]
          : (jsonDecode(savedTasks) as List)
              .map(
                (item) => TaskItem.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
              )
              .toList();

      if (!mounted) return;

      setState(() {
        children.addAll(loadedChildren);
        tasks.addAll(loadedTasks);

        if (savedChildren == null) {
          children.addAll([
            ChildProfile(
              name: 'Bé 1',
              birthDate: DateTime(2015, 5, 10),
              gender: 'Nam',
            ),
            ChildProfile(
              name: 'Bé 2',
              birthDate: DateTime(2018, 8, 20),
              gender: 'Nữ',
            ),
          ]);
        }

        if (savedTasks == null) {
          tasks.addAll([
            TaskItem(
              title: 'Hoàn thành bài tập',
              time: '17:00',
              done: true,
            ),
            TaskItem(
              title: 'Đọc sách 30 phút',
              time: '19:00',
            ),
            TaskItem(
              title: 'Chuẩn bị đi ngủ',
              time: '21:00',
            ),
          ]);
        }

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
        jsonEncode(
          children.map((child) => child.toJson()).toList(),
        ),
      );

      await prefs.setString(
        taskKey,
        jsonEncode(
          tasks.map((task) => task.toJson()).toList(),
        ),
      );

      if (!mounted) return;

      setState(() {
        storageError = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        storageError = 'Lưu dữ liệu thất bại: $e';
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

    await showDialog(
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
                        hintText: 'Nhập tên của bé',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: gender,
                      decoration: const InputDecoration(
                        labelText: 'Giới tính',
                        border: OutlineInputBorder(),
                      ),
                      items: ['Nam', 'Nữ'].map((value) {
                        return DropdownMenuItem<String>(
                          value: value,
                          child: Text(value),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            gender = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: DateTime(2018, 1, 1),
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                        );

                        if (picked != null) {
                          setDialogState(() {
                            birthDate = picked;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today),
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
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () async {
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

                    setState(() {
                      children.add(
                        ChildProfile(
                          name: name,
                          birthDate: birthDate!,
                          gender: gender,
                        ),
                      );
                    });

                    await saveData();

                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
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
  }

  // =====================================================
  // EDIT CHILD
  // =====================================================

  Future<void> editChild(ChildProfile child) async {
    final index = children.indexOf(child);

    if (index == -1) return;

    final nameController = TextEditingController(
      text: child.name,
    );

    DateTime birthDate = child.birthDate;
    String gender = child.gender;

    await showDialog(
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
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Họ và tên',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      value: gender,
                      decoration: const InputDecoration(
                        labelText: 'Giới tính',
                        border: OutlineInputBorder(),
                      ),
                      items: ['Nam', 'Nữ'].map((value) {
                        return DropdownMenuItem<String>(
                          value: value,
                          child: Text(value),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            gender = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: dialogContext,
                          initialDate: birthDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime.now(),
                        );

                        if (picked != null) {
                          setDialogState(() {
                            birthDate = picked;
                          });
                        }
                      },
                      icon: const Icon(Icons.calendar_today),
                      label: Text(
                        '${birthDate.day}/${birthDate.month}/${birthDate.year}',
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  onPressed: () async {
                    final name = nameController.text.trim();

                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Vui lòng nhập tên của bé.'),
                        ),
                      );
                      return;
                    }

                    setState(() {
                      children[index] = ChildProfile(
                        name: name,
                        birthDate: birthDate,
                        gender: gender,
                      );
                    });

                    await saveData();

                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                  },
                  child: const Text('Lưu thay đổi'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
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
            'Bạn có chắc muốn xóa hồ sơ của ${child.name} không?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Xóa'),
            ),
          ],
        );
      },
    );

    if (confirm == true && mounted) {
      setState(() {
        children.remove(child);
      });

      await saveData();
    }
  }

  // =====================================================
  // ADD TASK
  // =====================================================

  Future<void> addTask() async {
    final controller = TextEditingController();

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Thêm nhiệm vụ'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Ví dụ: Học tiếng Anh 30 phút',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () async {
                final title = controller.text.trim();

                if (title.isEmpty) return;

                setState(() {
                  tasks.add(
                    TaskItem(
                      title: title,
                      time: 'Mới thêm',
                    ),
                  );
                });

                await saveData();

                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              },
              child: const Text('Thêm'),
            ),
          ],
        );
      },
    );

    controller.dispose();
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
                  '${child.gender} • ${child.birthDate.day}/${child.birthDate.month}/${child.birthDate.year}',
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Quản lý hồ sơ',
            onSelected: (value) {
              if (value == 'edit') {
                editChild(child);
              } else if (value == 'delete') {
                deleteChild(child);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                value: 'edit',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined),
                    SizedBox(width: 10),
                    Text('Chỉnh sửa'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Xóa hồ sơ',
                      style: TextStyle(color: Colors.red),
                    ),
                  ],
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Checkbox(
            value: task.done,
            onChanged: (value) async {
              setState(() {
                task.done = value ?? false;
              });

              await saveData();
            },
          ),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFE5EEFF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.star_outline,
              color: Color(0xFF2864D8),
            ),
          ),
          const SizedBox(width: 12),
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
                const SizedBox(height: 4),
                Text(
                  task.time,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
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
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 760,
            ),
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
                      IconButton(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Thông báo sẽ được phát triển sau.',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.notifications_none,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),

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
                    style: TextStyle(
                      color: Colors.black54,
                      fontSize: 14,
                    ),
                  ),

                  const SizedBox(height: 22),

                  // FAMILY STATUS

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
                              size: 28,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'GIA ĐÌNH CỦA BẠN',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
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
                          'Quản lý thời gian, lịch sinh hoạt và những nhiệm vụ của trẻ.',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 25),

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
                        icon: const Icon(
                          Icons.add,
                          size: 18,
                        ),
                        label: const Text('Thêm'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cardWidth =
                          constraints.maxWidth >= 720
                              ? (constraints.maxWidth - 12) / 2
                              : constraints.maxWidth;

                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: children.map((child) {
                          return SizedBox(
                            width: cardWidth,
                            child: childCard(child),
                          );
                        }).toList(),
                      );
                    },
                  ),

                  const SizedBox(height: 28),

                  // SCREEN TIME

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
                        const Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Tổng thời gian sử dụng',
                              style: TextStyle(
                                color: Colors.black54,
                              ),
                            ),
                            Icon(
                              Icons.phone_android,
                              color: Color(0xFF2864D8),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '2 giờ 15 phút',
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF18345F),
                              ),
                            ),
                            SizedBox(width: 8),
                            Padding(
                              padding: EdgeInsets.only(bottom: 5),
                              child: Text(
                                '/ 3 giờ',
                                style: TextStyle(
                                  color: Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 15),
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
                          'Còn lại 45 phút trong giới hạn hôm nay.',
                          style: TextStyle(
                            color: Color(0xFF2864D8),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 5),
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

                  // TASKS

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Nhiệm vụ hôm nay',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF18345F),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: addTask,
                        icon: const Icon(
                          Icons.add,
                          size: 18,
                        ),
                        label: const Text('Thêm nhiệm vụ'),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  if (tasks.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Text(
                        'Chưa có nhiệm vụ nào. Hãy thêm nhiệm vụ mới nhé!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.black54,
                        ),
                      ),
                    ),

                  ...tasks.map((task) => taskCard(task)),

                  const SizedBox(height: 15),

                  Center(
                    child: Text(
                      '$completedTasks/${tasks.length} nhiệm vụ đã hoàn thành',
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 13,
                      ),
                    ),
                  ),

                  if (storageError != null) ...[
                    const SizedBox(height: 12),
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
}
