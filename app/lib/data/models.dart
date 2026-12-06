// Modelos tipados para todos os dados JSON do NoteQuest.

class RollRange {
  final int min;
  final int max;

  const RollRange(this.min, this.max);

  bool matches(int value) => value >= min && value <= max;

  factory RollRange.fromJson(dynamic json) {
    if (json is int) {
      return RollRange(json, json);
    }
    if (json is List && json.length == 2) {
      return RollRange(json[0] as int, json[1] as int);
    }
    throw FormatException('RollRange inválido: $json');
  }
}

class WeaponDef {
  final String name;
  final String damage;
  final bool twoHanded;
  final String? special;

  const WeaponDef({
    required this.name,
    required this.damage,
    this.twoHanded = false,
    this.special,
  });

  factory WeaponDef.fromJson(Map<String, dynamic> json) => WeaponDef(
        name: json['name'] as String,
        damage: json['damage'] as String,
        twoHanded: (json['two_handed'] as bool?) ?? false,
        special: json['special'] as String?,
      );
}

class ArmorDef {
  final String name;
  final int maxHp;
  int currentHp;
  final String slot;
  final String? special;

  ArmorDef({
    required this.name,
    required this.maxHp,
    int? currentHp,
    required this.slot,
    this.special,
  }) : currentHp = currentHp ?? maxHp;

  factory ArmorDef.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String;
    final hp = json['hp'] as int;
    return ArmorDef(
      name: name,
      maxHp: hp,
      slot: inferArmorSlot(name),
    );
  }

  static String inferArmorSlot(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('elmo') ||
        lower.contains('capacete') ||
        lower.contains('máscara') ||
        lower.contains('chapéu') ||
        lower.contains('coroa') ||
        lower.contains('penico')) {
      return 'elmo';
    }
    if (lower.contains('peitoral') || lower.contains('capa')) return 'peitoral';
    if (lower.contains('ombreira')) return 'ombreiras';
    if (lower.contains('bracelete')) return 'braceletes';
    if (lower.contains('bota') || lower.contains('sandália')) return 'botas';
    return 'anel';
  }
}

class RaceDef {
  final String id;
  final String name;
  final int hp;
  final String advantage;
  final String category;
  final String rollKey;

  const RaceDef({
    required this.id,
    required this.name,
    required this.hp,
    required this.advantage,
    required this.category,
    required this.rollKey,
  });

  factory RaceDef.fromJson(Map<String, dynamic> json, String category) => RaceDef(
        id: json['id'] as String,
        name: json['name'] as String,
        hp: json['hp'] as int,
        advantage: json['advantage'] as String,
        category: category,
        rollKey: json['roll'].toString(),
      );
}

class ClassDef {
  final String id;
  final String name;
  final int hpBonus;
  final String advantage;
  final WeaponDef startingWeapon;
  final int roll;

  const ClassDef({
    required this.id,
    required this.name,
    required this.hpBonus,
    required this.advantage,
    required this.startingWeapon,
    required this.roll,
  });

  factory ClassDef.fromJson(Map<String, dynamic> json) => ClassDef(
        id: json['id'] as String,
        name: json['name'] as String,
        hpBonus: json['hp_bonus'] as int,
        advantage: json['advantage'] as String,
        startingWeapon: WeaponDef.fromJson(json['starting_weapon'] as Map<String, dynamic>),
        roll: json['roll'] as int,
      );
}

class SpellDef {
  final String id;
  final String name;
  final String effect;
  final String school;
  final int roll;

  const SpellDef({
    required this.id,
    required this.name,
    required this.effect,
    required this.school,
    required this.roll,
  });

  factory SpellDef.fromJson(Map<String, dynamic> json, String school) => SpellDef(
        id: json['id'] as String,
        name: json['name'] as String,
        effect: json['effect'] as String,
        school: school,
        roll: json['roll'] as int,
      );
}

class MonsterTraitDef {
  final String id;
  final String name;
  final String trigger;
  final String effect;

  const MonsterTraitDef({
    required this.id,
    required this.name,
    required this.trigger,
    required this.effect,
  });

  factory MonsterTraitDef.fromJson(Map<String, dynamic> json) => MonsterTraitDef(
        id: json['id'] as String,
        name: json['name'] as String,
        trigger: json['trigger'] as String,
        effect: json['effect'] as String,
      );
}

class MonsterTemplate {
  final RollRange roll;
  final String countExpr;
  final String name;
  final int hp;
  final int damage;
  final List<String> traits;

  const MonsterTemplate({
    required this.roll,
    required this.countExpr,
    required this.name,
    required this.hp,
    required this.damage,
    required this.traits,
  });

  bool get isNone => countExpr == '0' || hp <= 0;

  factory MonsterTemplate.fromJson(Map<String, dynamic> json) => MonsterTemplate(
        roll: RollRange.fromJson(json['roll']),
        countExpr: json['count'].toString(),
        name: json['name'] as String,
        hp: json['hp'] as int,
        damage: json['damage'] as int,
        traits: (json['traits'] as List<dynamic>).map((e) => e.toString()).toList(),
      );
}

class BossTemplate {
  final int roll;
  final String name;
  final int count;
  final int hp;
  final int damage;
  final List<String> traits;
  final String description;

  const BossTemplate({
    required this.roll,
    required this.name,
    required this.count,
    required this.hp,
    required this.damage,
    required this.traits,
    required this.description,
  });

