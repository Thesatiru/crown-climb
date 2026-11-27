--!strict
-- ScoreService: conta os pontos de quem está na partida.
-- Por enquanto (Fase 0), a regra é simples: cada segundo no topo vale pontos.
-- Na fatia vertical, a coroa e o tempo de reinado entram aqui.
--
-- Os pontos ficam guardados no servidor. O cliente só recebe uma cópia pelo
-- atributo "Points" do jogador, para mostrar na tela. Ele nunca decide os pontos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local MapService = require(script.Parent.MapService)

local ScoreService = {}

-- Pontos com casas decimais (o tempo é contado em frações de segundo).
local points: { [Player]: number } = {}
local active = false
local elapsedSinceTick = 0

local function setPoints(player: Player, value: number)
	points[player] = value
	player:SetAttribute("Points", math.floor(value))
end

-- O jogador só conta como "no topo" se estiver vivo e com o corpo dentro da área.
local function isOnTop(player: Player): boolean
	local character = player.Character
	if not character then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return false
	end
	return MapService.isInTopZone(root.Position)
end

local function onHeartbeat(deltaTime: number)
	if not active then
		return
	end
	-- Junta o tempo e só confere de TickSeconds em TickSeconds, para não pesar o servidor.
	elapsedSinceTick += deltaTime
	if elapsedSinceTick < Config.Score.TickSeconds then
		return
	end
	local elapsed = elapsedSinceTick
	elapsedSinceTick = 0

	for player, value in points do
		if isOnTop(player) then
			setPoints(player, value + Config.Score.PointsPerSecondOnTop * elapsed)
		end
	end
end

function ScoreService.init()
	RunService.Heartbeat:Connect(onHeartbeat)
end

-- Zera tudo e começa a contar. Chamado no início de cada partida.
function ScoreService.startMatch()
	for player in points do
		player:SetAttribute("Points", nil)
	end
	table.clear(points)
	elapsedSinceTick = 0
	active = true
end

-- Para de contar. Os pontos ficam guardados até a próxima partida, para montar o ranking.
function ScoreService.stopMatch()
	active = false
end

function ScoreService.addPlayer(player: Player)
	if points[player] == nil then
		setPoints(player, 0)
	end
end

function ScoreService.removePlayer(player: Player)
	points[player] = nil
	player:SetAttribute("Points", nil)
end

-- Lista do maior para o menor número de pontos.
function ScoreService.getRanking(): { Types.RankingEntry }
	local ranking: { Types.RankingEntry } = {}
	for player, value in points do
		table.insert(ranking, {
			userId = player.UserId,
			name = player.DisplayName,
			points = math.floor(value),
		})
	end
	table.sort(ranking, function(a, b)
		return a.points > b.points
	end)
	return ranking
end

return ScoreService
