# NoteQuest SPD

Adaptação digital *data-driven* do RPG solo **NoteQuest** (Tiago Junges) utilizando um motor roguelike 2D inspirado em **Shattered Pixel Dungeon (SPD)**, construído em **Flutter Web + Flame**.

## Arquitetura
- `data/json/` — Regras, tabelas, raças, classes, magias, masmorras básicas/mortais e Mundo Expandido em formato JSON validado.
- `app/` — Aplicação Flutter Web + Flame:
  - `lib/data/` — Modelos tipados e repositório JSON (`NoteQuestRepository`).
  - `lib/engine/` — Motor roguelike em Dart puro (dados, grid 2D procedural, FOV/névoa de guerra, pathfinding A*, combate com os 14 traços de monstros, escuridão/tochas, cidade).
  - `lib/game/` — Renderizador Flame 2D com tilesets e sprites 16×16 padronizados (`FilterQuality.none`).
  - `lib/ui/` — HUD estilo SPD sem emojis, com ícones pixel art 16×16.
- `scripts/` — Scripts de extração, validação de JSON e normalização de sprites.

## Build Web (CI)
O workflow `.github/workflows/build-web.yml` executa automaticamente `flutter pub get`, `flutter analyze`, `flutter test` e `flutter build web --release`.
