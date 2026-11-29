import '../models.dart';

/// Illustrated stand-in portraits (DiceBear "notionists") for residents
/// without a photo — never photos of real people.
abstract final class Seed {
  static String avatar(String seed, CareType type) {
    final bg = switch (type) {
      CareType.children || CareType.women => 'f1e8d6',
      CareType.elders || CareType.recovery => 'dde7df',
      CareType.palliative => 'f2e3dc',
      CareType.specialNeeds => 'e1e8ea',
    };
    return 'https://api.dicebear.com/9.x/notionists/png'
        '?seed=${Uri.encodeComponent(seed)}&size=256&backgroundColor=$bg';
  }
}
