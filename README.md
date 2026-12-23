# Paçoca Adventure

Endless runner 3D em estilo cartoon pintado, em tela vertical, estrelado pela Paçoca, uma bulldog francesa fulva de bandana rosa, pelas ruas de Joinville. Feito em Godot 4.8.

![Visual atual](docs/visual.png)

![A Paçoca parada, correndo, pulando e deslizando](docs/pacoca.png)

![O calçadão do rio: reta, curva suave e curva fechada](docs/cenario.png)

## Como rodar
1. Instale o [Godot 4.8](https://godotengine.org/download) (versão padrão, não a .NET).
2. Clone o repositório e abra `project.godot` no Godot.
3. Aperte F5.

Controles: ← → ou A D trocam de faixa e viram nas curvas, ↑ W ou Espaço pulam, ↓ S desliza, Esc pausa. No celular (ou arrastando o mouse): deslize para os lados, para cima ou para baixo.

A Paçoca corre pelo calçadão do rio, com casas enxaimel de um lado e o rio do outro. A pista tem retas, rampas, curvas suaves inclinadas (a Paçoca acompanha sozinha), curvas fechadas de 90° (vire no tempo certo, seguindo a seta na casa do fundo ou, na floresta, a seta de madeira na frente da mata) e buracos com água (pule). Raspar de lado num obstáculo faz a Paçoca tropeçar e perder um pouco de velocidade.

Depois de 800 m, a Paçoca passa por um pórtico de madeira e entra na trilha da cachoeira do Piraí: estrada de terra no meio da mata, com a serra e a cachoeira ao fundo e pedras grandes no lugar dos caixotes. Aos 1600 m, a mata acaba e a Paçoca passa pela placa verde do "Centro da Cidade": anoitece, as janelas dos prédios acendem dos dois lados da avenida, e caçambas de lixo ficam no lugar dos caixotes. Aos 2400 m a Paçoca volta ao calçadão do rio, mas agora com chuva: céu cinza, rua molhada, pingos caindo na tela e o barulho da chuva. A distância percorrida aparece no canto da tela.

Cenoura: de vez em quando aparece uma cenoura numa faixa. Pegando, a Paçoca ganha turbo por 5 segundos: corre com o dobro da velocidade, com riscos de vento passando pela tela, derruba qualquer obstáculo no caminho, passa direto pelos portões e vira sozinha nas curvas. Uma barra "Turbo" mostra o tempo que resta.

Desafios de ortografia: de vez em quando aparece no alto da tela uma palavra com uma parte faltando (s, ss, ç, z, j, g, r, rr, x ou ch), e na pista surgem três portões, um por faixa, cada um com uma opção. Só o portão com a grafia certa abre; o errado segura a Paçoca e a corrida acaba mostrando a palavra certa. Cada acerto vale 50 pontos. As palavras ficam em `scripts/word_bank.gd`.

Loja e álbum: os biscoitos de cada corrida ficam guardados. Na Loja dá para comprar melhorias (ímã e cenoura duram mais, biscoito vale mais pontos), itens (escudo que aguenta uma batida e também aparece de vez em quando na pista, largada turbo) e adereços para a Paçoca (óculos escuros, laço, chapéu de festa, chapéu de palha, coroa de flores, chapéu de bruxa). Cada palavra acertada vai para o Álbum, separada por grafia; completar uma página dá 200 biscoitos. Com a dica falada ligada, a voz do aparelho lê a palavra do desafio.

Opções: no menu, o botão Opções ajusta o volume (0 a 100%) e o mudo da música, da dica falada e dos sons do jogo, e tem o botão Apagar progresso, que zera recordes, biscoitos guardados, compras e álbum depois de uma confirmação.

Fase secreta: dizem que uma das caçambas do centro da cidade esconde uma espiral... Quem acertar nela vai parar numa pista de neon flutuando no espaço, com curvas inclinadas, trechos que giram de cabeça para baixo, vãos, meteoros, lasers e três desafios de tabuada (passe pelo portão com a resposta certa). São 1000 m; chegando ao portal do fim, a Paçoca ganha o capacete de astronauta. Bater lá não gasta vida: ela só volta para o mesmo ponto da cidade.

Trechos especiais: de vez em quando a rua desce para um canal e a Paçoca segue de prancha, desviando de caixotes boiando; na floresta, ela atravessa um vale de tirolesa, desviando de colmeias. Nesses trechos só dá para trocar de faixa.

## Modelos
Os modelos são gerados por script no Blender 5.0:
- `blender -b -P tools/blender/build_pacoca.py` grava `assets/models/pacoca.glb` (malha, esqueleto e animações) e `assets/textures/pacoca_albedo.png` (textura pintada de 1024 px).
- `blender -b -P tools/blender/build_scenery.py` grava `assets/models/scenery.glb` com as peças do calçadão do rio: cerca, hortênsias, poste com a faixa de Joinville, palmeira, árvore, casas enxaimel, igreja, ponte de treliça e morros; e as da floresta: árvores da mata, araucária, samambaia, pedras com musgo, mata fechada e seta de madeira das curvas, pórtico e o vale da Cascata Piraí (morros de mata fechada, paredões de rocha, cachoeira em duas quedas, rio, ponte, quiosque e casinha); e as do centro da cidade à noite: prédios com janelas acesas, poste de luz, floreira, ponto de ônibus, pórtico de entrada, caçamba e a silhueta do fundo.
- `godot --rendering-driver opengl3 -s tools/icons/render_icons.gd` desenha o ícone do jogo e os do Android em `assets/icons/` (precisa de tela).
- `python tools/audio/build_sounds.py` (Python 3 com numpy e ffmpeg) grava os efeitos em `assets/audio/sfx/` e as músicas em loop `assets/audio/music/corrida.ogg` e `espaco.ogg` (fase secreta), tudo por síntese.

## Builds
O GitHub Actions exporta Web, Linux e Windows a cada push na `main` e em tags `v*`.
- A versão Web é publicada no GitHub Pages do repositório.
- O APK de teste para Android sai a cada push e em cada PR (artefato `pacoca-adventure-android`). O da `main` também fica no site, em `pacoca-adventure.apk`. Ele é assinado com uma chave de teste: para instalar, permita apps de fontes desconhecidas no celular.
- Os executáveis ficam nos artefatos de cada execução, na aba Actions.

## Estrutura e regras
Veja [CLAUDE.md](CLAUDE.md). Assets de terceiros estão em [CREDITS.md](CREDITS.md).
