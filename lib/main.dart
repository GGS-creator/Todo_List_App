import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));

  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
  );

  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'daily_reminders',
    'Daily Reminders',
    description: 'Specific time reminders',
    importance: Importance.max,
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  runApp(const GgListApp());
}

class Task {
  String id;
  String title;
  bool isCompleted;
  bool isWeekly;

  Task({
    required this.id,
    required this.title,
    this.isCompleted = false,
    this.isWeekly = false,
  });

  Task copyWith(
      {String? id, String? title, bool? isCompleted, bool? isWeekly}) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      isCompleted: isCompleted ?? this.isCompleted,
      isWeekly: isWeekly ?? this.isWeekly,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
        'isWeekly': isWeekly,
      };

  factory Task.fromJson(Map<String, dynamic> json) {
    return Task(
      id: json['id'],
      title: json['title'],
      isCompleted: json['isCompleted'] ?? false,
      isWeekly: json['isWeekly'] ?? false,
    );
  }
}

class Reminder {
  String id;
  String title;
  TimeOfDay time;
  int notificationId;

  Reminder({
    required this.id,
    required this.title,
    required this.time,
    required this.notificationId,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'hour': time.hour,
        'minute': time.minute,
        'notificationId': notificationId,
      };

  factory Reminder.fromJson(Map<String, dynamic> json) {
    return Reminder(
      id: json['id'],
      title: json['title'],
      time: TimeOfDay(hour: json['hour'], minute: json['minute']),
      notificationId: json['notificationId'] ?? 0,
    );
  }
}

class DayData {
  final DateTime date;
  final List<Task> dailyTasks;
  final List<Reminder> reminders;
  final Set<String> completedWeeklyTaskIds;

  DayData({
    required this.date,
    List<Task>? dailyTasks,
    List<Reminder>? reminders,
    Set<String>? completedWeeklyTaskIds,
  })  : dailyTasks = dailyTasks ?? [],
        reminders = reminders ?? [],
        completedWeeklyTaskIds = completedWeeklyTaskIds ?? {};

  String get dateKey => date.toIso8601String().split('T').first;

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'dailyTasks': dailyTasks.map((t) => t.toJson()).toList(),
        'reminders': reminders.map((r) => r.toJson()).toList(),
        'completedWeeklyTaskIds': completedWeeklyTaskIds.toList(),
      };

  void loadFromJson(Map<String, dynamic> json) {
    if (json['dailyTasks'] != null) {
      dailyTasks.clear();
      dailyTasks
          .addAll((json['dailyTasks'] as List).map((e) => Task.fromJson(e)));
    }
    if (json['reminders'] != null) {
      reminders.clear();
      reminders
          .addAll((json['reminders'] as List).map((e) => Reminder.fromJson(e)));
    }
    if (json['completedWeeklyTaskIds'] != null) {
      completedWeeklyTaskIds.clear();
      completedWeeklyTaskIds
          .addAll((json['completedWeeklyTaskIds'] as List).cast<String>());
    }
  }
}

