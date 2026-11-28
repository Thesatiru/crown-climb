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

## Ferramentas

- Rojo 7.7.1 via Rokit (`rokit.toml`). Comandos: `rokit install`, `rojo serve`, `rojo plugin install`.
- VS Code com as extensões Rojo e Luau Language Server.
- Git com GitHub Desktop ou linha de comando.
- Validar o projeto sem o Studio: `rojo build -o build.rbxl` (o `.rbxl` não vai para o Git).

## Regras de código (obrigatórias)

- `--!strict` no topo de todo arquivo e sem erros de tipo.
- **Servidor é a autoridade.** O cliente só pede; o servidor confere e decide. Pontos, coroa, barras e habilidades são decididos no servidor.
- Todo `RemoteEvent` é validado no servidor (estado da partida, quem pediu, limite de frequência). Exemplo: `onRequestJoin` em `RoundService`.
- Nada de números soltos: valores ajustáveis vão para `src/shared/Config.luau`, com comentário em português explicando.
- APIs modernas (`task.wait`, `task.spawn`, `task.delay`, `Random.new()`).
- Nomes de código em inglês; comentários e textos de interface em português.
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
| `src/client/init.client.luau` | StarterPlayerScripts.Client | Interface provisória criada por código |
| `src/client/PushController.luau` | módulo do cliente | Empurrão: controles (mouse, botão na tela, R2) e efeito de ser empurrado |

`default.project.json` também cria `ReplicatedStorage.MatchInfo` (Folder) e `ReplicatedStorage.Remotes` (`RequestJoin`, `MatchResults`, `RequestPush`, `ApplyKnockback`, `RecoverFromRagdoll`). RemoteEvents novos entram ali.

**Como o servidor conversa com o cliente:**
- Atributos em `MatchInfo`: `State`, `EndsAt`, `MinPlayers`, `KingUserId` (0 = sem rei), `OpeningEndsAt`, `Contested`.
- Atributos no `Player`: `InMatch`, `Points`, `CrownProgress`.
- Tempo: sempre `Workspace:GetServerTimeNow()`, igual no servidor e no cliente.

**Mapa:** se não existir `Workspace.Map`, o `MapService` cria um blocão de teste (pirâmide de degraus com 4 faces, lobby cercado). Um mapa feito no Studio precisa de `Map/LobbySpawn` (SpawnLocation), `Map/TopZone` (Part) e `Map/BaseSpawns` (Folder com Parts).

## Regras do jogo (resumo)

- Partidas de ~10 minutos com lobby; quem chega no meio espera no lobby e pode entrar pelo botão.
- Quem não é rei é **príncipe** (o Príncipe do Gelo sobe para virar Rei do Gelo).
- **Abertura** (1º minuto): sem rei; quem fizer mais pontos no topo vira o primeiro rei.
- **Coroação**: o rei vai para o topo e todos os outros voltam para a base.
- **Rei que morre perde a coroa** (Reset, queda do mapa, qualquer morte): ele renasce na base como príncipe e a coroa vai para quem tem mais pontos. Só o herdeiro vai ao topo, e as barras zeram. Cair tem que custar caro, porque a montanha vai crescer (`Config.Crown.KingLosesCrownOnDeath`).
- **Empurrão básico** (todos contra todos, inclusive o rei): clique esquerdo no PC, botão "Empurrar" na tela do celular, R2 no controle. Atinge **todos** dentro de um cone na frente do jogador; o alvo vira boneco mole (ragdoll, sem desmontar), voa para trás e para cima girando e fica caído pelo menos o tempo do atordoamento; depois disso levanta quando o jogador andar ou pular (ou sozinho após `MaxRagdollSeconds`). O servidor solta as juntas (todos veem); o cliente do alvo também solta, aplica o voo e o estado `Physics`, e ao levantar avisa o servidor (`RecoverFromRagdoll`, validado pelo tempo mínimo). Tempo de espera entre empurrões. **O servidor decide, o cliente do alvo aplica:** o servidor valida (partida, vivo, tempo de espera, alcance com folga para o atraso) e avisa o cliente de cada alvo, que aplica o impulso no próprio personagem (por causa do network ownership). Valores em `Config.Push`.
- **Rei**: passiva + build de 3 habilidades; poder proporcional ao número de jogadores; ganha pontos por tempo de reinado.
- **Príncipes**: passiva + 1 habilidade. Ficar 20 s no topo toma a coroa (+ bônus). A barra desce devagar fora do topo e trava com 2 ou mais príncipes no topo.
- **Roubo de habilidade**: quem toma a coroa usa uma habilidade do rei anterior durante o próprio reinado.
- **Reis do lançamento**: Fogo (dano e área), Gelo (controle, paredes, chão escorregadio), Ar (mobilidade e empurrão) grátis; Sombras (2 ou 3 invocações curtas) e Arthur (espada, escudo, investida, grito) por moedas. Cada rei: 1 passiva + 6 habilidades.
- **Monetização justa**: tudo desbloqueável jogando; Robux só adianta, nunca dá poder.
- Cuidado com direitos autorais: nada de elementos marcantes de obras existentes (ex.: sombras de Solo Leveling).

