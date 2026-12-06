import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../engine/game_state.dart';
import '../game/notequest_flame_game.dart';
import 'spd_inventory_modal.dart';

class GameScreen extends StatefulWidget {
  final NoteQuestGameState state;
  final VoidCallback? onReturnToMenu;

  const GameScreen({
    super.key,
    required this.state,
    this.onReturnToMenu,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final NoteQuestFlameGame _flameGame;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _flameGame = NoteQuestFlameGame(state: widget.state);
    widget.state.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onStateChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  Widget _pixelIcon(String assetPath, {double size = 18}) {
    return Image.asset(
      assetPath,
      width: size,
      height: size,
      filterQuality: FilterQuality.none,
      fit: BoxFit.contain,
    );
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      widget.state.moveByDelta(0, -1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      widget.state.moveByDelta(0, 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      widget.state.moveByDelta(-1, 0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) {
      widget.state.moveByDelta(1, 0);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKey,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0C12),
        body: SafeArea(
          child: Stack(
            children: [
              // Canvas Flame com Tileset 16x16 real (isolado em RepaintBoundary)
              Positioned.fill(
                child: RepaintBoundary(
                  child: GameWidget(game: _flameGame),
                ),
              ),

              // HUD Superior (estilo SPD com ícones pixel art)
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: _buildTopHud(s),
              ),

              // Controles de Zoom (+ / - / Centralizar) estilo SPD
              Positioned(
                top: 96,
                right: 10,
                child: Column(
                  children: [
                    _zoomBtn(Icons.add, () => _flameGame.adjustZoom(0.15)),
                    const SizedBox(height: 4),
                    _zoomBtn(Icons.remove, () => _flameGame.adjustZoom(-0.15)),
                    const SizedBox(height: 4),
                    _zoomBtn(Icons.my_location, _flameGame.recenterCamera),
                  ],
                ),
              ),

              // Log recente + Barra de Ações Inferior
              Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLogPreview(s),
                    const SizedBox(height: 6),
                    _buildActionBar(s),
                  ],
                ),
              ),

              if (s.pendingDoorChoice != null) _buildLockedDoorOverlay(s),
              if (s.pendingRoomEvent != null) _buildRoomEventOverlay(s),
              if (s.status == RunStatus.inCity) _buildCityOverlay(s),
              if (s.status == RunStatus.dead || s.status == RunStatus.victory)
                _buildEndOverlay(s),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHud(NoteQuestGameState s) {
    final hpRatio = (s.hp / s.maxHp).clamp(0.0, 1.0);
    final lowTorches = s.torches <= 2 && !s.hasLantern;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xE6181421),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF5A4E6E), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${s.heroName} • ${s.race.name} ${s.heroClass.name}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                'Nível ${s.currentDepth} • ${s.dungeon.name}',
                style: const TextStyle(color: Color(0xFFFFCA28), fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _pixelIcon('assets/images/ui/ui_heart.png', size: 18),
              const SizedBox(width: 6),
              Expanded(
                flex: 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      LinearProgressIndicator(
                        value: hpRatio,
                        minHeight: 16,
                        backgroundColor: const Color(0xFF3A1A1A),
                        valueColor: const AlwaysStoppedAnimation(Color(0xFFC62828)),
                      ),
                      Text(
                        '${s.hp}/${s.maxHp}${s.totalArmorHp > 0 ? " (+${s.totalArmorHp})" : ""}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _statChip(
                assetPath: 'assets/images/ui/item_torch.png',
                label: s.hasLantern ? 'Lamp' : '${s.torches}/10',
                color: lowTorches ? Colors.redAccent : Colors.orangeAccent,
              ),
              const SizedBox(width: 6),
              _statChip(
                assetPath: 'assets/images/ui/item_coin.png',
                label: '${s.coins}',
                color: Colors.amberAccent,
              ),
              const SizedBox(width: 6),
              _statChip(
                assetPath: 'assets/images/ui/item_key.png',
                label: s.hasMasterKey ? 'M' : '${s.keys}',
                color: Colors.lightBlueAccent,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statChip({required String assetPath, required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF262033),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF3F3652)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pixelIcon(assetPath, size: 16),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildLogPreview(NoteQuestGameState s) {
    final lines = s.combatLog.take(3).toList();
    return GestureDetector(
      onTap: () => _showFullLogDialog(s),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xD9120F1A),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFF3B324D)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: lines.isEmpty
              ? const [
                  Text(
                    'Toque em um tile ou porta para explorar.',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ]
              : lines
                  .asMap()
                  .entries
                  .map(
                    (e) => Text(
                      e.value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: e.key == 0 ? Colors.white : Colors.white60,
                        fontSize: 12,
                      ),
                    ),
                  )
                  .toList(),
        ),
      ),
    );
  }

  Widget _buildActionBar(NoteQuestGameState s) {
    final secretHint = s.currentRoomCanHaveSecret;
    final potionIdx = s.backpack.indexWhere((i) => i.kind == 'potion_hp');
    final provisionIdx = s.backpack.indexWhere((i) => i.kind == 'provision');
    final ferreiroCanRepair = s.heroClass.id == 'ferreiro' &&
        s.torches > 0 &&
        s.equippedArmor.values.any((a) => a.currentHp < a.maxHp);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xF0181421),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF5A4E6E), width: 1.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _actionPixelBtn(
            'assets/images/ui/item_torch.png',
            'Secreta',
            () => s.searchSecretPassage(),
            highlight: secretHint,
          ),
          _actionPixelBtn(
            'assets/images/vfx/trap_blade.png',
            'Desarmar',
            () => s.disarmTrapsInRoom(),
          ),
          _actionIconBtn(Icons.visibility_off, 'Furtivo', () => s.attemptStealth()),
          if (ferreiroCanRepair)
            _actionPixelBtn(
              'assets/images/ui/equip_hammer.png',
              'Forjar',
              () => s.ferreiroRepairArmorWithTorch(),
              highlight: true,
            ),
          if (potionIdx != -1)
            _actionPixelBtn(
              'assets/images/ui/item_potion.png',
              'Poção',
              () => s.useBackpackItem(potionIdx),
              highlight: s.hp <= s.maxHp ~/ 2,
            )
          else if (provisionIdx != -1)
            _actionPixelBtn(
              'assets/images/ui/item_provision.png',
              'Comer',
              () => s.useBackpackItem(provisionIdx),
              highlight: s.hp <= s.maxHp - 3,
            ),
          _actionPixelBtn('assets/images/ui/item_scroll.png', 'Magias', () => _showSpellsDialog(s)),
          _actionPixelBtn('assets/images/ui/item_bag.png', 'Mochila', () => _showBackpackDialog(s)),
          _actionPixelBtn('assets/images/ui/item_coin.png', 'Cidade', () => s.travelToCity()),
          _actionIconBtn(
            Icons.home,
            'Menu',
            () => widget.onReturnToMenu != null ? widget.onReturnToMenu!() : s.startNewRun(),
          ),
        ],
      ),
    );
  }

  Widget _zoomBtn(IconData icon, VoidCallback onTap) {
    return Material(
      color: const Color(0xCC181421),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: const BorderSide(color: Color(0xFF4B4060)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 18, color: Colors.white70),
        ),
      ),
    );
  }

  Widget _actionPixelBtn(
    String assetPath,
    String label,
    VoidCallback onTap, {
    bool highlight = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: highlight
            ? BoxDecoration(
                color: const Color(0x33FFCA28),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.amberAccent),
              )
            : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _pixelIcon(assetPath, size: 20),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: highlight ? Colors.amberAccent : Colors.white70,
                fontSize: 10,
                fontWeight: highlight ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionIconBtn(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: const Color(0xFFE0D7F5), size: 22),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomEventOverlay(NoteQuestGameState s) {
    final ev = s.pendingRoomEvent!;
    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      child: Card(
        color: const Color(0xFF1F1A2C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFF7B68A0), width: 1.5),
        ),
        margin: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _pixelIcon(ev.iconAsset, size: 28),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        ev.title,
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  ev.description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: ev.choices
                      .map(
                        (c) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: c.id == 'leave'
                              ? OutlinedButton(
                                  onPressed: () => s.resolveRoomEvent(c.id),
                                  child: Text(c.label),
                                )
                              : FilledButton(
                                  onPressed: c.enabled
                                      ? () => s.resolveRoomEvent(c.id)
                                      : null,
                                  child: Text(c.label),
                                ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLockedDoorOverlay(NoteQuestGameState s) {
    final choice = s.pendingDoorChoice!;
    return Container(
      color: Colors.black54,
      alignment: Alignment.center,
      child: Card(
        color: const Color(0xFF211C2D),
        margin: const EdgeInsets.all(24),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _pixelIcon('assets/images/ui/item_key.png', size: 22),
                  const SizedBox(width: 8),
                  const Text(
                    'Porta Trancada',
                    style: TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(choice.message, style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (s.keys > 0 || s.hasMasterKey)
                    ElevatedButton(
                      onPressed: () => s.resolveLockedDoor('key'),
                      child: Text(s.hasMasterKey ? 'Usar Chave-Mestra' : 'Usar Chave (${s.keys})'),
                    ),
                  ElevatedButton(
                    onPressed: () => s.resolveLockedDoor('lockpick'),
                    child: Text(s.heroClass.id == 'chaveiro'
                        ? 'Abrir Fechadura (Grátis)'
                        : 'Abrir Fechadura (1 Tocha)'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade800),
                    onPressed: () => s.resolveLockedDoor('break'),
                    child: const Text('Quebrar Porta (Barulho!)'),
                  ),
                  TextButton(
                    onPressed: () => s.resolveLockedDoor('cancel'),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCityOverlay(NoteQuestGameState s) {
    return Container(
      color: Colors.black87,
      alignment: Alignment.center,
      child: Card(
        color: const Color(0xFF1F1B2B),
        margin: const EdgeInsets.all(20),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Cidade Segura',
                style: TextStyle(color: Colors.amber, fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Moedas: ${s.coins} • Tochas: ${s.torches}/10 • PV: ${s.hp}/${s.maxHp}',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton(
                    onPressed: s.coins >= 1 ? s.cityRest : null,
                    child: const Text('Descansar (1 moeda)'),
                  ),
                  ElevatedButton(
                    onPressed: s.coins >= 1 && s.torches < 10 ? s.cityBuyTorch : null,
                    child: const Text('Comprar Tocha (1 moeda)'),
                  ),
                  ElevatedButton(
                    onPressed: s.coins >= 1 && s.equippedArmor.isNotEmpty ? s.cityRepairArmor : null,
                    child: const Text('Consertar Armadura (1 moeda)'),
                  ),
                  ElevatedButton(
                    onPressed: () => _showSellDialog(s),
                    child: Text('Vender Itens (${s.backpack.length})'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: s.returnToDungeonFromCity,
                child: Text(
                  s.waitingForNextDungeon
                      ? 'Partir para Nova Masmorra Aleatória (1 Tocha)'
                      : 'Voltar à Masmorra (1 Tocha)',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEndOverlay(NoteQuestGameState s) {
    final isVictory = s.status == RunStatus.victory;
    return Container(
      color: Colors.black87,
      alignment: Alignment.center,
      child: Card(
        color: const Color(0xFF211B2B),
        margin: const EdgeInsets.all(24),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _pixelIcon(
                isVictory ? 'assets/images/ui/item_chest.png' : 'assets/images/ui/ui_skull.png',
                size: 40,
              ),
              const SizedBox(height: 8),
              Text(
                isVictory ? 'MASMORRA CONQUISTADA!' : 'VOCÊ MORREU',
                style: TextStyle(
                  color: isVictory ? Colors.amberAccent : Colors.redAccent,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isVictory
                    ? 'Você derrotou o chefe de ${s.dungeonTitle}!\n'
                      '${s.heroName} sobreviveu com ${s.hp}/${s.maxHp} PV e ${s.coins} moedas '
                      '(Masmorras vencidas: ${s.dungeonsCleared}).'
                    : (s.causeOfDeath ?? 'A escuridão venceu.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
              if (!isVictory && s.cemetery.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Cemitério de Personagens (${s.cemetery.length}):',
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
                ...s.cemetery.take(3).map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _pixelIcon('assets/images/ui/ui_skull.png', size: 14),
                            const SizedBox(width: 4),
                            Text(
                              '${c.heroName} (${c.raceAndClass}) - ${c.causeOfDeath}',
                              style: const TextStyle(color: Colors.white54, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
              const SizedBox(height: 16),
              if (isVictory)
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    ElevatedButton.icon(
                      onPressed: s.goToCityAfterVictory,
                      icon: _pixelIcon('assets/images/ui/item_coin.png', size: 18),
                      label: const Text('Ir para a Cidade'),
                    ),
                    FilledButton.icon(
                      onPressed: () => s.continueToNextDungeon(),
                      icon: _pixelIcon('assets/images/ui/item_torch.png', size: 18),
                      label: const Text('Ir direto para outra Masmorra'),
                    ),
                  ],
                )
              else
                FilledButton(
                  onPressed: () {
                    if (widget.onReturnToMenu != null) {
                      widget.onReturnToMenu!();
                    } else {
                      s.startNewRun();
                    }
                  },
                  child: const Text('Criar Novo Aventureiro'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSpellsDialog(NoteQuestGameState s) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF211C2D),
        title: Row(
          children: [
            _pixelIcon('assets/images/ui/item_scroll.png', size: 22),
            const SizedBox(width: 8),
            const Text('Magias', style: TextStyle(color: Colors.white)),
          ],
        ),
        content: SizedBox(
          width: 340,
          child: s.spells.isEmpty
              ? const Text('Você não conhece nenhuma magia.', style: TextStyle(color: Colors.white70))
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: s.spells
                      .map(
                        (slot) => ListTile(
                          title: Text(
                            '${slot.spell.name} (${slot.usesRemaining}/${slot.maxUses})',
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(slot.spell.effect, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                          trailing: ElevatedButton(
                            onPressed: slot.usesRemaining > 0
                                ? () {
                                    Navigator.pop(context);
                                    s.castSpell(slot);
                                  }
                                : null,
                            child: const Text('Usar'),
                          ),
                        ),
                      )
                      .toList(),
                ),
        ),
      ),
    );
  }

  void _showBackpackDialog(NoteQuestGameState s) {
    showDialog<void>(
      context: context,
      builder: (_) => SpdInventoryModal(state: s),
    );
  }

  String _iconForItem(String kind) {
    return switch (kind) {
      'potion_hp' || 'potion_mana' => 'assets/images/ui/item_potion.png',
      'scroll' => 'assets/images/ui/item_scroll.png',
      'weapon' => 'assets/images/ui/item_sword.png',
      'armor' => 'assets/images/ui/item_armor.png',
      _ => 'assets/images/ui/item_coin.png',
    };
  }

  void _showSellDialog(NoteQuestGameState s) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF211C2D),
        title: const Text('Vender na Cidade', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: 340,
          child: s.backpack.isEmpty
              ? const Text('Sem itens para vender.', style: TextStyle(color: Colors.white70))
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: s.backpack.asMap().entries.map(
                    (e) => ListTile(
                      dense: true,
                      leading: _pixelIcon(_iconForItem(e.value.kind), size: 20),
                      title: Text(e.value.name, style: const TextStyle(color: Colors.white)),
                      trailing: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          s.citySellItem(e.key);
                        },
                        child: const Text('Vender'),
                      ),
                    ),
                  ).toList(),
                ),
        ),
      ),
    );
  }

  void _showFullLogDialog(NoteQuestGameState s) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1624),
        title: const Text('Diário de Exploração', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: 420,
          height: 360,
          child: ListView.builder(
            itemCount: s.combatLog.length,
            itemBuilder: (_, i) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                '• ${s.combatLog[i]}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
