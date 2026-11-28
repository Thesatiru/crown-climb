# Crown Climb

Party game de Roblox do estúdio Ratworks: rei da montanha com o giro rei contra todos.
O documento de design fica no Google Drive, na pasta do projeto.

## Primeira vez no computador

1. Clone o repositório e abra a pasta no VS Code.
2. No terminal da pasta, instale as ferramentas do projeto:
   ```
   rokit install
   ```
3. Inicie o Rojo:
   ```
   rojo serve
   ```
4. No Roblox Studio, abra um lugar novo (o modelo **Baseplate** serve), abra o plugin do Rojo e clique em **Connect**.
5. Aperte **Play**. Se o lugar não tiver uma pasta `Map` no Workspace, o blocão de teste é criado sozinho.

Para testar com mais de um jogador: aba **Test** > **Clients and Servers**, escolha 2 jogadores e clique em **Start**.

## O que já funciona (Fase 0)

- Lobby que espera o mínimo de jogadores (no Studio, 1 basta).
- Contagem, partida de 10 minutos e ranking no fim.
- Pontos por segundo em cima do topo, contados pelo servidor.
- Quem chega com a partida rolando aparece no lobby e pode entrar pelo botão.
- Quem morre ou cai do mapa durante a partida volta para a base da montanha.

## Coroa (início da Fase 1)

- Abertura de 1 minuto sem rei: quem fizer mais pontos no topo vira o primeiro rei.
- Na coroação, o rei vai para o topo e todos os outros voltam para a base.
- Cada príncipe tem uma barra: enche no topo, desce devagar fora dele e trava com 2 ou mais príncipes no topo.
- Quem fica 20 s no topo toma a coroa e ganha um bônus. O rei ganha pontos por segundo de reinado.
- Se o rei morrer (inclusive apertando Reset ou caindo do mapa), ele perde a coroa e renasce na base. A coroa vai para quem tem mais pontos, e só essa pessoa é levada ao topo.
- Se o rei sair do jogo, acontece o mesmo (provisório, ajustável na Config).
- O rei tem uma marca "REI" em cima da cabeça até a coroa ser modelada.

## Empurrão básico

- PC: botão esquerdo do mouse. Celular: botão "Empurrar" na tela. Controle: R2.
- Empurra todos os jogadores dentro de um cone na frente do personagem, inclusive o rei.
- Quem é empurrado vira boneco mole, voa para trás girando e fica caído no chão. Passado o atordoamento, levanta quando o jogador andar ou pular. Há um tempo de espera entre empurrões.
- O servidor decide se o empurrão vale; o computador de quem foi empurrado aplica o efeito. Valores na Config (seção `Push`).

## Onde fica cada coisa

| Arquivo | O que faz |
|---|---|
| `src/shared/Config.luau` | Todos os valores ajustáveis (tempos, pontos, tamanho do blocão). Comece por aqui. |
| `src/shared/Types.luau` | Tipos usados pelo servidor e pelo cliente. |
| `src/server/init.server.luau` | Liga os serviços do servidor. |
| `src/server/MapService.luau` | Encontra ou cria o mapa e teleporta jogadores. |
| `src/server/ScoreService.luau` | Guarda os pontos de cada jogador. |
| `src/server/CrownService.luau` | Abertura, coroação, barras dos príncipes e pontos do rei. |
| `src/server/PushService.luau` | Empurrão: confere o pedido e decide quem é empurrado. |
| `src/server/RagdollService.luau` | Deixa o personagem mole (ragdoll) por um tempo. |
| `src/server/RoundService.luau` | Ciclo da partida: lobby, contagem, partida e ranking. |
| `src/client/init.client.luau` | Interface provisória: tempo, pontos, coroa, barra, botão de entrar e ranking. |
| `src/client/PushController.luau` | Empurrão: controles e efeito de ser empurrado. |

## Montando o mapa de verdade

Crie no Workspace uma pasta `Map` com:

- `LobbySpawn` (SpawnLocation): onde os jogadores nascem e esperam.
- `TopZone` (Part, de preferência transparente e sem colisão): a área do topo que dá pontos.
- `BaseSpawns` (Folder): uma Part na base de cada face da montanha.

Com essa pasta no lugar, o blocão de teste não é mais criado.

## Regras de código

- O servidor é a autoridade: o cliente só pede, o servidor confere e decide.
- Todo RemoteEvent é validado no servidor.
- `--!strict` em todos os arquivos.
- Nada de números soltos no código: valores vão para `Config.luau`.
- Nomes de código em inglês, comentários em português.
