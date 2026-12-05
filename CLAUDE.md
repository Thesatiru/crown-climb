# Crown Climb

Party game de Roblox do estúdio **Ratworks**: rei da montanha com o giro "rei contra todos".
Público: crianças e pré-adolescentes, com foco também no Brasil. Lançamento-meta: **25/06/2027**.

O documento de design completo (fonte da verdade para regras e decisões) está no Google Drive:
https://docs.google.com/document/d/1JJqEDQboKuRsvgbFfvIBwHaM_ZB8da-fjbvQYvIhNIo/edit

## Quem trabalha aqui e como

- Equipe: Rafael (dono do projeto) e um colega da faculdade. Os dois são iniciantes em Luau.
- **O código é escrito pelo Claude.** As pessoas testam no Roblox Studio, decidem o design, montam mapas, fazem arte e animações e ajustam valores na `Config`.
- Fale sempre em **português**, com explicações **passo a passo** e aplicadas ao projeto.
- Ao terminar uma mudança, diga em poucas linhas o que mudou e **como testar no Studio** (o que fazer e o que deve aparecer).
- Se aparecer um erro do Output do Studio, peça a mensagem completa (arquivo e linha) antes de chutar a causa.
- O ritmo é flexível: só o checkpoint de 31/01/2027 e o lançamento são datas fixas. Prefira entregas pequenas que dá para testar no mesmo dia.
- Às vezes o Rafael trabalha num notebook com Linux, **sem Roblox Studio**. Nesses dias: valide com `rojo build`, não dependa de ver o resultado e deixe um roteiro de teste para rodar depois no PC.
- O documento de design é a fonte da verdade. Se uma regra daqui divergir dele, siga o documento e avise.

## Ferramentas

- Rojo 7.7.1 via Rokit (`rokit.toml`). Comandos: `rokit install`, `rojo serve`, `rojo plugin install`.
- VS Code com as extensões Rojo e Luau Language Server.
- Git com GitHub Desktop ou linha de comando.
- Validar o projeto sem o Studio: `rojo build -o build.rbxl` (o `.rbxl` não vai para o Git).
- Checar os tipos sem o Studio (usa o servidor da extensão Luau do VS Code):
  `rojo sourcemap -o sourcemap.json && ~/.vscode/extensions/johnnymorganz.luau-lsp-*/bin/server analyze --platform=roblox --sourcemap=sourcemap.json --definitions=$HOME/.config/Code/User/globalStorage/johnnymorganz.luau-lsp/globalTypes.PluginSecurity.d.luau src`
  No PC com Windows (Git Bash), o servidor é `~/.vscode/extensions/johnnymorganz.luau-lsp-*-win32-x64/bin/server.exe` e as definições ficam em `$APPDATA/Code/User/globalStorage/johnnymorganz.luau-lsp/globalTypes.PluginSecurity.d.luau`.

### Roblox Studio pelo MCP (PC com Windows, desde 05/12/2026)

O Claude está conectado ao Studio pelo MCP (`.mcp.json`). Regras:
- **Scripts continuam só em `src/`, pelo Rojo.** Nunca criar nem editar scripts pelo MCP (o Rojo sobrescreveria, e o código sairia do Git).
- Usar o MCP para **inspecionar** o place (hierarquia, `Workspace.Map`, objetos) e conferir se bate com o código.
- **Antes de criar ou apagar objetos no place pelo MCP, dizer o que vai fazer e esperar o Rafael confirmar.**
- Primeira inspeção (05/12/2026, modo Edit): o Workspace tem só `Terrain`, `Camera`, `Baseplate` e uma `SpawnLocation` padrão em (0, 0.5, 0). **Não existe `Workspace.Map`**, então `Map/LobbySpawn`, `Map/TopZone` e `Map/BaseSpawns` não existem no place: o `MapService` cria o blocão de teste ao dar Play. A `SpawnLocation` padrão fica no mesmo lugar do centro do blocão; o código manda todo mundo para o `LobbySpawn`. Decisão (05/12/2026): deixar como está e remover quando a Montanha Verde for montada.

## Regras de código (obrigatórias)

