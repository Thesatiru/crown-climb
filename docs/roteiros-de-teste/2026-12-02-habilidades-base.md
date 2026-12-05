# Roteiro de teste: base das habilidades e mobilidade do Rei do Ar (02/12/2026)

Cobre: base do sistema, Super Pulo, Pulo Duplo, Bola de Vento e Corrente Ascendente.

Feito no notebook sem o Studio: só passou no `rojo build` e na checagem de tipos. Este roteiro é o primeiro teste de verdade.

> **Atualização 05/12/2026:** este roteiro ficou parcialmente desatualizado. As teclas agora são **Q, E e R** (F fica reservado para a habilidade roubada), os nomes na tela estão em inglês (Super Jump, Wind Ball, Updraft, Double Jump) e a Wind Ball foi refeita (rápida, com curva e cancelamento). Super Jump e Updraft já foram aprovados.

## Antes de começar

1. `git pull`.
2. `rojo serve` e conecte o plugin do Rojo no Studio.
3. Para testar mais rápido, você pode pôr `Config.Round.IntermissionSeconds = 5` (volte depois para 15).

## Teste 1: sozinho (Play)

1. Aperte **Play**. No **Output**, não pode aparecer nenhuma linha começando com `[Config de habilidades]`. Se aparecer, copie a linha: é um erro de digitação na Config.
2. Espere a partida começar. No **canto inferior esquerdo** aparece um painel:
   ```
   Build de príncipe
   [Q] Super Pulo: pronta
   Passiva Pulo Duplo: pronta
   ```
   Durante a abertura (1º minuto) ainda não há rei, então você é príncipe.
3. **Super Pulo parado:** fique parado e aperte **Q**. O personagem sobe bem mais alto que o pulo normal (cerca de 3 vezes) e dá uma volta no ar. O painel mostra a recarga descendo de 5 até "pronta".
4. **Super Pulo com direção:** segure **W** e aperte **Q**. Ele vai para frente e para cima, girando, bem mais longe que um pulo normal. Teste também com A, S e D.
5. **Recarga:** aperte Q várias vezes seguidas. Só o primeiro funciona; os outros são ignorados até o painel dizer "pronta".
6. **Pulo Duplo:** pule (espaço) e aperte espaço de novo no ar. Ele dá um segundo pulo. O painel mostra a recarga de 7 s.
   - Tente um terceiro pulo no ar: não pode funcionar.
   - Com a passiva em recarga, o pulo no ar não pode funcionar.
   - Um toque só no espaço, no chão, faz só o pulo normal (não pode gastar o Pulo Duplo).
7. **Super Pulo + Pulo Duplo:** aperte Q e, no alto, espaço. Os dois juntos devem levar bem alto.
8. **Virar rei:** fique no topo até o fim da abertura. O painel muda para:
   ```
   Build de rei
   [Q] Super Pulo: pronta
   [E] Bola de Vento: pronta
   [F] Corrente Ascendente: pronta
   Passiva Pulo Duplo: pronta
   ```
   Teste E e F nas seções "Bola de Vento" e "Corrente Ascendente" abaixo.
9. **Morrer:** aperte Reset. Você perde a coroa e o painel volta para "Build de príncipe".
10. **Fim da partida:** quando aparecer o ranking, o painel some e Q não faz nada.

## Teste 2: celular e controle (Play)

1. Na aba **Test**, use o emulador de dispositivo (ícone de celular) e escolha um celular. Na partida, aparecem os botões **Empurrar** e **Super Pulo** perto do botão de pular. Como rei, aparecem também **Bola de Vento** e **Corrente Ascendente**.
   - Confira se os botões não ficam um em cima do outro. Se ficarem, me mande um print.
2. O Pulo Duplo no celular: toque no botão de pular e toque de novo no ar.
3. Se tiver um controle: **X** = Super Pulo, **Y** = Bola de Vento, **R1** = Corrente Ascendente, **A** no ar = Pulo Duplo, **R2** = empurrão.

## Teste 3: dois ou três jogadores (Test > Clients and Servers, 2 ou 3 jogadores)

1. **Empurrão com 5 s:** empurre alguém e tente de novo logo em seguida. O segundo só funciona depois de 5 s.
2. **Caído não usa habilidade:** empurre o outro jogador e, na janela dele, aperte Q e espaço enquanto ele está caído. Nada pode acontecer.
3. **Empurrado no meio do Super Pulo:** use o Super Pulo perto do outro e peça para ele empurrar você no ar. O boneco mole tem que voar normalmente, sem continuar girando nem ser puxado para a direção do pulo.
4. **Os outros veem:** na janela do outro jogador, o Super Pulo e o giro aparecem.
5. **Build muda com a coroa:** quem vira rei ganha as teclas E e F no painel; quem perde volta a ter só Q.

## Bola de Vento (E) — sozinho, como rei

Para ter a Bola de Vento, você precisa ser rei (fique no topo até o fim da abertura).

