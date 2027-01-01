import 'dart:math';

import 'package:flutter/material.dart';

import '../audio/sound_service.dart';
import '../ausmalen/coloring_screen.dart';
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
import '../wortbild/picture_level_screen.dart';
import '../wortbild/picture_levels.dart';
import '../logic/level_progress.dart';
import '../zahlenjagd/hunt_levels.dart';
import '../zahlenjagd/hunt_progress.dart';
import '../zahlenjagd/hunt_screen.dart';
import '../diktat/dictation_lists_screen.dart';
import '../balken/beam_progress.dart';
import '../balken/beam_select_screen.dart';
import '../duell/duel_link.dart';
import '../puck/puck_progress.dart';
import '../puck/puck_select_screen.dart';
import '../bewegung/body_source.dart';
import '../hampelmann/jack_art.dart';
import '../hampelmann/jack_progress.dart';
import '../hampelmann/jack_select_screen.dart';
import '../hochhaus/tower_level_screen.dart';
import '../hochhaus/tower_progress.dart';
import '../hochhaus/tower_puzzles.dart';
import '../schreibmaschine/type_game.dart';
import '../schreibmaschine/type_screens.dart';
import '../schreibmaschine/typewriter.dart';
import '../silben/syllable_level_screen.dart';
import '../silben/syllable_levels.dart';
import '../silben/syllable_progress.dart';
import '../putzbot/putzbot_levels.dart';
import '../putzbot/putzbot_progress.dart';
import '../putzbot/putzbot_screen.dart';
import '../putzbot/putzbot_select.dart';
import '../zirkel/circuit_home_screen.dart';
import '../zirkel/figure.dart';
import 'level_select_screen.dart';

/// Die Gruppen im Hauptmenü, in dieser Reihenfolge.
enum _Category {
  math('Rechnen', Icons.calculate_rounded,
      [Color(0xFFFB8C00), Color(0xFF8E2A5B)]),
  letters('Buchstaben & Wörter', Icons.abc_rounded,
      [Color(0xFF00ACC1), Color(0xFF1E3A6E)]),
  puzzles('Knobeln', Icons.extension_rounded,
      [Color(0xFF7CB342), Color(0xFF1E5A4C)]),
  movement('Bewegung', Icons.directions_run_rounded,
      [Color(0xFFEF5350), Color(0xFF6A1B4D)]);

  const _Category(this.label, this.icon, this.colors);

  final String label;
  final IconData icon;
  final List<Color> colors;
}

/// Ein Spiel im Hauptmenü. Neue Spiele werden in [MainMenuScreen._games]
/// eingetragen.
class _GameEntry {
  const _GameEntry({
    required this.category,
    required this.title,
    required this.description,
    required this.art,
    required this.colors,
    required this.open,
    required this.stars,
    required this.maxStars,
  });

  final _Category category;
  final String title;
  final String description;

  /// Bild auf der Karte (quadratisch).
  final Widget art;
  final List<Color> colors;
  final Widget Function() open;

  /// Gesammelte und mögliche Sterne.
  final int stars;
  final int maxStars;
}

