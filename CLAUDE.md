# Paçoca Adventure — regras do projeto

Endless runner 3D em estilo cartoon pintado, em tela vertical. Protagonista: Paçoca, bulldog francesa fulva de bandana rosa.
Plano completo: https://claude.ai/artifact/BDqsMLDouKjTvFVqsc3tYd
Direção de arte aprovada: https://claude.ai/artifact/4L6FhTg8cA9h9nNYxTNEob

## Versões fixas
- **Godot 4.8 stable** (GDScript). Não use APIs de outras versões nem C#.
- Renderizador `mobile` no PC/Android e `gl_compatibility` no Web. Todo shader precisa funcionar nos dois.

## Convenções de código
- Identificadores em inglês (`snake_case` para funções e variáveis, `PascalCase` para classes e nós). Comentários e textos para o jogador em português.
- Tipagem estática sempre: `var speed: float`, `func foo() -> void`, `:=` quando o tipo é óbvio.
- Um script por cena, na pasta `scripts/` (autoloads em `autoload/`).
- As partes conversam por **sinais**. Só o `GameState` guarda pontos, velocidade e estado; outros nós leem e reagem aos sinais dele.
- Nada de `get_node` com caminhos longos entre cenas diferentes. Use `@onready` para filhos diretos e sinais para o resto.
- A pista é feita de segmentos encadeados no mundo (`TrackSegment`); a Paçoca anda pelo caminho e a pista não se move. Posições no caminho usam `distance_on_segment` e `lateral`; converta sempre com `TrackSegment.path_point()`, `path_basis()` e `ground_world_y()`, que já tratam curva suave e inclinação. Na curva suave e na rampa, rua, calçada e chão são malhas contínuas que seguem o caminho (`_build_swept`), nunca caixas em pedaços (dão degraus). Peças do cenário fora da rua vão para o chão com `_ground_point()`, que segue o chão largo (nivelado na borda de fora da curva inclinada), não a inclinação da rua.
- Valores de ajuste (velocidade, larguras de faixa) como `const` ou `@export`, nunca números soltos no meio do código.

## Estrutura
```
autoload/        GameState (estado, pontos e vidas), SaveManager (recordes, biscoitos guardados, compras, álbum, opções), AudioManager (sons e dica falada)
scenes/          Game.tscn, Player, TrackSegment (reta/rampa/curva fechada/curva suave/buraco), Obstacle, Gate (portão do desafio de ortografia), Coin, Magnet, Carrot (turbo), Apple (super giro), Hud, Shop (loja), Album (álbum de palavras), Options (volumes, mudo e apagar progresso)
scripts/         um .gd por cena, mais classes sem nó: PatternGenerator, WordBank, ShopCatalog (preços e efeitos da loja), AccessoryKit (barquinho, roldana, escudo e bandeira de largada montados por código), Headwear (adereços da cabeça, uma malha por adereço) e MeshSculptor (junta formas com a cor nos vértices), ShopPreview (miniaturas 3D dos itens em SubViewport, renderizadas uma vez), UiStyle (peças de interface)
shaders/         toon.gdshader (cartoon pintado: rampa suave, sombra lilás, padrões procedurais; corpo em toon.gdshaderinc), toon_far.gdshader (o mesmo toon para a serra do fundo, com névoa própria mais leve), waterfall.gdshader (água da cachoeira), speed_lines.gdshader (riscos de velocidade do turbo), rain.gdshader (chuva na tela)
materials/       materiais .tres que usam os shaders
assets/          models (.glb), audio, textures, fonts
tests/           testes de lógica pura (run_tests.gd, sem dependências) e com a cena do jogo rodando (run_scene_tests.gd)
tools/blender/   scripts que geram modelos (build_pacoca.py → pacoca.glb, build_scenery.py → scenery.glb, com as peças dos três cenários)
tools/icons/     render_icons.gd → ícone do jogo e do Android (assets/icons/)
tools/audio/     build_sounds.py → efeitos (assets/audio/sfx/*.wav) música (assets/audio/music/corrida.ogg) e chuva (assets/audio/ambience/chuva.ogg) por síntese
                 build_voice.py → dica falada (assets/audio/words/*.ogg), com a voz do Kokoro e a sílaba tônica conferida
```

