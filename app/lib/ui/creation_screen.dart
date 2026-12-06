import 'dart:math';
import 'package:flutter/material.dart';
import '../data/models.dart';
import '../engine/game_state.dart';

/// Tela inicial de criação de personagem (rolar ou escolher Raça, Classe e Masmorra)
/// + botão para continuar run salva e visualizar o Cemitério de Personagens.
class CreationScreen extends StatefulWidget {
  final NoteQuestGameState state;
  final VoidCallback onEnterDungeon;

  const CreationScreen({
    super.key,
    required this.state,
    required this.onEnterDungeon,
  });

  @override
  State<CreationScreen> createState() => _CreationScreenState();
}

class _CreationScreenState extends State<CreationScreen> {
  final TextEditingController _nameController = TextEditingController(text: 'Aventureiro');
  late RaceDef _selectedRace;
  late ClassDef _selectedClass;
  late DungeonDef _selectedDungeon;
  bool _showDeadlyDungeons = true;
  final Random _rng = Random();

  @override
  void initState() {
    super.initState();
    _rollAll();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _rollAll() {
    final repo = widget.state.repo;
    final dice = widget.state.dice;
    _selectedRace = repo.raceBy2d6(dice.rollNd6(2));
    _selectedClass = repo.classBy2d6(dice.rollNd6(2));
    _selectedDungeon = _showDeadlyDungeons
        ? repo.randomDungeon(_rng)
        : (repo.dungeonsById[repo.dungeonTypeByRoll[dice.d6()]] ?? repo.basicDungeons.first);
  }

  String _spriteForRace(RaceDef r) {
    return switch (r.id) {
      'elfo' => 'assets/images/sprites/race_elfo.png',
      'anao' => 'assets/images/sprites/race_anao.png',
      'fada' => 'assets/images/sprites/race_fada.png',
      'gnomo' => 'assets/images/sprites/race_gnomo.png',
      'pequenino' => 'assets/images/sprites/race_pequenino.png',
      'vagaloide' => 'assets/images/sprites/race_vagaloide.png',
      'rinoceroide' => 'assets/images/sprites/race_rinoceroide.png',
      'homem_gosma' => 'assets/images/sprites/race_homem_gosma.png',
      'meio_dragao' => 'assets/images/sprites/race_meio_dragao.png',
      'povo_gato' => 'assets/images/sprites/race_povo_gato.png',
      _ => 'assets/images/sprites/hero_warrior.png',
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final repo = s.repo;
    final dungeons = _showDeadlyDungeons
        ? repo.dungeonsById.values.toList()
        : repo.basicDungeons;

    if (!dungeons.contains(_selectedDungeon)) {
      _selectedDungeon = dungeons.first;
    }

    final totalHp = _selectedRace.hp + _selectedClass.hpBonus;

    return Scaffold(
      backgroundColor: const Color(0xFF0E0C12),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/images/ui/item_torch.png',
                        width: 28,
                        height: 28,
                        filterQuality: FilterQuality.none,
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'NOTEQUEST SPD',
                        style: TextStyle(
                          color: Color(0xFFFFCA28),
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Image.asset(
                        'assets/images/ui/item_sword.png',
                        width: 28,
                        height: 28,
                        filterQuality: FilterQuality.none,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'RPG Solo Roguelike • Motor 16×16 Data-Driven',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  const SizedBox(height: 16),

                  // Continuar Run Salva
                  if (s.hasSavedRun) ...[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF2E7D32),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () async {
                        final ok = await s.resumeSavedRun();
                        if (ok) widget.onEnterDungeon();
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Continuar Run Salva no Navegador'),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Cartão de Preview do Personagem
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A1624),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF5A4E6E)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF110E18),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFF3E3550)),
                              ),
                              child: Image.asset(
                                _spriteForRace(_selectedRace),
                                filterQuality: FilterQuality.none,
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextField(
                                controller: _nameController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: const InputDecoration(
                                  labelText: 'Nome do Aventureiro',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Rolar tudo (2d6 / 3d6)',
                              onPressed: () => setState(_rollAll),
                              icon: const Icon(Icons.casino, color: Colors.amberAccent),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Raça
                        DropdownButtonFormField<RaceDef>(
                          value: _selectedRace,
                          dropdownColor: const Color(0xFF211C2D),
                          decoration: const InputDecoration(
                            labelText: 'Raça (2d6)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: repo.basicRaces
                              .map((r) => DropdownMenuItem(
                                    value: r,
                                    child: Text('${r.name} (${r.hp} PV)'),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedRace = v);
                          },
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Vantagem Racial: ${_selectedRace.advantage}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 12),

                        // Classe Básica
                        DropdownButtonFormField<ClassDef>(
                          value: _selectedClass,
                          dropdownColor: const Color(0xFF211C2D),
                          decoration: const InputDecoration(
                            labelText: 'Classe Básica (2d6)',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: repo.basicClasses
                              .map((c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(
                                      '${c.name} (+${c.hpBonus} PV • ${c.startingWeapon.name} ${c.startingWeapon.damage})',
                                    ),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedClass = v);
                          },
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Vantagem de Classe: ${_selectedClass.advantage}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 12),

                        // Masmorra
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<DungeonDef>(
                                value: _selectedDungeon,
                                dropdownColor: const Color(0xFF211C2D),
                                decoration: const InputDecoration(
                                  labelText: 'Masmorra',
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                ),
                                items: dungeons
                                    .map((d) => DropdownMenuItem(
                                          value: d,
                                          child: Text(
                                            '${d.name}${d.category == "mortal" ? " [Mortal]" : ""}',
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _selectedDungeon = v);
                                },
                              ),
                            ),
                          ],
                        ),
                        SwitchListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Incluir as 9 Masmorras Mortais',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          value: _showDeadlyDungeons,
                          onChanged: (v) => setState(() => _showDeadlyDungeons = v),
                        ),
                        const Divider(color: Colors.white24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'PV Inicial: $totalHp • Tochas: 10',
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Arma: ${_selectedClass.startingWeapon.name}',
                              style: const TextStyle(color: Colors.white70, fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () {
                      s.startNewRun(
                        name: _nameController.text,
                        fixedRace: _selectedRace,
                        fixedClass: _selectedClass,
                        fixedDungeon: _selectedDungeon,
                      );
                      widget.onEnterDungeon();
                    },
                    icon: const Icon(Icons.explore),
                    label: const Text('Entrar na Masmorra'),
                  ),

                  if (s.cemetery.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => _showCemeteryDialog(s),
                      icon: Image.asset(
                        'assets/images/ui/ui_skull.png',
                        width: 16,
                        height: 16,
                        filterQuality: FilterQuality.none,
                      ),
                      label: Text('Cemitério de Personagens (${s.cemetery.length})'),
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

  void _showCemeteryDialog(NoteQuestGameState s) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1624),
        title: const Text('Cemitério de Personagens', style: TextStyle(color: Colors.white)),
        content: SizedBox(
          width: 360,
          height: 300,
          child: ListView.builder(
            itemCount: s.cemetery.length,
            itemBuilder: (_, i) {
              final c = s.cemetery[i];
              return ListTile(
                dense: true,
                leading: Image.asset(
                  'assets/images/ui/ui_skull.png',
                  width: 18,
                  height: 18,
                  filterQuality: FilterQuality.none,
                ),
                title: Text('${c.heroName} (${c.raceAndClass})', style: const TextStyle(color: Colors.white)),
                subtitle: Text('${c.dungeonName} — ${c.causeOfDeath}', style: const TextStyle(color: Colors.white60, fontSize: 11)),
              );
            },
          ),
        ),
      ),
    );
  }
}