- `--!strict` no topo de todo arquivo e sem erros de tipo.
- **Servidor é a autoridade.** O cliente só pede; o servidor confere e decide. Pontos, coroa, barras e habilidades são decididos no servidor.
- Todo `RemoteEvent` é validado no servidor (estado da partida, quem pediu, limite de frequência). Exemplo: `onRequestJoin` em `RoundService`.
- Nada de números soltos: valores ajustáveis vão para `src/shared/Config.luau`, com comentário em português explicando.
- APIs modernas (`task.wait`, `task.spawn`, `task.delay`, `Random.new()`).
- Nomes de código em inglês; **comentários em português**; **textos da interface em inglês** (nomes de habilidades, botões, HUD). Nomes das habilidades na tela: Air Current, Wind Pressure, Tornado, Super Jump, Wind Ball, Updraft, Double Jump, Light Feet, Pressure Jump. Ainda em português, para traduzir: HUD provisório (`init.client.luau`), botão "Empurrar" (`PushController`) e marca "REI" (`Config.Crown.KingMarkerText`).
- Código só nos arquivos de `src/`. Nunca orientar a editar scripts dentro do Studio (o Rojo sobrescreve).
- Comentários explicam o "porquê" de cada parte, pensando em quem está aprendendo a ler Luau.

## Estrutura

| Caminho | Vira no Studio | O que faz |
|---|---|---|
| `src/shared/Config.luau` | ReplicatedStorage.Shared | Todos os valores ajustáveis |
| `src/shared/Types.luau` | ReplicatedStorage.Shared | Tipos compartilhados (`MatchState`, `RankingEntry`) |
| `src/server/init.server.luau` | ServerScriptService.Server | Liga os serviços na ordem |
| `src/server/MapService.luau` | módulo do servidor | Acha ou cria o mapa; teleporta (lobby, base, topo) |
| `src/server/ScoreService.luau` | módulo do servidor | Guarda pontos; pontos por ficar no topo na abertura |
| `src/server/CrownService.luau` | módulo do servidor | Abertura, coroação, barras dos príncipes, pontos do rei |
| `src/server/PushService.luau` | módulo do servidor | Empurrão: valida o pedido, acha os alvos no cone, avisa cada alvo |
| `src/server/RagdollService.luau` | módulo do servidor | Boneco mole no servidor: solta as juntas, valida o pedido de levantar, levanta sozinho após o tempo máximo |
| `src/shared/Ragdoll.luau` | ReplicatedStorage.Shared | Troca as juntas (Motor6D ou AnimationConstraint) por BallSocketConstraint e volta; usado pelos dois lados |
| `src/server/RoundService.luau` | módulo do servidor | Ciclo: Waiting → Intermission → Playing → Results |
| `src/shared/AbilityCatalog.luau` | ReplicatedStorage.Shared | Consulta reis, habilidades e passivas da Config; confere a Config ao iniciar (avisos no Output) |
| `src/server/AbilityService.luau` | módulo do servidor | Habilidades: publica a build de cada jogador, valida o pedido e chama o módulo da habilidade |
| `src/server/Abilities/` | módulos do servidor | Um módulo por habilidade feita (`activate`): decide o efeito e a força |
| `src/server/AbilityEffects.luau` | módulo do servidor | Visuais das habilidades: pasta `Workspace.AbilityEffects` (fora do personagem, por causa do ragdoll), parte de enfeite sem colisão, partículas |
| `src/client/AbilityController.luau` | módulo do cliente | Habilidades: teclas, pedido ao servidor, efeito quando aprovado e painel provisório de recargas |
| `src/client/Abilities/` | módulos do cliente | Um módulo por habilidade feita (`apply` no próprio personagem; `init` opcional, ex.: Pulo Duplo escuta o pulo) |
| `docs/roteiros-de-teste/` | (não vai para o Studio) | Roteiros para testar no Studio o que foi feito sem ele |
| `src/client/init.client.luau` | StarterPlayerScripts.Client | Interface provisória criada por código |
| `src/client/PushController.luau` | módulo do cliente | Empurrão: controles (mouse, botão na tela, R2) e efeito de ser empurrado |

