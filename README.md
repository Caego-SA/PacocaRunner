# Paçoca Adventure

Endless runner 3D em estilo cartoon pintado, em tela vertical, estrelado pela Paçoca, uma bulldog francesa fulva de bandana rosa, pelas ruas de Joinville. Feito em Godot 4.8.

![Visual atual](docs/visual.png)

![A Paçoca parada, correndo, pulando e deslizando](docs/pacoca.png)

## Como rodar
1. Instale o [Godot 4.8](https://godotengine.org/download) (versão padrão, não a .NET).
2. Clone o repositório e abra `project.godot` no Godot.
3. Aperte F5.

Controles: ← → ou A D trocam de faixa e viram nas curvas, ↑ W ou Espaço pulam, ↓ S desliza, Esc pausa. No celular (ou arrastando o mouse): deslize para os lados, para cima ou para baixo.

A pista tem retas, rampas, curvas suaves inclinadas (a Paçoca acompanha sozinha), curvas fechadas de 90° (vire no tempo certo, seguindo a seta no muro) e buracos com água (pule). Raspar de lado num obstáculo faz a Paçoca tropeçar e perder um pouco de velocidade.

## Modelo da Paçoca
O modelo é gerado por script no Blender 5.0: `blender -b -P tools/blender/build_pacoca.py`. Ele grava `assets/models/pacoca.glb` (malha, esqueleto e animações) e `assets/textures/pacoca_albedo.png` (textura pintada de 512 px).

## Builds
O GitHub Actions exporta Web, Linux e Windows a cada push na `main` e em tags `v*`.
- A versão Web é publicada no GitHub Pages do repositório.
- Os executáveis ficam nos artefatos de cada execução, na aba Actions.

## Estrutura e regras
Veja [CLAUDE.md](CLAUDE.md). Assets de terceiros estão em [CREDITS.md](CREDITS.md).
