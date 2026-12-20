# Paçoca Run — regras do projeto

Infinite runner 3D em cel shading. Protagonista: Paçoca, bulldog francesa fulva.
Plano completo: https://claude.ai/artifact/BDqsMLDouKjTvFVqsc3tYd

## Versões fixas
- **Godot 4.8 stable** (GDScript). Não use APIs de outras versões nem C#.
- Renderizador `mobile` no PC/Android e `gl_compatibility` no Web. Todo shader precisa funcionar nos dois.

## Convenções de código
- Identificadores em inglês (`snake_case` para funções e variáveis, `PascalCase` para classes e nós). Comentários e textos para o jogador em português.
- Tipagem estática sempre: `var speed: float`, `func foo() -> void`, `:=` quando o tipo é óbvio.
- Um script por cena, na pasta `scripts/` (autoloads em `autoload/`).
- As partes conversam por **sinais**. Só o `GameState` guarda pontos, velocidade e estado; outros nós leem e reagem aos sinais dele.
- Nada de `get_node` com caminhos longos entre cenas diferentes. Use `@onready` para filhos diretos e sinais para o resto.
- A pista é feita de segmentos encadeados no mundo (`TrackSegment`); a Paçoca anda pelo caminho e a pista não se move. Posições no caminho usam `distance_on_segment` e `lateral`; converta sempre com `TrackSegment.path_point()`, `path_basis()` e `ground_world_y()`, que já tratam curva suave e inclinação.
- Valores de ajuste (velocidade, larguras de faixa) como `const` ou `@export`, nunca números soltos no meio do código.

## Estrutura
```
autoload/        GameState, SaveManager, AudioManager
scenes/          Game.tscn, Player, TrackSegment (reta/rampa/curva fechada/curva suave/buraco), Obstacle, Coin, Hud
scripts/         um .gd por cena
shaders/         toon.gdshader (luz em faixas) e outline.gdshader (casco invertido)
materials/       materiais .tres que usam os shaders
assets/          models (.glb), audio, textures
tests/           testes de lógica pura (run_tests.gd, sem dependências)
```

## Arte
- Todo modelo usa o material toon (`materials/toon_*.tres`). O contorno entra como `next_pass`.
- Modelos low poly em glTF (`.glb`), texturas planas pequenas (até 256 px). Sem mapas de normal.
- Todo asset de terceiros entra em `CREDITS.md` com origem e licença (preferir CC0).

## Comandos (headless)
```
godot --headless --import                      # importa os assets
godot --headless --quit-after 60               # roda o jogo por 60 frames e mostra erros
godot --headless -s tests/run_tests.gd         # testes de lógica (sai com código 1 se falhar)
godot --headless --export-release "Web"        # também "Linux" e "Windows"
```
Antes de abrir PR: rodar o import, os testes e o jogo headless sem nenhum `SCRIPT ERROR`.
Lógica que não depende de nós (sorteio, pontuação) vai em classes `RefCounted` testáveis, como `PatternGenerator`.

## Escopo
Siga o roadmap por fases do plano. Tudo fora do MVP (loja, missões, biomas extras, placar online) vai para uma issue com o rótulo `depois`, não para o código.