`default.project.json` também cria `ReplicatedStorage.MatchInfo` (Folder) e `ReplicatedStorage.Remotes` (`RequestJoin`, `MatchResults`, `RequestPush`, `ApplyKnockback`, `RecoverFromRagdoll`, `RequestAbility`, `AbilityActivated`, `CancelAbility`). RemoteEvents novos entram ali.

**Como o servidor conversa com o cliente:**
- Atributos em `MatchInfo`: `State`, `EndsAt`, `MinPlayers`, `KingUserId` (0 = sem rei), `OpeningEndsAt`, `Contested`.
- Atributos no `Player`: `InMatch`, `Points`, `CrownProgress`; habilidades: `Ability1`..`Ability3` e `Passive` (build atual, só na partida) e `Cooldown_<Id>` (horário do servidor em que fica pronta).
- Tempo: sempre `Workspace:GetServerTimeNow()`, igual no servidor e no cliente.

**Mapa:** se não existir `Workspace.Map`, o `MapService` cria um blocão de teste (pirâmide de degraus com 4 faces, lobby cercado). Um mapa feito no Studio precisa de `Map/LobbySpawn` (SpawnLocation), `Map/TopZone` (Part) e `Map/BaseSpawns` (Folder com Parts). A Montanha Verde (abaixo) vai seguir essa mesma estrutura.

## Regras do jogo (resumo)

- Partidas de ~10 minutos com lobby; quem chega no meio espera no lobby e pode entrar pelo botão.
- **Sem HP e sem dano.** Ninguém perde vida por habilidade ou empurrão: o jogo é de derrubar (empurrão, boneco mole, controle). Habilidades nunca causam dano.
- Quem não é rei é **príncipe** (o Príncipe do Gelo sobe para virar Rei do Gelo).
- **Abertura** (1º minuto): sem rei; quem fizer mais pontos no topo vira o primeiro rei.
- **Coroação**: o rei vai para o topo e todos os outros voltam para a base.
- **Rei que morre perde a coroa** (Reset, queda do mapa, qualquer morte): ele renasce na base como príncipe e a coroa vai para quem tem mais pontos. Só o herdeiro vai ao topo, e as barras zeram. Cair tem que custar caro, porque a montanha vai crescer (`Config.Crown.KingLosesCrownOnDeath`).
- **Empurrão básico** (todos contra todos, inclusive o rei): clique esquerdo no PC, botão "Empurrar" na tela do celular, R2 no controle. Atinge **todos** dentro de um cone na frente do jogador; o alvo vira boneco mole (ragdoll, sem desmontar), voa para trás e para cima girando e fica caído pelo menos o tempo do atordoamento; depois disso levanta quando o jogador andar ou pular (ou sozinho após `MaxRagdollSeconds`). O servidor solta as juntas (todos veem); o cliente do alvo também solta, aplica o voo e o estado `Physics`, e ao levantar avisa o servidor (`RecoverFromRagdoll`, validado pelo tempo mínimo). **O servidor decide, o cliente do alvo aplica:** o servidor valida (partida, vivo, tempo de espera, alcance com folga para o atraso) e avisa o cliente de cada alvo, que aplica o impulso no próprio personagem (por causa do network ownership). Valores em `Config.Push`.
- **Recarga do empurrão: 5 s** (decidido em 02/12/2026, para dois jogadores não prenderem um terceiro só com empurrões). Já está em `Config.Push.CooldownSeconds`.
- **Estrutura de cada rei:** 6 habilidades em duas categorias (3 de **ataque e controle** e 3 de **mobilidade**) e algumas **passivas**.
  - **Rei:** escolhe 3 habilidades, misturando as categorias como quiser, e 1 passiva. Poder proporcional ao número de jogadores; ganha pontos por tempo de reinado.
  - **Príncipe:** 1 habilidade e 1 passiva. Ficar 20 s no topo toma a coroa (+ bônus). A barra desce devagar fora do topo e trava com 2 ou mais príncipes no topo.
