import 'package:flutter/material.dart';

import '../diktat/dictation_store.dart' show dictationDate;
import 'circuit_store.dart';
import 'circuit_widgets.dart';
import 'exercises.dart';

/// Dauer in ganzen Minuten, z. B. „8 Minuten“.
String circuitMinutes(int seconds) {
  final m = (seconds / 60).round();
  return m < 1
      ? 'weniger als 1 Minute'
      : m == 1
          ? '1 Minute'
          : '$m Minuten';
}

/// Der Montag der Woche, in der [d] liegt.
DateTime mondayOf(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));

/// Wochenkalender, Sterne je Übung und alle Trainings.
class CircuitLogScreen extends StatefulWidget {
  const CircuitLogScreen({super.key, required this.store, this.now});

  final CircuitStore store;

  /// Für Tests: der heutige Tag.
  final DateTime? now;

  @override
  State<CircuitLogScreen> createState() => _CircuitLogScreenState();
}

class _CircuitLogScreenState extends State<CircuitLogScreen> {
  static const _days = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  late final DateTime _today = widget.now ?? DateTime.now();

  /// Um so viele Wochen wurde zurückgeblättert.
  int _back = 0;

  @override
  Widget build(BuildContext context) => CircuitFrame(
        title: 'Protokoll',
        builder: (t) {
          final log = widget.store.log;
          return ListView.builder(
            itemCount: log.length + 2,
            itemBuilder: (context, i) => Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: t * 120),
                child: switch (i) {
                  0 => _week(t),
                  1 => _exercises(t),
                  _ => _entry(t, log[i - 2]),
                },
              ),
            ),
          );
        },
      );

  Widget _box(double t, Widget child) => Container(
        width: double.infinity,
        margin: EdgeInsets.only(bottom: t * 2),
        padding: EdgeInsets.all(t * 2.5),
        decoration: BoxDecoration(
          color: circuitPaper,
          borderRadius: BorderRadius.circular(t * 2.5),
        ),
        child: child,
      );

  TextStyle _style(double t, double size, {bool bold = false}) => TextStyle(
        fontSize: t * size,
        height: 1.3,
        fontWeight: bold ? FontWeight.w800 : null,
        color: circuitDark,
      );

  Widget _week(double t) {
    final monday = mondayOf(_today);
    final start = DateTime(monday.year, monday.month, monday.day - 7 * _back);
    DateTime day(int i) => DateTime(start.year, start.month, start.day + i);
    final days = [for (var i = 0; i < 8; i++) day(i)];
    final entries = [
      for (final e in widget.store.log)
        if (!e.start.isBefore(days[0]) && e.start.isBefore(days[7])) e,
    ];
    final count = entries.length;
    final seconds = entries.fold(0, (s, e) => s + e.seconds);
    String short(DateTime d) => '${d.day}.${d.month}.';
    return _box(
      t,
      Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Woche davor',
                iconSize: t * 5,
                color: circuitDark,
                onPressed: () => setState(() => _back++),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  switch (_back) {
                    0 => 'Diese Woche',
                    1 => 'Letzte Woche',
                    _ => '${short(days[0])} bis ${short(days[6])}',
                  },
                  textAlign: TextAlign.center,
                  style: _style(t, 4.2, bold: true),
                ),
              ),
              IconButton(
                tooltip: 'Woche danach',
                iconSize: t * 5,
                color: circuitDark,
                onPressed: _back == 0 ? null : () => setState(() => _back--),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          SizedBox(height: t),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Column(
                    children: [
                      Text(_days[i], style: _style(t, 3)),
                      _dot(
                        t,
                        days[i],
                        entries.any((e) =>
                            !e.start.isBefore(days[i]) &&
                            e.start.isBefore(days[i + 1])),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          SizedBox(height: t * 1.5),
          Text(
            count == 0
                ? 'Kein Training'
                : '${count == 1 ? '1 Training' : '$count Trainings'} · '
                    '${circuitMinutes(seconds)}',
            style: _style(t, 3.6),
          ),
        ],
      ),
    );
  }

  Widget _dot(double t, DateTime day, bool trained) {
    final today = DateUtils.isSameDay(day, _today);
    return Semantics(
      label: trained ? 'trainiert' : null,
      child: Container(
        width: t * 8,
        height: t * 8,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: trained ? const Color(0xFF43A047) : circuitTile,
          border: today
              ? Border.all(color: const Color(0xFFF9A825), width: t * .6)
              : null,
        ),
        child: trained
            ? Icon(Icons.check_rounded, size: t * 5.5, color: Colors.white)
            : Text('${day.day}', style: _style(t, 3)),
      ),
    );
  }

  Widget _exercises(double t) => _box(
        t,
        Column(
          children: [
            Text('Meine Übungen', style: _style(t, 4.2, bold: true)),
            Text(
              'Sterne gibt es fürs Mitmachen: nach 1, 5 und 15 Trainings '
              'mit der Übung.',
              textAlign: TextAlign.center,
              style: _style(t, 3),
            ),
            SizedBox(height: t * 1.5),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: t * 1.5,
              runSpacing: t * 1.5,
              children: [
                for (final e in Exercise.values)
                  ExerciseTile(
                    e,
                    size: t * 20,
                    stars: widget.store.starsFor(e),
                    note: switch (widget.store.best(e)) {
                      0 => 'noch nie',
                      final n => 'Rekord: ${e.short(n)}',
                    },
                    onTap: () => showExercise(context, e),
                  ),
              ],
            ),
          ],
        ),
      );

  Widget _entry(double t, CircuitEntry e) {
    final time = '${e.start.hour}:${'${e.start.minute}'.padLeft(2, '0')} Uhr';
    return _box(
      t,
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(e.plan, style: _style(t, 4, bold: true)),
          Text(
            '${dictationDate(e.start, now: _today)} · $time · '
            '${circuitMinutes(e.seconds)}'
            '${e.complete ? '' : ' · früher beendet'}',
            style: _style(t, 3.1),
          ),
          SizedBox(height: t * .5),
          Text(
            [
              for (final MapEntry(key: x, value: n) in e.totals.entries)
                '${x.label} ${x.short(n)}',
            ].join(', '),
            style: _style(t, 3.1).copyWith(color: Colors.blueGrey.shade700),
          ),
        ],
      ),
    );
  }
}
