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

	Score = {
		-- Pontos ganhos por segundo em cima do topo.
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
