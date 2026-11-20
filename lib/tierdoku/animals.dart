/// Die Tiere, aus denen man zu Beginn von TierDoku wählt.
enum Animal {
  katze('Katze', '🐱'),
  hund('Hund', '🐶'),
  hase('Hase', '🐰'),
  fuchs('Fuchs', '🦊'),
  panda('Panda', '🐼'),
  frosch('Frosch', '🐸'),
  pinguin('Pinguin', '🐧'),
  eule('Eule', '🦉');

  const Animal(this.label, this.emoji);
  final String label;
  final String emoji;
}
