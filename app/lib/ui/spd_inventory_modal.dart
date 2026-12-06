import 'package:flutter/material.dart';
import '../data/item_visuals.dart';
import '../data/models.dart';
import '../engine/game_state.dart';

/// Janela de Inventário no estilo clássico do Shattered Pixel Dungeon:
/// - 6 slots de equipamento com sprites 16x16 ÚNICOS (Arma + 5 peças de Armadura)
/// - Grade 5x6 (30 slots) com stack infinito (badge xN)
/// - Destaque visual de encantamento/modificador (glow + badge) e descrição mecânica explícita.
class SpdInventoryModal extends StatefulWidget {
  final NoteQuestGameState state;

  const SpdInventoryModal({super.key, required this.state});

  @override
  State<SpdInventoryModal> createState() => _SpdInventoryModalState();
}

class _SpdInventoryModalState extends State<SpdInventoryModal> {
  static const List<(String, String)> _armorSlots = [
    ('elmo', 'Elmo'),
    ('peitoral', 'Peitoral'),
    ('ombreiras', 'Ombreiras'),
    ('braceletes', 'Braceletes'),
    ('botas', 'Botas'),
  ];

  Color _borderForItem(BackpackItem item, EnchantmentVisual? enchant) {
    if (enchant != null) return enchant.glowColor;
    return switch (item.kind) {
      'magic' || 'wonder' => const Color(0xFFBA68C8),
      'potion_hp' || 'potion_mana' => const Color(0xFFE57373),
      'provision' => const Color(0xFF81C784),
      'scroll' => const Color(0xFF64B5F6),
      'treasure' => const Color(0xFFFFD54F),
      'weapon' || 'armor' => const Color(0xFF90A4AE),
      _ => const Color(0xFF5A4E6E),
    };
  }

