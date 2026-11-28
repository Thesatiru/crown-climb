--!strict
-- ScoreService: guarda os pontos de quem está na partida.
--
-- De onde vêm os pontos:
--   - Abertura (primeiro minuto): cada segundo no topo vale pontos. Quem tiver mais vira o primeiro rei.
--   - Depois disso: o CrownService dá pontos por tempo de reinado e um bônus a cada coroa conquistada.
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
-- Ligado só durante a abertura: enquanto estiver ligado, ficar no topo dá pontos.
local topPointsEnabled = false
local elapsedSinceTick = 0

local function setPoints(player: Player, value: number)
	points[player] = value
	player:SetAttribute("Points", math.floor(value))
end

-- O jogador só conta como "no topo" se estiver vivo e com o corpo dentro da área.
function ScoreService.isOnTop(player: Player): boolean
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
	if not topPointsEnabled then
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
		if ScoreService.isOnTop(player) then
			setPoints(player, value + Config.Score.PointsPerSecondOnTop * elapsed)
		end
	end
end

function ScoreService.init()
	RunService.Heartbeat:Connect(onHeartbeat)
end

-- Zera tudo. Chamado no início de cada partida.
function ScoreService.startMatch()
	for player in points do
		player:SetAttribute("Points", nil)
	end
	table.clear(points)
	elapsedSinceTick = 0
end

-- Para de contar. Os pontos ficam guardados até a próxima partida, para montar o ranking.
function ScoreService.stopMatch()
	topPointsEnabled = false
end

-- Liga ou desliga os pontos por ficar no topo (o CrownService liga na abertura e desliga depois).
function ScoreService.setTopPointsEnabled(enabled: boolean)
	topPointsEnabled = enabled
	elapsedSinceTick = 0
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

-- Soma pontos para um jogador que está na partida.
function ScoreService.addPoints(player: Player, amount: number)
	local current = points[player]
	if current == nil then
		return
	end
	setPoints(player, current + amount)
end

-- Quem tem mais pontos entre os jogadores passados (ignora quem tem zero). Nil se ninguém pontuou.
function ScoreService.getTopScorer(candidates: { Player }): Player?
	local best: Player? = nil
	local bestPoints = 0
	for _, player in candidates do
		local value = points[player] or 0
		if value > bestPoints then
			best = player
			bestPoints = value
		end
	end
	return best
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
