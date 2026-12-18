import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/sound_service.dart';
import '../nachspuren/trace_screen.dart';
import '../screens/main_menu_screen.dart';
import '../widgets/audio_toggles.dart';
import 'pattern_pad.dart';
import 'player_data.dart';
import 'profile_store.dart';

const profileBackground = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [Color(0xFF0A0E2A), Color(0xFF4A2F6E)],
);

const _hintColor = Color(0xFFFFE082);
const _errorColor = Color(0xFFFF8A80);

/// Hintergrundfarbe für ein Profilbild.
Color avatarColor(String avatar) {
  final i = max(0, profileAvatars.indexOf(avatar));
  return HSVColor.fromAHSV(1, (i * 360 / profileAvatars.length), 0.45, 0.75)
      .toColor();
}

/// Rundes Profilbild.
class AvatarCircle extends StatelessWidget {
  const AvatarCircle({super.key, required this.avatar, required this.size});

  final String avatar;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: avatarColor(avatar),
        boxShadow: const [BoxShadow(blurRadius: 10, color: Colors.black38)],
      ),
      child: Text(avatar, style: TextStyle(fontSize: size * 0.58)),
    );
  }
}

/// Gemeinsamer Rahmen: Hintergrund, Zurück-Knopf und Maß [unit].
Widget _frame(
  BuildContext context, {
  required Widget Function(double unit) builder,
  bool back = true,
  List<Widget> Function(double unit)? actions,
}) {
  return Scaffold(
    body: Container(
      decoration: const BoxDecoration(gradient: profileBackground),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final unit = min(c.maxWidth, c.maxHeight) / 100;
            return Stack(
              children: [
                Positioned.fill(child: builder(unit)),
                if (back)
                  Positioned(
                    top: unit * 1.2,
                    left: unit * 1.2,
                    child: IconButton(
                      tooltip: 'Zurück',
                      iconSize: unit * 6,
                      color: Colors.white70,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  ),
                if (actions != null)
                  Positioned(
                    top: unit * 1.2,
                    right: unit * 1.2,
                    child: Row(children: actions(unit)),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

// ===================================================================
// Muster zeichnen
// ===================================================================

/// Muster abfragen ([PatternScreen.check], liefert `true`) oder neu
/// festlegen ([PatternScreen.create], liefert das Muster).
class PatternScreen extends StatefulWidget {
  const PatternScreen.check({
    super.key,
    required this.title,
    required bool Function(List<int>) this.check,
    this.avatar,
    this.icon,
  });

  const PatternScreen.create({
    super.key,
    required this.title,
    this.avatar,
    this.icon,
  }) : check = null;

  final String title;
  final String? avatar;
  final IconData? icon;
  final bool Function(List<int>)? check;

  @override
  State<PatternScreen> createState() => _PatternScreenState();
}

class _PatternScreenState extends State<PatternScreen> {
  late String _message = widget.check != null
      ? 'Zeichne dein Muster.'
      : 'Denk dir ein Muster aus und verbinde mindestens '
          '$minPatternLength Punkte.';
  bool _error = false;

  /// Beim Festlegen: das erste Muster, das bestätigt werden muss.
  List<int>? _first;
  bool _done = false;

  void _say(String message, {bool error = false}) => setState(() {
        _message = message;
        _error = error;
      });

  void _finish(Object result) {
    _done = true;
    Timer(const Duration(milliseconds: 450), () {
      if (mounted) Navigator.of(context).pop(result);
    });
  }

  PatternResult _onDone(List<int> pattern) {
    if (_done) return PatternResult.neutral;
    final check = widget.check;
    if (check != null) {
      if (check(pattern)) {
        _say('Richtig!');
        _finish(true);
        return PatternResult.ok;
      }
      _say('Das war nicht das richtige Muster. Versuch es nochmal.',
          error: true);
      return PatternResult.wrong;
    }
    final first = _first;
    if (first == null) {
      if (pattern.length < minPatternLength) {
        _say(
          'Das sind zu wenige Punkte – verbinde mindestens '
          '$minPatternLength.',
          error: true,
        );
        return PatternResult.wrong;
      }
      _first = pattern;
      _say('Zeichne das Muster zur Sicherheit noch einmal.');
      return PatternResult.neutral;
    }
    if (samePattern(first, pattern)) {
      _say('Muster gespeichert!');
      _finish(first);
      return PatternResult.ok;
    }
    _first = null;
    _say(
      'Das war ein anderes Muster. Fang nochmal von vorn an.',
      error: true,
    );
    return PatternResult.wrong;
  }

  @override
  Widget build(BuildContext context) {
    return _frame(
      context,
      builder: (unit) => Padding(
        padding: EdgeInsets.all(unit * 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.avatar != null)
                    AvatarCircle(avatar: widget.avatar!, size: unit * 24)
                  else if (widget.icon != null)
                    Icon(widget.icon, size: unit * 20, color: _hintColor),
                  SizedBox(height: unit * 4),
                  Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: unit * 6.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: unit * 3),
                  SizedBox(
                    height: unit * 12,
                    child: Text(
                      _message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: unit * 3.8,
                        fontWeight: FontWeight.bold,
                        color: _error ? _errorColor : _hintColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: unit * 4),
            Container(
              width: unit * 80,
              height: unit * 80,
              padding: EdgeInsets.all(unit * 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(unit * 6),
                border: Border.all(color: Colors.white24, width: unit * 0.4),
              ),
              child: PatternPad(onDone: _onDone),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fragt das Eltern-Muster ab.
Future<bool> askParentPattern(BuildContext context, ProfileStore profiles) {
  return Navigator.of(context)
      .push<bool>(MaterialPageRoute(
        builder: (_) => PatternScreen.check(
          title: 'Eltern-Muster',
          icon: Icons.shield_rounded,
          check: profiles.checkParent,
        ),
      ))
      .then((ok) => ok ?? false);
}

/// Neues Profil anlegen: Name und Tier wählen, dann das Muster festlegen.
Future<void> createProfile(BuildContext context, ProfileStore profiles) async {
  final navigator = Navigator.of(context);
  final draft = await navigator.push<(String, String)>(
    MaterialPageRoute(builder: (_) => ProfileEditScreen(profiles: profiles)),
  );
  if (draft == null) return;
  final (name, avatar) = draft;
  final pattern = await navigator.push<List<int>>(MaterialPageRoute(
    builder: (_) =>
        PatternScreen.create(title: 'Muster für $name', avatar: avatar),
  ));
  if (pattern == null) return;
  profiles.addProfile(name: name, avatar: avatar, pattern: pattern);
}

// ===================================================================
// Profilauswahl
// ===================================================================

/// Startbildschirm: Wer spielt?
class ProfileSelectScreen extends StatelessWidget {
  const ProfileSelectScreen({
    super.key,
    required this.profiles,
    required this.sound,
  });

  final ProfileStore profiles;
  final SoundService sound;

  Future<void> _open(BuildContext context, Profile profile) async {
    final navigator = Navigator.of(context);
    final ok = await navigator.push<bool>(MaterialPageRoute(
      builder: (_) => PatternScreen.check(
        title: 'Hallo ${profile.name}!',
        avatar: profile.avatar,
        check: (p) => samePattern(p, profile.pattern),
      ),
    ));
    if (ok != true) return;
    final player = await PlayerData.load(profile);
    await navigator.push(MaterialPageRoute<void>(
      builder: (_) => MainMenuScreen(
        player: player,
        sound: sound,
        profile: profile,
        profiles: profiles,
      ),
    ));
  }

  Future<void> _setUp(BuildContext context) async {
    final pattern = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(
        builder: (_) => const PatternScreen.create(
          title: 'Eltern-Muster festlegen',
          icon: Icons.shield_rounded,
        ),
      ),
    );
    if (pattern == null || !context.mounted) return;
    profiles.setParentPattern(pattern);
    await createProfile(context, profiles);
  }

  Future<void> _add(BuildContext context) async {
    if (!await askParentPattern(context, profiles)) return;
    if (context.mounted) await createProfile(context, profiles);
  }

  Future<void> _parents(BuildContext context) async {
    if (!await askParentPattern(context, profiles)) return;
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ParentScreen(profiles: profiles),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: profiles,
      builder: (context, _) => _frame(
        context,
        back: false,
        actions: (unit) => [
          if (profiles.hasParentPattern)
            TextButton.icon(
              onPressed: () => _parents(context),
              icon: Icon(Icons.shield_rounded, size: unit * 4.5),
              label: Text('Eltern', style: TextStyle(fontSize: unit * 3.2)),
              style: TextButton.styleFrom(foregroundColor: Colors.white70),
            ),
          SizedBox(width: unit * 2),
          AudioToggles(sound: sound, size: unit * 6),
        ],
        builder: (unit) => Padding(
          padding: EdgeInsets.all(unit * 3),
          child: Column(
            children: [
              Text(
                'Lernspiele',
                style: TextStyle(
                  fontSize: unit * 9,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                !profiles.hasParentPattern
                    ? 'Willkommen!'
                    : profiles.profiles.isEmpty
                        ? 'Lege das erste Profil an!'
                        : 'Wer spielt?',
                style: TextStyle(fontSize: unit * 3.5, color: Colors.white70),
              ),
              Expanded(
                child: Center(
                  child: profiles.hasParentPattern
                      ? _buildProfiles(context, unit)
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _buildWelcome(context, unit),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcome(BuildContext context, double unit) {
    return Container(
      width: unit * 100,
      padding: EdgeInsets.all(unit * 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(unit * 5),
        border: Border.all(color: Colors.white24, width: unit * 0.4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.shield_rounded, size: unit * 14, color: _hintColor),
          SizedBox(height: unit * 3),
          Text(
            'Jedes Kind bekommt ein eigenes Profil mit einem geheimen Muster. '
            'Zuerst legt ein Erwachsener ein Eltern-Muster fest. Damit kann '
            'man Profile anlegen, löschen und vergessene Muster neu setzen.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: unit * 3.6, color: Colors.white),
          ),
          SizedBox(height: unit * 4),
          FilledButton.icon(
            onPressed: () => _setUp(context),
            icon: Icon(Icons.gesture_rounded, size: unit * 5),
            label: Text(
              'Eltern-Muster festlegen',
              style:
                  TextStyle(fontSize: unit * 3.6, fontWeight: FontWeight.bold),
            ),
            style: FilledButton.styleFrom(
              padding: EdgeInsets.symmetric(
                horizontal: unit * 4,
                vertical: unit * 2.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfiles(BuildContext context, double unit) {
    final list = profiles.profiles;
    final count = list.length + 1;
    // Karten so groß wie möglich, höchstens 6 pro Reihe.
    final perRow = min(count, 6);
    final rows = (count / perRow).ceil();
    final size = min(unit * 36, min(160 / perRow, 70 / rows) * unit);
    return SingleChildScrollView(
      child: Wrap(
        spacing: unit * 4,
        runSpacing: unit * 4,
        alignment: WrapAlignment.center,
        children: [
          for (final p in list)
            _ProfileCard(
              size: size,
              label: p.name,
              onTap: () => _open(context, p),
              child: AvatarCircle(avatar: p.avatar, size: size * 0.62),
            ),
          _ProfileCard(
            size: size,
            label: 'Neues Profil',
            faded: true,
            onTap: () => _add(context),
            child: Icon(
              Icons.add_circle_outline_rounded,
              size: size * 0.5,
              color: Colors.white54,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.size,
    required this.label,
    required this.onTap,
    required this.child,
    this.faded = false,
  });

  final double size;
  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.12);
    return Material(
      color: Colors.white.withValues(alpha: faded ? 0.05 : 0.12),
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size * 1.05,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              child,
              SizedBox(height: size * 0.06),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: size * 0.06),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: size * 0.12,
                      fontWeight: FontWeight.w800,
                      color: faded ? Colors.white54 : Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===================================================================
// Profil anlegen
// ===================================================================

/// Name und Tier für ein neues Profil wählen. Liefert `(name, avatar)`.
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.profiles});

  final ProfileStore profiles;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _name = TextEditingController();
  late String _avatar = profileAvatars.firstWhere(
    (a) => !widget.profiles.profiles.any((p) => p.avatar == a),
    orElse: () => profileAvatars.first,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _trimmed => _name.text.trim();

  bool get _taken => widget.profiles.profiles
      .any((p) => p.name.toLowerCase() == _trimmed.toLowerCase());

  bool get _valid => _trimmed.isNotEmpty && !_taken;

  @override
  Widget build(BuildContext context) {
    return _frame(
      context,
      builder: (unit) => Padding(
        padding: EdgeInsets.fromLTRB(unit * 10, unit * 3, unit * 10, unit * 3),
        child: Row(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Text(
                        'Neues Profil',
                        style: TextStyle(
                          fontSize: unit * 7,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: unit * 3),
                      AvatarCircle(avatar: _avatar, size: unit * 22),
                      SizedBox(height: unit * 3),
                      TextField(
                        controller: _name,
                        textAlign: TextAlign.center,
                        textCapitalization: TextCapitalization.words,
                        maxLength: traceNameMaxLength,
                        style: TextStyle(
                          fontSize: unit * 6,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Name',
                          counterText: '',
                          errorText:
                              _taken ? 'Diesen Namen gibt es schon.' : null,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(traceNameAllowed),
                        ],
                        onChanged: (_) => setState(() {}),
                      ),
                      SizedBox(height: unit * 4),
                      FilledButton.icon(
                        onPressed: _valid
                            ? () =>
                                Navigator.of(context).pop((_trimmed, _avatar))
                            : null,
                        icon: Icon(Icons.arrow_forward_rounded, size: unit * 5),
                        label: Text(
                          'Weiter zum Muster',
                          style: TextStyle(
                            fontSize: unit * 3.6,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.symmetric(
                            horizontal: unit * 4,
                            vertical: unit * 2.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: unit * 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Wähle dein Tier',
                    style: TextStyle(
                      fontSize: unit * 4,
                      fontWeight: FontWeight.bold,
                      color: _hintColor,
                    ),
                  ),
                  SizedBox(height: unit * 2),
                  AvatarGrid(
                    unit: unit,
                    selected: _avatar,
                    onSelect: (a) => setState(() => _avatar = a),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Alle Tiere zum Auswählen, das gewählte mit weißem Ring.
class AvatarGrid extends StatelessWidget {
  const AvatarGrid({
    super.key,
    required this.unit,
    required this.selected,
    required this.onSelect,
  });

  final double unit;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: unit * (4 * 15.6 + 3 * 3),
      child: Wrap(
        spacing: unit * 3,
        runSpacing: unit * 3,
        children: [
          for (final a in profileAvatars)
            GestureDetector(
              onTap: () => onSelect(a),
              child: Container(
                padding: EdgeInsets.all(unit * 0.8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: a == selected ? Colors.white : Colors.transparent,
                    width: unit * 0.8,
                  ),
                ),
                child: AvatarCircle(avatar: a, size: unit * 12.4),
              ),
            ),
        ],
      ),
    );
  }
}

/// Ein anderes Tier für ein bestehendes Profil wählen. Liefert das Tier
/// oder null (zurück ohne Änderung).
class AvatarPickScreen extends StatefulWidget {
  const AvatarPickScreen({super.key, required this.profile});

  final Profile profile;

  @override
  State<AvatarPickScreen> createState() => _AvatarPickScreenState();
}

class _AvatarPickScreenState extends State<AvatarPickScreen> {
  late String _avatar = widget.profile.avatar;

  @override
  Widget build(BuildContext context) {
    return _frame(
      context,
      builder: (unit) => Padding(
        padding: EdgeInsets.fromLTRB(unit * 10, unit * 3, unit * 10, unit * 3),
        child: Row(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Text(
                        widget.profile.name,
                        style: TextStyle(
                          fontSize: unit * 7,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: unit * 3),
                      AvatarCircle(avatar: _avatar, size: unit * 22),
                      SizedBox(height: unit * 5),
                      FilledButton.icon(
                        onPressed: () => Navigator.of(context).pop(_avatar),
                        icon: Icon(Icons.check_rounded, size: unit * 5),
                        label: Text(
                          'Fertig',
                          style: TextStyle(
                            fontSize: unit * 3.6,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.symmetric(
                            horizontal: unit * 5,
                            vertical: unit * 2.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: unit * 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Wähle dein Tier',
                    style: TextStyle(
                      fontSize: unit * 4,
                      fontWeight: FontWeight.bold,
                      color: _hintColor,
                    ),
                  ),
                  SizedBox(height: unit * 2),
                  AvatarGrid(
                    unit: unit,
                    selected: _avatar,
                    onSelect: (a) => setState(() => _avatar = a),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lässt ein anderes Tier für [profile] wählen und speichert es.
Future<void> changeAvatar(
  BuildContext context,
  ProfileStore profiles,
  Profile profile,
) async {
  final avatar = await Navigator.of(context).push<String>(
    MaterialPageRoute(builder: (_) => AvatarPickScreen(profile: profile)),
  );
  if (avatar != null) profiles.setAvatar(profile.id, avatar);
}

// ===================================================================
// Eltern-Bereich
// ===================================================================

class ParentScreen extends StatelessWidget {
  const ParentScreen({super.key, required this.profiles});

  final ProfileStore profiles;

  void _tell(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _newPattern(BuildContext context, Profile p) async {
    final pattern = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(
        builder: (_) => PatternScreen.create(
          title: 'Neues Muster für ${p.name}',
          avatar: p.avatar,
        ),
      ),
    );
    if (pattern == null || !context.mounted) return;
    profiles.setPattern(p.id, pattern);
    _tell(context, 'Das neue Muster für ${p.name} ist gespeichert.');
  }

  Future<void> _delete(BuildContext context, Profile p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Profil „${p.name}“ löschen?'),
        content: Text(
          'Alle Spielstände von ${p.name} gehen dabei verloren. '
          'Das lässt sich nicht rückgängig machen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await profiles.removeProfile(p.id);
    if (context.mounted) _tell(context, 'Das Profil ${p.name} ist gelöscht.');
  }

  Future<void> _parentPattern(BuildContext context) async {
    final pattern = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute(
        builder: (_) => const PatternScreen.create(
          title: 'Neues Eltern-Muster',
          icon: Icons.shield_rounded,
        ),
      ),
    );
    if (pattern == null || !context.mounted) return;
    profiles.setParentPattern(pattern);
    _tell(context, 'Das neue Eltern-Muster ist gespeichert.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: profiles,
      builder: (context, _) => _frame(
        context,
        builder: (unit) {
          final buttonStyle = TextStyle(
            fontSize: unit * 3,
            fontWeight: FontWeight.bold,
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(unit * 12, unit * 3, unit * 12, 0),
            child: Column(
              children: [
                Text(
                  'Eltern-Bereich',
                  style: TextStyle(
                    fontSize: unit * 7,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: unit * 3),
                Expanded(
                  child: ListView(
                    children: [
                      if (profiles.profiles.isEmpty)
                        Padding(
                          padding: EdgeInsets.all(unit * 4),
                          child: Text(
                            'Noch kein Profil angelegt.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: unit * 3.6,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      for (final p in profiles.profiles)
                        Container(
                          margin: EdgeInsets.only(bottom: unit * 2),
                          padding: EdgeInsets.symmetric(
                            horizontal: unit * 3,
                            vertical: unit * 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(unit * 3),
                          ),
                          child: Row(
                            children: [
                              AvatarCircle(avatar: p.avatar, size: unit * 10),
                              SizedBox(width: unit * 3),
                              Expanded(
                                child: Text(
                                  p.name,
                                  style: TextStyle(
                                    fontSize: unit * 4.5,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    changeAvatar(context, profiles, p),
                                icon: Icon(Icons.pets_rounded, size: unit * 4),
                                label: Text('Tier', style: buttonStyle),
                              ),
                              SizedBox(width: unit * 2),
                              OutlinedButton.icon(
                                onPressed: () => _newPattern(context, p),
                                icon:
                                    Icon(Icons.gesture_rounded, size: unit * 4),
                                label: Text('Muster neu', style: buttonStyle),
                              ),
                              SizedBox(width: unit * 2),
                              OutlinedButton.icon(
                                onPressed: () => _delete(context, p),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _errorColor,
                                ),
                                icon: Icon(Icons.delete_outline_rounded,
                                    size: unit * 4),
                                label: Text('Löschen', style: buttonStyle),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: unit * 3),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FilledButton.icon(
                          onPressed: () => createProfile(context, profiles),
                          icon:
                              Icon(Icons.person_add_rounded, size: unit * 4.5),
                          label: Text('Neues Profil', style: buttonStyle),
                        ),
                        SizedBox(width: unit * 3),
                        FilledButton.tonalIcon(
                          onPressed: () => _parentPattern(context),
                          icon: Icon(Icons.shield_rounded, size: unit * 4.5),
                          label:
                              Text('Eltern-Muster ändern', style: buttonStyle),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
