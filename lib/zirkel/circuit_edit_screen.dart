import 'package:flutter/material.dart';

import 'circuit_plan.dart';
import 'circuit_store.dart';
import 'circuit_widgets.dart';
import 'exercises.dart';
import 'figure.dart';

/// Eine Zeile im Editor; das Objekt selbst dient als Schlüssel, damit
/// dieselbe Übung mehrmals vorkommen kann.
class _Row {
  _Row(this.exercise, this.amount);

  final Exercise exercise;
  int amount;
}

/// Stellt einen Plan zusammen: Übungen antippen, ordnen, Anzahl einstellen.
class CircuitEditScreen extends StatefulWidget {
  const CircuitEditScreen({
    super.key,
    required this.store,
    this.plan,
    this.copy = false,
  });

  final CircuitStore store;

  /// Der Plan zum Ändern, null für einen neuen.
  final CircuitPlan? plan;

  /// Als neuen Plan speichern.
  final bool copy;

  @override
  State<CircuitEditScreen> createState() => _CircuitEditScreenState();
}

class _CircuitEditScreenState extends State<CircuitEditScreen> {
  static const _defaultName = 'Mein Training';

  late final _name = TextEditingController(
      text: widget.plan == null
          ? ''
          : widget.copy
              ? 'Mein ${widget.plan!.name}'
              : widget.plan!.name);
  late final String _id = widget.plan == null || widget.copy
      ? CircuitPlan.newId()
      : widget.plan!.id;
  late final List<_Row> _rows = [
    for (final s in widget.plan?.steps ?? const <CircuitStep>[])
      _Row(s.exercise, s.amount),
  ];
  late int _rounds = widget.plan?.rounds ?? 1;
  late int _rest = widget.plan?.rest ?? 20;
  late final CircuitPlan _before = _plan;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // Jetzt festhalten, bevor etwas geändert wird.
    _before;
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _scroll.dispose();
    super.dispose();
  }

  CircuitPlan get _plan {
    final name = CircuitPlan.cleanName(_name.text);
    return CircuitPlan(
      id: _id,
      name: name.isEmpty ? _defaultName : name,
      steps: [for (final r in _rows) CircuitStep(r.exercise, r.amount)],
      rounds: _rounds,
      rest: _rest,
    );
  }

  void _add(Exercise e) {
    if (_rows.length >= CircuitPlan.maxSteps) return;
    setState(() => _rows.add(_Row(e, e.start)));
    // Die neue Übung steht unten.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _save() {
    widget.store.put(_plan);
    Navigator.of(context).pop();
  }

  Future<void> _leave() async {
    final navigator = Navigator.of(context);
    final ok = await circuitConfirm(
      context,
      title: 'Ohne Speichern zurück?',
      text: 'Deine Änderungen gehen verloren.',
      yes: 'Verwerfen',
      no: 'Weiter bearbeiten',
    );
    if (ok) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width > size.height;
    return PopScope(
      canPop: _plan.sameAs(_before),
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: CircuitFrame(
        title:
            widget.plan == null || widget.copy ? 'Neuer Plan' : 'Plan ändern',
        action: Builder(builder: (context) {
          final t = circuitUnit(context);
          return circuitButton(t * .85, 'Speichern', Icons.check_rounded,
              _rows.isEmpty ? null : _save,
              main: true);
        }),
        builder: (t) => Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          children: [
            Expanded(flex: 6, child: _list(t)),
            SizedBox.square(dimension: t * 2),
            Expanded(flex: wide ? 5 : 4, child: _catalog(t)),
          ],
        ),
      ),
    );
  }

  Widget _list(double t) => Container(
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(t * 2.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: ReorderableListView(
          scrollController: _scroll,
          padding: EdgeInsets.all(t * 1.5),
          buildDefaultDragHandles: false,
          header: _settings(t),
          footer: _rows.isEmpty
              ? Padding(
                  padding: EdgeInsets.all(t * 4),
                  child: Text(
                    'Tippe auf eine Übung, um sie hinzuzufügen.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: t * 3.6, color: Colors.white),
                  ),
                )
              : null,
          onReorderItem: (from, to) =>
              setState(() => _rows.insert(to, _rows.removeAt(from))),
          children: [
            for (final (i, r) in _rows.indexed) _rowCard(t, i, r),
          ],
        ),
      );

  Widget _settings(double t) {
    final label = TextStyle(fontSize: t * 3.2, color: Colors.white);
    return Padding(
      padding: EdgeInsets.only(bottom: t * 1.5),
      child: Column(
        children: [
          TextField(
            controller: _name,
            maxLength: CircuitPlan.maxNameLength,
            textCapitalization: TextCapitalization.sentences,
            style: TextStyle(fontSize: t * 3.8, color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Name des Plans',
              hintText: _defaultName,
              counterText: '',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          SizedBox(height: t),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: t * 3,
            children: [
              _stepper(
                t,
                name: 'Runden',
                value: _rounds == 1 ? '1 Runde' : '$_rounds Runden',
                less: _rounds > 1 ? () => _rounds-- : null,
                more: _rounds < CircuitPlan.maxRounds ? () => _rounds++ : null,
              ),
              _stepper(
                t,
                name: 'Pause',
                value: '$_rest s Pause',
                less: _rest > CircuitPlan.rests.first
                    ? () =>
                        _rest = CircuitPlan.rests.lastWhere((r) => r < _rest)
                    : null,
                more: _rest < CircuitPlan.rests.last
                    ? () =>
                        _rest = CircuitPlan.rests.firstWhere((r) => r > _rest)
                    : null,
              ),
            ],
          ),
          if (_rows.isNotEmpty) Text(_plan.summary, style: label),
        ],
      ),
    );
  }

  Widget _stepper(
    double t, {
    required String name,
    required String value,
    required VoidCallback? less,
    required VoidCallback? more,
    Color color = Colors.white,
    double width = 21,
  }) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '$name: weniger',
            iconSize: t * 5,
            color: color,
            onPressed: less == null ? null : () => setState(less),
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          SizedBox(
            width: t * width,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: t * 3.4,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: '$name: mehr',
            iconSize: t * 5,
            color: color,
            onPressed: more == null ? null : () => setState(more),
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      );

  Widget _rowCard(double t, int i, _Row r) {
    final e = r.exercise;
    final less = e.less(r.amount), more = e.more(r.amount);
    return Card(
      key: ObjectKey(r),
      color: circuitPaper,
      margin: EdgeInsets.only(bottom: t),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: i,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t, vertical: t * 2.5),
              child: Icon(Icons.drag_handle_rounded,
                  size: t * 5, color: Colors.blueGrey),
            ),
          ),
          SizedBox(
            width: t * 9,
            height: t * 9,
            child: ExerciseFigure(e, animate: false),
          ),
          SizedBox(width: t),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                e.label,
                style: TextStyle(
                  fontSize: t * 3.4,
                  fontWeight: FontWeight.w800,
                  color: circuitDark,
                ),
              ),
            ),
          ),
          _stepper(
            t,
            name: e.label,
            value: e.short(r.amount),
            less: less == null ? null : () => r.amount = less,
            more: more == null ? null : () => r.amount = more,
            color: circuitDark,
            width: 10,
          ),
          IconButton(
            tooltip: '${e.label} entfernen',
            iconSize: t * 4.5,
            color: Colors.blueGrey,
            onPressed: () => setState(() => _rows.remove(r)),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }

  Widget _catalog(double t) => LayoutBuilder(builder: (context, c) {
        final gap = t * 1.5;
        final columns = (c.maxWidth / (t * 22)).ceil();
        final size = (c.maxWidth - gap * (columns - 1)) / columns;
        return SingleChildScrollView(
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final e in Exercise.values)
                ExerciseTile(
                  e,
                  // Rundungsfehler sollen keine Spalte kosten.
                  size: size - .01,
                  onTap: () => _add(e),
                  onInfo: () => showExercise(context, e),
                ),
            ],
          ),
        );
      });
}