/// Startbildschirm: Auswahl der Kategorie, danach des Spiels.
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
  SyllableProgress get syllableProgress => player.syllableProgress;
  LevelProgress get pictureProgress => player.pictureProgress;
  LevelProgress get typeProgress => player.typeProgress;
  JackProgress get jackProgress => player.jackProgress;
  BeamProgress get beamProgress => player.beamProgress;
  PuckProgress get puckProgress => player.puckProgress;

  /// So erscheint der Spieler auf dem Gerät des Mitspielers.
  DuelPlayer get _me {
    final id = profile?.id;
    final p = id == null ? null : profiles?.byId(id) ?? profile;
    return DuelPlayer(p?.name ?? 'Dein Mitspieler', p?.avatar ?? '🐾');
  }

  List<_GameEntry> get _games {
    final stars = levels.fold(0, (sum, l) => sum + store.starsFor(l.number));
    return [
      _GameEntry(
        category: _Category.math,
        title: 'Sternenflug',
        description: 'Fliege durch den Ring mit der richtigen Lösung!',
        art: Image.asset('assets/images/sternenflug.png', fit: BoxFit.cover),
        colors: const [Color(0xFFE8833A), Color(0xFF6A3FA0)],
        stars: stars,
        maxStars: levels.length * 3,
        open: () => LevelSelectScreen(store: store, sound: sound),
      ),
      _GameEntry(
        category: _Category.math,
        title: 'Blitzrechnen',
        description: 'Das Einmaleins im Schnelldurchlauf – auf Zeit!',
        art: const BlitzArt(),
        colors: const [Color(0xFFFFD54F), Color(0xFF4A148C)],
        stars: blitzProgress.totalStars,
        maxStars: blitzLevels.length * 3,
        open: () => BlitzLevelScreen(progress: blitzProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.math,
        title: 'Mengenmagnet',
        description: 'Führe zwei Mengen zur richtigen Summe zusammen!',
        art: const MagnetArt(),
        colors: const [Color(0xFFEC407A), Color(0xFF3A1F5C)],
        stars: magnetProgress.totalStars,
        maxStars: magnetLevels.length * 3,
        open: () => MagnetLevelScreen(progress: magnetProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.math,
        title: 'Zahlenjagd',
        description: 'Spring über die Hundertertafel bis zur Zielzahl!',
        art: const HuntArt(),
        colors: const [Color(0xFF26C6DA), Color(0xFF0F2D4A)],
        stars: huntProgress.totalStars,
        maxStars: huntLevels.length * 3,
        open: () => HuntLevelScreen(progress: huntProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.math,
        title: 'Rechentresor',
        description: 'Dreh die Zahlenräder und rechne schriftlich plus!',
        art: const SafeArt(),
        colors: const [Color(0xFF90A4AE), Color(0xFF263238)],
        stars: safeProgress.totalStars,
        maxStars: safeLevels.length * 3,
        open: () => SafeLevelScreen(progress: safeProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.letters,
        title: 'Buchstabensuche',
        description: 'Finde den Buchstaben – groß und klein!',
        art: const LetterArt(),
        colors: const [Color(0xFFFF8A65), Color(0xFF5D2A42)],
        stars: letterProgress.totalStars,
        maxStars: letterLevels.length * 3,
        open: () =>
            LetterLevelScreen.search(progress: letterProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.letters,
        title: 'Nachspuren',
        description: 'Fahre die Punkte nach und schreibe den Buchstaben!',
        art: const TraceArt(),
        colors: const [Color(0xFFFFCA28), Color(0xFF6D4C41)],
        stars: traceProgress.totalStars,
        maxStars: letterLevels.length * 3,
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
          extras: [
            (context, size) => TraceNameCard(
                  size: size,
                  progress: traceProgress,
                  sound: sound,
                ),
            (context, size) => ColoringCard(
                  size: size,
                  progress: traceProgress,
                  sound: sound,
                ),
          ],
        ),
      ),
      _GameEntry(
        category: _Category.letters,
        title: 'Silbenmemory',
        description: 'Finde Silben, bau daraus Wörter und lies sie!',
        art: const SyllableArt(),
        colors: const [Color(0xFF9575CD), Color(0xFF2A1A5E)],
        stars: syllableProgress.totalStars,
        maxStars: syllableLevels.length * 3,
        open: () =>
            SyllableLevelScreen(progress: syllableProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.letters,
        title: 'Wort-Bild-Memory',
        description: 'Lies das Wort und finde das passende Bild!',
        art: const PictureArt(),
        colors: const [Color(0xFF4DB6AC), Color(0xFF12404A)],
        stars: pictureProgress.totalStars,
        maxStars: pictureLevelWords.length * 3,
        open: () => PictureLevelScreen(progress: pictureProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.letters,
        title: 'Silbenschreibmaschine',
        description: 'Schreib Wörter mit den Silbentasten!',
        art: const TypeArt(),
        colors: const [Color(0xFFA1887F), Color(0xFF3E2723)],
        stars: typeProgress.totalStars,
        maxStars: typeWords.length * 3,
        open: () => TypeLevelScreen(progress: typeProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.letters,
        title: 'Wortsuche',
        description: 'Finde die versteckten Wörter im Buchstabenfeld!',
        art: const WordSearchArt(),
        colors: const [Color(0xFF26A69A), Color(0xFF1E3A6E)],
        stars: wordProgress.totalStars,
        maxStars: wordLevels.length * 3,
        open: () => WordLevelScreen(progress: wordProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.letters,
        title: 'Diktat',
        description: 'Übe deine eigenen Wörter: hören und schreiben!',
        art: const DictationArt(),
        colors: const [Color(0xFF42A5A9), Color(0xFF14425C)],
        // Ein Stern pro gelerntem Wort.
        stars: player.dictation.learnedWords,
        maxStars: player.dictation.totalWords,
        open: () => DictationListsScreen(store: player.dictation, sound: sound),
      ),
      _GameEntry(
        category: _Category.puzzles,
        title: 'TierDoku',
        description: 'Ein Tier pro Zeile, Spalte und Farbe!',
        art: const TierDokuArt(),
        colors: const [Color(0xFF66BB6A), Color(0xFF1E5A3C)],
        stars: tierDokuProgress.totalStars,
        maxStars: tierDokuLevels.length * 3,
        open: () =>
            AnimalSelectScreen(progress: tierDokuProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.puzzles,
        title: 'Hochhausstadt',
        description: 'Wie viele Häuser siehst du? Baue die Stadt im Kopf!',
        art: const TowerArt(),
        colors: const [Color(0xFF5C7FB8), Color(0xFF1B2A4A)],
        stars: towerProgress.totalStars,
        maxStars: towerPuzzles.length * 3,
        open: () => TowerLevelScreen(progress: towerProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.puzzles,
        title: 'Farbenlabor',
        description: 'Gieße die Farben, bis jedes Glas nur eine hat!',
        art: const LabArt(),
        colors: const [Color(0xFF7E57C2), Color(0xFF2A1B5E)],
        stars: labProgress.totalStars,
        maxStars: labLevels.length * 3,
        open: () => LabLevelScreen(progress: labProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.puzzles,
        title: 'Schiebepuzzle',
        description: 'Zahlen ordnen oder Bilder aus Deutschland legen!',
        art: const SlideNumberArt(),
        colors: const [Color(0xFF29B6F6), Color(0xFF1A3D7C)],
        stars: slideProgress.totalStars,
        maxStars: pictureLevels.length * 3,
        open: () => SlideModeScreen(progress: slideProgress, sound: sound),
      ),
      _GameEntry(
        category: _Category.puzzles,
        title: 'Putzbot',
        description: 'Programmiere den Roboter und räum den Park auf!',
        art: const PutzbotArt(),
        colors: const [Color(0xFF8FD3EE), Color(0xFF2E7D6B)],
        stars: putzbotProgress.totalStars,
        maxStars: putzbotLevels.length * 3,
        open: () => PutzbotWorldScreen(progress: putzbotProgress, sound: sound),
      ),
      // Diese Spiele brauchen die Körpererkennung von iPad und iPhone.
      if (BodySource.supported) ...[
        _GameEntry(
          category: _Category.movement,
          title: 'Hampelmann',
          description: 'Spring vor der Kamera saubere Hampelmänner!',
          art: const JackArt(),
          colors: const [Color(0xFFFFB74D), Color(0xFFB23A48)],
          stars: jackProgress.totalStars,
          maxStars: jackProgress.maxStars,
          open: () => JackSelectScreen(progress: jackProgress, sound: sound),
        ),
        _GameEntry(
          category: _Category.movement,
          title: 'Balkenhüpfen',
          description: 'Hüpf auf dem Band über die Holzbalken!',
          art: const BeamArt(),
          colors: const [Color(0xFF4DB6AC), Color(0xFF1D3F53)],
          stars: beamProgress.totalStars,
          maxStars: beamProgress.maxStars,
          open: () => BeamSelectScreen(progress: beamProgress, sound: sound),
        ),
        _GameEntry(
          category: _Category.movement,
          title: 'Puck-Duell',
          description: 'Zu zweit mit zwei Geräten: Spring auf den Puck!',
          art: const PuckArt(),
          colors: const [Color(0xFF64B5F6), Color(0xFF1F3568)],
          stars: puckProgress.totalStars,
          maxStars: puckProgress.maxStars,
          open: () => PuckSelectScreen(
            progress: puckProgress,
            sound: sound,
            me: _me,
          ),
        ),
      ],
      _GameEntry(
        category: _Category.movement,
        title: 'Zirkeltraining',
        description: 'Stell dir dein eigenes Training zusammen!',
        art: const CircuitArt(),
        colors: const [Color(0xFF81C784), Color(0xFF1B4D4A)],
        // Sterne fürs Mitmachen, je Übung bis zu drei.
        stars: player.circuit.totalStars,
        maxStars: player.circuit.maxStars,
        open: () => CircuitHomeScreen(store: player.circuit, sound: sound),
      ),
    ];
  }

  List<_GameEntry> _gamesOf(_Category category) =>
      _games.where((g) => g.category == category).toList();

  @override
  Widget build(BuildContext context) => _MenuFrame(
        player: player,
        builder: _buildLayout,
      );

  Widget _buildLayout(BuildContext context, BoxConstraints constraints) {
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    final unit = min(w, h) / 100;
    final pad = unit * 3;
    final portrait = h > w;
    // Hochkant ist neben dem Spieler-Knopf kein Platz für den Titel, er
    // rutscht darunter.
    final titleTop = profile != null && portrait ? unit * 8 : 0.0;

    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.all(pad),
          child: Column(
            children: [
              SizedBox(height: titleTop),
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
                'Was möchtest du spielen?',
                style: TextStyle(
                  fontSize: unit * 3.5,
                  height: 1.4,
                  color: Colors.white70,
                ),
              ),
              SizedBox(height: unit * 4),
              Expanded(
                child: Flex(
                  direction: portrait ? Axis.vertical : Axis.horizontal,
                  children: [
                    // Kategorien ohne Spiele (auf diesem Gerät) weglassen.
                    for (final category in _Category.values
                        .where((c) => _gamesOf(c).isNotEmpty)) ...[
                      if (category.index > 0) SizedBox.square(dimension: pad),
                      Expanded(
                        child: _CategoryCard(
                          category: category,
                          games: _gamesOf(category),
                          slots: _Category.values
                              .map((c) => _gamesOf(c).length)
                              .reduce(max),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => _CategoryScreen(
                                menu: this,
                                category: category,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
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

/// Gemeinsamer Nachthimmel; baut bei neuen Sternen neu.
class _MenuFrame extends StatelessWidget {
  const _MenuFrame({required this.player, required this.builder});

  final PlayerData player;
  final Widget Function(BuildContext, BoxConstraints) builder;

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
            builder: (context, _) => LayoutBuilder(builder: builder),
          ),
        ),
      ),
    );
  }
}

/// Die Spiele einer Kategorie.
class _CategoryScreen extends StatelessWidget {
  const _CategoryScreen({required this.menu, required this.category});

  final MainMenuScreen menu;
  final _Category category;

  @override
  Widget build(BuildContext context) => _MenuFrame(
        player: menu.player,
        builder: _buildLayout,
      );

  Widget _buildLayout(BuildContext context, BoxConstraints constraints) {
    final unit = min(constraints.maxWidth, constraints.maxHeight) / 100;
    final pad = unit * 3;
    final gap = unit * 4;
    final games = menu._gamesOf(category);

    return Padding(
      padding: EdgeInsets.all(pad),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Zum Hauptmenü',
                iconSize: unit * 7,
                color: Colors.white70,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              SizedBox(width: unit * 2),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Icon(category.icon, size: unit * 9, color: Colors.white),
                      SizedBox(width: unit * 2),
                      Text(
                        category.label,
                        style: TextStyle(
                          fontSize: unit * 7.5,
                          height: 1.2,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: unit * 2),
              AudioToggles(sound: menu.sound, size: unit * 6),
            ],
          ),
          SizedBox(height: unit * 3),
          Expanded(
            child: LayoutBuilder(
              builder: (context, area) {
                // Spaltenzahl wählen, bei der die Karten am größten werden.
                var cardW = 0.0;
                var cardH = 0.0;
                for (var cols = 1; cols <= games.length; cols++) {
                  final rows = (games.length / cols).ceil();
                  var cw = (area.maxWidth - gap * (cols - 1)) / cols;
                  var ch = (area.maxHeight - gap * (rows - 1)) / rows;
                  cw = min(cw, ch * 1.7);
                  ch = min(ch, cw / 0.8);
                  if (cw * ch > cardW * cardH) {
                    cardW = cw.floorToDouble();
                    cardH = ch.floorToDouble();
                  }
                }
                return Center(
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
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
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

/// Gesammelte Sterne, z. B. „★ 4 / 30“.
Widget _starCount(int stars, int maxStars, double size) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, size: size * 1.35, color: Colors.amber),
          SizedBox(width: size * 0.17),
          Text(
            '$stars / $maxStars',
            style: TextStyle(
              fontSize: size,
              height: 1.2,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );

/// Große Kachel einer Kategorie mit den Bildern ihrer Spiele.
class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.games,
    required this.slots,
    required this.onTap,
  });

  final _Category category;
  final List<_GameEntry> games;

  /// Platz für so viele Bilder: die meisten Spiele einer Kategorie, damit
  /// die Bilder in jeder Kachel gleich groß sind.
  final int slots;
  final VoidCallback onTap;

  /// Größe und Abstand der Bilder, bevor sie eingepasst werden.
  static const _art = 100.0;
  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Hohe Kachel: Bilder zu zweit nebeneinander, breite: alle in einer
      // Reihe.
      final tall = c.maxHeight > c.maxWidth;
      final u = min(c.maxWidth, c.maxHeight * (tall ? 1 : 1.6)) / 100;
      final (cols, rows) = tall ? (2, (slots / 2).ceil()) : (slots, 1);
      final radius = BorderRadius.circular(u * 7);
      return Material(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        elevation: 8,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: category.colors,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(u * 6),
              child: Column(
                children: [
                  if (tall)
                    Icon(category.icon, size: u * 24, color: Colors.white),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!tall) ...[
                          Icon(category.icon,
                              size: u * 15, color: Colors.white),
                          SizedBox(width: u * 3),
                        ],
                        Text(
                          category.label,
                          style: TextStyle(
                            fontSize: u * 11,
                            height: 1.2,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: u * 4),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        child: SizedBox(
                          width: cols * _art + (cols - 1) * _gap,
                          height: rows * _art + (rows - 1) * _gap,
                          child: Wrap(
                            spacing: _gap,
                            runSpacing: _gap,
                            alignment: WrapAlignment.center,
                            runAlignment: WrapAlignment.center,
                            children: [
                              for (final game in games)
                                SizedBox.square(
                                  dimension: _art,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: game.art,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: u * 4),
                  _starCount(
                    games.fold(0, (sum, g) => sum + g.stars),
                    games.fold(0, (sum, g) => sum + g.maxStars),
                    u * 8,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Karte eines Spiels: Bild, Titel, Beschreibung und Sterne.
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
    final radius = BorderRadius.circular(u * 9);
    // Auf kleinen Karten (iPhone) wäre die Beschreibung unlesbar klein.
    final textSize = u * 5.4;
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
              padding: EdgeInsets.all(u * 5),
              child: Column(
                children: [
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(u * 7),
                        child: game.art,
                      ),
                    ),
                  ),
                  SizedBox(height: u * 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      game.title,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: u * 12,
                        height: 1.15,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (textSize >= 10) ...[
                    SizedBox(height: u * 1),
                    Text(
                      game.description,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: textSize,
                        height: 1.2,
                        color: Colors.white,
                      ),
                    ),
                  ],
                  SizedBox(height: u * 1.5),
                  if (game.maxStars > 0)
                    _starCount(game.stars, game.maxStars, u * 7.5),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
