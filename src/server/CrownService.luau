--!strict
-- CrownService: tudo sobre a coroa durante a partida.
--
-- Como funciona:
--   1. Abertura (Config.Crown.OpeningSeconds): ainda não há rei. Quem fizer mais pontos
--      no topo vira o primeiro rei quando a abertura acaba.
--   2. Coroação: o rei vai para o topo e todos os outros voltam para a base.
--   3. Disputa: cada príncipe tem uma barra. Ela enche enquanto ele está no topo e desce
--      devagar fora dele. Com 2 ou mais príncipes no topo, a barra de ninguém enche.
--      Quem enche a barra (Config.Crown.CaptureSeconds) toma a coroa.
--   4. O rei ganha pontos por segundo de reinado e um bônus a cada coroa conquistada.
--   5. Se o rei morrer ou sair do jogo, a coroa passa para quem tem mais pontos
--      (só o herdeiro vai ao topo; os outros ficam onde estão, com as barras zeradas).
--
-- O que o cliente recebe para mostrar na tela:
--   MatchInfo: KingUserId (0 = sem rei), OpeningEndsAt, Contested (topo disputado)
--   Jogador:   CrownProgress (segundos de barra)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local MapService = require(script.Parent.MapService)
local ScoreService = require(script.Parent.ScoreService)

local matchInfo = ReplicatedStorage:WaitForChild("MatchInfo")

local KING_MARKER_NAME = "KingMarker"

local CrownService = {}

-- Quem está na partida (o RoundService avisa quem entra e quem sai).
local players: { [Player]: boolean } = {}
-- Barra de cada príncipe, em segundos.
local progress: { [Player]: number } = {}
local king: Player? = nil
local active = false
local openingResolved = false
local openingEndsAt = 0
local elapsedSinceTick = 0
-- Ligação com o evento "Died" do Humanoid do rei atual (para saber quando ele morre).
local kingDiedConnection: RBXScriptConnection? = nil

-- Declarada aqui e preenchida mais abaixo, porque setKing (que vem antes) precisa dela.
local onKingDied: (player: Player) -> ()

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function getPlayerList(): { Player }
	local list = {}
	for player in players do
		table.insert(list, player)
	end
	return list
end

local function setProgress(player: Player, value: number)
	progress[player] = value
	player:SetAttribute("CrownProgress", value)
end

local function removeKingMarker(player: Player)
	local character = player.Character
	local marker = character and character:FindFirstChild(KING_MARKER_NAME, true)
	if marker then
		marker:Destroy()
	end
end