## Onde estamos

- **Fase 0 pronta e testada no Studio:** lobby, contagem, partida, pontos no topo, ranking, entrada no meio da partida, volta à base ao morrer.
- **Fase 1 (fatia vertical) começou:** sistema da coroa feito (abertura, coroação, barra de 20 s com decaimento e trava, pontos e bônus do rei, marca "REI" provisória). Testado no Studio com 1, 2 e 3 jogadores.
- **Empurrão básico feito e testado no Studio** (boneco mole, arremesso longe, levanta ao se mexer). Falta testar num servidor de verdade para sentir o atraso de rede; a animação de empurrar (feita pela equipe) vai ajudar a esconder esse atraso. Ponto fraco conhecido: um trapaceiro pode ignorar o aviso de empurrão no próprio cliente (dá para conferir no servidor mais tarde).
- **Decisão provisória:** se o rei sair do jogo, a coroa vai para quem tem mais pontos, do mesmo jeito que quando ele morre (`Config.Crown.GiveCrownToTopScorerWhenKingLeaves`).

## Próximos passos (trilho principal da Fase 1, nesta ordem)

1. ~~Testar a coroa no Studio com 2 e 3 jogadores e ajustar.~~ Feito.
2. ~~Protótipo do empurrão básico.~~ Feito.
3. **Sistema de habilidades**: cooldown, build de 3 para o rei e 1 para o príncipe, configuração por tabela.
4. **Passiva e 6 habilidades do primeiro rei** (ainda a escolher; sugestão: Rei do Ar, porque força a resolver o empurrão cedo).
5. Roubo de habilidade ao tomar a coroa.
6. Poder do rei proporcional ao número de jogadores.
7. HUD mínimo da coroa (já existe uma versão provisória no cliente).
8. Evoluir o blocão para o primeiro mapa jogável (feito no Studio).
9. Partidas de teste e checkpoint de 31/01/2027: a fatia está jogável e divertida?

Tarefas livres (podem ser feitas em qualquer dia) e o backlog completo estão no documento de design.

## Pontos em aberto (não decidir sozinho; perguntar)

- Como evitar o rei que nunca cai (opção registrada: "cabeça a prêmio").
- Número de jogadores por servidor e o que acontece com poucos jogadores.
- O que acontece se o rei sair (hoje: provisório, ver acima).
- Passiva e habilidades de cada rei; preços e moedas por colocação; eventos de cada mapa.

## Trabalho em dupla

- O jogo está publicado (privado) na comunidade Ratworks, com acesso por cargo só para quem trabalha no Crown Climb. O código vem do Git pelo Rojo; mapa e modelos ficam no lugar compartilhado (Team Create).
- **Antes de conectar o Rojo no lugar compartilhado, rode `git pull`.** Quem conecta sobe o código do próprio PC e pode sobrescrever o do outro.
- Commits pequenos, com mensagem em português dizendo o que mudou.
