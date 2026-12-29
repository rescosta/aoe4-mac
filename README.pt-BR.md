# Age of Empires IV no Mac com Apple Silicon

Scripts e correções para jogar a **sua cópia da Steam** do Age of Empires IV no Mac, de graça e sem o Rosetta.

Este é um fork de [Coderunner07/aoe4-mac](https://github.com/Coderunner07/aoe4-mac), que criou o método e tem as próprias
medidas, num MacBook Air M5. As correções
do FEX vêm de [ageofempires-android](https://github.com/tarikbc/ageofempires-android), de Tarik Caramanico. Aqui elas
foram adaptadas ao MetalSharp 17, com tela Retina e o clique do mouse corrigido nos MacBooks com recorte da câmera.
Projeto não oficial, sem ligação com Microsoft, Relic, Valve, Bridgeplay ou MetalSharp.
Os detalhes técnicos completos estão no [README em inglês](README.md).

## Por que o jogo travava

A proteção do jogo provoca de propósito milhares de exceções de "instrução inválida" por segundo (15 a 45 mil, segundo
o autor original), e o próprio jogo trata cada uma. Pelo Rosetta, cada exceção passa pelo macOS e volta, o que custa
cerca de 20 µs. O processador gasta o tempo nisso e a placa de vídeo fica esperando. Por isso baixar os gráficos não
ajuda. O FEX corrigido resolve a exceção sem sair do código traduzido.

O jogo **não é modificado** e a proteção continua funcionando: só muda o tradutor.

## Resultados

**Já dá para jogar.** Num M2 Pro (32 GB, macOS 27.2.1), 3024x1890, qualidade Alta:

| | Escala 70% | Escala 60% |
|---|---|---|
| Primeira missão da campanha, FPS médio / pior | 41 a 43 / 34 a 35 | 53 a 61 / 42 a 44 (duas partidas, de 1,5 e 3 minutos) |
| Online, 67 minutos, com chat de voz | 35,6 / 26,4 | não medido |

Só a partida de 1,5 minuto usou a própria v0.3.1. As outras usaram versões da véspera ou do mesmo dia, com a mesma correção
de imagem. Neste Mac o limite é a placa de
vídeo, então a escala de resolução é a primeira opção a mexer. Só testamos o MetalSharp 17 neste Mac: relatos de outros são
bem-vindos.

Como chegamos aqui, contra a IA:

| Medida | Bridgeplay + Rosetta | Este método |
|---|---|---|
| M2 Pro: custo de uma exceção, 1 thread | 21,3 µs | **0,77 µs** |
| M2 Pro: custo de uma exceção, 4 threads | 53,4 µs | **2,6 µs** |
| M2 Pro: FPS contra a IA | 14,5 em 1280x800, gráfico baixo | **cerca de 36 em 3024x1890 (Retina)**, qualidade Alta, escala 70% |

Com os mesmos gráficos em Retina, o MetalSharp 5.0 fazia cerca de 26 FPS no M2 Pro. O MetalSharp 17 sem as correções
gasta 2,2 µs (1 thread) e 20,5 µs (4 threads) por exceção.

M2 Pro: 32 GB, macOS 27.2.1. Os 36 e os 26 FPS são medidas curtas, do começo de partidas
diferentes. Uma partida inteira contra a IA (18 minutos), com o limite do jogo em 30, teve média de 30 FPS e pior trecho
de 23. Só dois Macs foram testados, e o MetalSharp 17 só no M2 Pro.

## Como funciona

Steam do Mac → Bridgeplay → MetalSharp-Wine → jogo

| Peça | O que faz |
|---|---|
| Steam do Mac | Baixa o jogo, confirma que ele é seu e sincroniza o progresso |
| [Bridgeplay](https://github.com/raymondchins/Bridgeplay) | Faz a Steam do Mac aceitar jogos de Windows |
| [MetalSharp-Wine](https://github.com/metalsharp/MetalSharp-Wine) | Responde ao jogo como se fosse o Windows |
| FEX corrigido | Traduz o código Intel para o chip da Apple |
| Wine corrigido | Volta mais rápido ao código traduzido depois de uma exceção |
| Mullion (no MetalSharp) | Traduz DirectX 12 para Metal |
| `below-notch` | Mantém a tela abaixo do recorte da câmera enquanto o jogo roda |

## Instalação

Precisa de: Mac com Apple Silicon e macOS 27, [Steam do Mac](https://store.steampowered.com/about/),
[Bridgeplay](https://github.com/raymondchins/Bridgeplay/releases/latest) configurado, o jogo instalado na Steam e aberto
uma vez, internet e 12 GB livres. O instalador confere cada item e mostra o que falta.

### Pelo DMG

1. Baixe o `AoE4-Mac.dmg` e arraste o **AoE4 Mac** para Aplicativos.
2. Abra o app. Ele não é notarizado pela Apple, então o macOS bloqueia na primeira vez: vá em
   **Ajustes do Sistema → Privacidade e Segurança** e clique em **Abrir Mesmo Assim**.
3. Clique em **Instalar**. Ele baixa cerca de 1,7 GB, e a Steam fecha e reabre no final.
4. Clique em Jogar na Steam e escolha a maior resolução nas opções de vídeo.

Se você já usava este método com o MetalSharp 5.0, as configurações e os saves são copiados. A instalação antiga não muda.

O MetalSharp-Wine vem do projeto original, e as duas DLLs da Steam vêm da Valve. Os downloads são conferidos por SHA-256.

### Pelo Terminal

```bash
./scripts/build-local.sh     # opcional: compila aqui o FEX e o msbridge, em vez de usar os prontos
./setup.sh                   # baixa e confere tudo e prepara a pasta ~/wine-patch
./steam-tool/map-aoe4.sh     # fecha e reabre a Steam; muda só o AoE IV
```

Para gerar o DMG: `./installer/build-dmg.sh` (precisa do Xcode).

## Retina e FPS

O instalador liga o Retina: o jogo enxerga os pixels reais da tela. No MacBook Pro de 14", escolha **3024x1890**. A tela
pisca ao abrir o jogo, porque muda para um modo que termina abaixo da câmera, e volta ao normal quando ele fecha.

Se faltar FPS, mexa em uma coisa por vez: primeiro a escala de resolução (60% deu o maior ganho aqui), depois a qualidade da
imagem, depois a resolução. O jogo tem um
limite de FPS próprio (30, 60…): 30 constantes podem parecer mais lisos do que um número maior variando.

Para instalar sem Retina: `AOE4_RETINA=n ./setup.sh` na primeira vez.

## Problemas conhecidos

**O jogo fechou uma vez numa partida online com o chat de voz ligado.** A causa foi corrigida e uma partida longa com a voz
ligada foi até o fim, mas o lançador ainda desliga o chat de voz por segurança.

- **Visto uma vez:** aos 24 minutos de uma partida online, antes da correção, dentro do chat de voz do jogo (`PartyWin.dll`).
- **Causa provável:** um defeito do Wine. Quando uma pausa enche o buffer do microfone, o jogo é mandado ler depois do fim.
- **Chat de voz desligado:** o lançador desliga uma vez para cada jogador. Em instalação nova, isso vale a partir da segunda
  abertura, porque o jogo só cria o arquivo de opções na primeira.
  Se você ligar de novo, ele continua ligado. `AOE4_KEEP_VOICE_CHAT=1` no `extra.env` evita o desligamento.
- **Correção:** o `setup.sh` corrige a nossa cópia do driver de áudio do MetalSharp
  (`scripts/fix-audio.sh`; `--undo` volta ao original). A mudança no código está em `audio/capture-overrun.patch`, sob a
  LGPL 2.1 do Wine.
- **Teste:** uma partida online de 67 minutos com a voz ligada e o microfone aberto, sem queda. Ela usou o driver do
  [MetalSharp-Wine#380](https://github.com/metalsharp/MetalSharp-Wine/pull/380), que faz a mesma correção.

## Correções do Wine

O `setup.sh` troca o `ntdll.so` e o `wineserver` da nossa cópia do MetalSharp por versões corrigidas (`scripts/fix-wine.sh`;
`--undo` volta aos originais). O código está em `wine/*.patch`.

**`wineserver`, novo na v0.3.1.** Um programa com um temporizador parado se mantinha ocupado à toa, e o `wineserver` também,
com cerca de meio núcleo cada. O Wine corrigiu isso em 14 de dezembro (commit `7a89cb87c7`, de Piotr Caban), depois da versão
que o MetalSharp 17.0 usa. O AoE IV tem o problema o tempo todo, até no menu. Primeiros dois minutos da primeira missão da
campanha, medianas:

| | Antes | Depois |
|---|---|---|
| `wineserver` | 42 a 43% de um núcleo | 2% |
| Jogo, todas as tarefas | 287 a 292% | 229% |

A partida "depois" usou uma pequena mudança nossa no `ntdll.dll`, que evita o mesmo estouro. Com a v0.3.1 como
foi publicada, numa partida de um minuto e meio, o `wineserver` ficou em 3%. O FPS não mudou, porque neste Mac o limite é a placa de vídeo.

**`ntdll.so`.** A volta ao código emulado não precisa mais de um sinal do macOS, que é lento, e três indicadores do
processador (PF, AF e DF) são mantidos quando uma tarefa é pausada.

- Com o FEX deste projeto e 4 tarefas: de 2,4 para 1,6 µs por exceção. Com 1 tarefa não muda (0,54 e 0,53 µs).
- Com a mudança menor do FEX proposta ao MetalSharp, uma pausa de uns 4 s depois do início da missão apareceu em 3 de 3
  partidas com o Wine original e em nenhuma das 2 com esta correção. Ela não aumenta o FPS.
- Com tudo o que está na v0.3.0, pela Steam e pelo Bridgeplay, no M2 Pro (3024x1890, Alta, escala 70%, limite em 60): 3,5
  minutos da primeira missão da campanha tiveram média de 43 FPS e pior momento de 35,5, sem pausa longa.

## Mullion

O `setup.sh` põe um Mullion mais novo na nossa cópia (`scripts/fix-mullion.sh`; `--undo` volta ao original). O AoE IV pede duas
vezes por quadro a mesma cópia suavizada da imagem, e a nossa mudança dispensa a segunda. O ganho é de cerca de 1 FPS. Na
primeira abertura os shaders são preparados de novo, então espere engasgos curtos nos primeiros minutos. Detalhes em
`mullion/README.md`.

## Correções do FEX na v0.3.0

Os patches 0006 e 0007 corrigem defeitos deste fork, não do MetalSharp. O AoE IV nunca mostrou esses defeitos. Eles
apareceram quando abrimos outro jogo, o It Takes Two, que fechava em 6 segundos, e numa revisão do código.

- DLLs abertas só como dados não são mais lidas como se estivessem carregadas.
- Código que reescreve a si mesmo, traduções reaproveitadas e registradores lidos por outra tarefa agora dão o resultado certo.
- `tests/map_data.c` e `tests/review_checks.c` reproduzem a maior parte deles.

O It Takes Two agora abre, mas ainda não jogamos com este FEX, e só o AoE IV usa esta ferramenta.

## Propostas ao MetalSharp e ao Mullion

O Age of Empires IV é a base de teste: gera milhares de exceções por segundo e reescreve o próprio código o tempo todo.
Carregamos a primeira missão da campanha mais de 20 vezes para descobrir de quais correções ele precisa, e jogamos cinco
sessões com elas.

- Wine: [#371](https://github.com/metalsharp/MetalSharp-Wine/pull/371) e
  [#390](https://github.com/metalsharp/MetalSharp-Wine/pull/390)
- Mullion: [dttdrv/mullion#809](https://github.com/dttdrv/mullion/pull/809)
- FEX: [#373](https://github.com/metalsharp/MetalSharp-Wine/pull/373),
  [#374](https://github.com/metalsharp/MetalSharp-Wine/pull/374) e o plano na
  [#372](https://github.com/metalsharp/MetalSharp-Wine/issues/372)

Este projeto mantém as próprias cópias até uma versão do MetalSharp trazer essas correções.

## Problemas comuns

| Sintoma | O que fazer |
|---|---|
| O clique do mouse cai fora do lugar | Escolha no jogo a maior resolução da lista (no MacBook Pro 14", 3024x1890) em tela cheia, ou use o modo janela |
| Engasgos curtos, umas duas vezes por segundo, que pioram com a partida | Desligue o **treinamento dinâmico** nas opções do jogo |
| O jogo fecha sozinho numa partida online | Desligue o **chat de voz do jogo** e use outro programa, como o Discord (veja **Problemas conhecidos**) |
| FPS preso em 30 | Aumente o limite de FPS nas opções de vídeo do jogo |
| Tela preta depois da página de acessibilidade | Desligue o HDR (veja o README em inglês) |
| O jogo perde a conexão online | Veja `scripts/net-fix.sh` e **leia antes o aviso de segurança**: ele enfraquece uma checagem de certificados |
| Parou de abrir depois de uma atualização | Rode `./setup.sh` de novo e depois `./steam-tool/map-aoe4.sh` |
| Quero voltar ao MetalSharp 5.0 que eu já tinha | Crie o arquivo `~/wine-patch/metalsharp/use-ms5`; apague-o para usar o 17. Cada versão tem os próprios saves |

**Desfazer:** `./steam-tool/map-aoe4.sh undo` devolve o AoE IV ao Bridgeplay. No app, é o botão **Desfazer**.

## Avisos

- No modo **online**, três partidas foram testadas no M2 Pro: uma caiu aos 24 minutos, no chat de voz, antes da correção; uma com a v0.3.0 e a voz desligada foi até o fim (uns 40 minutos, média de 33,6 FPS); e uma de 67 minutos com a voz ligada também (média de 35,6 FPS). Usar é por sua conta e risco.
- O Wine não isola o jogo: programas de Windows nesse ambiente podem ler e gravar os seus arquivos.
- Não publique o `config.vdf` nem as cópias dele: podem conter o acesso à sua conta da Steam.
- Este projeto não remove nem contorna a proteção do jogo, e não vai fazer isso.

## Agradecimentos

Quase tudo aqui se apoia no trabalho de outras pessoas:

- **Coderunner07**, que criou o [aoe4-mac](https://github.com/Coderunner07/aoe4-mac) e mostrou que dava para rodar o jogo assim
- **Tarik Caramanico**, autor das correções do FEX no [ageofempires-android](https://github.com/tarikbc/ageofempires-android)
- A equipe do [MetalSharp](https://github.com/metalsharp/MetalSharp-Wine), pelo Wine para Apple Silicon
- **dttdrv** e os colaboradores do [Mullion](https://github.com/dttdrv/mullion), que traduz DirectX 12 para Metal
- **Ryan Houdek** e a equipe do [FEX](https://github.com/FEX-Emu/FEX), pelo tradutor de código Intel
- [Bridgeplay](https://github.com/raymondchins/Bridgeplay) e [NotProton](https://github.com/NotProtonNot/NotProton), que ligam a Steam do Mac aos jogos de Windows
- O projeto [Wine](https://www.winehq.org), base de tudo isso

As licenças estão em [LICENSE](LICENSE) e na pasta [LICENSES](LICENSES).
