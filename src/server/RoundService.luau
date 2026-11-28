--!strict
-- RoundService: controla o ciclo da partida.
--
--   Waiting  ->  Intermission  ->  Playing  ->  Results  ->  (volta para Waiting)
--   (lobby)      (contagem)        (montanha)    (ranking)
--
-- O estado atual fica em atributos da pasta ReplicatedStorage.MatchInfo:
--   State      -> nome da fase (ver Types.MatchState)
--   EndsAt     -> horário do servidor em que a fase termina (0 se não tiver fim)
--   MinPlayers -> mínimo de jogadores para começar
-- O cliente só lê esses atributos para mostrar na tela.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local MapService = require(script.Parent.MapService)
local ScoreService = require(script.Parent.ScoreService)
local CrownService = require(script.Parent.CrownService)

local matchInfo = ReplicatedStorage:WaitForChild("MatchInfo")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestJoinEvent = remotes:WaitForChild("RequestJoin") :: RemoteEvent
local matchResultsEvent = remotes:WaitForChild("MatchResults") :: RemoteEvent

local RoundService = {}

local currentState: Types.MatchState = "Waiting"
-- Quem está jogando a partida atual (quem ficou no lobby não entra aqui).
local participants: { [Player]: boolean } = {}
-- Último pedido de entrada de cada jogador, para limitar pedidos repetidos.
local lastJoinRequest: { [Player]: number } = {}

-- Relógio do servidor, o mesmo que o cliente consegue ler. Assim o tempo na tela bate.
local function now(): number
	return Workspace:GetServerTimeNow()
end

local function getMinPlayers(): number
	if RunService:IsStudio() then
		return Config.Round.MinPlayersInStudio
	end
	return Config.Round.MinPlayers
end

local function setState(state: Types.MatchState, durationSeconds: number?)
	currentState = state
	matchInfo:SetAttribute("State", state)
	matchInfo:SetAttribute("EndsAt", if durationSeconds then now() + durationSeconds else 0)
	matchInfo:SetAttribute("MinPlayers", getMinPlayers())
end

local function hasEnoughPlayers(): boolean
	return #Players:GetPlayers() >= getMinPlayers()
end

local function countParticipants(): number
	local count = 0
	for _ in participants do
		count += 1
	end
	return count
end

local function addToMatch(player: Player)
	if participants[player] then
		return
	end
	participants[player] = true
	player:SetAttribute("InMatch", true)
	ScoreService.addPlayer(player)
	CrownService.addPlayer(player)
	MapService.sendToBase(player)
end

-- Fase 1: lobby parado até ter gente suficiente.
local function waitForPlayers()
	setState("Waiting")
	while not hasEnoughPlayers() do
		task.wait(Config.Round.LoopCheckSeconds)
	end
end

-- Fase 2: contagem no lobby. Se alguém sair e faltar gente, cancela e volta a esperar.
local function runIntermission(): boolean
	setState("Intermission", Config.Round.IntermissionSeconds)
	local endsAt = now() + Config.Round.IntermissionSeconds
	while now() < endsAt do
		if not hasEnoughPlayers() then
			return false
		end
		task.wait(Config.Round.LoopCheckSeconds)
	end
	return true
end

-- Fase 3: a partida. Todo mundo que está no servidor vai para a base da montanha.
local function runMatch()
	ScoreService.startMatch()
	CrownService.startMatch()
	for _, player in Players:GetPlayers() do
		addToMatch(player)
	end

	setState("Playing", Config.Round.MatchSeconds)
	local endsAt = now() + Config.Round.MatchSeconds
	while now() < endsAt do
		-- Se todos os participantes saírem do jogo, a partida acaba antes.
		if countParticipants() == 0 then
			break
		end
		task.wait(Config.Round.LoopCheckSeconds)
	end

	ScoreService.stopMatch()
	CrownService.stopMatch()
end

-- Fase 4: ranking na tela e todos de volta ao lobby.
local function showResults()
	local ranking = ScoreService.getRanking()
	matchResultsEvent:FireAllClients(ranking)

	for player in participants do
		player:SetAttribute("InMatch", false)
		MapService.sendToLobby(player)
	end
	table.clear(participants)

	setState("Results", Config.Round.ResultsSeconds)
	task.wait(Config.Round.ResultsSeconds)
end

-- Pedido do botão "Entrar na partida".
-- Nunca confiar no cliente: o servidor confere tudo antes de aceitar.
local function onRequestJoin(player: Player)
	local clock = os.clock()
	local last = lastJoinRequest[player]
	if last and clock - last < Config.Round.JoinRequestCooldownSeconds then
		return
	end
	lastJoinRequest[player] = clock

	if not Config.Round.AllowLateJoin then
		return
	end
	if currentState ~= "Playing" or participants[player] then
		return
	end
	addToMatch(player)
end

-- Quando o personagem nasce de novo (depois de morrer ou cair do mapa),
-- quem está na partida volta para a montanha em vez de ficar no lobby
-- (o rei volta para o topo, os príncipes para a base).
local function onCharacterAdded(player: Player, character: Model)
	if not participants[player] then
		return
	end
	character:WaitForChild("HumanoidRootPart")
	task.wait() -- espera um quadro para o Roblox terminar de posicionar o personagem
	if participants[player] then
		CrownService.placeAfterRespawn(player)
	end
end

local function onPlayerAdded(player: Player)
	player.RespawnLocation = MapService.getLobbySpawn()
	player:SetAttribute("InMatch", false)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
end

local function onPlayerRemoving(player: Player)
	participants[player] = nil
	lastJoinRequest[player] = nil
	CrownService.removePlayer(player)
	ScoreService.removePlayer(player)
end

function RoundService.init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	-- No Studio, o jogador pode entrar antes deste script rodar.
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	requestJoinEvent.OnServerEvent:Connect(onRequestJoin)

	task.spawn(function()
		while true do
			waitForPlayers()
			if runIntermission() then
				runMatch()
				showResults()
			end
		end
	end)
end

return RoundService
