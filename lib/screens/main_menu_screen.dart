import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../blitzrechnen/blitz_levels.dart';
import '../blitzrechnen/blitz_progress.dart';
import '../blitzrechnen/blitz_screen.dart';
import '../buchstaben/letter_level_screen.dart';
import '../buchstaben/letter_levels.dart';
import '../buchstaben/letter_progress.dart';
import '../logic/levels.dart';
import '../nachspuren/trace_progress.dart';
import '../profile/player_data.dart';
import '../profile/profile_screens.dart';
import '../profile/profile_store.dart';
import '../nachspuren/trace_screen.dart';
import '../logic/progress_store.dart';
import '../rechentresor/safe_levels.dart';
import '../rechentresor/safe_progress.dart';
import '../rechentresor/safe_screen.dart';
import '../mengenmagnet/blob_painter.dart';
import '../mengenmagnet/magnet_level_screen.dart';
import '../mengenmagnet/magnet_levels.dart';
import '../mengenmagnet/magnet_progress.dart';
import '../farbenlabor/lab_art.dart';
import '../schiebepuzzle/slide_levels.dart';
import '../schiebepuzzle/slide_progress.dart';
import '../schiebepuzzle/slide_screens.dart';
import '../farbenlabor/lab_level_screen.dart';
import '../farbenlabor/lab_levels.dart';
import '../farbenlabor/lab_progress.dart';
import '../tierdoku/animal_select_screen.dart';
import '../tierdoku/tierdoku_art.dart';
import '../tierdoku/tierdoku_levels.dart';
import '../tierdoku/tierdoku_progress.dart';
import '../widgets/audio_toggles.dart';
import '../wordsearch/word_level_screen.dart';
import '../wordsearch/word_levels.dart';
import '../wordsearch/word_progress.dart';
import '../wordsearch/word_search_art.dart';
import '../zahlenjagd/hunt_levels.dart';
import '../zahlenjagd/hunt_progress.dart';
import '../zahlenjagd/hunt_screen.dart';
import '../hochhaus/tower_level_screen.dart';
import '../hochhaus/tower_progress.dart';
import '../hochhaus/tower_puzzles.dart';
import '../putzbot/putzbot_levels.dart';
import '../putzbot/putzbot_progress.dart';
import '../putzbot/putzbot_screen.dart';
import '../putzbot/putzbot_select.dart';
import 'level_select_screen.dart';

/// Ein Spiel im Hauptmenü. Neue Spiele werden in [MainMenuScreen._games]
/// eingetragen.
class _GameEntry {
  const _GameEntry({
    required this.title,
    required this.description,
    required this.art,
    required this.colors,
    required this.open,
    this.progress,
  });

  final String title;
  final String description;

  /// Bild auf der Karte (quadratisch).
  final Widget art;
  final List<Color> colors;
  final Widget Function() open;

  /// Fortschritt, z. B. „★ 4 / 30“ (optional).
  final String? progress;
}

/// Startbildschirm: Auswahl des Spiels.
class MainMenuScreen extends StatelessWidget {
  const MainMenuScreen({
    super.key,
    required this.player,
    required this.sound,
    this.profile,
    this.profiles,
  });

  /// Die Spielstände des angemeldeten Spielers.
  final PlayerData player;
  final SoundService sound;

  /// Der angemeldete Spieler (für den Knopf „Spieler wechseln“).
  final Profile? profile;

  /// Die Profile, damit der Spieler sein Tier ändern kann.
  final ProfileStore? profiles;

  ProgressStore get store => player.store;
  WordProgress get wordProgress => player.wordProgress;
  TierDokuProgress get tierDokuProgress => player.tierDokuProgress;
  LabProgress get labProgress => player.labProgress;
  SlideProgress get slideProgress => player.slideProgress;
  MagnetProgress get magnetProgress => player.magnetProgress;
  LetterProgress get letterProgress => player.letterProgress;
  TraceProgress get traceProgress => player.traceProgress;
  HuntProgress get huntProgress => player.huntProgress;
  SafeProgress get safeProgress => player.safeProgress;
  BlitzProgress get blitzProgress => player.blitzProgress;
  PutzbotProgress get putzbotProgress => player.putzbotProgress;
  TowerProgress get towerProgress => player.towerProgress;

