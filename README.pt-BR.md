# Bring to Mac: jogos de Windows da Steam no Mac com Apple Silicon

Roda os seus próprios jogos de Windows pela **Steam do Mac**, de graça e sem o Rosetta. Você liga o jogo uma vez e depois
clica em Jogar na Steam, como sempre. Projeto não oficial, sem ligação com a Valve, os donos dos jogos, o Bridgeplay ou o
MetalSharp.

**[Read in English](README.md)**

Fork de [Coderunner07/aoe4-mac](https://github.com/Coderunner07/aoe4-mac), que mostrou que o Age of Empires IV podia rodar assim
e tem as próprias medidas, num MacBook Air M5.

## Jogos

Testados só num M2 Pro (32 GB, macOS 27.2.1). Relatos de outros Macs são bem-vindos.

| Jogo | Situação | Do que a receita cuida |
|---|---|---|
| Age of Empires IV | jogado, campanha | pula uma checagem de memória que trava a abertura; desliga uma vez o chat de voz do jogo |
| Unravel Two | abre, 60 FPS; teste curto | o aplicativo da EA |
| It Takes Two | abre; ainda não jogado | usa os mesmos saves do Bridgeplay |

### Age of Empires IV, antes e depois

Primeira missão da campanha (Hastings), 3024x1890, Alta, escala 60%, de dois minutos e meio a quatro minutos cada:

| | FPS médio | Pior FPS |
|---|---|---|
| MetalSharp 18.0 como foi lançado | 47,2 | 40,4 |
| MetalSharp 18.0 com o nosso Mullion (v0.4.0) | **51,9 e 54,3** | **45,3 e 44,8** |

Uma partida da primeira, depois de outra de aquecimento, e duas da segunda; a mais longa deu 51,9.

O Age of Empires IV é a nossa base de teste porque é um caso difícil: gera milhares de
exceções por segundo, reescreve o próprio código e desenha em HDR. Carregamos essa missão dezenas de vezes, em várias sessões,
para descobrir o que o deixa lento. **Partidas online ainda não foram testadas com esta versão**; com a v0.3.1, uma de 67 minutos
foi até o fim.

## Instalação

Precisa de: Mac com Apple Silicon e macOS 27, [Steam do Mac](https://store.steampowered.com/about/),
[Bridgeplay](https://github.com/raymondchins/Bridgeplay/releases/latest), 12 GB livres e o jogo instalado na Steam e **aberto uma
vez pelo Bridgeplay**. Não tem problema se o jogo falhar ali: essa primeira abertura instala o que ele precisa.

**Pelo DMG**

1. Arraste o **Bring to Mac** do `Bring-to-Mac.dmg` para Aplicativos e abra. Ele não é notarizado pela Apple, então o macOS
   bloqueia na primeira vez: vá em **Ajustes do Sistema → Privacidade e Segurança** e clique em **Abrir Mesmo Assim**.
2. O app mostra o que falta. Clique em **Ligar** ao lado do jogo. Na primeira vez ele baixa cerca de 1,6 GB, e a Steam fecha e
   reabre no final.
3. Clique em Jogar na Steam. O botão **Voltar ao Bridgeplay** desfaz.

**Pelo Terminal**

```bash
git clone https://github.com/rescosta/bring-to-mac.git && cd bring-to-mac
./setup.sh 1466860                  # o número do jogo na Steam; pode rodar de novo sem problema
./steam-tool/map-game.sh 1466860    # fecha e reabre a Steam; com "undo" no fim, volta ao Bridgeplay
```

Para gerar o DMG: `./installer/build-dmg.sh` (precisa do Xcode).

**Quem vem da v0.4.0 ou da v0.4.1:** troque o app e clique em **Atualizar** em um jogo; o Mullion é o mesmo para todos. A primeira abertura pode ter
travadinhas, enquanto os shaders são preparados de novo.

**Quem vem da v0.3.1 ou anterior:** clique em **Atualizar** ao lado de cada jogo. Configurações, saves e os seus arquivos `.env` são copiados. A instalação
antiga fica em `~/wine-patch/ms17`; apague essa pasta quando não precisar mais dela. Na primeira abertura os gráficos são
preparados de novo, então espere travadinhas nos primeiros minutos.

## Como funciona

Steam do Mac → Bridgeplay → MetalSharp-Wine → jogo

| Peça | O que faz |
|---|---|
| [Bridgeplay](https://github.com/raymondchins/Bridgeplay) | faz a Steam do Mac aceitar jogos de Windows |
| [MetalSharp-Wine 18.0](https://github.com/metalsharp/MetalSharp-Wine) | Wine nativo para o chip da Apple, com o FEX para o código Intel do jogo. Baixado do lançamento oficial e conferido |
| Mullion, compilado por nós | traduz DirectX 10 a 12 para Metal, com uma mudança: veja [mullion/README.md](mullion/README.md) |
| `games/<número>.game` | a receita: o que cada jogo precisa antes de abrir |
| `below-notch` | mantém a tela abaixo do recorte da câmera durante o jogo, para o clique cair no lugar certo |

Os arquivos e a proteção dos jogos não são alterados.

**E as nossas correções do FEX, do Wine e do áudio?** Já estão no MetalSharp 18.0
([#371](https://github.com/metalsharp/MetalSharp-Wine/pull/371), [#373](https://github.com/metalsharp/MetalSharp-Wine/pull/373),
[#374](https://github.com/metalsharp/MetalSharp-Wine/pull/374), [#390](https://github.com/metalsharp/MetalSharp-Wine/pull/390),
[#396](https://github.com/metalsharp/MetalSharp-Wine/pull/396), [#398](https://github.com/metalsharp/MetalSharp-Wine/pull/398),
[#399](https://github.com/metalsharp/MetalSharp-Wine/pull/399)), então este projeto não carrega mais cópias. Duas das nossas
mudanças do Mullion, a [#809](https://github.com/dttdrv/mullion/pull/809) e a [#830](https://github.com/dttdrv/mullion/pull/830), estão no próprio Mullion desde 31 de dezembro de 2026.

### Onde fica cada coisa

| Caminho | O que é |
|---|---|
| `~/wine-patch/ms18/app`, `app-live` | o MetalSharp 18.0 como foi baixado, e a cópia com o nosso Mullion, que a Steam usa |
| `~/wine-patch/ms18/pfx`, `prefixes/<número>` | a pasta do Windows do AoE IV e a de cada outro jogo, **com as configurações e os saves locais** |
| `~/wine-patch/ms18/extra.env`, `games/<número>.env` | opcional: as suas próprias variáveis para o AoE IV e para cada outro jogo. São executadas como código, então só ponha ali o que você entende |
| `~/wine-patch/config-backups` | cópias do `config.vdf` da Steam, de antes de cada mudança |
| `~/wine-patch/save-backups` | uma cópia dos saves do It Takes Two, de antes de serem compartilhados |
| `…/steamapps/compatdata/<número>/metalsharp-run.log` | o registro de cada abertura |

## Dicas

- **Mais FPS no AoE IV:** neste Mac o limite é a placa de vídeo, então baixe primeiro a escala de resolução. Desligue o
  **treinamento dinâmico** nas opções do jogo: ele causava uma travadinha a cada meio segundo, mais ou menos.
- **Contador de FPS:** `MTL_HUD_ENABLED=0` no arquivo `.env` esconde; `MTL_HUD_ELEMENTS=fps` mostra só o FPS.
- **Retina** vem ligado. Para instalar sem ele: `AOE4_RETINA=n ./setup.sh <número>` na primeira vez.

| Sintoma | O que fazer |
|---|---|
| O clique cai fora do lugar | escolha a maior resolução da lista ou use o modo janela |
| O AoE IV perde a conexão online | leia "Avisos de segurança" e depois use `scripts/net-fix.sh` |
| O AoE IV fecha numa partida online | deixe o chat de voz do jogo desligado. Ele caiu uma vez, antes de uma correção que hoje está no MetalSharp |
| Tela preta no AoE IV depois da página de acessibilidade | com o jogo fechado, troque `"hdr"` para `variantBool = false` no `configuration_system.lua` |
| "OS Error 260" na Steam, ou parou de abrir depois de uma atualização | clique em **Atualizar** no app ou rode os dois comandos de novo |

## Avisos de segurança

- **Arquivos já compilados.** `mullion/bin/mullion.tar.xz`, `steam-bridge/msbridge.exe` e `display/bin/below-notch` foram compilados
  por nós, sem assinatura de desenvolvedor conhecido. O `SHA256SUMS` detecta arquivo danificado, não prova de onde ele veio. O código está
  aqui ou indicado em `mullion/README.md`.
- **O `net-fix.sh` enfraquece uma checagem:** os programas na pasta do Windows do AoE IV deixam de notar um certificado cancelado. É
  opcional, e `net-fix.sh undo` desfaz.
- **O Wine não isola o jogo.** Programas de Windows podem ler e gravar os seus arquivos.
- **Nunca publique o `config.vdf` nem as cópias dele.** Podem conter o acesso à sua conta da Steam.
- **Jogar online é por sua conta e risco.** Ninguém aprovou este método. Este projeto não contorna a proteção nem o anti-cheat de nenhum
  jogo, e não vai fazer isso.

## Desinstalar

Clique em **Voltar ao Bridgeplay** em cada jogo (ou use `steam-tool/map-game.sh <número> undo`). Depois mova para o Lixo
`~/Library/Application Support/Steam/compatibilitytools.d/bridgeplay-proton-metalsharp-fex` e `~/wine-patch/ms18`. **A segunda pasta
guarda saves locais.**

A pasta `legacy-rosetta-route/` guarda as correções do autor original para o caminho antigo. Nada aqui as usa.

## Agradecimentos

- **Coderunner07**, que criou o [aoe4-mac](https://github.com/Coderunner07/aoe4-mac)
- **Tarik Caramanico**, autor das correções do FEX no [ageofempires-android](https://github.com/tarikbc/ageofempires-android), de onde
  isto partiu
- A equipe do [MetalSharp](https://github.com/metalsharp/MetalSharp-Wine), pelo Wine para Apple Silicon
- **dttdrv** e os colaboradores do [Mullion](https://github.com/dttdrv/mullion), que traduz DirectX para Metal
- **Ryan Houdek** e a equipe do [FEX](https://github.com/FEX-Emu/FEX), pelo tradutor de código Intel
- [Bridgeplay](https://github.com/raymondchins/Bridgeplay) e [NotProton](https://github.com/NotProtonNot/NotProton), que ligam a Steam do
  Mac aos jogos de Windows
- O projeto [Wine](https://www.winehq.org), base de tudo isso

Os roteiros, o `msbridge` e o `below-notch` estão sob a [licença MIT](LICENSE). O [Mullion](https://github.com/dttdrv/mullion) está sob a
LGPL 2.1 ou posterior e inclui código do DXMT e do LLVM; os textos estão em `LICENSES/`. O MetalSharp-Wine e as duas DLLs da Valve são
baixados dos donos, não vêm aqui.
