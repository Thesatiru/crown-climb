--!strict
-- Interface provisória da Fase 0, criada por código:
--   - texto no topo com a fase da partida e o tempo
--   - pontos do jogador
--   - botão "Entrar na partida" para quem chegou com a partida rolando
--   - quem é o rei, a abertura e a barra para tomar a coroa
--   - ranking no fim da partida
-- e liga o empurrão (PushController) e as habilidades (AbilityController).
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
	Opening = "Abertura: %d s  -  quem fizer mais pontos no topo vira rei",
	King = "Rei: %s",
	YouAreKing = "Você é o rei! Defenda o topo",
	NoKing = "Coroa vaga: fique no topo para tomar",
	Contested = "Topo disputado! Derrube os outros",
	Bar = "Coroa: %d / %d s",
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
	BarColor = Color3.fromRGB(255, 200, 40),
	BarBackgroundColor = Color3.fromRGB(60, 60, 70),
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

local crownLabel: TextLabel = create("TextLabel", {
	Name = "Crown",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 92),
	Size = UDim2.new(0, 420, 0, 28),
	BackgroundColor3 = UI.PanelColor,
	BackgroundTransparency = UI.PanelTransparency,
	Font = UI.Font,
	TextColor3 = UI.BarColor,
	TextScaled = true,
	Visible = false,
}, screen)

-- Barra para tomar a coroa: um fundo e um preenchimento que cresce da esquerda para a direita.
local barFrame: Frame = create("Frame", {
	Name = "CrownBar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -110),
	Size = UDim2.new(0, 320, 0, 28),
	BackgroundColor3 = UI.BarBackgroundColor,
	Visible = false,
}, screen)
local barFill: Frame = create("Frame", {
	Name = "Fill",
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = UI.BarColor,
	BorderSizePixel = 0,
}, barFrame)
local barText: TextLabel = create("TextLabel", {
	Name = "Label",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = UI.Font,
	TextColor3 = UI.TextColor,
	TextStrokeTransparency = 0.5,
	TextScaled = true,
	ZIndex = 2,
}, barFrame)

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

-- Parte da coroa: quem é o rei, a abertura e a barra do próprio jogador.
local function updateCrown(playing: boolean, inMatch: boolean)
	crownLabel.Visible = playing
	barFrame.Visible = false
	if not playing then
		return
	end

	local kingUserId = (matchInfo:GetAttribute("KingUserId") :: number?) or 0
	local openingEndsAt = (matchInfo:GetAttribute("OpeningEndsAt") :: number?) or 0
	local openingLeft = openingEndsAt - Workspace:GetServerTimeNow()
	local isKing = kingUserId == player.UserId

	if kingUserId == 0 and openingLeft > 0 then
		crownLabel.Text = string.format(TEXTS.Opening, math.ceil(openingLeft))
		return
	elseif isKing then
		crownLabel.Text = TEXTS.YouAreKing
	elseif matchInfo:GetAttribute("Contested") == true then
		crownLabel.Text = TEXTS.Contested
	elseif kingUserId == 0 then
		crownLabel.Text = TEXTS.NoKing
	else
		local king = Players:GetPlayerByUserId(kingUserId)
		crownLabel.Text = string.format(TEXTS.King, if king then king.DisplayName else "?")
	end

	-- A barra só aparece para príncipes que já começaram a enchê-la.
	local barSeconds = (player:GetAttribute("CrownProgress") :: number?) or 0
	if inMatch and not isKing and barSeconds > 0 then
		local capture = Config.Crown.CaptureSeconds
		barFrame.Visible = true
		barFill.Size = UDim2.fromScale(math.clamp(barSeconds / capture, 0, 1), 1)
		barText.Text = string.format(TEXTS.Bar, math.floor(barSeconds), capture)
	end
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

	updateCrown(state == "Playing", inMatch)
end

joinButton.Activated:Connect(function()
	-- O cliente só PEDE para entrar. Quem decide é o servidor (RoundService).
	requestJoinEvent:FireServer()
end)

matchResultsEvent.OnClientEvent:Connect(showRanking)
RunService.Heartbeat:Connect(updateHud)

-- Empurrão básico: controles e efeito de ser empurrado (ver PushController).
local PushController = require(script.PushController)
PushController.init()

-- Habilidades: teclas, pedidos ao servidor, efeitos e painel provisório (ver AbilityController).
local AbilityController = require(script.AbilityController)
AbilityController.init()