  List<_GameEntry> get _games {
    final stars = levels.fold(0, (sum, l) => sum + store.starsFor(l.number));
    return [
      _GameEntry(
        title: 'Sternenflug',
        description: 'Fliege durch den Ring mit der richtigen Lösung!',
        art: Image.asset('assets/images/sternenflug.png', fit: BoxFit.cover),
        colors: const [Color(0xFFE8833A), Color(0xFF6A3FA0)],
        progress: '$stars / ${levels.length * 3}',
        open: () => LevelSelectScreen(store: store, sound: sound),
      ),
      _GameEntry(
        title: 'Wortsuche',
        description: 'Finde die versteckten Wörter im Buchstabenfeld!',
        art: const WordSearchArt(),
        colors: const [Color(0xFF26A69A), Color(0xFF1E3A6E)],
        progress: '${wordProgress.totalStars} / ${wordLevels.length * 3}',
        open: () => WordLevelScreen(progress: wordProgress, sound: sound),
      ),
      _GameEntry(
        title: 'TierDoku',
        description: 'Ein Tier pro Zeile, Spalte und Farbe!',
        art: const TierDokuArt(),
        colors: const [Color(0xFF66BB6A), Color(0xFF1E5A3C)],
        progress:
            '${tierDokuProgress.totalStars} / ${tierDokuLevels.length * 3}',
        open: () =>
            AnimalSelectScreen(progress: tierDokuProgress, sound: sound),
      ),
      _GameEntry(
        title: 'Farbenlabor',
        description: 'Gieße die Farben, bis jedes Glas nur eine hat!',
        art: const LabArt(),
        colors: const [Color(0xFF7E57C2), Color(0xFF2A1B5E)],
        progress: '${labProgress.totalStars} / ${labLevels.length * 3}',
        open: () => LabLevelScreen(progress: labProgress, sound: sound),
      ),
      _GameEntry(
        title: 'Schiebepuzzle',
        description: 'Zahlen ordnen oder Bilder aus Deutschland legen!',
        art: const SlideNumberArt(),
        colors: const [Color(0xFF29B6F6), Color(0xFF1A3D7C)],
        progress: pictureLevels.isEmpty
            ? null
            : '${slideProgress.totalStars} / ${pictureLevels.length * 3}',
        open: () => SlideModeScreen(progress: slideProgress, sound: sound),
      ),
      _GameEntry(
        title: 'Mengenmagnet',
        description: 'Führe zwei Mengen zur richtigen Summe zusammen!',
        art: const MagnetArt(),
        colors: const [Color(0xFFEC407A), Color(0xFF3A1F5C)],
        progress: '${magnetProgress.totalStars} / ${magnetLevels.length * 3}',
        open: () => MagnetLevelScreen(progress: magnetProgress, sound: sound),
      ),
      _GameEntry(
        title: 'Buchstabensuche',
        description: 'Finde den Buchstaben – groß und klein!',
        art: const LetterArt(),
        colors: const [Color(0xFFFF8A65), Color(0xFF5D2A42)],
        progress: '${letterProgress.totalStars} / ${letterLevels.length * 3}',
        open: () =>
            LetterLevelScreen.search(progress: letterProgress, sound: sound),
      ),
      _GameEntry(
        title: 'Nachspuren',
        description: 'Fahre die Punkte nach und schreibe den Buchstaben!',
        art: const TraceArt(),
        colors: const [Color(0xFFFFCA28), Color(0xFF6D4C41)],
        progress: '${traceProgress.totalStars} / ${letterLevels.length * 3}',
        open: () => LetterLevelScreen(
          title: 'Nachspuren',
          subtitle: 'Fahre die Punkte mit dem Finger oder Stift nach!',
          progress: traceProgress,
          starsFor: traceProgress.starsFor,
          sound: sound,
          background: traceBackground,
          openLevel: (level) => TraceScreen(
            level: level,
            progress: traceProgress,
            sound: sound,
          ),
          extra: (context, size) => TraceNameCard(
            size: size,
            progress: traceProgress,
            sound: sound,
          ),
        ),
      ),
      _GameEntry(
        title: 'Zahlenjagd',
        description: 'Spring über die Hundertertafel bis zur Zielzahl!',
        art: const HuntArt(),
        colors: const [Color(0xFF26C6DA), Color(0xFF0F2D4A)],
        progress: '${huntProgress.totalStars} / ${huntLevels.length * 3}',
        open: () => HuntLevelScreen(progress: huntProgress, sound: sound),
      ),
      _GameEntry(
        title: 'Rechentresor',
        description: 'Dreh die Zahlenräder und rechne schriftlich plus!',
        art: const SafeArt(),
        colors: const [Color(0xFF90A4AE), Color(0xFF263238)],
        progress: '${safeProgress.totalStars} / ${safeLevels.length * 3}',
        open: () => SafeLevelScreen(progress: safeProgress, sound: sound),
      ),
      _GameEntry(
        title: 'Blitzrechnen',
        description: 'Das Einmaleins im Schnelldurchlauf – auf Zeit!',
        art: const BlitzArt(),
        colors: const [Color(0xFFFFD54F), Color(0xFF4A148C)],
        progress: '${blitzProgress.totalStars} / ${blitzLevels.length * 3}',
        open: () => BlitzLevelScreen(progress: blitzProgress, sound: sound),
      ),
      _GameEntry(
        title: 'Putzbot',
        description: 'Programmiere den Roboter und räum den Park auf!',
        art: const PutzbotArt(),
        colors: const [Color(0xFF8FD3EE), Color(0xFF2E7D6B)],
        progress: '${putzbotProgress.totalStars} / '
            '${putzbotLevels.length * 3}',
        open: () => PutzbotWorldScreen(progress: putzbotProgress, sound: sound),
      ),
      _GameEntry(
        title: 'Hochhausstadt',
        description: 'Wie viele Häuser siehst du? Baue die Stadt im Kopf!',
        art: const TowerArt(),
        colors: const [Color(0xFF5C7FB8), Color(0xFF1B2A4A)],
        progress: '${towerProgress.totalStars} / ${towerPuzzles.length * 3}',
        open: () => TowerLevelScreen(progress: towerProgress, sound: sound),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0A0E2A), Color(0xFF4A2F6E)],
          ),
        ),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: player.listenable,
            builder: (context, _) => LayoutBuilder(
              builder: (context, constraints) =>
                  _buildLayout(context, constraints),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLayout(BuildContext context, BoxConstraints constraints) {
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    final unit = min(w, h) / 100;
    final pad = unit * 3;
    final gap = unit * 4;
    final titleSize = unit * 9;
    final subtitleSize = unit * 3.5;

    final games = _games;
    final cards = games.length + 1; // + „Bald mehr“
    final headerHeight = titleSize * 1.25 + subtitleSize * 1.4 + unit * 4;
    final areaW = w - 2 * pad;
    final areaH = h - 2 * pad - headerHeight;

    // Spaltenzahl wählen, bei der die Karten am größten werden
    // (Karten etwas höher als breit).
    const aspect = 0.8;
    var cardW = 0.0;
    var cardH = 0.0;
    for (var cols = 1; cols <= cards; cols++) {
      final rows = (cards / cols).ceil();
      var cw = (areaW - gap * (cols - 1)) / cols;
      final ch = (areaH - gap * (rows - 1)) / rows;
      cw = min(cw, ch * aspect);
      if (cw > cardW) {
        cardW = cw;
        cardH = cw / aspect;
      }
    }

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(pad),
          child: Column(
            children: [
              Text(
                'Lernspiele',
                style: TextStyle(
                  fontSize: titleSize,
                  height: 1.2,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
              ),
              Text(
                'Wähle ein Spiel!',
                style: TextStyle(fontSize: subtitleSize, color: Colors.white70),
              ),
              SizedBox(height: unit * 4),
              Expanded(
                child: Center(
                  child: Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final game in games)
                        _GameCard(
                          game: game,
                          width: cardW,
                          height: cardH,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => game.open(),
                            ),
                          ),
                        ),
                      _ComingSoonCard(width: cardW, height: cardH),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (profile != null)
          Positioned(
            top: pad * 0.4,
            left: pad * 0.4,
            child: profiles == null
                ? _SwitchPlayerButton(profile: profile!, unit: unit)
                : ListenableBuilder(
                    listenable: profiles!,
                    builder: (context, _) => _SwitchPlayerButton(
                      profile: profiles!.byId(profile!.id) ?? profile!,
                      unit: unit,
                      onChangeAvatar: (p) =>
                          changeAvatar(context, profiles!, p),
                    ),
                  ),
          ),
        Positioned(
          top: pad * 0.4,
          right: pad * 0.4,
          child: AudioToggles(sound: sound, size: unit * 6),
        ),
      ],
    );
  }
}