  Widget _pixelImg(String path, {double size = 28, EnchantmentVisual? enchant}) {
    final img = Image.asset(
      path,
      width: size,
      height: size,
      filterQuality: FilterQuality.none,
      fit: BoxFit.contain,
    );
    if (enchant == null) return img;

    // Efeito visual de encantamento / modificador (aura luminosa + brilho sutil)
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            enchant.glowColor.withValues(alpha: 0.45),
            enchant.glowColor.withValues(alpha: 0.0),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: enchant.glowColor.withValues(alpha: 0.55),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
      child: img,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final weaponEnchant = ItemVisuals.detectEnchantment(
      s.equippedWeapon.name,
      s.equippedWeapon.special,
    );

    return Dialog(
      backgroundColor: const Color(0xFF1A1624),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0xFF6A5C82), width: 2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Cabeçalho estilo SPD
                Row(
                  children: [
                    _pixelImg('assets/images/ui/item_bag.png', size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Mochila & Equipamento (${s.backpack.length}/${NoteQuestGameState.maxBackpackSlots})',
                        style: const TextStyle(
                          color: Color(0xFFFFCA28),
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    ),
                  ],
                ),
                const Divider(color: Color(0xFF3F3552), height: 12),

                // EQUIPADOS (Arma + 5 Peças de Armadura — cada um com sprite único!)
                const Text(
                  'EQUIPADO',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 6),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 1.55,
                  children: [
                    // Slot Arma com sprite único + glow se encantada (ou Chifre do Rinoceróide)
                    _buildEquipSlot(
                      label: s.race.id == 'rinoceroide' && s.useHornAttack
                          ? 'Chifre (Rinoceróide)'
                          : s.equippedWeapon.name,
                      sub: s.race.id == 'rinoceroide' && s.useHornAttack
                          ? '1d6 • Natural'
                          : '${s.equippedWeapon.damage}${s.equippedWeapon.twoHanded ? " 2M" : ""}',
                      asset: ItemVisuals.weaponAsset(s.equippedWeapon.name),
                      occupied: true,
                      enchant: s.race.id == 'rinoceroide' && s.useHornAttack ? null : weaponEnchant,
                      borderColor: s.race.id == 'rinoceroide' && s.useHornAttack
                          ? const Color(0xFF81C784)
                          : (weaponEnchant?.glowColor ?? const Color(0xFFFFB74D)),
                      onTap: () => _showWeaponInspectDialog(s.equippedWeapon, weaponEnchant),
                    ),
                    // 5 Slots de Armadura (cada peça com sprite único!)
                    for (final (slotId, slotName) in _armorSlots)
                      _buildArmorSlot(s, slotId, slotName),
                  ],
                ),

                if (s.hasLantern ||
                    s.hasMasterKey ||
                    s.heroClass.id == 'ferreiro' ||
                    s.race.id == 'rinoceroide') ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (s.hasLantern)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: const Color(0xFF2B243B),
                          avatar: _pixelImg('assets/images/ui/item_lantern.png', size: 16),
                          label: const Text('Lamparina (Mãos Livres)', style: TextStyle(fontSize: 11)),
                        ),
                      if (s.hasMasterKey)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: const Color(0xFF2B243B),
                          avatar: _pixelImg('assets/images/ui/item_master_key.png', size: 16),
                          label: const Text('Chave-Mestra', style: TextStyle(fontSize: 11)),
                        ),
                      if (s.heroClass.id == 'ferreiro')
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: const Color(0xFF3A2418),
                          side: const BorderSide(color: Color(0xFFFFB74D)),
                          avatar: _pixelImg('assets/images/ui/equip_hammer.png', size: 16),
                          label: Text(
                            'Forjar Armaduras (1 Tocha)',
                            style: TextStyle(
                              fontSize: 11,
                              color: s.torches > 0 && s.equippedArmor.isNotEmpty
                                  ? Colors.amberAccent
                                  : Colors.white38,
                            ),
                          ),
                          onPressed: s.torches > 0 && s.equippedArmor.isNotEmpty
                              ? () {
                                  s.ferreiroRepairArmorWithTorch();
                                  setState(() {});
                                }
                              : null,
                        ),
                      if (s.race.id == 'rinoceroide')
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: s.useHornAttack
                              ? const Color(0xFF1F3826)
                              : const Color(0xFF2B243B),
                          side: BorderSide(
                            color: s.useHornAttack
                                ? const Color(0xFF81C784)
                                : const Color(0xFF6A5C82),
                          ),
                          avatar: _pixelImg('assets/images/sprites/race_rinoceroide.png', size: 16),
                          label: Text(
                            s.useHornAttack ? 'Ataque: Chifre (1d6)' : 'Ataque: Arma Equipada',
                            style: const TextStyle(fontSize: 11, color: Colors.white),
                          ),
                          onPressed: () {
                            s.toggleRhinoHornAttack();
                            setState(() {});
                          },
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 10),
                const Text(
                  'MOCHILA 5×6 (ITENS IGUAIS EMPILHAM INFINITAMENTE)',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 6),

                // GRADE 5 COLUNAS × 6 LINHAS = 30 SLOTS (EXATO ESTILO SPD!)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: NoteQuestGameState.maxBackpackSlots,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 5,
                    crossAxisSpacing: 5,
                    childAspectRatio: 1.0,
                  ),
                  itemBuilder: (_, idx) {
                    if (idx >= s.backpack.length) {
                      return Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF120F1A),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFF2B243B)),
                        ),
                      );
                    }
                    final item = s.backpack[idx];
                    final enchant = ItemVisuals.detectEnchantment(item.name, item.description);
                    final borderColor = _borderForItem(item, enchant);

                    return InkWell(
                      onTap: () => _showItemInspectDialog(idx, item, enchant),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: enchant != null
                              ? enchant.glowColor.withValues(alpha: 0.14)
                              : const Color(0xFF241E33),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: borderColor,
                            width: enchant != null ? 2.0 : 1.3,
                          ),
                          boxShadow: enchant != null
                              ? [
                                  BoxShadow(
                                    color: enchant.glowColor.withValues(alpha: 0.35),
                                    blurRadius: 6,
                                  ),
                                ]
                              : null,
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            _pixelImg(
                              ItemVisuals.itemAsset(item),
                              size: 30,
                              enchant: enchant,
                            ),
                            // Badge de Stack (x2, x10, etc.)
                            if (item.quantity > 1)
                              Positioned(
                                left: 0,
                                top: 0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: Colors.black87,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    'x${item.quantity}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            // Indicador de encantamento no canto superior direito
                            if (enchant != null)
                              Positioned(
                                right: 1,
                                top: 1,
                                child: Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: enchant.glowColor,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(color: enchant.glowColor, blurRadius: 4),
                                    ],
                                  ),
                                ),
                              ),
                            if (item.sellValue != null)
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 3),
                                  color: Colors.black87,
                                  child: Text(
                                    '${item.sellValue}\$',
                                    style: const TextStyle(
                                      color: Colors.amberAccent,
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 10),
                Text(
                  'Raça: ${s.race.advantage}\nClasse: ${s.heroClass.advantage}',
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildArmorSlot(NoteQuestGameState s, String slotId, String slotName) {
    final piece = s.equippedArmor[slotId];
    final enchant = piece != null
        ? ItemVisuals.detectEnchantment(piece.name, piece.special)
        : null;
    return _buildEquipSlot(
      label: piece?.name ?? slotName,
      sub: piece != null ? '${piece.currentHp}/${piece.maxHp} PV' : 'Vazio',
      asset: ItemVisuals.armorAsset(slotId, piece?.name ?? slotName),
      occupied: piece != null,
      enchant: enchant,
      borderColor: enchant?.glowColor ??
          (piece != null ? const Color(0xFF64B5F6) : const Color(0xFF332C44)),
      onTap: piece == null ? null : () => _showArmorInspectDialog(slotId, piece, enchant),
    );
  }

  Widget _buildEquipSlot({
    required String label,
    required String sub,
    required String asset,
    required bool occupied,
    required Color borderColor,
    EnchantmentVisual? enchant,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: enchant != null
              ? enchant.glowColor.withValues(alpha: 0.14)
              : (occupied ? const Color(0xFF251F35) : const Color(0xFF13101B)),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: borderColor, width: enchant != null ? 1.8 : 1.2),
          boxShadow: enchant != null
              ? [BoxShadow(color: enchant.glowColor.withValues(alpha: 0.35), blurRadius: 6)]
              : null,
        ),
        child: Row(
          children: [
            Opacity(
              opacity: occupied ? 1.0 : 0.25,
              child: _pixelImg(asset, size: 24, enchant: enchant),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: enchant != null
                          ? enchant.glowColor
                          : (occupied ? Colors.white : Colors.white38),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: occupied ? Colors.amberAccent : Colors.white24,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnchantmentBox(EnchantmentVisual enchant) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: enchant.glowColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: enchant.glowColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ENCANTAMENTO: ${enchant.badge}',
            style: TextStyle(
              color: enchant.glowColor,
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            enchant.effectText,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
      ),
    );
  }

  void _showItemInspectDialog(int index, BackpackItem item, EnchantmentVisual? enchant) {
    final isEquip = item.weapon != null || item.armor != null;
    final isConsumable = item.kind == 'potion_hp' ||
        item.kind == 'potion_mana' ||
        item.kind == 'provision' ||
        item.kind == 'scroll' ||
        item.name.toLowerCase().contains('fúria') ||
        item.name.toLowerCase().contains('sorte');

    final primaryLabel = isEquip
        ? 'EQUIPAR'
        : (item.kind == 'provision'
            ? 'COMER (+3 PV)'
            : (item.kind == 'scroll' ? 'LER' : (isConsumable ? 'BEBER / USAR' : 'INSPECIONAR')));

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E192B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: _borderForItem(item, enchant), width: 1.8),
        ),
        title: Row(
          children: [
            _pixelImg(ItemVisuals.itemAsset(item), size: 28, enchant: enchant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${item.name}${item.quantity > 1 ? " (x${item.quantity})" : ""}',
                style: TextStyle(
                  color: enchant?.glowColor ?? Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.description,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            if (enchant != null) _buildEnchantmentBox(enchant),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.state.dropBackpackItem(index);
              setState(() {});
            },
            child: const Text('LARGAR 1', style: TextStyle(color: Colors.redAccent)),
          ),
          if (isEquip || isConsumable)
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                widget.state.useBackpackItem(index);
                setState(() {});
              },
              child: Text(primaryLabel),
            ),
        ],
      ),
    );
  }

  void _showWeaponInspectDialog(WeaponDef weapon, EnchantmentVisual? enchant) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E192B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: enchant?.glowColor ?? const Color(0xFFFFB74D), width: 1.5),
        ),
        title: Row(
          children: [
            _pixelImg(ItemVisuals.weaponAsset(weapon.name), size: 28, enchant: enchant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                weapon.name,
                style: TextStyle(color: enchant?.glowColor ?? Colors.amberAccent, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Dano: ${weapon.damage}\n'
              '${weapon.twoHanded ? "Arma de Duas Mãos (precisa de Lamparina/Luz extra).\n" : "Arma de Uma Mão.\n"}'
              '${weapon.special ?? ""}',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            if (enchant != null) _buildEnchantmentBox(enchant),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  void _showArmorInspectDialog(String slotId, ArmorDef piece, EnchantmentVisual? enchant) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E192B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: enchant?.glowColor ?? const Color(0xFF64B5F6), width: 1.5),
        ),
        title: Row(
          children: [
            _pixelImg(ItemVisuals.armorAsset(slotId, piece.name), size: 28, enchant: enchant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                piece.name,
                style: TextStyle(color: enchant?.glowColor ?? Colors.white, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Durabilidade: ${piece.currentHp}/${piece.maxHp} PV\n'
              'Slot: ${piece.slot}\n'
              '${piece.special ?? ""}',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            if (enchant != null) _buildEnchantmentBox(enchant),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.state.unequipArmor(slotId);
              setState(() {});
            },
            child: const Text('DESEQUIPAR'),
          ),
        ],
      ),
    );
  }
}
