import 'dart:async';
import 'package:flutter/material.dart';
import 'package:app_badge_plus/app_badge_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

void main() {
  runApp(const CountdownApp());
}

class CountdownApp extends StatelessWidget {
  const CountdownApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Countdown with Badge',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const CountdownHome(),
    );
  }
}

class CountdownHome extends StatefulWidget {
  const CountdownHome({super.key});
  @override
  State<CountdownHome> createState() => _CountdownHomeState();
}

class _CountdownHomeState extends State<CountdownHome> {
  DateTime? targetDateTime;
  Duration remaining = Duration.zero;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    _loadSavedTarget();
  }

  Future<void> _loadSavedTarget() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('targetDateTime');
    if (saved != null) {
      targetDateTime = DateTime.parse(saved);
      _startCountdown();
    }
  }

  void _startCountdown() {
    timer?.cancel();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        remaining = targetDateTime!.difference(DateTime.now());
        if (remaining.isNegative) {
          remaining = Duration.zero;
          timer?.cancel();
          AppBadgePlus.updateBadge(0); // clear badge
        }
      });
      _updateBadge();
    });
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: now,
      lastDate: DateTime(now.year + 5),
      initialDate: now,
    );
    if (date == null) return;

    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 0, minute: 0),
    );

    final dt = DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? 0,
      time?.minute ?? 0,
    );

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('targetDateTime', dt.toIso8601String());

    setState(() {
      targetDateTime = dt;
    });
    _startCountdown();
  }

  Future<void> _updateBadge() async {
    if (targetDateTime == null) return;
    final daysLeft = targetDateTime!.difference(DateTime.now()).inDays;
    if (daysLeft > 0) {
      if (await AppBadgePlus.isSupported()) {
        AppBadgePlus.updateBadge(daysLeft);
      }
    } else {
      AppBadgePlus.updateBadge(0);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    AppBadgePlus.updateBadge(0);
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final days = d.inDays;
    final hours = d.inHours % 24;
    final minutes = d.inMinutes % 60;
    final seconds = d.inSeconds % 60;
    return '$days Days  ${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Countdown with Badge'),
        backgroundColor: Colors.deepPurple,
      ),
      body: Center(
        child: targetDateTime == null
            ? ElevatedButton.icon(
                onPressed: _pickDateTime,
                icon: const Icon(Icons.calendar_today),
                label: const Text('Pick Date & Time'),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Target: ${DateFormat('dd MMM yyyy, hh:mm a').format(targetDateTime!)}',
                    style: const TextStyle(fontSize: 18),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    _formatDuration(remaining),
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.bold,
                      color: Colors.deepPurple,
                    ),
                  ),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    onPressed: _pickDateTime,
                    child: const Text('Change Target'),
                  ),
                ],
              ),
      ),
    );
  }
}