- **Teclas das habilidades:** rei usa **Q, E e R** para as 3 habilidades da build e **F** para a habilidade roubada; príncipe usa **Q**. Controle: X, Y, R1 (e L1 para a roubada). Celular: um botão na tela por habilidade. Em `Config.AbilitySystem.Slots` e `StolenSlot`.
- **Roubo de habilidade**: quem toma a coroa usa uma habilidade do rei anterior durante o próprio reinado (tecla F, já reservada; o roubo ainda não existe).
- **Reis do lançamento**: Fogo (área), Gelo (controle, paredes, chão escorregadio), Ar (mobilidade e empurrão), Sombras (2 ou 3 invocações curtas) e Arthur (espada, escudo, investida, grito).
- **Escolha de rei:** na primeira vez, o jogador escolhe **1 rei inicial** entre Fogo, Gelo e Ar. Os outros reis e as habilidades extras são comprados com moedas.
- **Monetização justa**: tudo desbloqueável jogando; Robux só adianta, nunca dá poder.
- Cuidado com direitos autorais: nada de elementos marcantes de obras existentes (ex.: sombras de Solo Leveling, a bola de ar do Aang).

## Rei do Ar (primeiro rei, definido em 02/12/2026)

Detalhes e motivos de cada regra: seção "Rei do Ar: habilidades (rascunho)" do documento de design. Valores provisórios, para ajustar nos testes.

| Nome na tela (nome em português) | Tipo | Recarga | Resumo |
|---|---|---|---|
| Air Current (Corrente de Ar) | Ataque e controle | 10 s | Faixa de vento por ~5 s na direção em que o usuário olha. Empurra quem está dentro; contra o vento, fica lento. Sem ragdoll. No topo, só deixa lento. |
| Wind Pressure (Pressão de Vento) | Ataque e controle | 13 s | Vento de cima para baixo numa área circular: ragdoll no chão por ~3 s. Quem usa fica parado e sem outras habilidades enquanto conjura. Quem está preso na zona da coroa não enche a barra. |
| Tornado | Ataque e controle | 20 s | Conjuração interrompível (se atingido, perde e espera os 20 s). Nasce pequeno, cresce e some, andando devagar em linha reta. Prende no máximo 1,5 a 2 s e solta perto. |
| Super Jump (Super Pulo) | Mobilidade | 5 s | Pulo giratório alto para a direção escolhida. |
| Wind Ball (Bola de Vento) | Mobilidade | 15 s | Bem mais rápida que andar (~2,5x), com arrancada no início. Faz curva com o movimento/câmera, com limite de giro (como uma bola rolando, sem andar de lado de repente). Dura 3 a 4 s; pular ou apertar a tecla de novo cancela antes. Não leva ninguém. Serve para subir rotas fáceis e se reposicionar no topo. (Regra revista em 05/12/2026 depois do teste: a versão em linha reta mudava pouco a velocidade e não dava para controlar.) |
| Updraft (Corrente Ascendente) | Mobilidade | 15 s | Coluna de vento para cima por 4 s, mais alta que o Super Pulo; **qualquer jogador** pode usar. Pode ser criada na zona da coroa (quem sobe controla a queda e volta). |
| Double Jump (Pulo Duplo) | Passiva | 7 s | Pulo extra no ar; o ícone da passiva no HUD mostra a recarga. |
| Light Feet (Pés Leves) | Passiva | 6 s após o efeito | Ao derrubar alguém (habilidade ou empurrão), +50% de velocidade por 3 s. |
| Pressure Jump (Pulo de Pressão) | Passiva | 15 s | O pulo vai mais alto e derruba quem está perto (ragdoll de ~1 s). Por enquanto dispara em qualquer pulo. |

As habilidades que aparecem no protótipo do inventário eram só exemplo; valem as desta tabela.

## Mapas

