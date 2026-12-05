import 'package:material_ui/material_ui.dart';

import '../services/native_student_forms_api.dart';

class MentorshipPage extends StatefulWidget {
  const MentorshipPage({super.key, required this.api, this.embedded = false});

  final bool embedded;

  final NativeStudentFormsApi api;

  @override
  State<MentorshipPage> createState() => _MentorshipPageState();
}

class _MentorshipPageState extends State<MentorshipPage> {
  static const _pakistanOffset = Duration(hours: 5);
  late Future<Map<String, dynamic>> _data;
  String _topic = '';
  DateTime? _preferred;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _data = widget.api.loadMentorship();
  }

  Future<void> _reload() async {
    final next = widget.api.loadMentorship();
    setState(() => _data = next);
    try {
      await next;
    } catch (_) {
      // FutureBuilder displays retry feedback.
    }
  }

  String _time(DateTime utc) {
    final wall = utc.toUtc().add(_pakistanOffset);
    final localizations = MaterialLocalizations.of(context);
    return '${localizations.formatMediumDate(wall)} · '
        '${localizations.formatTimeOfDay(TimeOfDay(hour: wall.hour, minute: wall.minute))} PKT';
  }

  Future<void> _pickTime() async {
    final wallNow = DateTime.now().toUtc().add(_pakistanOffset);
    final today = DateTime(wallNow.year, wallNow.month, wallNow.day);
    final date = await showDatePicker(
      context: context,
      initialDate: today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 180)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
      helpText: 'Preferred time (Pakistan time)',
    );
    if (time == null || !mounted) return;
    setState(() {
      _preferred = DateTime.utc(date.year, date.month, date.day, time.hour, time.minute)
          .subtract(_pakistanOffset);
    });
  }

  Future<void> _change(String action, String id) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await widget.api.changeMentorship(action, id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(action == 'book' ? 'Session booked.' : 'Session cancelled.'),
      ));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Could not update this session. Check availability and try again.'),
      ));
    } finally {
      if (mounted) {
        await _reload();
        if (mounted) setState(() => _saving = false);
      }
    }
  }

  List<Map<String, dynamic>> _rows(dynamic rows) =>
      rows is List ? rows.whereType<Map<String, dynamic>>().toList() : [];

  Widget _session(Map<String, dynamic> row, {required bool available}) {
    final start = DateTime.parse(row['starts_at'] as String);
    final status = row['status'] as String?;
    return Card(
      child: ListTile(
        title: Text('${row['topic']} · ${row['mentor']}'),
        subtitle: Text('${_time(start)}\n${row['venue']}'
            '${status == null ? '' : '\n${status[0].toUpperCase()}${status.substring(1)}'}'),
        isThreeLine: true,
        trailing: start.isAfter(DateTime.now()) && (available || status == 'confirmed')
            ? TextButton(
                onPressed: _saving ? null : () => _change(
                  available ? 'book' : 'cancel', row['id'] as String,
                ),
                child: Text(available ? 'Book' : 'Cancel'),
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = FutureBuilder<Map<String, dynamic>>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data;
          if (snapshot.hasError || data == null) {
            return Center(child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not load mentorship.'),
                TextButton(onPressed: _reload, child: const Text('Retry')),
              ],
            ));
          }
          final preferred = _preferred;
          final available = _rows(data['slots']);
          final catalog = data['topics'];
          final topics = catalog is List
              ? catalog.whereType<String>().toSet()
              : available.map((slot) => slot['topic']).whereType<String>().toSet();
          final selectedTopic = topics.contains(_topic) ? _topic : '';
          final matches = available.where((slot) {
            final start = DateTime.parse(slot['starts_at'] as String);
            return (selectedTopic.isEmpty || slot['topic'] == selectedTopic) &&
                (preferred == null || !start.isBefore(preferred));
          }).toList();
          final exact = matches.where((slot) =>
              DateTime.parse(slot['starts_at'] as String) == preferred).toList();
          final slots = preferred == null ? matches : exact.isNotEmpty ? exact : matches.take(3);
          final sessions = _rows(data['sessions']);
          final heading = Theme.of(context).textTheme.titleLarge;
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(16, 16, 16, widget.embedded ? 108 : 16),
              children: [
                if (widget.embedded) Text('Mentorship', style: heading),
                const Text('Book a 30-minute session with an SMIU student mentor.'),
                const SizedBox(height: 12),
                DropdownButton<String>(
                  value: selectedTopic,
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All topics')),
                    for (final topic in topics)
                      DropdownMenuItem(value: topic, child: Text(topic)),
                  ],
                  onChanged: (topic) => setState(() => _topic = topic ?? ''),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _pickTime,
                      child: Text(preferred == null ? 'Preferred time (PKT)' : _time(preferred)),
                    ),
                    if (preferred != null)
                      TextButton(onPressed: () => setState(() => _preferred = null),
                        child: const Text('Clear time')),
                  ],
                ),
                const SizedBox(height: 16),
                Text('Available sessions', style: heading),
                if (preferred != null && exact.isEmpty && slots.isNotEmpty)
                  const Text('No match at your preferred time. These slots are available later.'),
                if (slots.isEmpty) const Text('No matching sessions available.'),
                for (final slot in slots) _session(slot, available: true),
                const SizedBox(height: 16),
                Text('My sessions', style: heading),
                if (sessions.isEmpty) const Text('No sessions yet.'),
                for (final session in sessions) _session(session, available: false),
              ],
            ),
          );
        },
    );
    return widget.embedded ? content : Scaffold(
      appBar: AppBar(title: const Text('Mentorship')),
      body: content,
    );
  }
}