## Arte
Siga a direção de arte aprovada (link acima). Em resumo:
- Todo modelo usa o material toon (`materials/toon_*.tres`): rampa de luz suave, sombra puxada para o lilás `#8E8CC8`, luz do céu por cima e rebatida quente `#E8C9A0` por baixo, borda quente `#FFE9C4`. **Sem contorno.**
- Tela vertical (720×1280). Câmera baixa e próxima, atrás da Paçoca. Sombra real só perto da câmera; neblina a partir de ~18 m.
- Modelos low poly em glTF (`.glb`), texturas pintadas à mão em atlas de até 1024 px (Paçoca 1024 px). Sem fotos e sem mapas de normal.
- Paçoca: fulva `#E3A464`, focinho `#4A3328`, orelhas escuras por fora `#5A3B2C` e rosa por dentro `#F2A9A3`, bandana rosa `#D93F7E`.
- Árvores e pedras do `build_scenery.py` usam degradê nos vértices (escuro embaixo, claro em cima; musgo no topo das pedras), tufos de folhas com calombos (`_leaf_clump`) e pedras arredondadas (`_rock`).
- Montanhas do fundo (`Hills` e `Mountains`) são grades de altura (`_ridge`): picos em sino com contorno irregular, cor por altura e inclinação (mata embaixo, verde-claro em cima, rocha nas encostas íngremes) e tufos de árvores nas partes baixas. Usam `materials/toon_far.tres`, sem a neblina do ambiente.
- Cenários (`PatternGenerator.Biome`: `TOWN`, `FOREST`, `CITY`, `TOWN_RAIN`): calçadão do rio na largada e, a partir de `FOREST_DISTANCE` (800 m), estrada de terra na mata até a cachoeira do Piraí (pórtico de madeira na entrada, árvores da mata atlântica, araucárias, samambaias, mata fechada (`TreeWall`) com seta de madeira (`WoodArrow`) no fundo das curvas fechadas, vale da Cascata Piraí ao fundo (morros cobertos de mata fechada com paredões de rocha clara, cachoeira em duas quedas no vão entre eles, poço com espuma, rio com pedras, pontezinha, quiosque e casinha branca)). Quando a floresta acaba (`CITY_DISTANCE`, 1600 m), o centro da cidade à noite: asfalto, calçada de concreto, prédios dos dois lados (`CityShop`, `CityBlock`, `CityTowerSlim`, `CityOffice` colados na calçada e torres `CityTower` atrás), postes de luz, floreiras, ponto de ônibus, pórtico verde "Centro da Cidade" na entrada, prédio no fundo das curvas fechadas e caçamba (`Dumpster`) no lugar do caixote; ao fundo, a silhueta dos prédios (`Skyline`, com `materials/toon_far_night.tres`) e estrelas. Cada segmento nasce com o seu cenário; o `Backdrop` troca o fundo pelo sinal `biome_changed` do `GameState` e, no centro, vira noite: céu, neblina e sol viram luar, e o parâmetro global de shader `night_amount` (em `project.godot`) escurece a luz ambiente do toon.
- Depois do centro (`RAIN_DISTANCE`, 2400 m), volta o calçadão do rio, só que com chuva (`Biome.TOWN_RAIN`: mesmas peças do calçadão, `PatternGenerator.scenery_of()`): o `Backdrop` deixa o céu e a neblina cinzas e mais perto, o sol fraco, e liga o parâmetro global `rain_amount` (o toon escurece e dá reflexo às faces viradas para cima, como chão molhado); o Hud mostra pingos caindo (`shaders/rain.gdshader`) e o `AudioManager` toca o barulho de chuva em loop (`assets/audio/ambience/chuva.ogg`, do `build_sounds.py`). O clima de cada cenário (céu, neblina, luz, chão e os globais) fica nos `_moods` do `Backdrop`.
- Brilho próprio (janelas, postes, letreiros): no `build_scenery.py`, cores com `lit()` guardam o brilho no alfa da cor dos vértices (alfa 1 = sem brilho) e o toon soma a cor como emissão (`glow_strength`).
- Casas do calçadão (`House`, `HouseSmall`): enxaimel de Joinville com base de pedra, andar de cima saliente, vigas na frente e nas laterais, janelas com venezianas e floreiras, porta com degrau e lampião, oitão com janela redonda, telhado de telhas com fileiras, água-furtada (só na larga) e chaminé. A parede da frente fica em `y = depth / 2`.
- Código dos obstáculos: caixote de madeira (pedra grande, na floresta) = desviar, cavalete listrado vermelho e branco ou buraco de contorno orgânico numa faixa (com montinho de terra e cone laranja atrás, para ser visto de longe) = pular, faixa azul = deslizar. Moedas douradas com pata. Os objetos da corrida também saem do `build_scenery.py` (`Crate`, `Barrier`, `Awning`, `FruitCart`, `Coin`, `Carrot`, `GateFrame`), com a base no chão e do tamanho da colisão do `obstacle.gd`; biscoito e cenoura usam o material brilhante `materials/toon_prop.tres`. Cenoura laranja = turbo: por `GameState.BOOST_DURATION` a Paçoca corre mais rápido (`GameState.move_speed()`), atravessa qualquer obstáculo (que voa longe) e passa sozinha por curvas e portões; riscos brancos correm do centro para as bordas da tela (`SpeedLines` no Hud).
- Maçã vermelha = super giro: por `GameState.SPIN_POWER_DURATION` cada toque rápido na tela (ou E/Shift no teclado, ação `spin`) faz a Paçoca dar uma cambalhota para frente (`GameState.start_roll()`, `SPIN_ROLL_TIME`), um pouco mais rápida (`SPIN_DASH_FACTOR`); o obstáculo em que ela encosta rolando voa longe (o buraco ela passa rolando). Portões do desafio não abrem com a cambalhota. A maçã é montada por código no `apple.gd` (como o ímã).
- Loja (`ShopCatalog`): os biscoitos de cada corrida vão para `SaveManager.bank`. Melhorias por nível (ímã e cenoura mais longos, biscoito valioso), itens que gastam um por uso (escudo aguenta uma batida; largada turbo) e adereços presos no osso `head` da Paçoca (`Headwear`: óculos, laço, chapéus de festa, de palha e de bruxa, coroa de flores; as medidas seguem a superfície da cabeça, e as abas têm furo com debrum para as orelhas). A tela tem abas (Melhorias, Itens, Adereços), miniatura 3D de cada item (`ShopPreview`), nível em gomos e preço com o biscoito; adereços em grade de dois. Preços e efeitos só no `ShopCatalog`; o `GameState` lê os níveis (`magnet_duration()`, `boost_duration()`, `coin_score()`).
- Álbum: cada palavra acertada entra na página da sua grafia (`WordBank.ALBUM_RULES`); página completa dá `SaveManager.ALBUM_PAGE_REWARD` biscoitos. Na tela, cada página tem selo colorido com a grafia, barra de progresso e prêmio; a grafia aparece colorida dentro da palavra (`WordBank.album_gap()`), e as que faltam mostram só a grafia. A dica falada (`AudioManager.speak`) toca a gravação da palavra (`assets/audio/words/`, nome em `WordBank.audio_name()`) quando o desafio aparece. As gravações saem de `tools/audio/build_voice.py`, que tem a sílaba tônica e os fonemas de cada palavra: palavra nova no `WordBank` precisa entrar lá e ser gravada (os testes cobram o arquivo).
- Opções (`Options`): volume de 0 a 100% e mudo para música, dica falada e sons do jogo (`SaveManager.Channel`, `effective_volume()`; o mudo da dica falada é a própria dica desligada) e botão de apagar o progresso (`SaveManager.reset_progress()`: recordes, biscoitos, compras, adereços e álbum; as opções ficam), sempre com confirmação. O `AudioManager` aplica os volumes pelo sinal `audio_options_changed`.
- Vidas (`Lives`, `scripts/lives.gd`): a corrida começa com `Lives.MAX_LIVES` corações (pílula no canto direito do Hud). Bater, cair ou errar o portão gasta uma: o `GameState` entra em `RESPAWNING`, mostra a batida por `RESPAWN_DELAY` e recarrega a cena com a pista começando `Lives.RESPAWN_BACK` metros antes (`GameState.track_start`, lido pelo `TrackManager`), mantendo biscoitos, palavras e pontos (a distância só pontua acima da maior já alcançada). Sem vidas, `run_ended` e fim de corrida como antes.
- Trechos especiais (`Segment.SPECIAL`, depois de 250 m, no máximo um a cada 12 trechos): no calçadão, barquinho num canal (caixotes boiando); na floresta, tirolesa sobre um vale com rio (colmeias penduradas); no centro, o barquinho no canal também. Lá só dá para trocar de faixa; a altura vem de `TrackSegment.special_height()`.
- Desafio de ortografia: palavra com lacuna no alto da tela e três portões de placa clara (rosa, creme, azul) com moldura de madeira, um por faixa; o certo voa para cima e libera, o errado segura a Paçoca. As palavras ficam no `WordBank` (`scripts/word_bank.gd`): toda opção errada precisa formar uma palavra que não existe (nada de caça/casa, preso/preço).
- Interface: pílulas azul-marinho `#1E3A66` a 75%, botões laranja `#FF9F1C`, fontes Baloo 2 (títulos e números) e Nunito (textos).
- A Paçoca é gerada por `tools/blender/build_pacoca.py` (Blender 5.0): malha, textura pintada, esqueleto e animações `idle`, `run`, `jump`, `slide`, `crash` (com piscadas, língua e ponta da bandana balançando, e cara de susto na batida). Para mudar o modelo, edite o script e rode de novo; não edite o `.glb` à mão.
- O cenário (calçadão do rio e floresta) sai de `tools/blender/build_scenery.py`: cada peça é um objeto do `scenery.glb`, com a cor pintada nos vértices. O `SceneryKit` entrega as malhas já com o material toon, e cada segmento da pista junta as cópias de uma peça numa `MultiMeshInstance3D` (uma chamada de desenho por peça).
- Os sons saem de `tools/audio/build_sounds.py` (Python + numpy, ffmpeg para o OGG); para mudar um som, edite o script e rode de novo. O `AudioManager` toca tudo reagindo aos sinais do `GameState`; a Paçoca chama `AudioManager.play()` para pulo, deslize e troca de faixa.
- Todo asset de terceiros entra em `CREDITS.md` com origem e licença (preferir CC0).

## Comandos (headless)
```
godot --headless --import                      # importa os assets
godot --headless --quit-after 60               # roda o jogo por 60 frames e mostra erros
godot --headless -s tests/run_tests.gd         # testes de lógica (sai com código 1 se falhar)
godot --headless --fixed-fps 60 -s tests/run_scene_tests.gd  # testes com a cena do jogo (pista, vidas, desafio, toque)
godot --headless --export-release "Web"        # também "Linux" e "Windows"
godot --headless --export-debug "Android" build/android/PacocaAdventure.apk  # APK de teste (precisa do Android SDK, JDK 17 e chave de teste)
```
Antes de abrir PR: rodar o import, os testes e o jogo headless sem nenhum `SCRIPT ERROR`.
Lógica que não depende de nós (sorteio, pontuação) vai em classes `RefCounted` testáveis, como `PatternGenerator` e `WordBank`.

## Escopo
Siga o roadmap por fases do plano. Tudo fora do MVP (loja, missões, biomas extras, placar online) vai para uma issue com o rótulo `depois`, não para o código.
