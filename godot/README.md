# Rupb em Godot

Port para Godot 4 do jogo em HaxeFlixel deste repositório. O original continua na raiz (`source/`, `assets/`, `Project.xml`); tudo do port fica nesta pasta, menos a versão exportada que roda no site, em `docs/`. Medidas, velocidades e regras são as do original: 1 pixel do mundo aqui é 1 pixel lá.

## Abrir e rodar

1. Instale o [Godot 4.7](https://godotengine.org/download) ou mais novo (versão padrão, sem .NET).
2. No gerenciador de projetos, clique em **Importar** e escolha `godot/project.godot`.
3. Aperte **F5**. Para rodar só a cena aberta, **F6**.

## Controles

| Ação | Teclado e mouse | Controle | Toque |
| --- | --- | --- | --- |
| Andar | A / D ou setas | Direcional ou analógico esquerdo | Arrastar o dedo para os lados |
| Pular | W ou seta para cima | A (Xbox) / X (PlayStation) ou para cima | Arrastar para cima |
| Subir escada | Segurar W ou seta para cima | Segurar o botão de pular | Segurar para cima |
| Atacar (depois de pegar a espada) | P, Espaço ou clique esquerdo | X (Xbox) / Quadrado (PlayStation) | Toque rápido |
| Zoom | 1 afasta, 2 aproxima, ou roda do mouse | | |
| Voltar ao menu | Esc | Start | |
| Volume | 0 silencia, + e - ajustam | | |
| Tela cheia | F11 | | |

Zoom e Esc valem durante a fase. As teclas ficam em **Projeto > Configurações do Projeto > Mapa de Entrada**.

## Pastas

| Pasta | O que tem |
| --- | --- |
| `actors/` | Jogador e inimigos: `skeleton` (o *cuteSkull*) e `orc_masked` (o *littleJumper*) |
| `assets/` | Sprites, tiles, sons, músicas e fonte |
| `autoload/` | `Game` (vida, moedas, espada, troca de fase) e `Audio` |
| `core/` | `Flx`: a conta de velocidade do HaxeFlixel, para o movimento sair igual |
| `levels/` | As fases, o script comum a elas (`level.gd`) e a câmera |
| `objects/` | Caixa, pedra, moeda, água, escada, espada e placa de saída |
| `ui/` | Menu, instruções, créditos, HUD, painel de fim de fase, controles de toque e tema |
| `tests/` | Robô que joga as fases do início ao fim; não entra no jogo exportado |
| `tools/` | Importador das fases do Ogmo; não entra no jogo exportado |

## Editar as fases

Abra uma cena de `levels/`. Dentro dela:

- `Color`, `Background`, `Collision` e `FakeCollision` são as camadas de tiles (16x16). Só `Collision` é sólida; `FakeCollision` parece parede, mas deixa passar.
- `Entities` guarda o que não é tile. Para acrescentar algo, arraste a cena de `objects/` ou `actors/enemies/` para dentro dela. A origem de cada cena é o canto superior esquerdo da área de colisão. Deixe sempre um só `Player`.
- Escada são duas coisas: os tiles em `Collision`, que são só desenho e não barram ninguém, e um `objects/ladder.tscn` no meio de cada tile, que é o que permite subir.
- No nó raiz ficam o tamanho da fase em pixels (`size`), a música (`music`: `flags` ou `warped`) e se ela começa com a espada (`start_with_sword`).

Câmera, HUD, painel de fim e controles de toque são criados pelo `level.gd` quando a fase começa, então não aparecem na cena.

A ordem das fases é a lista `LEVELS` em `autoload/game.gd`. Fase nova só entra no jogo depois de adicionada lá. `cavern.tscn` está fora da lista: vem de um mapa que o original guarda mas nunca carrega, e não tem placa de saída.

### Reimportar do Ogmo

As fases vieram dos arquivos do Ogmo do original: `assets/data/ogmo/tutorial.json`, `godot/tools/ogmo/room-002.oel` (`dungeon`) e `assets/data/ogmo/level_1.json` (`cavern`). Para gerar as cenas de novo, na raiz do repositório:

```sh
godot --headless --path godot --import
godot --headless --path godot -s res://tools/import_ogmo.gd
```

A pasta `tools/ogmo/` guarda também os outros mapas e o projeto antigo do Ogmo 2, que só existiam dentro do site em Haxe.

Isso sobrescreve essas três cenas e o `levels/tileset.tres`. O que tiver sido editado neles pelo Godot se perde.

## Testar

Um robô joga as duas fases do início ao fim, só com as ações de input, e sai com erro se morrer ou travar. Na raiz do repositório:

```sh
godot --headless --fixed-fps 60 --path godot res://tests/playthrough.tscn
```

`-- --seed=3` no fim muda a direção inicial das caveiras, e `-- --level=dungeon` joga só uma fase.

## Exportar

Instale os modelos em **Editor > Gerenciar Modelos de Exportação** (uma vez por versão do Godot) e use **Projeto > Exportar**. Os quatro alvos já estão configurados. Pela linha de comando, na raiz do repositório:

```sh
mkdir -p godot/build/{web,windows,linux,macos}
touch godot/build/.gdignore
godot --headless --path godot --import
godot --headless --path godot --export-release "Web"
godot --headless --path godot --export-release "Windows"
godot --headless --path godot --export-release "Linux"
godot --headless --path godot --export-release "macOS"
```

O resultado sai em `godot/build/`, que o git ignora. O `.gdignore` impede o editor de importar os arquivos exportados.

- **Web**: envie a pasta `build/web` inteira. A versão não usa threads, então funciona no GitHub Pages sem cabeçalhos especiais. Abrir o `index.html` direto do disco não funciona; para testar, `python3 -m http.server -d godot/build/web` e acesse `http://localhost:8000`.
- **Windows e Linux**: um executável só, com tudo dentro.
- **macOS**: um `.zip` para Intel e Apple Silicon, sem certificado da Apple. Na primeira vez o sistema bloqueia; libere em **Ajustes do Sistema > Privacidade e Segurança** ou com `xattr -dr com.apple.quarantine Rupb.app`.

### Atualizar o site

O site, https://fersasil.github.io/rupb/, é a pasta `docs/` da branch `master`, com a exportação Web dentro. Para atualizar, na raiz do repositório:

```sh
godot --headless --path godot --import
godot --headless --path godot --export-release "Web" ../docs/index.html
```

Depois faça o commit de `docs/`. O GitHub Pages publica quando ele chega na `master`.

## Créditos

Jogo original desenvolvido por Guilherme Sabino, [Fersasil](https://github.com/Fersasil), na matéria optativa [GEX640] Tópicos especiais em computação XVIII, sob orientação de Fernando Bevilacqua, [Dovyski](https://github.com/Dovyski).

Arte, de licença livre:

- A platformer in the forest (tileset), por Buch: https://opengameart.org/users/buch
- Dungeon Tileset II (personagens), por Robert: https://0x72.itch.io/
- Micro Character Bases (personagens), por Kacper Woźniak: https://thkaspar.itch.io/
- Cute Knight (personagem), por @goglilol (twitter): https://goglilol.itch.io/cute-knight

Efeitos sonoros:

- Moeda, por bradwesson: https://freesound.org/people/bradwesson/sounds/135936/
- Espada, por lmbubec: https://freesound.org/people/lmbubec/sounds/118792/
- Espada de madeira, por qubodup: https://freesound.org/people/qubodup/sounds/442903/

Músicas (`flags.ogg` e `warped.ogg`): Alexander Ehlers, segundo os metadados dos arquivos. O repositório original não registra a fonte nem a licença.
