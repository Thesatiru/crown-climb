--!strict
-- AbilityController: base do sistema de habilidades (lado do cliente).
--
-- Faz três coisas:
--   1. Lê a build que o servidor publicou nos atributos do jogador (Ability1, Ability2, Ability3
--      e Passive) e liga uma tecla para cada habilidade:
--        PC: Q, E, R | Controle: X, Y, R1 | Celular: um botão na tela para cada habilidade
--      (F / L1 ficam reservados para a habilidade roubada, que ainda não existe)
--      (teclas em Config.AbilitySystem.Slots).
--   2. Ao apertar, só PEDE a habilidade ao servidor (RequestAbility). Quem decide é o servidor
--      (AbilityService). Quando ele aprova, avisa este cliente (AbilityActivated) e o módulo
--      da habilidade (pasta Abilities) faz o efeito no personagem.
--   3. Mostra um painel provisório com as habilidades e as recargas (o HUD de verdade vem depois).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local AbilityCatalog = require(Shared:WaitForChild("AbilityCatalog"))

local player = Players.LocalPlayer
local matchInfo = ReplicatedStorage:WaitForChild("MatchInfo")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestAbilityEvent = remotes:WaitForChild("RequestAbility") :: RemoteEvent
local abilityActivatedEvent = remotes:WaitForChild("AbilityActivated") :: RemoteEvent

-- Efeito de cada habilidade feita, no próprio personagem.
local effects: { [string]: Types.AbilityEffect } = {
	SuperJump = require(script.Parent.Abilities.SuperJump),
	DoubleJump = require(script.Parent.Abilities.DoubleJump),
	WindBall = require(script.Parent.Abilities.WindBall),
	Updraft = require(script.Parent.Abilities.Updraft),
}

-- Textos do painel provisório (a interface do jogo é em inglês).
local TEXTS = {
	KingBuild = "King build",
	PrinceBuild = "Prince build",
	Slot = "[%s] %s: %s",
	Passive = "Passive %s: %s",
	Ready = "ready",
	Cooldown = "%.1f s",
	NotImplemented = "not made yet",
	-- Tecla reservada para a habilidade roubada (o roubo ainda não existe).
	StolenSlot = "[%s] Stolen: none yet",
}

local PANEL = {
	Position = UDim2.new(0, 10, 1, -220),
	Size = UDim2.new(0, 300, 0, 140),
	Font = Enum.Font.GothamBold,
	TextColor = Color3.new(1, 1, 1),
	BackgroundColor = Color3.fromRGB(20, 20, 30),
	BackgroundTransparency = 0.3,
	TextSize = 16,
}

local ACTION_PREFIX = "AbilitySlot"

local AbilityController = {}

-- Horário (os.clock) até quando não pedimos a mesma habilidade de novo, esperando a resposta.
local pendingUntil: { [string]: number } = {}
local panel: TextLabel

-- Quantos segundos faltam para a habilidade ficar pronta (0 = pronta).
-- O servidor grava o horário no atributo Cooldown_<Habilidade>, no relógio do servidor.
local function getCooldownLeft(skillId: string): number
	local readyAt = (player:GetAttribute(AbilityCatalog.cooldownAttribute(skillId)) :: number?) or 0
	return math.max(0, readyAt - Workspace:GetServerTimeNow())
end

-- Pede uma habilidade ao servidor. As conferências daqui só evitam mandar pedidos que o
-- servidor vai recusar; a conferência que vale de verdade é a do servidor.
local function requestUse(skillId: string)
	if player:GetAttribute("InMatch") ~= true then
		return
	end
	local info = AbilityCatalog.getInfo(skillId)
	if not info or not info.Implemented then
		return
	end
	if getCooldownLeft(skillId) > 0 or os.clock() < (pendingUntil[skillId] or 0) then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- Estado Physics = caído depois de um empurrão. Caído não usa habilidade.
	if not humanoid or humanoid.Health <= 0 or humanoid:GetState() == Enum.HumanoidStateType.Physics then
		return
	end
	pendingUntil[skillId] = os.clock() + Config.AbilitySystem.ClientPendingSeconds
	-- Manda junto para onde o jogador está mandando andar (teclado, analógico ou celular).
	-- O Super Pulo usa isso como a direção do pulo.
	requestAbilityEvent:FireServer(skillId, humanoid.MoveDirection)
end