  factory BossTemplate.fromJson(Map<String, dynamic> json) => BossTemplate(
        roll: json['roll'] as int,
        name: json['name'] as String,
        count: (json['count'] as int?) ?? 1,
        hp: json['hp'] as int,
        damage: json['damage'] as int,
        traits: (json['traits'] as List<dynamic>).map((e) => e.toString()).toList(),
        description: (json['description'] as String?) ?? '',
      );
}

class TextRollEntry {
  final RollRange roll;
  final String text;
  final bool canHaveSecret;

  const TextRollEntry({
    required this.roll,
    required this.text,
    this.canHaveSecret = false,
  });

  factory TextRollEntry.fromJson(Map<String, dynamic> json) => TextRollEntry(
        roll: RollRange.fromJson(json['roll']),
        text: (json['text'] ?? json['result']) as String,
        canHaveSecret: (json['can_have_secret'] as bool?) ?? false,
      );
}

class DungeonDef {
  final String id;
  final String name;
  final String category;
  final bool hasBoss;
  final String intro;
  final Map<String, List<TextRollEntry>> segments;
  final List<TextRollEntry> secretPassage;
  final List<TextRollEntry> content;
  final List<TextRollEntry> traps;
  final List<MonsterTemplate> monsters;
  final Map<String, List<TextRollEntry>> rewards;
  final List<BossTemplate> bosses;
  final List<WeaponDef> weapons;
  final List<ArmorDef> armors;

  const DungeonDef({
    required this.id,
    required this.name,
    required this.category,
    required this.hasBoss,
    required this.intro,
    required this.segments,
    required this.secretPassage,
    required this.content,
    required this.traps,
    required this.monsters,
    required this.rewards,
    required this.bosses,
    required this.weapons,
    required this.armors,
  });

  factory DungeonDef.fromJson(Map<String, dynamic> json) {
    final segRaw = json['segments'] as Map<String, dynamic>;
    final segMap = <String, List<TextRollEntry>>{};
    for (final entry in segRaw.entries) {
      if (entry.key == 'dice') continue;
      segMap[entry.key] = (entry.value as List<dynamic>)
          .map((e) => TextRollEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final rewRaw = json['rewards'] as Map<String, dynamic>;
    final rewMap = <String, List<TextRollEntry>>{};
    for (final entry in rewRaw.entries) {
      if (entry.key == 'dice') continue;
      rewMap[entry.key] = (entry.value as List<dynamic>)
          .map((e) => TextRollEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final bossList = json['bosses'] != null
        ? ((json['bosses'] as Map<String, dynamic>)['entries'] as List<dynamic>)
            .map((e) => BossTemplate.fromJson(e as Map<String, dynamic>))
            .toList()
        : <BossTemplate>[];

    final weaponList = json['weapons'] != null
        ? ((json['weapons'] as Map<String, dynamic>)['entries'] as List<dynamic>)
            .map((e) => WeaponDef.fromJson(e as Map<String, dynamic>))
            .toList()
        : <WeaponDef>[];

    final armorList = json['armors'] != null
        ? ((json['armors'] as Map<String, dynamic>)['entries'] as List<dynamic>)
            .map((e) => ArmorDef.fromJson(e as Map<String, dynamic>))
            .toList()
        : <ArmorDef>[];

    return DungeonDef(
      id: json['id'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      hasBoss: (json['has_boss'] as bool?) ?? false,
      intro: json['intro'] as String,
      segments: segMap,
      secretPassage: ((json['secret_passage'] as Map<String, dynamic>)['entries'] as List<dynamic>)
          .map((e) => TextRollEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      content: ((json['content'] as Map<String, dynamic>)['entries'] as List<dynamic>)
          .map((e) => TextRollEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      traps: ((json['traps'] as Map<String, dynamic>)['entries'] as List<dynamic>)
          .map((e) => TextRollEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
      monsters: ((json['monsters'] as Map<String, dynamic>)['entries'] as List<dynamic>)
          .map((e) => MonsterTemplate.fromJson(e as Map<String, dynamic>))
          .toList(),
      rewards: rewMap,
      bosses: bossList,
      weapons: weaponList,
      armors: armorList,
    );
  }
}

class BackpackItem {
  final String name;
  final String description;
  final String kind; // potion, scroll, treasure, key, weapon, armor, wonder, magic
  final int? sellValue;
  final WeaponDef? weapon;
  final ArmorDef? armor;
  final SpellDef? scrollSpell;
  int quantity;

  BackpackItem({
    required this.name,
    required this.description,
    required this.kind,
    this.sellValue,
    this.weapon,
    this.armor,
    this.scrollSpell,
    this.quantity = 1,
  });

  /// Dois itens exatamente iguais podem stackar infinitamente no mesmo slot.
  bool canStackWith(BackpackItem other) {
    return name == other.name &&
        kind == other.kind &&
        description == other.description &&
        sellValue == other.sellValue &&
        weapon?.name == other.weapon?.name &&
        weapon?.damage == other.weapon?.damage &&
        armor?.name == other.armor?.name &&
        armor?.currentHp == other.armor?.currentHp &&
        armor?.maxHp == other.armor?.maxHp &&
        scrollSpell?.id == other.scrollSpell?.id;
  }

  BackpackItem singleCopy() => BackpackItem(
        name: name,
        description: description,
        kind: kind,
        sellValue: sellValue,
        weapon: weapon,
        armor: armor,
        scrollSpell: scrollSpell,
        quantity: 1,
      );
}