/// Zeigt den angemeldeten Spieler; ein Tipp führt zurück zur Profilauswahl.
class _SwitchPlayerButton extends StatelessWidget {
  const _SwitchPlayerButton({
    required this.profile,
    required this.unit,
    this.onChangeAvatar,
  });

  final Profile profile;
  final double unit;

  /// Tipp auf das Tier: anderes Tier wählen.
  final ValueChanged<Profile>? onChangeAvatar;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(unit * 5);
    return Tooltip(
      message: 'Spieler wechseln',
      child: Material(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () => Navigator.of(context).pop(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(unit, unit, unit * 2.5, unit),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (onChangeAvatar == null)
                  AvatarCircle(avatar: profile.avatar, size: unit * 7)
                else
                  Tooltip(
                    message: 'Tier ändern',
                    child: GestureDetector(
                      onTap: () => onChangeAvatar!(profile),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AvatarCircle(avatar: profile.avatar, size: unit * 7),
                          Positioned(
                            right: -unit * 0.6,
                            bottom: -unit * 0.6,
                            child: Container(
                              width: unit * 3.4,
                              height: unit * 3.4,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x44000000),
                                    blurRadius: 3,
                                  ),
                                ],
                              ),
                              child: Icon(
                                Icons.edit_rounded,
                                size: unit * 2.2,
                                color: const Color(0xFF3F51B5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SizedBox(width: unit * 1.5),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name,
                      style: TextStyle(
                        fontSize: unit * 3.4,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Spieler wechseln',
                      style: TextStyle(
                        fontSize: unit * 2.4,
                        color: Colors.white60,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.game,
    required this.width,
    required this.height,
    required this.onTap,
  });

  final _GameEntry game;
  final double width;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = min(width, height) / 100;
    final radius = BorderRadius.circular(u * 7);
    return SizedBox(
      width: width,
      height: height,
      child: Material(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        elevation: 8,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: game.colors,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(u * 6),
              child: Column(
                children: [
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(u * 9),
                        child: game.art,
                      ),
                    ),
                  ),
                  SizedBox(height: u * 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      game.title,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: u * 11,
                        height: 1.1,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  SizedBox(height: u * 1.5),
                  Text(
                    game.description,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: u * 5, color: Colors.white),
                  ),
                  if (game.progress != null) ...[
                    SizedBox(height: u * 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star_rounded,
                            size: u * 8, color: Colors.amber),
                        SizedBox(width: u * 1.5),
                        Text(
                          game.progress!,
                          style: TextStyle(
                            fontSize: u * 6,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Platzhalter für weitere Spiele.
class _ComingSoonCard extends StatelessWidget {
  const _ComingSoonCard({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final u = min(width, height) / 100;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(u * 7),
        border: Border.all(color: Colors.white24, width: u * 0.8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.auto_awesome_rounded, size: u * 22, color: Colors.white38),
          SizedBox(height: u * 4),
          Text(
            'Bald mehr Spiele',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: u * 8,
              fontWeight: FontWeight.w800,
              color: Colors.white54,
            ),
          ),
        ],
      ),
    );
  }
}