-- Liga (ou desliga) a tecla e o botão de cada espaço de habilidade conforme a build atual.
local function updateBindings()
	local inMatch = player:GetAttribute("InMatch") == true
	for slot, keys in Config.AbilitySystem.Slots do
		local actionName = ACTION_PREFIX .. slot
		local abilityId = player:GetAttribute(AbilityCatalog.slotAttribute(slot))
		local info = if typeof(abilityId) == "string" then AbilityCatalog.getAbility(abilityId) else nil
		if inMatch and info and typeof(abilityId) == "string" then
			local id: string = abilityId
			ContextActionService:BindAction(actionName, function(_name, inputState, _input)
				if inputState == Enum.UserInputState.Begin then
					-- Habilidade que dura (ex.: Bola de Vento) e está ativa: a tecla cancela em vez de pedir de novo.
					local effect = effects[id]
					if effect and effect.cancel and effect.cancel() then
						return Enum.ContextActionResult.Sink
					end
					requestUse(id)
				end
				return Enum.ContextActionResult.Sink
			end, true, keys.Key, keys.GamepadKey)
			ContextActionService:SetTitle(actionName, info.Name)
		else
			ContextActionService:UnbindAction(actionName)
		end
	end
end

local function describe(skillId: string, info: Types.SkillInfo): string
	if not info.Implemented then
		return TEXTS.NotImplemented
	end
	local left = getCooldownLeft(skillId)
	return if left > 0 then string.format(TEXTS.Cooldown, left) else TEXTS.Ready
end

-- Atualiza o painel provisório a cada quadro.
local function updatePanel()
	if player:GetAttribute("InMatch") ~= true then
		panel.Visible = false
		return
	end
	local isKing = matchInfo:GetAttribute("KingUserId") == player.UserId
	local lines = { if isKing then TEXTS.KingBuild else TEXTS.PrinceBuild }
	for slot, keys in Config.AbilitySystem.Slots do
		local abilityId = player:GetAttribute(AbilityCatalog.slotAttribute(slot))
		if typeof(abilityId) == "string" then
			local info = AbilityCatalog.getAbility(abilityId)
			if info then
				table.insert(lines, string.format(TEXTS.Slot, keys.Key.Name, info.Name, describe(abilityId, info)))
			end
		end
	end
	if isKing then
		-- Só mostra a tecla reservada; ela ainda não faz nada.
		table.insert(lines, string.format(TEXTS.StolenSlot, Config.AbilitySystem.StolenSlot.Key.Name))
	end
	local passiveId = player:GetAttribute(AbilityCatalog.PASSIVE_ATTRIBUTE)
	if typeof(passiveId) == "string" then
		local info = AbilityCatalog.getPassive(passiveId)
		if info then
			table.insert(lines, string.format(TEXTS.Passive, info.Name, describe(passiveId, info)))
		end
	end
	panel.Text = table.concat(lines, "\n")
	panel.Visible = true
end

-- O servidor aprovou uma habilidade deste jogador: faz o efeito no personagem.
-- Mesmo vindo do servidor, conferimos os dados antes de usar.
local function onAbilityActivated(skillId: unknown, payload: unknown)
	if typeof(skillId) ~= "string" or typeof(payload) ~= "table" then
		return
	end
	local id = skillId :: string
	local effect = effects[id]
	local character = player.Character
	if not effect or not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	pendingUntil[id] = nil
	effect.apply(character, humanoid, root, payload :: Types.AbilityPayload)
end

local function createPanel()
	local screen = Instance.new("ScreenGui")
	screen.Name = "AbilityPanel"
	screen.ResetOnSpawn = false
	panel = Instance.new("TextLabel")
	panel.Name = "Abilities"
	panel.Position = PANEL.Position
	panel.Size = PANEL.Size
	panel.BackgroundColor3 = PANEL.BackgroundColor
	panel.BackgroundTransparency = PANEL.BackgroundTransparency
	panel.Font = PANEL.Font
	panel.TextColor3 = PANEL.TextColor
	panel.TextSize = PANEL.TextSize
	panel.TextXAlignment = Enum.TextXAlignment.Left
	panel.TextYAlignment = Enum.TextYAlignment.Top
	panel.Visible = false
	panel.Parent = screen
	screen.Parent = player:WaitForChild("PlayerGui")
end

function AbilityController.init()
	createPanel()

	-- Religa as teclas sempre que a build ou a entrada na partida mudar.
	player:GetAttributeChangedSignal("InMatch"):Connect(updateBindings)
	for slot in Config.AbilitySystem.Slots do
		player:GetAttributeChangedSignal(AbilityCatalog.slotAttribute(slot)):Connect(updateBindings)
	end
	updateBindings()

	-- Habilidades que precisam escutar algo sozinhas (ex.: o Pulo Duplo escuta o botão de pular).
	for _, effect in effects do
		if effect.init then
			effect.init(requestUse)
		end
	end

	abilityActivatedEvent.OnClientEvent:Connect(onAbilityActivated)
	RunService.Heartbeat:Connect(updatePanel)
end

return AbilityController