class GgListApp extends StatelessWidget {
  const GgListApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'gglist',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFF2F2F2),
        primaryColor: const Color(0xFF4A4A4A),
        dividerColor: const Color(0xFFD1D1D1),
        iconTheme: const IconThemeData(color: Color(0xFF4A4A4A)),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Color(0xFF4A4A4A), fontFamily: 'Roboto'),
          bodyMedium: TextStyle(color: Color(0xFF4A4A4A), fontFamily: 'Roboto'),
          titleLarge: TextStyle(
            color: Color(0xFF4A4A4A),
            fontWeight: FontWeight.bold,
            letterSpacing: -0.5,
          ),
        ),
        colorScheme: ColorScheme.fromSwatch().copyWith(
          secondary: const Color(0xFF00E5FF),
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final DateTime? initialDate;
  const HomeScreen({super.key, this.initialDate});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

Widget buildWeeklyPieChart({
  required List<DayData> weekDays,
  required List<Task> weeklyTasks,
}) {
  int totalWeeklyTasks = weeklyTasks.length;
  int totalDailyTasks = 0;
  int completedWeekly = 0;
  int completedDaily = 0;

  for (var day in weekDays) {
    totalDailyTasks += day.dailyTasks.length;
    completedDaily += day.dailyTasks.where((t) => t.isCompleted).length;
    completedWeekly += day.completedWeeklyTaskIds.length;
  }

  int totalTasks = totalWeeklyTasks + totalDailyTasks;
  if (totalTasks == 0) {
    return const SizedBox(
      height: 160,
      child: Center(child: Text("No tasks this week")),
    );
  }

  final weeklyPercent = completedWeekly / totalTasks;
  final dailyPercent = completedDaily / totalTasks;
  final remaining = 1 - ((completedWeekly + completedDaily) / totalTasks);

  return SizedBox(
    height: 180,
    child: Stack(
      alignment: Alignment.center,
      children: [
        CustomPaint(
          size: const Size(160, 160),
          painter: WeeklyPiePainter(
            weekly: weeklyPercent,
            daily: dailyPercent,
            remaining: remaining,
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Weekly Total",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              "${(((weeklyPercent + dailyPercent) * 100).toInt())}%",
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

Widget buildWeeklyBarGraph({
  required List<DayData> weekDays,
  required List<Task> weeklyTasks,
}) {
  return LayoutBuilder(
    builder: (context, constraints) {
      return Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: weekDays.asMap().entries.map((entry) {
          int idx = entry.key;
          DayData day = entry.value;

          int total = weeklyTasks.length + day.dailyTasks.length;

          int completedWeekly = weeklyTasks
              .where((t) => day.completedWeeklyTaskIds.contains(t.id))
              .length;
          int completedDaily =
              day.dailyTasks.where((t) => t.isCompleted).length;

          int done = completedWeekly + completedDaily;
          double percentage = total == 0 ? 0 : (done / total).clamp(0.0, 1.0);

          return Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              SizedBox(
                height: 14,
                child: Text(
                  "${(percentage * 100).toInt()}%",
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Container(
                    width: 14,
                    height: constraints.maxHeight * 0.75,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0E0E0),
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutCubic,
                    width: 14,
                    height: (constraints.maxHeight * 0.75) * percentage,
                    decoration: BoxDecoration(
                      color:
                          percentage == 1.0 ? Colors.blueAccent : Colors.blue,
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                ['M', 'T', 'W', 'T', 'F', 'S', 'S'][idx],
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
            ],
          );
        }).toList(),
      );
    },
  );
}

class WeeklyPiePainter extends CustomPainter {
  final double weekly;
  final double daily;
  final double remaining;

  WeeklyPiePainter({
    required this.weekly,
    required this.daily,
    required this.remaining,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()..style = PaintingStyle.fill;

    double startAngle = -pi / 2;

    // Weekly tasks – RED
    paint.color = Colors.redAccent;
    canvas.drawArc(rect, startAngle, 2 * pi * weekly, true, paint);
    startAngle += 2 * pi * weekly;

    // Daily tasks – BLUE
    paint.color = Colors.blueAccent;
    canvas.drawArc(rect, startAngle, 2 * pi * daily, true, paint);
    startAngle += 2 * pi * daily;

    // Remaining – GREY
    paint.color = Colors.grey.shade300;
    canvas.drawArc(rect, startAngle, 2 * pi * remaining, true, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _PiePainter extends CustomPainter {
  final double weekly;
  final double daily;
  final double remaining;

  _PiePainter({
    required this.weekly,
    required this.daily,
    required this.remaining,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()..style = PaintingStyle.fill;

    double startAngle = -pi / 2;

    // Weekly (RED)
    paint.color = Colors.redAccent;
    canvas.drawArc(rect, startAngle, 2 * pi * weekly, true, paint);
    startAngle += 2 * pi * weekly;

    // Daily (BLUE)
    paint.color = Colors.blueAccent;
    canvas.drawArc(rect, startAngle, 2 * pi * daily, true, paint);
    startAngle += 2 * pi * daily;

    // Remaining (GREY)
    paint.color = Colors.grey.shade300;
    canvas.drawArc(rect, startAngle, 2 * pi * remaining, true, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showProductivity = false;
  bool _isHeaderExpanded = true;
  String _randomEmoji = '';
  double _productivityWidth = 400.0;

  late List<DayData> _weekDays;
  final List<Task> _globalWeeklyTasks = [];
  Map<String, dynamic> _allDaysMap = {};
  late int _selectedDayIndex;

  Task? _clipboardTask;
  DayData? _clipboardDay;

  final ScrollController _mainScrollController = ScrollController();

  @override
  void dispose() {
    _mainScrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _initializeWeek();
    _loadData();
    _requestNotificationPermissions();

    final emojis = ['😀', '🎯', '🚀', '🌟', '🔥', '💡', '📅', '✅'];
    _randomEmoji = emojis[Random().nextInt(emojis.length)];
  }

  void _requestNotificationPermissions() {
    flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  void _initializeWeek() {
    DateTime now = widget.initialDate ?? DateTime.now();
    DateTime monday = now.subtract(Duration(days: now.weekday - 1));
    // Reset time to midnight
    monday = DateTime(monday.year, monday.month, monday.day);

    _weekDays = List.generate(7, (index) {
      return DayData(
        date: monday.add(Duration(days: index)),
      );
    });

    if (widget.initialDate != null) {
      _selectedDayIndex = widget.initialDate!.weekday - 1;
    } else {
      _selectedDayIndex = DateTime.now().weekday - 1;
    }
  }

  bool _isNewWeek(DateTime lastSavedDate, DateTime currentDate) {
    final lastDate =
        DateTime(lastSavedDate.year, lastSavedDate.month, lastSavedDate.day);
    final currentDateDate =
        DateTime(currentDate.year, currentDate.month, currentDate.day);

    final lastMonday = lastDate.subtract(Duration(days: lastDate.weekday - 1));
    final currentMonday =
        currentDateDate.subtract(Duration(days: currentDateDate.weekday - 1));

    return !lastMonday.isAtSameMomentAs(currentMonday);
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();

    if (widget.initialDate == null) {
      // Only update last opened if we are on the main current week
    }

    final weeklyJson =
        jsonEncode(_globalWeeklyTasks.map((t) => t.toJson()).toList());
    await prefs.setString('admin_weekly_tasks', weeklyJson);

    // Update global map with current week data
    for (var day in _weekDays) {
      _allDaysMap[day.dateKey] = day.toJson();
    }
    await prefs.setString('admin_days_data', jsonEncode(_allDaysMap));
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();

    // Load Weekly Tasks
    final weeklyString = prefs.getString('admin_weekly_tasks');
    if (weeklyString != null) {
      final List<dynamic> decoded = jsonDecode(weeklyString);
      setState(() {
        _globalWeeklyTasks.clear();
        _globalWeeklyTasks.addAll(decoded.map((e) => Task.fromJson(e)));
      });
    }

    // Load All Days History
    final daysString = prefs.getString('admin_days_data');
    if (daysString != null) {
      _allDaysMap = jsonDecode(daysString);
    }

    // Populate current week from history
    setState(() {
      for (var day in _weekDays) {
        if (_allDaysMap.containsKey(day.dateKey)) {
          day.loadFromJson(_allDaysMap[day.dateKey]);
        }
      }
    });
  }

  void _copyDay() {
    final sourceDay = _weekDays[_selectedDayIndex];

    final copiedDaily = sourceDay.dailyTasks.map((t) => t.copyWith()).toList();
    final copiedReminders = sourceDay.reminders
        .map((r) => Reminder(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: r.title,
            time: r.time,
            notificationId: DateTime.now().millisecondsSinceEpoch ~/ 1000))
        .toList();

    setState(() {
      _clipboardDay = DayData(
        date: DateTime.now(),
        dailyTasks: copiedDaily,
        reminders: copiedReminders,
      );
    });
  }

  void _deleteDay() {
    setState(() {
      _weekDays[_selectedDayIndex].dailyTasks.clear();
      _saveData();
    });
  }

  void _pasteDay() {
    if (_clipboardDay == null) return;

    setState(() {
      final targetDay = _weekDays[_selectedDayIndex];

      for (var t in _clipboardDay!.dailyTasks) {
        targetDay.dailyTasks.add(
            t.copyWith(id: DateTime.now().microsecondsSinceEpoch.toString()));
      }

      for (var r in _clipboardDay!.reminders) {
        targetDay.reminders.add(Reminder(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: r.title,
            time: r.time,
            notificationId: DateTime.now().millisecondsSinceEpoch ~/ 1000));
      }

      _saveData();
    });
  }

  void _editDailyTask(Task task, String newTitle) {
    setState(() {
      task.title = newTitle;
      _saveData();
    });
  }

  void _addDailyTask(String title) {
    if (title.trim().isEmpty) return;
    setState(() {
      _weekDays[_selectedDayIndex].dailyTasks.add(
            Task(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                title: title,
                isWeekly: false),
          );
      _saveData();
    });
  }

  void _addWeeklyTask(String title) {
    if (title.trim().isEmpty) return;
    setState(() {
      _globalWeeklyTasks.add(
        Task(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: title,
            isWeekly: true),
      );
      _saveData();
    });
  }

  void _editWeeklyTask(Task task, String newTitle) {
    setState(() {
      task.title = newTitle;
      _saveData();
    });
  }

  void _deleteWeeklyTask(String id) {
    setState(() {
      _globalWeeklyTasks.removeWhere((t) => t.id == id);
      for (var day in _weekDays) {
        day.completedWeeklyTaskIds.remove(id);
      }
      _saveData();
    });
  }

  Future<void> _addReminder(String title, TimeOfDay time) async {
    if (title.trim().isEmpty) return;
    final int notificationId = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    final dayDate = _weekDays[_selectedDayIndex].date;
    final scheduledDate = DateTime(
        dayDate.year, dayDate.month, dayDate.day, time.hour, time.minute);

    if (!scheduledDate.isAfter(DateTime.now())) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot set reminder for past time'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    try {
      await flutterLocalNotificationsPlugin.zonedSchedule(
        notificationId,
        'Reminder',
        title,
        tz.TZDateTime.from(scheduledDate, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_reminders',
            'Daily Reminders',
            channelDescription: 'Specific time reminders',
            importance: Importance.max,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      print("Error scheduling notification: $e");
    }

    setState(() {
      _weekDays[_selectedDayIndex].reminders.add(
            Reminder(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              title: title,
              time: time,
              notificationId: notificationId,
            ),
          );
      _saveData();
    });
  }

  void _toggleTask(Task task, {required bool isForSelectedDay}) {
    setState(() {
      if (task.isWeekly) {
        final daySet = _weekDays[_selectedDayIndex].completedWeeklyTaskIds;
        if (daySet.contains(task.id)) {
          daySet.remove(task.id);
        } else {
          daySet.add(task.id);
        }
      } else {
        task.isCompleted = !task.isCompleted;
      }
      _saveData();
    });
  }

  void _deleteTask(Task task) {
    setState(() {
      if (task.isWeekly) {
        _deleteWeeklyTask(task.id);
      } else {
        _weekDays[_selectedDayIndex].dailyTasks.remove(task);
        _saveData();
      }
    });
  }

  void _copyTask(Task task) {
    setState(() {
      _clipboardTask = task;
    });
  }

  void _pasteTask() {
    if (_clipboardTask == null) return;
    setState(() {
      if (_clipboardTask!.isWeekly) {
        _globalWeeklyTasks.add(_clipboardTask!.copyWith(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            isWeekly: true,
            isCompleted: false));
      } else {
        _weekDays[_selectedDayIndex].dailyTasks.add(
              Task(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                title: _clipboardTask!.title,
                isWeekly: false,
                isCompleted: false,
              ),
            );
      }
      _saveData();
    });
  }

  void _showAddDialog({required bool isWeekly}) {
    TextEditingController controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFF2F2F2),
        title: Text(isWeekly ? "New Weekly Task" : "New Daily Task"),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: "Enter task name..."),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A4A4A),
                foregroundColor: Colors.white),
            onPressed: () {
              if (isWeekly) {
                _addWeeklyTask(controller.text);
              } else {
                _addDailyTask(controller.text);
              }
              Navigator.pop(ctx);
            },
            child: const Text("Add"),
          )
        ],
      ),
    );
  }

  void _showWeeklyEditor() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFF2F2F2),
        title: const Text("Weekly Task Editor"),
        content: SizedBox(
          width: 400,
          child: StatefulBuilder(
            builder: (ctx, setDialogState) {
              return ListView.builder(
                shrinkWrap: true,
                itemCount: _globalWeeklyTasks.length,
                itemBuilder: (context, index) {
                  final task = _globalWeeklyTasks[index];
                  return ListTile(
                    leading: const Icon(Icons.repeat, color: Colors.purple),
                    title: Text(task.title),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, size: 20),
                          onPressed: () async {
                            TextEditingController editCtrl =
                                TextEditingController(text: task.title);
                            await showDialog(
                                context: context,
                                builder: (c) => AlertDialog(
                                      title: const Text("Edit Title"),
                                      content: TextField(controller: editCtrl),
                                      actions: [
                                        TextButton(
                                            onPressed: () => Navigator.pop(c),
                                            child: const Text("Save"))
                                      ],
                                    ));
                            if (editCtrl.text.isNotEmpty) {
                              _editWeeklyTask(task, editCtrl.text);
                              setDialogState(() {});
                              setState(() {});
                            }
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete,
                              size: 20, color: Colors.red),
                          onPressed: () {
                            _deleteWeeklyTask(task.id);
                            setDialogState(() {});
                            setState(() {});
                          },
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _showAddDialog(isWeekly: true);
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A4A4A),
                foregroundColor: Colors.white),
            child: const Text("Add New Weekly Task"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Done"),
          ),
        ],
      ),
    );
  }

  void _showReminderDialog() async {
    TextEditingController controller = TextEditingController();
    TimeOfDay? selectedTime = TimeOfDay.now();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          backgroundColor: const Color(0xFFF2F2F2),
          title: const Text("New Reminder"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration:
                    const InputDecoration(hintText: "Review Document..."),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text("Time: "),
                  TextButton(
                    onPressed: () async {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: selectedTime!,
                      );
                      if (t != null) setState(() => selectedTime = t);
                    },
                    child: Text(selectedTime!.format(context),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ],
              )
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4A4A4A),
                  foregroundColor: Colors.white),
              onPressed: () {
                _addReminder(controller.text, selectedTime!);
                Navigator.pop(ctx);
              },
              child: const Text("Set Reminder"),
            )
          ],
        ),
      ),
    );
  }

  String _getDayName(int weekday) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[weekday - 1];
  }

  String _getMonthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    final currentDayData = _weekDays[_selectedDayIndex];

    Widget leftPanel = Column(
      children: [
        InkWell(
          onTap: () async {
            if (widget.initialDate != null) {
              // We are in a sub-view, go back to Calendar is handled by Back button usually,
              // but let's make this button also go back to Calendar (or pop the stack)
              Navigator.pop(context);
            } else {
              // Go to Calendar View
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) =>
                        CalendarScreen(allDaysMap: _allDaysMap)),
              ).then((_) {
                // Reload data when coming back in case changes were made
                _loadData();
              });
            }
          },
          child: Container(
            padding: const EdgeInsets.all(20),
            width: double.infinity,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Color(0xFFD1D1D1))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "WEEK OF",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[600],
                        letterSpacing: 1.2,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                          _isHeaderExpanded
                              ? Icons.expand_less
                              : Icons.expand_more,
                          size: 20,
                          color: Colors.grey),
                      onPressed: () => setState(
                          () => _isHeaderExpanded = !_isHeaderExpanded),
                    )
                  ],
                ),
                if (_isHeaderExpanded) ...[
                  InkWell(
                    onTap: _showWeeklyEditor,
                    child: Text(
                      "${_getMonthName(_weekDays.first.date.month)} ${_weekDays.first.date.day} — ${_getMonthName(_weekDays.last.date.month)} ${_weekDays.last.date.day}",
                      style:
                          Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: const Color(0xFF4A4A4A),
                                fontWeight: FontWeight.bold,
                              ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text("(Tap date to manage weekly tasks)",
                      style: TextStyle(fontSize: 10, color: Colors.grey)),
                ]
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline,
                      size: 14, color: Colors.grey),
                  label: const Text("Delete Day",
                      style: TextStyle(fontSize: 12, color: Colors.grey)),
                  onPressed: _deleteDay,
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 14),
                  label: const Text("Copy Day", style: TextStyle(fontSize: 12)),
                  onPressed: _copyDay,
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  icon: const Icon(Icons.paste, size: 14),
                  label:
                      const Text("Paste Day", style: TextStyle(fontSize: 12)),
                  onPressed: _clipboardDay != null ? _pasteDay : null,
                ),
                const SizedBox(width: 12),
                Text(_randomEmoji, style: const TextStyle(fontSize: 18)),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 60,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: 7,
            itemBuilder: (context, index) {
              final day = _weekDays[index];
              final isSelected = index == _selectedDayIndex;
              return InkWell(
                onTap: () => setState(() => _selectedDayIndex = index),
                child: Container(
                  width: 80,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.white : Colors.transparent,
                    border: Border(
                      bottom: BorderSide(
                        color: isSelected
                            ? const Color(0xFF4A4A4A)
                            : Colors.transparent,
                        width: 3,
                      ),
                      right: const BorderSide(
                          color: Color(0xFFD1D1D1), width: 0.5),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _getDayName(day.date.weekday),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: isSelected
                              ? const Color(0xFF4A4A4A)
                              : Colors.grey,
                        ),
                      ),
                      Text(
                        "${day.date.day}",
                        style: TextStyle(
                          fontSize: 12,
                          color: isSelected
                              ? const Color(0xFF4A4A4A)
                              : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1, color: Color(0xFFD1D1D1)),
        Expanded(
          child: Container(
            color: Colors.white,
            child: Scrollbar(
              controller: _mainScrollController,
              thumbVisibility: true,
              trackVisibility: true,
              child: ListView(
                controller: _mainScrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  if (_globalWeeklyTasks.isNotEmpty) ...[
                    _buildSectionHeader("WEEKLY TASKS"),
                    ..._globalWeeklyTasks.map((task) {
                      final isDone = currentDayData.completedWeeklyTaskIds
                          .contains(task.id);
                      return _buildTaskTile(task,
                          forceIsDone: isDone, isWeeklyRender: true);
                    }),
                    const SizedBox(height: 20),
                  ],
                  _buildSectionHeader("DAILY TASKS"),
                  if (currentDayData.dailyTasks.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(left: 8.0, top: 8.0, bottom: 20),
                      child: Text("No tasks for today.",
                          style: TextStyle(
                              color: Colors.grey, fontStyle: FontStyle.italic)),
                    ),
                  ...currentDayData.dailyTasks
                      .map((task) => _buildTaskTile(task)),
                  const SizedBox(height: 30),
                  _buildSectionHeader("REMINDERS FOR THE DAY"),
                  if (currentDayData.reminders.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(left: 8.0, top: 8.0),
                      child: Text("No reminders set.",
                          style: TextStyle(
                              color: Colors.grey, fontStyle: FontStyle.italic)),
                    ),
                  ...currentDayData.reminders.map((reminder) =>
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                              minWidth:
                                  MediaQuery.of(context).size.width * 0.6),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Row(
                              children: [
                                const Icon(Icons.access_time,
                                    color: Colors.grey),
                                const SizedBox(width: 16),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(reminder.title,
                                        style: const TextStyle(fontSize: 16)),
                                    Text(reminder.time.format(context),
                                        style: const TextStyle(
                                            fontSize: 14, color: Colors.grey)),
                                  ],
                                ),
                                const SizedBox(width: 16),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    setState(() {
                                      flutterLocalNotificationsPlugin
                                          .cancel(reminder.notificationId);
                                      currentDayData.reminders.remove(reminder);
                                      _saveData();
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      )),
                ],
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 15, 20, 25),
            decoration: const BoxDecoration(
              color: Color(0xFFF2F2F2),
              border: Border(top: BorderSide(color: Color(0xFFD1D1D1))),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildActionButton("Daily Task", Icons.add,
                      () => _showAddDialog(isWeekly: false)),
                  const SizedBox(width: 10),
                  _buildActionButton("Weekly Task", Icons.repeat,
                      () => _showAddDialog(isWeekly: true)),
                  const SizedBox(width: 10),
                  _buildActionButton(
                      "Reminder", Icons.alarm_add, _showReminderDialog),
                  const SizedBox(width: 10),
                  IconButton(
                    tooltip: "Productivity",
                    icon: const Icon(Icons.bar_chart),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ProductivityScreen(
                            weekDays: _weekDays,
                            weeklyTasks: _globalWeeklyTasks,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 20),
                  IconButton(
                    tooltip: "Paste Task",
                    onPressed: _clipboardTask == null ? null : _pasteTask,
                    icon: Icon(Icons.paste,
                        color: _clipboardTask == null
                            ? Colors.grey
                            : const Color(0xFF4A4A4A)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );

    Widget rightPanel = Container(
      color: const Color(0xFFF9F9F9),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Productivity",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF4A4A4A),
            ),
          ),
          const Text(
            "This Week's Performance",
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 40),
          Expanded(
            child: LayoutBuilder(
              builder: (ctx, constraints) {
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: _weekDays.asMap().entries.map((entry) {
                    int idx = entry.key;
                    DayData day = entry.value;

                    int total =
                        _globalWeeklyTasks.length + day.dailyTasks.length;

                    int completedWeekly = _globalWeeklyTasks
                        .where((t) => day.completedWeeklyTaskIds.contains(t.id))
                        .length;
                    int completedDaily =
                        day.dailyTasks.where((t) => t.isCompleted).length;
                    int done = completedWeekly + completedDaily;

                    double percentage =
                        total == 0 ? 0 : (done / total).clamp(0.0, 1.0);

                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          height: 14,
                          child: Text(
                            "${(percentage * 100).toInt()}%",
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey),
                            textAlign: TextAlign.center,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            Container(
                              width: 12,
                              height: constraints.maxHeight * 0.7,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE0E0E0),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.easeOutCubic,
                              width: 12,
                              height:
                                  (constraints.maxHeight * 0.7) * percentage,
                              decoration: BoxDecoration(
                                color: percentage == 1.0
                                    ? Colors.blueAccent[700]
                                    : Colors.blue[400],
                                borderRadius: BorderRadius.circular(6),
                                gradient: percentage == 1.0
                                    ? const LinearGradient(
                                        begin: Alignment.bottomCenter,
                                        end: Alignment.topCenter,
                                        colors: [
                                          Color(0xFF42A5F5),
                                          Color(0xFF1565C0)
                                        ],
                                      )
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _getDayName(day.date.weekday)[0],
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: idx == _selectedDayIndex
                                ? const Color(0xFF4A4A4A)
                                : Colors.grey,
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          const Spacer(),
          const SizedBox(height: 20),
          _buildWeeklyPieChart(),
          const Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Opacity(
                opacity: 0.4,
                child: Text(
                  "Made by GG",
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.black,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          bool isMobile = constraints.maxWidth < 800;

          if (isMobile) {
            return leftPanel;
          } else {
            return leftPanel;
          }
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0, top: 4.0),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
          color: Color(0xFF9E9E9E),
        ),
      ),
    );
  }

  Widget _buildActionButton(String label, IconData icon, VoidCallback onTap) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF4A4A4A),
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: const BorderSide(color: Color(0xFFD1D1D1)),
      ),
    );
  }

  Widget _buildTaskTile(Task task,
      {bool? forceIsDone, bool isWeeklyRender = false}) {
    bool isChecked = forceIsDone ?? task.isCompleted;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
            bottom:
                BorderSide(color: const Color(0xFFD1D1D1).withOpacity(0.5))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: MediaQuery.of(context).size.width * 0.6,
          ),
          child: Row(
            children: [
              InkWell(
                onTap: () => _toggleTask(task, isForSelectedDay: true),
                child: Container(
                  width: 24,
                  height: 24,
                  margin: const EdgeInsets.only(left: 12),
                  decoration: BoxDecoration(
                    border: Border.all(
                        color: isChecked ? Colors.transparent : Colors.grey),
                    borderRadius: BorderRadius.circular(6),
                    gradient: isChecked
                        ? const LinearGradient(
                            colors: [Color(0xFF00E5FF), Color(0xFF2979FF)])
                        : null,
                  ),
                  child: isChecked
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                task.title,
                style: TextStyle(
                  decoration: isChecked ? TextDecoration.lineThrough : null,
                  color: isChecked ? Colors.grey : const Color(0xFF4A4A4A),
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 8),
              if (isWeeklyRender)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                      color: Colors.purple.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4)),
                  child: const Text("WEEKLY",
                      style: TextStyle(
                          fontSize: 8,
                          color: Colors.purple,
                          fontWeight: FontWeight.bold)),
                ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, color: Colors.grey),
                onSelected: (value) async {
                  if (value == 'copy') _copyTask(task);
                  if (value == 'delete') _deleteTask(task);
                  if (value == 'edit') {
                    TextEditingController editCtrl =
                        TextEditingController(text: task.title);
                    await showDialog(
                        context: context,
                        builder: (c) => AlertDialog(
                              title: const Text("Edit Task"),
                              content: TextField(controller: editCtrl),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(c),
                                    child: const Text("Save"))
                              ],
                            ));
                    if (editCtrl.text.isNotEmpty) {
                      if (task.isWeekly) {
                        _editWeeklyTask(task, editCtrl.text);
                      } else {
                        _editDailyTask(task, editCtrl.text);
                      }
                    }
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text("Edit")),
                  const PopupMenuItem(value: 'copy', child: Text("Copy")),
                  const PopupMenuItem(value: 'delete', child: Text("Delete")),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Map<String, double> _calculateWeeklyProductivity() {
    int totalWeeklyTasks = _globalWeeklyTasks.length;
    int totalDailyTasks = 0;
    int completedWeekly = 0;
    int completedDaily = 0;

    for (var day in _weekDays) {
      totalDailyTasks += day.dailyTasks.length;
      completedDaily += day.dailyTasks.where((t) => t.isCompleted).length;
      completedWeekly += day.completedWeeklyTaskIds.length;
    }

    int totalTasks = totalWeeklyTasks + totalDailyTasks;
    if (totalTasks == 0) {
      return {
        'weekly': 0,
        'daily': 0,
        'remaining': 1,
      };
    }

    return {
      'weekly': completedWeekly / totalTasks,
      'daily': completedDaily / totalTasks,
      'remaining': 1 - ((completedWeekly + completedDaily) / totalTasks),
    };
  }

  Widget _buildWeeklyPieChart() {
    final data = _calculateWeeklyProductivity();

    return SizedBox(
      height: 180,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(160, 160),
            painter: _PiePainter(
              weekly: data['weekly']!,
              daily: data['daily']!,
              remaining: data['remaining']!,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Weekly Total",
                  style: TextStyle(fontWeight: FontWeight.bold)),
              Text(
                "${(((data['weekly']! + data['daily']!) * 100).toInt())}%",
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class CalendarScreen extends StatefulWidget {
  final Map<String, dynamic> allDaysMap;
  const CalendarScreen({required this.allDaysMap, super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class ProductivityScreen extends StatelessWidget {
  final List<DayData> weekDays;
  final List<Task> weeklyTasks;

  const ProductivityScreen({
    super.key,
    required this.weekDays,
    required this.weeklyTasks,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Weekly Productivity"),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Daily Completion",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 260,
                child: buildWeeklyBarGraph(
                  weekDays: weekDays,
                  weeklyTasks: weeklyTasks,
                ),
              ),
              const SizedBox(height: 40),
              const Text(
                "Weekly Total",
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              Center(
                child: buildWeeklyPieChart(
                  weekDays: weekDays,
                  weeklyTasks: weeklyTasks,
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _currentMonth = DateTime.now();
  late Map<String, dynamic> _localDaysMap;

  @override
  void initState() {
    super.initState();
    _localDaysMap = Map<String, dynamic>.from(widget.allDaysMap);
  }

  Future<void> _refreshData() async {
    final prefs = await SharedPreferences.getInstance();
    final daysString = prefs.getString('admin_days_data');
    if (daysString != null) {
      if (mounted) {
        setState(() {
          _localDaysMap = jsonDecode(daysString);
        });
      }
    }
  }

  void _changeMonth(int offset) {
    setState(() {
      _currentMonth =
          DateTime(_currentMonth.year, _currentMonth.month + offset);
    });
  }

  void _changeYear(int year) {
    setState(() {
      _currentMonth = DateTime(year, _currentMonth.month);
    });
  }

  List<List<DateTime>> _getWeeksForMonth(DateTime month) {
    List<List<DateTime>> weeks = [];

    // Start from the first day of the month
    DateTime firstOfMonth = DateTime(month.year, month.month, 1);

    // Find the Monday before or on the 1st
    DateTime currentDay =
        firstOfMonth.subtract(Duration(days: firstOfMonth.weekday - 1));

    // We want to display 6 weeks to cover any month fully
    for (int w = 0; w < 6; w++) {
      List<DateTime> week = [];
      for (int d = 0; d < 7; d++) {
        week.add(currentDay);
        currentDay = currentDay.add(const Duration(days: 1));
      }
      weeks.add(week);

      // Stop if the week started in next month (and not the first iteration)
      if (week.first.month != month.month && week.first.isAfter(firstOfMonth)) {
        if (w > 0) break;
      }
    }
    return weeks;
  }

  bool _hasReminders(DateTime date) {
    String key = date.toIso8601String().split('T').first;
    if (_localDaysMap.containsKey(key)) {
      final data = _localDaysMap[key];
      if (data['reminders'] != null && (data['reminders'] as List).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final weeks = _getWeeksForMonth(_currentMonth);

    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F2),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => _changeMonth(-1),
                  ),
                  Text(
                    "${_getMonthName(_currentMonth.month)} ",
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  DropdownButton<int>(
                    value: _currentMonth.year,
                    items: List.generate(401, (index) => 1900 + index).map((y) {
                      return DropdownMenuItem(value: y, child: Text("$y"));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) _changeYear(val);
                    },
                    underline: Container(),
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => _changeMonth(1),
                  ),
                  const Spacer(),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Days Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
                  .map((d) => SizedBox(
                        width: 40,
                        child: Text(d,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.grey)),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 10),
            // Weeks
            Expanded(
              child: ListView.builder(
                itemCount: weeks.length,
                itemBuilder: (context, index) {
                  final week = weeks[index];
                  return InkWell(
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              HomeScreen(initialDate: week.first),
                        ),
                      );
                      // Refresh state to update dots
                      await _refreshData();
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(
                          vertical: 4, horizontal: 8),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFD1D1D1)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: week.map((date) {
                          bool isToday = date.day == DateTime.now().day &&
                              date.month == DateTime.now().month &&
                              date.year == DateTime.now().year;
                          bool isCurrentMonth =
                              date.month == _currentMonth.month;
                          bool hasReminder = _hasReminders(date);

                          return SizedBox(
                            width: 40,
                            child: Column(
                              children: [
                                Text(
                                  "${date.day}",
                                  style: TextStyle(
                                    color: isCurrentMonth
                                        ? Colors.black
                                        : Colors.grey[300],
                                    fontWeight: isToday
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                if (hasReminder)
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF1565C0), // Dark Blue
                                      shape: BoxShape.circle,
                                    ),
                                  )
                                else
                                  const SizedBox(height: 6),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getMonthName(int month) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return months[month - 1];
  }
}
