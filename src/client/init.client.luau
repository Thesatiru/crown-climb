--!strict
-- Interface provisória da Fase 0, criada por código:
--   - texto no topo com a fase da partida e o tempo
--   - pontos do jogador
--   - botão "Entrar na partida" para quem chegou com a partida rolando
--   - ranking no fim da partida
-- A interface de verdade será feita depois. Esta serve para testar o ciclo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

local player = Players.LocalPlayer
local matchInfo = ReplicatedStorage:WaitForChild("MatchInfo")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestJoinEvent = remotes:WaitForChild("RequestJoin") :: RemoteEvent
local matchResultsEvent = remotes:WaitForChild("MatchResults") :: RemoteEvent

-- Textos da tela. Ficam juntos para facilitar trocar ou traduzir depois.
local TEXTS = {
	Waiting = "Esperando jogadores (%d/%d)",
	Intermission = "A partida começa em %d",
	Playing = "Tempo restante: %s",
	Results = "Fim da partida!",
	Points = "Pontos: %d",
	Join = "Entrar na partida",
	RankingTitle = "Ranking",
	RankingLine = "%dº  %s  -  %d pts",
}

-- Tamanhos e cores da interface provisória.
local UI = {
	Font = Enum.Font.GothamBold,
	TextColor = Color3.new(1, 1, 1),
	PanelColor = Color3.fromRGB(20, 20, 30),
	PanelTransparency = 0.3,
	ButtonColor = Color3.fromRGB(255, 190, 40),
	ButtonTextColor = Color3.fromRGB(30, 30, 30),
	MaxRankingLines = 10,
	RankingLineHeight = 28,
}

-- Cria um componente de interface já com as propriedades passadas.
local function create(className: string, properties: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	for name, value in properties do
		(instance :: any)[name] = value
	end
	instance.Parent = parent
	return instance
end

local screen = create("ScreenGui", { Name = "MatchHud", ResetOnSpawn = false }, player:WaitForChild("PlayerGui"))

local statusLabel: TextLabel = create("TextLabel", {
	Name = "Status",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.new(0, 360, 0, 40),
	BackgroundColor3 = UI.PanelColor,
	BackgroundTransparency = UI.PanelTransparency,
	Font = UI.Font,
	TextColor3 = UI.TextColor,
	TextScaled = true,
	Text = "",
}, screen)

local pointsLabel: TextLabel = create("TextLabel", {
	Name = "Points",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 56),
	Size = UDim2.new(0, 200, 0, 30),
	BackgroundColor3 = UI.PanelColor,
	BackgroundTransparency = UI.PanelTransparency,
	Font = UI.Font,
	TextColor3 = UI.TextColor,
	TextScaled = true,
	Visible = false,
}, screen)

local joinButton: TextButton = create("TextButton", {
	Name = "JoinButton",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -40),
	Size = UDim2.new(0, 260, 0, 56),
	BackgroundColor3 = UI.ButtonColor,
	Font = UI.Font,
	TextColor3 = UI.ButtonTextColor,
	TextScaled = true,
	Text = TEXTS.Join,
	Visible = false,
}, screen)

local rankingFrame: Frame = create("Frame", {
	Name = "Ranking",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(0, 360, 0, (UI.MaxRankingLines + 1) * UI.RankingLineHeight),
	BackgroundColor3 = UI.PanelColor,
	BackgroundTransparency = UI.PanelTransparency,
	Visible = false,
}, screen)
create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, rankingFrame)

local function formatTime(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", total // 60, total % 60)
end

local function addRankingLine(text: string, order: number)
	create("TextLabel", {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, UI.RankingLineHeight),
		BackgroundTransparency = 1,
		Font = UI.Font,
		TextColor3 = UI.TextColor,
		TextScaled = true,
		Text = text,
	}, rankingFrame)
end

local function showRanking(ranking: { Types.RankingEntry })
	for _, child in rankingFrame:GetChildren() do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	addRankingLine(TEXTS.RankingTitle, 0)
	for position, entry in ranking do
		if position > UI.MaxRankingLines then
			break
		end
		addRankingLine(string.format(TEXTS.RankingLine, position, entry.name, entry.points), position)
	end
	rankingFrame.Visible = true
	task.delay(Config.Round.ResultsSeconds, function()
		rankingFrame.Visible = false
	end)
end

-- Atualiza a tela a cada quadro com o que o servidor publicou.
local function updateHud()
	local state = matchInfo:GetAttribute("State") :: Types.MatchState?
	local endsAt = (matchInfo:GetAttribute("EndsAt") :: number?) or 0
	local remaining = endsAt - Workspace:GetServerTimeNow()
	local inMatch = player:GetAttribute("InMatch") == true

	if state == "Waiting" then
		local minPlayers = (matchInfo:GetAttribute("MinPlayers") :: number?) or 0
		statusLabel.Text = string.format(TEXTS.Waiting, #Players:GetPlayers(), minPlayers)
	elseif state == "Intermission" then
		statusLabel.Text = string.format(TEXTS.Intermission, math.max(0, math.ceil(remaining)))
	elseif state == "Playing" then
		statusLabel.Text = string.format(TEXTS.Playing, formatTime(remaining))
	elseif state == "Results" then
		statusLabel.Text = TEXTS.Results
	end

	pointsLabel.Visible = inMatch
	pointsLabel.Text = string.format(TEXTS.Points, (player:GetAttribute("Points") :: number?) or 0)

	joinButton.Visible = Config.Round.AllowLateJoin and state == "Playing" and not inMatch
end

joinButton.Activated:Connect(function()
	-- O cliente só PEDE para entrar. Quem decide é o servidor (RoundService).
	requestJoinEvent:FireServer()
end)

matchResultsEvent.OnClientEvent:Connect(showRanking)
RunService.Heartbeat:Connect(updateHud)
