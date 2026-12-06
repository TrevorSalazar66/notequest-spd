import 'package:flutter/material.dart';
import '../data/models.dart';
import '../engine/game_state.dart';

/// Janela de Inventário, Equipáveis (Arma + 5 Peças de Armadura) e Consumíveis
/// no estilo visual clássico do Shattered Pixel Dungeon.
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

  String _assetForItem(BackpackItem item) {
    final n = item.name.toLowerCase();
    if (n.contains('lamparina')) return 'assets/images/ui/item_lantern.png';
    if (n.contains('chave')) return 'assets/images/ui/item_master_key.png';
    if (n.contains('coroa')) return 'assets/images/ui/item_crown.png';
    if (n.contains('fúria')) return 'assets/images/ui/item_elixir_fury.png';
    if (n.contains('sorte')) return 'assets/images/ui/item_elixir_luck.png';
    if (n.contains('jóia') || n.contains('safira') || n.contains('rubi')) {
      return 'assets/images/ui/item_gem.png';
    }
    return switch (item.kind) {
      'potion_hp' || 'potion_mana' => 'assets/images/ui/item_potion.png',
      'scroll' => 'assets/images/ui/item_scroll.png',
      'weapon' => 'assets/images/ui/item_sword.png',
      'armor' => 'assets/images/ui/item_armor.png',
      _ => 'assets/images/ui/item_coin.png',
    };
  }

  Color _borderForItem(BackpackItem item) {
    return switch (item.kind) {
      'magic' || 'wonder' => const Color(0xFFBA68C8),
      'potion_hp' || 'potion_mana' => const Color(0xFFE57373),
      'scroll' => const Color(0xFF64B5F6),
      'treasure' => const Color(0xFFFFD54F),
      'weapon' || 'armor' => const Color(0xFF90A4AE),
      _ => const Color(0xFF5A4E6E),
    };
  }

  Widget _pixelImg(String path, {double size = 28}) {
    return Image.asset(
      path,
      width: size,
      height: size,
      filterQuality: FilterQuality.none,
      fit: BoxFit.contain,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;

    return Dialog(
      backgroundColor: const Color(0xFF1A1624),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Color(0xFF6A5C82), width: 2),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Título estilo SPD
                Row(
                  children: [
                    _pixelImg('assets/images/ui/item_bag.png', size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Mochila & Equipamento (${s.backpack.length}/10)',
                        style: const TextStyle(
                          color: Color(0xFFFFCA28),
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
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
                const Divider(color: Color(0xFF3F3552), height: 14),

                // EQUIPADOS (Arma + 5 Peças de Armadura)
                const Text(
                  'EQUIPADO',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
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
                    // Slot Arma
                    _buildEquipSlot(
                      label: s.equippedWeapon.name,
                      sub: '${s.equippedWeapon.damage}${s.equippedWeapon.twoHanded ? " 2M" : ""}',
                      asset: 'assets/images/ui/item_sword.png',
                      occupied: true,
                      borderColor: const Color(0xFFFFB74D),
                      onTap: () => _showMessage(
                        s.equippedWeapon.name,
                        'Dano: ${s.equippedWeapon.damage}\n'
                        '${s.equippedWeapon.twoHanded ? "Duas Mãos (precisa de Lamparina/Luz extra).\n" : ""}'
                        '${s.equippedWeapon.special ?? "Arma equipada atualmente."}',
                      ),
                    ),
                    // 5 Slots de Armadura do NoteQuest
                    for (final (slotId, slotName) in _armorSlots)
                      _buildArmorSlot(s, slotId, slotName),
                  ],
                ),

                // Relíquias passivas ativas
                if (s.hasLantern || s.hasMasterKey) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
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
                    ],
                  ),
                ],

                const SizedBox(height: 12),
                const Text(
                  'MOCHILA (TOQUE PARA USAR / EQUIPAR / LARGAR)',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 6),

                // GRADE 5x2 DE 10 SLOTS (EXATO ESTILO SPD!)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 10,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 1.0,
                  ),
                  itemBuilder: (_, idx) {
                    if (idx >= s.backpack.length) {
                      return Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF120F1A),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFF2F2840)),
                        ),
                      );
                    }
                    final item = s.backpack[idx];
                    return InkWell(
                      onTap: () => _showItemInspectDialog(idx, item),
                      borderRadius: BorderRadius.circular(4),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF241E33),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: _borderForItem(item), width: 1.5),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            _pixelImg(_assetForItem(item), size: 32),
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
                                      fontSize: 9,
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
    return _buildEquipSlot(
      label: piece?.name ?? slotName,
      sub: piece != null ? '${piece.currentHp}/${piece.maxHp} PV' : 'Vazio',
      asset: 'assets/images/ui/item_armor.png',
      occupied: piece != null,
      borderColor: piece != null ? const Color(0xFF64B5F6) : const Color(0xFF332C44),
      onTap: piece == null
          ? null
          : () => _showArmorInspectDialog(slotId, piece),
    );
  }

  Widget _buildEquipSlot({
    required String label,
    required String sub,
    required String asset,
    required bool occupied,
    required Color borderColor,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: occupied ? const Color(0xFF251F35) : const Color(0xFF13101B),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: borderColor, width: 1.3),
        ),
        child: Row(
          children: [
            Opacity(
              opacity: occupied ? 1.0 : 0.25,
              child: _pixelImg(asset, size: 22),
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
                      color: occupied ? Colors.white : Colors.white38,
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

  void _showItemInspectDialog(int index, BackpackItem item) {
    final isEquip = item.weapon != null || item.armor != null;
    final isConsumable = item.kind == 'potion_hp' ||
        item.kind == 'potion_mana' ||
        item.kind == 'scroll' ||
        item.name.toLowerCase().contains('fúria') ||
        item.name.toLowerCase().contains('sorte');

    final primaryLabel = isEquip
        ? 'EQUIPAR'
        : (item.kind == 'scroll' ? 'LER' : (isConsumable ? 'BEBER / USAR' : 'INSPECIONAR'));

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E192B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: _borderForItem(item), width: 1.5),
        ),
        title: Row(
          children: [
            _pixelImg(_assetForItem(item), size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                item.name,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ],
        ),
        content: Text(
          item.description,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              widget.state.dropBackpackItem(index);
              setState(() {});
            },
            child: const Text('LARGAR', style: TextStyle(color: Colors.redAccent)),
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

  void _showArmorInspectDialog(String slotId, ArmorDef piece) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E192B),
        title: Text(piece.name, style: const TextStyle(color: Colors.white)),
        content: Text(
          'Durabilidade: ${piece.currentHp}/${piece.maxHp} PV\n'
          'Slot: ${piece.slot}\n'
          '${piece.special ?? ""}',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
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

  void _showMessage(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E192B),
        title: Text(title, style: const TextStyle(color: Colors.amberAccent)),
        content: Text(body, style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }
}