1. **Parado:** desça para a base, fique parado e aperte **E**. Aparece uma esfera transparente com partículas verdes embaixo do personagem; ele fica mais alto (em cima dela) e anda sozinho **para onde está olhando**, por cerca de 4 s.
2. **Com direção:** segure **D** e aperte **E**. A bola vai para a direita, em linha reta.
3. **Linha reta:** durante a bola, aperte outras direções. Ela **não pode virar**.
4. **Sem pulo:** durante a bola, aperte espaço. Ele **não pode pular**.
5. **Fim:** depois de ~4 s, a bola some, o personagem volta à altura normal e você anda e pula de novo normalmente. O painel mostra a recarga de 15 s.
6. **Parede:** vá com a bola contra um degrau da montanha. Ela para no degrau (não sobe parede). Isso é o esperado.
7. **Beira:** vá com a bola para fora de um degrau. Ele cai junto com a bola e continua em linha reta até o tempo acabar.

## Bola de Vento — com 2 jogadores

1. **Não leva ninguém:** o outro jogador fica parado na frente do rei; o rei usa a bola na direção dele. A bola **não pode empurrar nem carregar** o outro (pode, no máximo, esbarrar no corpo do rei como num jogador andando).
2. **Os outros veem:** na janela do outro jogador, a bola aparece embaixo do rei e anda com ele.
3. **Empurrado em cima da bola:** o outro empurra o rei durante a bola. A bola some na hora, o rei voa como boneco mole normal e, ao levantar, anda e pula normalmente (altura normal, consegue virar).

## Corrente Ascendente (F) — sozinho, como rei

1. Na base, aperte **F**. Aparece uma coluna transparente e alta, com partículas subindo, uns 8 studs **na sua frente**, apoiada no chão. Ela some depois de ~4 s. O painel mostra a recarga de 15 s.
2. **Entrar:** ande para dentro da coluna. Você é lançado **bem alto** (mais alto que o Super Pulo, uns 37 studs).
3. **Controle no ar:** no ar, ande para os lados. Você controla o movimento normalmente.
4. **Cair na mesma área:** se você não mexer, cai de volta dentro da coluna e é lançado de novo (enquanto ela durar). Isso é esperado; diga se ficou chato.
5. **Na zona da coroa:** suba ao topo e crie a coluna lá. Quem sobe por ela tem que conseguir cair de volta no topo, sem ser jogado para fora.
6. **Beira:** crie a coluna olhando para fora da montanha, na beira de um degrau. Ela fica no degrau de baixo (procura o chão até 20 studs para baixo) ou na altura dos seus pés se não houver chão.
7. **Com Pulo Duplo:** no alto do lançamento, aperte espaço. O Pulo Duplo funciona.

## Corrente Ascendente — com 2 ou 3 jogadores

1. **Qualquer um é lançado:** o rei cria a coluna e o **outro jogador** entra nela. Ele também é lançado.
2. **Caído não é lançado:** empurre alguém para dentro da coluna. Enquanto está caído (boneco mole), ele não é lançado.
3. **Quem está no lobby não é lançado:** só jogadores da partida.

## O que anotar

- Se der erro no Output: a mensagem completa, com arquivo e linha.
- Sensação: o Super Pulo está alto ou longe demais? O giro é rápido ou devagar demais? O Pulo Duplo está fraco?
  Os valores ficam em `Config.Abilities.SuperJump` e `Config.Passives.DoubleJump`.
- Bola de Vento: rápida ou lenta demais (`Speed`)? Curta ou longa demais (`DurationSeconds`)? O personagem fica bem "em cima" da bola ou flutuando / afundado (`BallDiameter`, `RideHeight`)?
- Corrente Ascendente: alta demais (`VerticalSpeed`)? Longe demais na frente (`ForwardDistance`)? Larga ou estreita demais (`Radius`)?
  Valores em `Config.Abilities.WindBall` e `Config.Abilities.Updraft`.
- **Atraso:** no Studio quase não há atraso. Num servidor de verdade, entre apertar Q e pular passa o tempo de ida e volta da conexão (o servidor confere antes). Quando testarem publicado, digam se dá para sentir.

## Pontos de risco (onde eu acho que pode dar problema)

- **Altura do Super Pulo:** o pulo normal do Roblox pode "brigar" com a velocidade do Super Pulo no primeiro quadro. Se o Super Pulo sair com a altura de um pulo normal, me avise.
- **Bola de Vento com avatar R6:** a altura da bola foi calculada para R15 e R6, mas só deu para conferir a conta. Se a bola aparecer longe dos pés, me avise qual avatar estava usando.
- **Super Pulo durante a Bola de Vento:** não fiz nenhuma regra para isso. Teste e diga o que acontece (o esperado é algo estranho, tipo pular pouco e continuar em linha reta). Aí decidimos se uma cancela a outra.
- **Corrente Ascendente com atraso:** o servidor vê as posições um pouco atrasado, então num servidor de verdade o lançamento pode acontecer um pouquinho depois de entrar na coluna.
- **Pulo Duplo que não dispara:** ele só vale no estado de queda (Freefall). Se ele falhar quando você aperta logo no começo do pulo, me avise; dá para liberar também no começo do pulo.
