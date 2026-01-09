import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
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

  Reminder({
    required this.id,
    required this.title,
    required this.time,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'hour': time.hour,
        'minute': time.minute,
      };

  factory Reminder.fromJson(Map<String, dynamic> json) {
    return Reminder(
      id: json['id'],
      title: json['title'],
      time: TimeOfDay(hour: json['hour'], minute: json['minute']),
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
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _showProductivity = true;
  bool _isHeaderExpanded = true;
  String _randomEmoji = '';
  double _productivityWidth = 400.0;

  late List<DayData> _weekDays;
  final List<Task> _globalWeeklyTasks = [];

  int _selectedDayIndex = 0;

  Task? _clipboardTask;
  DayData? _clipboardDay;

  @override
  void initState() {
    super.initState();
    _initializeWeek();
    _loadData();

    final emojis = ['😀', '🎯', '🚀', '🌟', '🔥', '💡', '📅', '✅'];
    _randomEmoji = emojis[Random().nextInt(emojis.length)];
  }

  void _initializeWeek() {
    DateTime now = DateTime.now();
    DateTime monday = now.subtract(Duration(days: now.weekday - 1));

    _weekDays = List.generate(7, (index) {
      return DayData(
        date: monday.add(Duration(days: index)),
      );
    });

    _selectedDayIndex = now.weekday - 1;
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

    await prefs.setString(
      'last_opened_date',
      DateTime.now().toIso8601String(),
    );

    final weeklyJson =
        jsonEncode(_globalWeeklyTasks.map((t) => t.toJson()).toList());
    await prefs.setString('admin_weekly_tasks', weeklyJson);

    Map<String, dynamic> daysMap = {};
    for (var day in _weekDays) {
      daysMap[day.dateKey] = day.toJson();
    }
    await prefs.setString('admin_days_data', jsonEncode(daysMap));
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();

    final lastOpenedString = prefs.getString('last_opened_date');
    final now = DateTime.now();

    bool isNewWeek = false;
    if (lastOpenedString != null) {
      final lastOpened = DateTime.parse(lastOpenedString);
      isNewWeek = _isNewWeek(lastOpened, now);
    }

    setState(() {
      final weeklyString = prefs.getString('admin_weekly_tasks');
      if (weeklyString != null) {
        final List<dynamic> decoded = jsonDecode(weeklyString);
        _globalWeeklyTasks.clear();
        _globalWeeklyTasks.addAll(decoded.map((e) => Task.fromJson(e)));
      }

      if (!isNewWeek) {
        final daysString = prefs.getString('admin_days_data');
        if (daysString != null) {
          final Map<String, dynamic> decodedDays = jsonDecode(daysString);

          for (var day in _weekDays) {
            if (decodedDays.containsKey(day.dateKey)) {
              day.loadFromJson(decodedDays[day.dateKey]);
            }
          }
        }
      }
    });
  }

  void _copyDay() {
    final sourceDay = _weekDays[_selectedDayIndex];

    final copiedDaily = sourceDay.dailyTasks.map((t) => t.copyWith()).toList();
    final copiedReminders = sourceDay.reminders
        .map((r) =>
            Reminder(id: UniqueKey().toString(), title: r.title, time: r.time))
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
        targetDay.dailyTasks.add(t.copyWith(id: UniqueKey().toString()));
      }

      for (var r in _clipboardDay!.reminders) {
        targetDay.reminders.add(
            Reminder(id: UniqueKey().toString(), title: r.title, time: r.time));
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
            Task(id: UniqueKey().toString(), title: title, isWeekly: false),
          );
      _saveData();
    });
  }

  void _addWeeklyTask(String title) {
    if (title.trim().isEmpty) return;
    setState(() {
      _globalWeeklyTasks.add(
        Task(id: UniqueKey().toString(), title: title, isWeekly: true),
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

  void _addReminder(String title, TimeOfDay time) {
    if (title.trim().isEmpty) return;
    setState(() {
      _weekDays[_selectedDayIndex].reminders.add(
            Reminder(id: UniqueKey().toString(), title: title, time: time),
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
            id: UniqueKey().toString(), isWeekly: true, isCompleted: false));
      } else {
        _weekDays[_selectedDayIndex].dailyTasks.add(
              Task(
                id: UniqueKey().toString(),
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
          onTap: () {},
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
                label: const Text("Paste Day", style: TextStyle(fontSize: 12)),
                onPressed: _clipboardDay != null ? _pasteDay : null,
              ),
              const SizedBox(width: 8),
              Text(_randomEmoji, style: const TextStyle(fontSize: 18)),
            ],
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
              thumbVisibility: true,
              trackVisibility: true,
              child: ListView(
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
                  ...currentDayData.reminders
                      .map((reminder) => SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                  minWidth:
                                      MediaQuery.of(context).size.width * 0.6),
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.access_time,
                                    color: Colors.grey),
                                title: Text(reminder.title),
                                subtitle: Text(reminder.time.format(context)),
                                trailing: IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    setState(() {
                                      currentDayData.reminders.remove(reminder);
                                      _saveData();
                                    });
                                  },
                                ),
                              ),
                            ),
                          )),
                ],
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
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
                  onPressed: () {
                    setState(() {
                      _showProductivity = !_showProductivity;
                    });
                  },
                  icon: Icon(
                      _showProductivity
                          ? Icons.bar_chart
                          : Icons.bar_chart_outlined,
                      color: _showProductivity ? Colors.blue : Colors.grey),
                  tooltip: "Toggle Productivity Chart",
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

                    int completedWeekly = day.completedWeeklyTaskIds.length;
                    int completedDaily =
                        day.dailyTasks.where((t) => t.isCompleted).length;
                    int done = completedWeekly + completedDaily;

                    double percentage = total == 0 ? 0 : done / total;

                    return Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          "${(percentage * 100).toInt()}%",
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: const [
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
            return Column(
              children: [
                Expanded(flex: 2, child: leftPanel),
                if (_showProductivity) Expanded(flex: 1, child: rightPanel),
              ],
            );
          } else {
            return Row(
              children: [
                Expanded(child: leftPanel),
                if (_showProductivity)
                  MouseRegion(
                    cursor: SystemMouseCursors.resizeColumn,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onPanUpdate: (details) {
                        setState(() {
                          _productivityWidth -= details.delta.dx;
                          _productivityWidth = _productivityWidth.clamp(
                              200.0, constraints.maxWidth * 0.6);
                        });
                      },
                      child: Container(
                        width: 8,
                        color: Colors.grey[200],
                        child: const Center(
                          child: Icon(Icons.drag_indicator,
                              size: 12, color: Colors.grey),
                        ),
                      ),
                    ),
                  ),
                if (_showProductivity)
                  SizedBox(
                    width: _productivityWidth,
                    child: rightPanel,
                  ),
              ],
            );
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
}
