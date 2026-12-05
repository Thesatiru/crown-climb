--!strict
-- Config: todos os valores ajustáveis do jogo ficam aqui.
-- Mudou um número? Salve o arquivo, o Rojo sincroniza com o Studio e é só testar de novo.
-- Os valores atuais são provisórios: o certo é ajustar nos testes.
--
-- Observação: o número MÁXIMO de jogadores por servidor não fica aqui.
-- Ele é definido no Roblox, em Game Settings > Places > Max Players.

local Config = {
	Round = {
		-- Mínimo de jogadores no servidor para a partida começar.
		MinPlayers = 2,
		-- Mínimo usado só dentro do Roblox Studio, para dar para testar sozinho.
		MinPlayersInStudio = 1,
		-- Contagem no lobby antes da partida começar (segundos).
		IntermissionSeconds = 15,
		-- Duração da partida (segundos). 600 = 10 minutos.
		-- Dica: para testar mais rápido, coloque 60 aqui e depois volte para 600.
		MatchSeconds = 600,
		-- Quanto tempo o ranking fica na tela antes de voltar ao lobby (segundos).
		ResultsSeconds = 10,
		-- Quem chega com a partida em andamento pode entrar nela pelo botão.
		AllowLateJoin = true,
		-- Intervalo mínimo entre dois pedidos de entrada do mesmo jogador (segundos).
		-- Protege o servidor de alguém apertando o botão (ou um exploit) sem parar.
		JoinRequestCooldownSeconds = 1,
		-- De quanto em quanto tempo o servidor confere se a fase atual deve continuar (segundos).
		LoopCheckSeconds = 0.5,
	},

	Crown = {
		-- Abertura: duração (segundos). Nela ainda não há rei e quem fizer mais pontos no topo vira o primeiro rei.
		OpeningSeconds = 60,
		-- Tempo que um príncipe precisa ficar no topo para tomar a coroa (segundos).
		CaptureSeconds = 20,
		-- Quanto a barra desce por segundo fora do topo (em segundos de barra).
		-- Com 0.25, uma barra cheia de 20 s leva 80 s para zerar.
		ProgressDecayPerSecond = 0.25,
		-- Pontos por segundo de reinado.
		PointsPerSecondAsKing = 1,
		-- Bônus por conquistar a coroa.
		CaptureBonusPoints = 10,
		-- Se o rei morrer (apertando Reset, caindo do mapa ou de qualquer outro jeito), ele perde
		-- a coroa e renasce na base como príncipe. Assim, cair custa caro e o Reset não serve
		-- de atalho para voltar ao topo. A coroa vai para quem tem mais pontos (só ele vai ao topo).
		-- Com false, o rei renasce no topo e continua rei.
		KingLosesCrownOnDeath = true,
		-- PROVISÓRIO (ponto em aberto no documento de design): se o rei sair do jogo,
		-- a coroa vai na hora para quem tem mais pontos (só ele vai ao topo).
		-- Com false, a coroa fica vaga até alguém encher a barra.
		GiveCrownToTopScorerWhenKingLeaves = true,
		-- Texto e cor da marca em cima da cabeça do rei (provisório, até ter a coroa modelada).
		KingMarkerText = "REI",
		KingMarkerColor = Color3.fromRGB(255, 200, 40),
		KingMarkerOffset = Vector3.new(0, 3, 0),
		KingMarkerSize = UDim2.fromOffset(100, 40),
	},

	Push = {
		-- Tempo de espera entre dois empurrões do mesmo jogador (segundos).
		-- 5 s (decisão de 02/12/2026): com recarga curta, dois jogadores conseguiam prender
		-- um terceiro no chão só alternando empurrões.
		CooldownSeconds = 5,
		-- Folga no tempo de espera conferido pelo servidor (segundos). Com atraso de conexão,
		-- dois pedidos enviados com 5 s de diferença podem chegar um pouco mais próximos.
		CooldownToleranceSeconds = 0.2,
		-- Alcance do empurrão (studs), do centro de um personagem ao do outro.
		Range = 8,
		-- Folga no alcance conferido pelo servidor (studs). O servidor vê as posições com um
		-- pouco de atraso; sem folga, empurrões que pareciam certos na tela seriam recusados.
		RangeTolerance = 3,
		-- Abertura do cone na frente do personagem (graus). 60 = 30 para cada lado.
		-- Todos os jogadores dentro do cone são empurrados.
		ConeAngleDegrees = 60,
		-- Velocidade aplicada no alvo: para longe do atacante e para cima (studs por segundo).
		-- Para ir mais longe, aumente os dois: mais para cima = mais tempo no ar = voa mais longe.
		HorizontalSpeed = 30,
		VerticalSpeed = 40,
		-- Tempo mínimo que o alvo fica mole (ragdoll) e sem controle depois do empurrão (segundos).
		-- Inclui o voo e o tempo caído. Depois disso, ele levanta quando o jogador andar ou pular.
		StunSeconds = 1.5,
		-- Se o jogador não se mexer, o personagem levanta sozinho depois deste tempo (segundos).
		MaxRagdollSeconds = 6,
		-- Folga do servidor ao aceitar o pedido de levantar (segundos), por causa do atraso de conexão.
		RecoverToleranceSeconds = 0.3,
		-- Ragdoll: quanto cada junta do boneco mole pode dobrar (graus). Maior = mais mole.
		RagdollJointAngle = 60,
		-- Ragdoll: quanto cada junta pode torcer para cada lado (graus).
		RagdollTwistAngle = 45,
		-- Giro aleatório dado no corpo ao ser empurrado (radianos por segundo). 0 = voa sem girar.
		RagdollSpinSpeed = 10,
		-- Controles. No celular, o botão "Empurrar" aparece na tela sozinho.
		MouseInput = Enum.UserInputType.MouseButton1, -- PC: botão esquerdo do mouse
		GamepadKey = Enum.KeyCode.ButtonR2, -- controle: gatilho direito
	},

	-- ===================== HABILIDADES =====================
	-- Regras gerais do sistema de habilidades, builds e teclas.
	AbilitySystem = {
		-- Quantas habilidades cada papel usa (regra do documento de design).
		KingAbilityCount = 3, -- rei: 3 habilidades, misturando as categorias como quiser
		PrinceAbilityCount = 1, -- príncipe: 1 habilidade
		-- Build padrão: por enquanto TODO MUNDO usa esta. A escolha de build pelo jogador vem depois.
		-- Os nomes são as chaves das tabelas Kings, Abilities e Passives logo abaixo.
		-- Habilidades com Implemented = false aparecem no painel, mas ainda não funcionam.
		DefaultBuild = {
			King = "Air",
			-- Por enquanto, as 3 de mobilidade do Rei do Ar (as que já dá para testar).
			KingAbilities = { "SuperJump", "WindBall", "Updraft" },
			KingPassive = "DoubleJump",
			PrinceAbilities = { "SuperJump" },
			PrincePassive = "DoubleJump",
		},
		-- Teclas de cada espaço de habilidade, na ordem da build.
		-- Rei: Q, E e R (as 3 habilidades). Príncipe: só Q (a habilidade dele fica no 1º espaço).
		-- No celular, cada habilidade ganha um botão na tela sozinha.
		Slots = {
			{ Key = Enum.KeyCode.Q, GamepadKey = Enum.KeyCode.ButtonX },
			{ Key = Enum.KeyCode.E, GamepadKey = Enum.KeyCode.ButtonY },
			{ Key = Enum.KeyCode.R, GamepadKey = Enum.KeyCode.ButtonR1 },
		},
		-- Tecla RESERVADA para a habilidade roubada do rei anterior (só o rei usa).
		-- O roubo de habilidade ainda não existe: por enquanto esta tecla não faz nada
		-- e não aparece botão no celular. Fica aqui para ninguém usar o F para outra coisa.
		StolenSlot = { Key = Enum.KeyCode.F, GamepadKey = Enum.KeyCode.ButtonL1 },
		-- Folga na recarga conferida pelo servidor (segundos), por causa do atraso de conexão.
		CooldownToleranceSeconds = 0.2,
		-- Intervalo mínimo entre dois pedidos de habilidade do mesmo jogador (segundos).
		-- Protege o servidor de um exploit mandando pedidos sem parar.
		RequestMinIntervalSeconds = 0.1,
		-- Depois de pedir uma habilidade, o cliente espera este tempo antes de pedir a mesma
		-- de novo (segundos). Evita mandar vários pedidos enquanto a resposta do servidor não chega.
		ClientPendingSeconds = 0.5,
	},

	-- Reis: nome e quais habilidades e passivas pertencem a cada um.
	-- Cada rei tem 6 habilidades (3 de ataque e controle e 3 de mobilidade) e algumas passivas.
	Kings = {
		Air = {
			Name = "Air King",
			Abilities = { "AirCurrent", "WindPressure", "Tornado", "SuperJump", "WindBall", "Updraft" },
			Passives = { "DoubleJump", "LightFeet", "PressureJump" },
		},
	},

	-- Habilidades. Cada uma tem:
	--   Name: nome que aparece na tela (em inglês, como toda a interface)
	--   King: a qual rei pertence (chave da tabela Kings)
	--   Category: "AttackControl" (ataque e controle) ou "Mobility" (mobilidade)
	--   CooldownSeconds: recarga (segundos)
	--   Implemented: true quando o código da habilidade já existe
	-- e os valores próprios de cada uma. Recargas do documento de design (provisórias).
	Abilities = {
		AirCurrent = {
			Name = "Air Current",
			King = "Air",
			Category = "AttackControl",
			CooldownSeconds = 10,
			Implemented = false,
		},
		WindPressure = {
			Name = "Wind Pressure",
			King = "Air",
			Category = "AttackControl",
			CooldownSeconds = 13,
			Implemented = false,
		},
		Tornado = {
			Name = "Tornado",
			King = "Air",
			Category = "AttackControl",
			CooldownSeconds = 20,
			Implemented = false,
		},
		SuperJump = {
			Name = "Super Jump",
			King = "Air",
			Category = "Mobility",
			CooldownSeconds = 5,
			Implemented = true,
			-- Velocidade para cima no início do pulo (studs por segundo).
			-- Altura aproximada = VerticalSpeed² / 392. Com 90, cerca de 20 studs
			-- (o pulo normal sobe cerca de 7).
			VerticalSpeed = 90,
			-- Velocidade para a direção escolhida (studs por segundo). O pulo normal anda a 16.
			-- Parado (sem apertar direção), o Super Pulo vai reto para cima.
			HorizontalSpeed = 30,
			-- Por quanto tempo a velocidade para a direção escolhida é mantida (segundos).
			-- Sem isso, o controle normal do personagem no ar frearia o pulo quase na hora.
			BoostSeconds = 0.6,
			-- Giro do pulo: quantas voltas e em quanto tempo (segundos). Só visual.
			SpinTurns = 1,
			SpinSeconds = 0.7,
		},
		WindBall = {
			Name = "Wind Ball",
			King = "Air",
			Category = "Mobility",
			CooldownSeconds = 15,
			Implemented = true,
			-- Quanto tempo o jogador fica em cima da bola (segundos). Pular ou apertar a tecla
			-- de novo cancela antes (a recarga continua contando do mesmo jeito).
			DurationSeconds = 3.5,
			-- Velocidade da bola (studs por segundo). Andar normal = 16, então 40 = 2,5x.
			-- A direção inicial é para onde o jogador anda ao usar; parado, para onde ele olha.
			Speed = 40,
			-- Arrancada: a bola começa nesta velocidade e vai baixando até a Speed (studs por segundo).
			LaunchSpeed = 60,
			-- Quanto tempo a arrancada leva para baixar até a Speed (segundos).
			LaunchSeconds = 0.6,
			-- Limite de curva (graus por segundo). A bola vira na direção que o jogador manda
			-- (teclas/analógico, em relação à câmera), mas no máximo isto por segundo:
			-- 120 = meia volta em 1,5 s. Maior = curva mais fechada.
			TurnRateDegrees = 120,
			-- Força máxima que a bola usa para mover o personagem. Precisa ser bem maior que a força
			-- do andar normal, senão o personagem "puxa" para onde o jogador aperta e a bola não vira certo.
			MaxForce = 100000,
			-- Depois de subir na bola, ignora o botão de pular por este tempo (segundos).
			-- Evita cancelar sem querer se o jogador estava segurando o pulo ao usar.
			JumpCancelGraceSeconds = 0.2,
			-- Tamanho da bola (diâmetro, em studs) e quanto o personagem sobe para ficar em cima dela.
			-- Com RideHeight um pouco menor que o diâmetro, os pés afundam um pouco na bola.
			BallDiameter = 4,
			RideHeight = 3,
			-- Visual provisório: esfera transparente com folhas (partículas) girando.
			BallColor = Color3.fromRGB(200, 240, 220),
			BallTransparency = 0.6,
			ParticleColor = Color3.fromRGB(110, 190, 90),
			ParticleRate = 25, -- partículas por segundo
			-- De quanto em quanto tempo o servidor confere se a bola deve sumir antes da hora
			-- (jogador derrubado ou morto) (segundos).
			CheckSeconds = 0.1,
		},
		Updraft = {
			Name = "Updraft",
			King = "Air",
			Category = "Mobility",
			CooldownSeconds = 15,
			Implemented = true,
			-- Quanto tempo a coluna fica ativa (segundos).
			DurationSeconds = 4,
			-- Distância da coluna até quem usou, para a frente (studs).
			ForwardDistance = 8,
			-- Raio da coluna (studs). Quem tiver o centro do corpo dentro desse raio é lançado.
			Radius = 4,
			-- Altura da parte de baixo da coluna que lança (studs, a partir do chão).
			-- Quem cai de volta nessa parte é lançado de novo.
			TriggerHeight = 8,
			-- Velocidade para cima de quem é lançado (studs por segundo).
			-- Altura aproximada = VerticalSpeed² / 392. Com 120, cerca de 37 studs (Super Pulo: cerca de 20).
			-- O lançamento é só para cima: no ar, o jogador controla o movimento e cai na mesma área.
			VerticalSpeed = 120,
			-- Tempo mínimo entre dois lançamentos do mesmo jogador pela mesma coluna (segundos).
			RelaunchSeconds = 1,
			-- Até quantos studs para baixo o servidor procura o chão para apoiar a coluna.
			GroundSearchDistance = 20,
			-- Visual provisório: coluna transparente com partículas subindo.
			VisualHeight = 40, -- só o desenho; a parte que lança é a TriggerHeight
			ColumnColor = Color3.fromRGB(220, 245, 255),
			ColumnTransparency = 0.75,
			ParticleColor = Color3.fromRGB(255, 255, 255),
			ParticleRate = 40, -- partículas por segundo
			-- De quanto em quanto tempo o servidor confere quem está dentro da coluna (segundos).
			CheckSeconds = 0.1,
		},
	},

	-- Passivas. Mesmos campos das habilidades, menos a categoria.
	-- Passivas não têm tecla: disparam sozinhas (ex.: o Pulo Duplo dispara ao pular no ar).
	Passives = {
		DoubleJump = {
			Name = "Double Jump",
			King = "Air",
			CooldownSeconds = 7,
			Implemented = true,
			-- Velocidade para cima do pulo extra (studs por segundo). 50 = igual ao pulo normal.
			VerticalSpeed = 50,
			-- Tempo mínimo no ar antes do pulo extra valer (segundos). Evita que um toque só
			-- no botão de pular gaste os dois pulos de uma vez.
			MinAirSeconds = 0.15,
		},
		LightFeet = {
			Name = "Light Feet",
			King = "Air",
			CooldownSeconds = 6, -- contada a partir do fim do efeito
			Implemented = false,
		},
		PressureJump = {
			Name = "Pressure Jump",
			King = "Air",
			CooldownSeconds = 15,
			Implemented = false,
		},
	},

	Score = {
		-- Pontos ganhos por segundo em cima do topo (só durante a abertura).
		PointsPerSecondOnTop = 1,
		-- De quanto em quanto tempo o servidor confere quem está no topo (segundos).
		TickSeconds = 0.25,
	},

	Map = {
		-- Altura extra ao teleportar alguém para um spawn, para não nascer dentro do chão.
		SpawnHeightOffset = 4,

		-- Blocão de teste: só é criado se o Workspace não tiver uma pasta "Map".
		Placeholder = {
			-- A montanha é uma pirâmide de degraus, que dá para subir por qualquer face.
			TierCount = 6,
			-- Altura de cada degrau. Precisa ser menor que a altura do pulo padrão (cerca de 7).
			TierHeight = 5,
			-- Largura do degrau de baixo.
			BaseWidth = 112,
			-- Quanto cada degrau encolhe em relação ao de baixo.
			TierStep = 16,
			-- Altura da área invisível do topo que dá pontos.
			TopZoneHeight = 10,
			TopZoneTransparency = 0.8,
			-- Distância do centro da montanha até os spawns da base de cada face.
			BaseSpawnDistance = 70,
			BaseSpawnSize = Vector3.new(6, 1, 6),
			-- Chão criado só quando o lugar não tem o "Baseplate" padrão.
			GroundSize = Vector3.new(400, 2, 400),
			-- Lobby: plataforma longe da montanha, com paredes para ninguém sair.
			LobbyPosition = Vector3.new(0, 20, 300),
			LobbySize = Vector3.new(60, 2, 60),
			LobbyWallHeight = 12,
			LobbyWallThickness = 2,

			MountainColor = Color3.fromRGB(120, 120, 130),
			TopZoneColor = Color3.fromRGB(255, 200, 40),
			GroundColor = Color3.fromRGB(90, 140, 80),
			LobbyColor = Color3.fromRGB(70, 80, 110),
		},
	},
}

return Config