- **Lançamento:** a **Montanha Verde** (neutra, floresta com montanha, sem tema de rei) e um mapa com o tema de um rei; um terceiro se o prazo deixar. Os outros mapas temáticos vêm em atualizações.
- **Montanha Verde:** base de ~200 studs, topo a ~70 studs, anel do meio a 35. Topo de ~40 studs com a zona da coroa no centro, **sem grade** (para dar para empurrar) e uma entrada por face.
- **Quatro rotas:** Norte parkour nas árvores (~15 s), Leste corrida com troncos rolando e pêndulos de pedra (~20 s), Sul escalada em paredões com agarras e vinhas (~20 s), Oeste trilha segura em zigue-zague (~25 s).
- **Anel do meio** liga as rotas e segura quem cai: quem cai de um desafio para no patamar de baixo, não na base. Cantos fechados por paredões que não dá para subir.
- Desenhos do layout: Drive, `Crown Climb/04 - Arte e assets/Mapas`. Modelos: `Modelos/Estruturas/Mapa 1 (Floresta com montanha)`.

## Arte e assets

- Modelos 3D: low poly com faces retas, em FBX, com uma parte separada por cor ou material (cor e material ajustados no Studio). Já existem: coroa do rei e tiara do príncipe (`Modelos/Reis`), trono (`Modelos/Estruturas`) e o pacote da floresta, a árvore espiral e os paredões e topo da Montanha Verde.
- Interfaces, ícones e cartas: **pixel art**. Referência: o protótipo do inventário de reis em `04 - Arte e assets/HUD e interfaces`.
- Animações: publicadas no Roblox com a comunidade **Ratworks** como dona (animação de outro dono não toca num jogo do grupo). O ID publicado é o que vai no código.
- A marca "REI" em cima da cabeça é provisória: a troca pela coroa modelada é uma tarefa pendente.

## Onde estamos

- **Fase 0 pronta e testada no Studio:** lobby, contagem, partida, pontos no topo, ranking, entrada no meio da partida, volta à base ao morrer.
- **Fase 1 (fatia vertical):** coroa feita e testada com 1, 2 e 3 jogadores (abertura, coroação, barra de 20 s com decaimento e trava, pontos e bônus do rei, rei que morre perde a coroa). Empurrão com boneco mole feito e testado no Studio; falta sentir o atraso num servidor de verdade. Ponto fraco conhecido: um trapaceiro pode ignorar o aviso de empurrão no próprio cliente.
- **Design do Rei do Ar fechado.**
- **Sistema de habilidades (base) feito em 02/12/2026 no notebook; primeiro teste no Studio em 05/12/2026** (resultado abaixo). Roteiro de teste: `docs/roteiros-de-teste/2026-12-02-habilidades-base.md`.
  - Definições em `Config.Kings`, `Config.Abilities`, `Config.Passives` (categoria, recarga, `Implemented` e valores); regras, build padrão e teclas em `Config.AbilitySystem`.
  - Todos usam a build padrão: rei = Super Pulo, Bola de Vento, Corrente Ascendente (as 3 de mobilidade) + Pulo Duplo; príncipe = Super Pulo + Pulo Duplo. As habilidades com `Implemented = false` aparecem no painel como "ainda não feita".
  - Teclas: rei Q/E/R (+ F reservado para a roubada), príncipe Q; controle X/Y/R1 (+ L1); botões na tela no celular.
  - O servidor confere: limite de frequência, partida rolando, jogador na partida, habilidade na build atual, habilidade feita, recarga, vivo e não caído (ragdoll).
  - Mesmo padrão do empurrão: o servidor decide e o cliente aplica no próprio personagem. Isso dá um atraso de ida e volta (o ping) entre apertar e pular; sentir num servidor de verdade se incomoda.
  - Feitas: **Super Pulo**, **Pulo Duplo**, **Bola de Vento** e **Corrente Ascendente**. Teste no Studio (05/12/2026): Super Pulo e Corrente Ascendente aprovados; Bola de Vento refeita com a regra nova (velocidade, arrancada, curva com limite, cancelar), **falta testar**; Pulo Duplo sem resultado registrado.
  - Bola de Vento: o controle do jogador fica intacto e a direção desejada vem de `humanoid.MoveDirection` (já em relação à câmera). Quem move é uma `LinearVelocity` no modo plano (só horizontal, `Config.Abilities.WindBall.MaxForce`), criada pelo cliente no próprio personagem; o corpo é virado para a direção da bola (`AutoRotate` desligado). Tentativas que não funcionaram: forçar `AssemblyLinearVelocity` no Heartbeat (o controle do personagem freava) e ler o `PlayerModule` com `humanoid:Move` (a bola não virava no teste). Alternativa guardada (05/12/2026): se a curva pelas teclas ficar ruim no teste, no PC virar pela câmera (shift lock).
  - Habilidade que dura pode ter `cancel`: no cliente, a tecla da habilidade ativa cancela em vez de pedir de novo; o cliente avisa o servidor pelo RemoteEvent `CancelAbility` (validado: limite de frequência, texto, habilidade na build) e o servidor chama o `cancel` do módulo. A recarga não muda ao cancelar.
  - Habilidade que afeta outros jogadores (ex.: Corrente Ascendente): o servidor confere quem é atingido e manda `AbilityActivated` para o cliente de **cada** atingido, que aplica o efeito no próprio personagem. O `AbilityController` aplica qualquer efeito aprovado pelo servidor, mesmo de habilidade que não está na build do jogador.
  - Visuais criados pelo servidor (todos veem): bola presa ao personagem com Weld, coluna ancorada no chão (raio para baixo, ignorando personagens e partes sem colisão).
  - Em aberto para os testes: o que acontece ao usar o Super Pulo em cima da Bola de Vento (hoje não há regra). Habilidade nova = módulo em `src/server/Abilities/` + módulo em `src/client/Abilities/` + uma linha em cada lista (`handlers` e `effects`) + `Implemented = true`.
