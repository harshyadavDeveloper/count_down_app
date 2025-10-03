import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'package:home_widget/home_widget.dart';

class CountdownPage extends StatefulWidget {
  const CountdownPage({super.key});

  @override
  State<CountdownPage> createState() => _CountdownPageState();
}

class _CountdownPageState extends State<CountdownPage> {
  DateTime? targetDate;
  Duration remaining = Duration.zero;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _loadSavedDate();
    _initializeWorkManager();
  }

  /// Initialize WorkManager for background tasks
  void _initializeWorkManager() {
    Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: false,
    );
  }

  /// Schedule daily widget update
  Future<void> _scheduleDailyWidgetUpdate() async {
    await Workmanager().registerPeriodicTask(
      "widgetUpdate",
      "updateHomeWidget",
      frequency: const Duration(hours: 24),
      constraints: Constraints(
        networkType: NetworkType.not_required,
      ),
    );
  }

  /// Load target date from shared preferences
  Future<void> _loadSavedDate() async {
    final prefs = await SharedPreferences.getInstance();
    final savedDateString = prefs.getString("targetDate");

    if (savedDateString != null) {
      final savedDate = DateTime.tryParse(savedDateString);
      if (savedDate != null && savedDate.isAfter(DateTime.now())) {
        setState(() {
          targetDate = savedDate;
        });
        startCountdown(savedDate);
      } else if (savedDate != null) {
        // Date has passed, clear it
        await prefs.remove("targetDate");
        await Workmanager().cancelByUniqueName("widgetUpdate");
      }
    }
  }

  /// Save target date to shared preferences
  Future<void> _saveDate(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("targetDate", date.toIso8601String());

    // Schedule daily widget updates
    await _scheduleDailyWidgetUpdate();

    // Update widget immediately
    await _updateHomeWidget();
  }

  /// Update home screen widget with countdown
  Future<void> _updateHomeWidget() async {
    if (targetDate == null) return;

    final now = DateTime.now();
    final difference = targetDate!.difference(now);
    final days = difference.inDays;
    final hours = difference.inHours % 24;
    final minutes = difference.inMinutes % 60;

    try {
      // Save data for widget
      await HomeWidget.saveWidgetData<int>('days', days);
      await HomeWidget.saveWidgetData<int>('hours', hours);
      await HomeWidget.saveWidgetData<int>('minutes', minutes);
      await HomeWidget.saveWidgetData<String>(
          'target_date', targetDate!.toLocal().toString().split('.')[0]);

      // Update widget
      await HomeWidget.updateWidget(
        name: 'CountdownWidgetProvider', // Android
        iOSName: 'CountdownWidget', // iOS
      );

      debugPrint("Widget updated: $days days, $hours hours, $minutes minutes");
    } catch (e) {
      debugPrint('Failed to update widget: $e');
    }
  }

  void startCountdown(DateTime date) {
    targetDate = date;
    _saveDate(date);
    timer?.cancel();

    // Immediately update the remaining time
    setState(() {
      remaining = targetDate!.difference(DateTime.now());
      if (remaining.isNegative) {
        remaining = Duration.zero;
      }
    });

    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        remaining = targetDate!.difference(DateTime.now());
        if (remaining.isNegative) {
          timer?.cancel();
          remaining = Duration.zero;
        }
      });
    });
  }

  Future<void> pickDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: DateTime(now.year + 10),
    );

    if (picked != null) {
      // Show dialog asking if user wants to pick time
      final shouldPickTime = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Set Time"),
          content: const Text(
              "Do you want to set a specific time for the countdown?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text("No (12:00 AM)"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text("Yes"),
            ),
          ],
        ),
      );

      DateTime finalDateTime;

      if (shouldPickTime == true) {
        // User wants to pick a time
        final pickedTime = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.now(),
        );

        if (pickedTime != null) {
          finalDateTime = DateTime(
            picked.year,
            picked.month,
            picked.day,
            pickedTime.hour,
            pickedTime.minute,
            0,
          );
        } else {
          finalDateTime = DateTime(
            picked.year,
            picked.month,
            picked.day,
            0,
            0,
            0,
          );
        }
      } else {
        finalDateTime = DateTime(
          picked.year,
          picked.month,
          picked.day,
          0,
          0,
          0,
        );
      }

      startCountdown(finalDateTime);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');

    final days = remaining.inDays;
    final hours = twoDigits(remaining.inHours % 24);
    final minutes = twoDigits(remaining.inMinutes % 60);
    final seconds = twoDigits(remaining.inSeconds % 60);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Countdown App"),
        centerTitle: true,
        backgroundColor: Colors.deepPurple,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => pickDate(context),
              icon: const Icon(Icons.calendar_today, color: Colors.white),
              label: Text(
                targetDate != null ? "Change Date" : "Pick a Date",
                style: const TextStyle(fontSize: 18, color: Colors.white),
              ),
            ),
            const SizedBox(height: 30),
            if (targetDate != null) ...[
              Text(
                "Target: ${targetDate!.toLocal().toString().split('.')[0]}",
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 20),

              // Countdown Card
              Card(
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                color: Colors.deepPurple.shade50,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 30, vertical: 40),
                  child: Text(
                    "$days Days\n$hours:$minutes:$seconds",
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: Colors.deepPurple,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Widget info
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.widgets, color: Colors.blue.shade700),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        "Add home screen widget to see countdown!",
                        style: TextStyle(
                          color: Colors.blue.shade700,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// Background task callback
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask(
    (task, inputData) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedDateString = prefs.getString("targetDate");

        if (savedDateString != null) {
          final savedDate = DateTime.tryParse(savedDateString);
          if (savedDate != null && savedDate.isAfter(DateTime.now())) {
            final now = DateTime.now();
            final difference = savedDate.difference(now);
            final days = difference.inDays;
            final hours = difference.inHours % 24;
            final minutes = difference.inMinutes % 60;

            // Update widget
            await HomeWidget.saveWidgetData<int>('days', days);
            await HomeWidget.saveWidgetData<int>('hours', hours);
            await HomeWidget.saveWidgetData<int>('minutes', minutes);
            await HomeWidget.saveWidgetData<String>(
                'target_date', savedDate.toLocal().toString().split('.')[0]);

            await HomeWidget.updateWidget(
              name: 'CountdownWidgetProvider',
              iOSName: 'CountdownWidget',
            );

            debugPrint("Background widget update: $days days remaining");
          }
        }
        return Future.value(true);
      } catch (e) {
        debugPrint("Background task error: $e");
        return Future.value(false);
      }
    },
  );
}