-- Marca provisória em cima da cabeça do rei, até a coroa ser modelada.
local function addKingMarker(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head or head:FindFirstChild(KING_MARKER_NAME) then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = KING_MARKER_NAME
	billboard.Size = Config.Crown.KingMarkerSize
	billboard.StudsOffset = Config.Crown.KingMarkerOffset
	billboard.AlwaysOnTop = true

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Config.Crown.KingMarkerColor
	label.TextStrokeTransparency = 0
	label.Text = Config.Crown.KingMarkerText
	label.Parent = billboard

	billboard.Parent = head
end

local function stopWatchingKingDeath()
	if kingDiedConnection then
		kingDiedConnection:Disconnect()
		kingDiedConnection = nil
	end
end

-- Fica de olho na morte do rei. Precisa ser refeito a cada personagem novo,
-- porque cada personagem tem o próprio Humanoid.
local function watchKingDeath(player: Player)
	stopWatchingKingDeath()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	kingDiedConnection = humanoid.Died:Connect(function()
		onKingDied(player)
	end)
end

local function setKing(newKing: Player?)
	if king then
		removeKingMarker(king)
	end
	stopWatchingKingDeath()
	king = newKing
	matchInfo:SetAttribute("KingUserId", if newKing then newKing.UserId else 0)
	if newKing then
		addKingMarker(newKing)
		watchKingDeath(newKing)
	end
end

-- Coroa um jogador: ele vai para o topo, todos os outros voltam para a base e as barras zeram.
local function crown(newKing: Player, giveBonus: boolean)
	setKing(newKing)
	if giveBonus then
		ScoreService.addPoints(newKing, Config.Crown.CaptureBonusPoints)
	end
	for player in players do
		setProgress(player, 0)
		if player == newKing then
			MapService.sendToSummit(player)
		else
			MapService.sendToBase(player)
		end
	end
end

-- Herança: o rei perdeu a coroa sem ninguém tomá-la (morreu ou saiu do jogo).
-- A coroa vai para quem tem mais pontos, sem contar o rei antigo. Só o herdeiro vai ao topo;
-- os outros continuam onde estão, com as barras zeradas. Se ninguém tiver pontos, a coroa fica vaga.
local function passCrownToTopScorer(formerKing: Player)
	setKing(nil)
	local candidates: { Player } = {}
	for player in players do
		if player ~= formerKing then
			table.insert(candidates, player)
		end
	end
	local heir = ScoreService.getTopScorer(candidates)
	if not heir then
		return
	end
	setKing(heir)
	for player in players do
		setProgress(player, 0)
	end
	MapService.sendToSummit(heir)
end

onKingDied = function(player: Player)
	-- Confere se a partida ainda está rolando e se quem morreu ainda é o rei.
	if not active or king ~= player or not Config.Crown.KingLosesCrownOnDeath then
		return
	end
	passCrownToTopScorer(player)
end

-- Fim da abertura: quem fez mais pontos no topo vira o primeiro rei.
-- Se ninguém pontuou, a coroa fica vaga e vai para quem encher a barra primeiro.
local function resolveOpening()
	openingResolved = true
	ScoreService.setTopPointsEnabled(false)
	local firstKing = ScoreService.getTopScorer(getPlayerList())
	if firstKing then
		crown(firstKing, true)
	end
end

local function updateBars(deltaTime: number)
	local onTop: { Player } = {}
	for player in players do
		if player ~= king and ScoreService.isOnTop(player) then
			table.insert(onTop, player)
		end
	end
	local contested = #onTop >= 2
	matchInfo:SetAttribute("Contested", contested)

	for player in players do
		if player == king then
			continue
		end
		local value = progress[player] or 0
		if table.find(onTop, player) then
			-- No topo: enche, a não ser que esteja disputado (aí a barra só para).
			if not contested then
				value += deltaTime
			end
		else
			-- Fora do topo: desce devagar, sem zerar de uma vez.
			value = math.max(0, value - Config.Crown.ProgressDecayPerSecond * deltaTime)
		end
		setProgress(player, value)

		if value >= Config.Crown.CaptureSeconds then
			crown(player, true)
			return
		end
	end
end

local function onHeartbeat(deltaTime: number)
	if not active then
		return
	end
	elapsedSinceTick += deltaTime
	if elapsedSinceTick < Config.Score.TickSeconds then
		return
	end
	local elapsed = elapsedSinceTick
	elapsedSinceTick = 0

	if not openingResolved then
		if now() < openingEndsAt then
			return
		end
		resolveOpening()
	end

	local currentKing = king
	if currentKing then
		ScoreService.addPoints(currentKing, Config.Crown.PointsPerSecondAsKing * elapsed)
	end
	updateBars(elapsed)
end

function CrownService.init()
	matchInfo:SetAttribute("KingUserId", 0)
	RunService.Heartbeat:Connect(onHeartbeat)
end

-- Chamado no início da partida, antes de os jogadores entrarem.
function CrownService.startMatch()
	table.clear(players)
	table.clear(progress)
	setKing(nil)
	openingResolved = false
	openingEndsAt = now() + Config.Crown.OpeningSeconds
	elapsedSinceTick = 0
	matchInfo:SetAttribute("OpeningEndsAt", openingEndsAt)
	matchInfo:SetAttribute("Contested", false)
	ScoreService.setTopPointsEnabled(true)
	active = true
end

function CrownService.stopMatch()
	active = false
	ScoreService.setTopPointsEnabled(false)
	setKing(nil)
	for player in players do
		player:SetAttribute("CrownProgress", nil)
	end
	table.clear(players)
	table.clear(progress)
	matchInfo:SetAttribute("Contested", false)
end

function CrownService.addPlayer(player: Player)
	players[player] = true
	setProgress(player, 0)
end

function CrownService.removePlayer(player: Player)
	players[player] = nil
	progress[player] = nil
	player:SetAttribute("CrownProgress", nil)

	if king ~= player then
		return
	end
	-- O rei saiu da partida.
	if Config.Crown.GiveCrownToTopScorerWhenKingLeaves then
		passCrownToTopScorer(player)
	else
		setKing(nil)
	end
end

function CrownService.isKing(player: Player): boolean
	return king == player
end

-- Chamado quando o personagem de quem está na partida nasce de novo.
-- Normalmente quem renasce é príncipe (o rei perde a coroa ao morrer) e vai para a base.
-- O rei só renasce como rei se KingLosesCrownOnDeath estiver false, ou se ele virou
-- herdeiro enquanto estava morto: aí volta para o topo com a marca.
function CrownService.placeAfterRespawn(player: Player)
	if king == player then
		MapService.sendToSummit(player)
		addKingMarker(player)
		watchKingDeath(player)
	else
		MapService.sendToBase(player)
	end
end

return CrownService