- **Decisão provisória:** se o rei sair do jogo, a coroa vai para quem tem mais pontos (`Config.Crown.GiveCrownToTopScorerWhenKingLeaves`).

## Próximos passos (trilho principal da Fase 1, nesta ordem)

1. ~~Recarga do empurrão para 5 s.~~ Feito.
2. ~~Base do sistema de habilidades com o Super Pulo e o Pulo Duplo.~~ Feito; **falta testar no Studio** (`docs/roteiros-de-teste/2026-12-02-habilidades-base.md`).
3. ~~Resto da mobilidade: Bola de Vento e Corrente Ascendente.~~ Feito. Corrente Ascendente aprovada; **Bola de Vento refeita, falta testar**.
4. Ataque e controle: Corrente de Ar, Pressão de Vento e, por último, o Tornado.
5. Passivas restantes: Pés Leves e Pulo de Pressão.
6. Roubo de habilidade ao tomar a coroa.
7. Poder do rei proporcional ao número de jogadores.
8. HUD mínimo: barra, quem é o rei, tempo, habilidades e recargas.
9. Montar a Montanha Verde no Studio a partir do blocão, com os modelos do Drive.
10. Obstáculos móveis da rota leste (troncos rolando, pêndulos) e escalada da rota sul (agarras e vinhas).
11. Partidas de teste e checkpoint de 31/01/2027: a fatia está jogável e divertida?

Tarefas livres e o backlog completo estão no documento de design.

## Pontos em aberto (não decidir sozinho; perguntar)

- Como evitar o rei que nunca cai (opção registrada: "cabeça a prêmio").
- Número de jogadores por servidor e o que acontece com poucos jogadores.
- O que acontece se o rei sair (hoje: provisório, ver acima).
- Habilidades e passivas dos outros 4 reis.
- Moedas por colocação e preços.
- Eventos da Montanha Verde e qual rei ganha o primeiro mapa temático.

## Trabalho em dupla

- O jogo está publicado (privado) na comunidade Ratworks, com acesso por cargo só para quem trabalha no Crown Climb. O código vem do Git pelo Rojo; mapa e modelos ficam no lugar compartilhado (Team Create).
- **Antes de conectar o Rojo no lugar compartilhado, rode `git pull`.** Quem conecta sobe o código do próprio PC e pode sobrescrever o do outro.
- Commits pequenos, com mensagem em português dizendo o que mudou.
- Outros chats do Claude cuidam de outras partes: documentação e organização, modelagem 3D, e layout de telas e mapas. Aqui é só código.
