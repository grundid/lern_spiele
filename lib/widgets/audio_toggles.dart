import 'package:flutter/material.dart';

import '../audio/sound_service.dart';

/// Knöpfe für Musik und Ton (oben rechts in den Menüs).
class AudioToggles extends StatelessWidget {
  const AudioToggles({super.key, required this.sound, required this.size});

  final SoundService sound;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: sound,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: sound.musicOn ? 'Musik ausschalten' : 'Musik einschalten',
            iconSize: size,
            color: Colors.white70,
            onPressed: sound.toggleMusic,
            icon: Icon(
              sound.musicOn
                  ? Icons.music_note_rounded
                  : Icons.music_off_rounded,
            ),
          ),
          IconButton(
            tooltip: sound.muted ? 'Ton einschalten' : 'Ton ausschalten',
            iconSize: size,
            color: Colors.white70,
            onPressed: sound.toggleMuted,
            icon: Icon(
              sound.muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
            ),
          ),
        ],
      ),
    );
  }
}
