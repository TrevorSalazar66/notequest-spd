import 'package:flutter/material.dart';
import 'data/notequest_repository.dart';
import 'engine/game_state.dart';
import 'ui/creation_screen.dart';
import 'ui/game_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NoteQuestSpdApp());
}

class NoteQuestSpdApp extends StatelessWidget {
  const NoteQuestSpdApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NoteQuest SPD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD4A017),
          brightness: Brightness.dark,
        ),
      ),
      home: const _BootstrapScreen(),
    );
  }
}

class _BootstrapScreen extends StatefulWidget {
  const _BootstrapScreen();

  @override
  State<_BootstrapScreen> createState() => _BootstrapScreenState();
}

class _BootstrapScreenState extends State<_BootstrapScreen> {
  NoteQuestGameState? _state;
  String? _error;
  bool _inGame = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final repo = await NoteQuestRepository.loadFromAssets();
      final state = NoteQuestGameState(repo: repo);
      await state.loadPersistentMeta();
      if (mounted) {
        setState(() => _state = state);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Erro ao carregar dados do NoteQuest:\n$_error'),
          ),
        ),
      );
    }
    if (_state == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF0E0C12),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Carregando grimório do NoteQuest...'),
            ],
          ),
        ),
      );
    }
    if (!_inGame) {
      return CreationScreen(
        state: _state!,
        onEnterDungeon: () => setState(() => _inGame = true),
      );
    }
    return GameScreen(
      state: _state!,
      onReturnToMenu: () => setState(() => _inGame = false),
    );
  }
}
