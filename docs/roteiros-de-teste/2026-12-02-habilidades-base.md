# Roteiro de teste: base das habilidades, Super Pulo e Pulo Duplo (02/12/2026)

Feito no notebook sem o Studio: só passou no `rojo build` e na checagem de tipos. Este roteiro é o primeiro teste de verdade.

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
   [E] Corrente de Ar: ainda não feita
   [F] Corrente Ascendente: ainda não feita
   Passiva Pulo Duplo: pronta
   ```
   E e F não fazem nada (ainda não existem). Isso é o esperado.
9. **Morrer:** aperte Reset. Você perde a coroa e o painel volta para "Build de príncipe".
10. **Fim da partida:** quando aparecer o ranking, o painel some e Q não faz nada.

## Teste 2: celular e controle (Play)

1. Na aba **Test**, use o emulador de dispositivo (ícone de celular) e escolha um celular. Na partida, aparecem os botões **Empurrar** e **Super Pulo** perto do botão de pular. Como rei, aparecem também **Corrente de Ar** e **Corrente Ascendente**.
   - Confira se os botões não ficam um em cima do outro. Se ficarem, me mande um print.
2. O Pulo Duplo no celular: toque no botão de pular e toque de novo no ar.
3. Se tiver um controle: **X** = Super Pulo, **A** no ar = Pulo Duplo, **R2** = empurrão.

## Teste 3: dois ou três jogadores (Test > Clients and Servers, 2 ou 3 jogadores)

1. **Empurrão com 5 s:** empurre alguém e tente de novo logo em seguida. O segundo só funciona depois de 5 s.
2. **Caído não usa habilidade:** empurre o outro jogador e, na janela dele, aperte Q e espaço enquanto ele está caído. Nada pode acontecer.
3. **Empurrado no meio do Super Pulo:** use o Super Pulo perto do outro e peça para ele empurrar você no ar. O boneco mole tem que voar normalmente, sem continuar girando nem ser puxado para a direção do pulo.
4. **Os outros veem:** na janela do outro jogador, o Super Pulo e o giro aparecem.
5. **Build muda com a coroa:** quem vira rei ganha as teclas E e F no painel; quem perde volta a ter só Q.

## O que anotar

- Se der erro no Output: a mensagem completa, com arquivo e linha.
- Sensação: o Super Pulo está alto ou longe demais? O giro é rápido ou devagar demais? O Pulo Duplo está fraco?
  Os valores ficam em `Config.Abilities.SuperJump` e `Config.Passives.DoubleJump`.
- **Atraso:** no Studio quase não há atraso. Num servidor de verdade, entre apertar Q e pular passa o tempo de ida e volta da conexão (o servidor confere antes). Quando testarem publicado, digam se dá para sentir.

## Pontos de risco (onde eu acho que pode dar problema)

- **Altura do Super Pulo:** o pulo normal do Roblox pode "brigar" com a velocidade do Super Pulo no primeiro quadro. Se o Super Pulo sair com a altura de um pulo normal, me avise.
- **Pulo Duplo que não dispara:** ele só vale no estado de queda (Freefall). Se ele falhar quando você aperta logo no começo do pulo, me avise; dá para liberar também no começo do pulo.
