--!strict
-- AbilityService: base do sistema de habilidades (lado do servidor).
--
-- Como funciona (o servidor decide, o cliente aplica, igual ao empurrão):
--   1. Build: o servidor escolhe a build de cada jogador da partida (de rei ou de príncipe)
--      e publica nos atributos do Player (Ability1, Ability2, Ability3 e Passive).
--      Por enquanto todo mundo usa a build padrão da Config (Config.AbilitySystem.DefaultBuild).
--      Quando a coroa muda de dono, as builds são publicadas de novo.
--   2. Pedido: o cliente aperta a tecla e só PEDE a habilidade (RemoteEvent RequestAbility).
--   3. Conferência: partida rolando, jogador na partida, habilidade na build atual dele,
--      habilidade já feita, recarga pronta, vivo e não caído (ragdoll).
--   4. Execução: o módulo da habilidade (pasta Abilities) faz o efeito. Para habilidades que
--      mexem no próprio personagem (como o Super Pulo), ele avisa o cliente do jogador
--      (AbilityActivated) com a força decidida aqui, porque cada jogador controla a física
--      do próprio personagem (network ownership).
--   5. Recarga: o servidor grava no Player o horário em que a habilidade fica pronta de novo
--      (atributo Cooldown_<Habilidade>). O cliente lê esse atributo para mostrar a recarga.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local AbilityCatalog = require(ReplicatedStorage.Shared.AbilityCatalog)
local RagdollService = require(script.Parent.RagdollService)

local matchInfo = ReplicatedStorage:WaitForChild("MatchInfo")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestAbilityEvent = remotes:WaitForChild("RequestAbility") :: RemoteEvent
local cancelAbilityEvent = remotes:WaitForChild("CancelAbility") :: RemoteEvent

-- Código de cada habilidade já feita. Habilidade nova = um módulo novo na pasta Abilities
-- e uma linha aqui (e Implemented = true na Config).
local handlers: { [string]: Types.AbilityHandler } = {
	SuperJump = require(script.Parent.Abilities.SuperJump),
	DoubleJump = require(script.Parent.Abilities.DoubleJump),
	WindBall = require(script.Parent.Abilities.WindBall),
	Updraft = require(script.Parent.Abilities.Updraft),
}

local AbilityService = {}

-- Último pedido de cada jogador, para o limite de frequência.
local lastRequest: { [Player]: number } = {}
-- Último pedido de cancelamento (separado, para cancelar e usar outra habilidade logo em seguida não se barrarem).
local lastCancel: { [Player]: number } = {}

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- Publica a build atual do jogador nos atributos dele. Fora da partida, apaga tudo
-- (aí o cliente tira as teclas e os botões da tela).
local function publishBuild(player: Player)
	local build: Types.Build? = nil
	if player:GetAttribute("InMatch") == true then
		local isKing = matchInfo:GetAttribute("KingUserId") == player.UserId
		build = AbilityCatalog.getDefaultBuild(isKing)
	end
	for slot = 1, #Config.AbilitySystem.Slots do
		player:SetAttribute(AbilityCatalog.slotAttribute(slot), if build then build.abilities[slot] else nil)
	end
	player:SetAttribute(AbilityCatalog.PASSIVE_ATTRIBUTE, if build then build.passive else nil)
end

local function publishAllBuilds()
	for _, player in Players:GetPlayers() do
		publishBuild(player)
	end
end

-- A habilidade (ou passiva) está na build atual do jogador?
-- Dá para confiar nos atributos porque só o servidor escreve neles: o que um cliente
-- muda nos próprios atributos não chega ao servidor.
local function isInBuild(player: Player, skillId: string): boolean
	if player:GetAttribute(AbilityCatalog.PASSIVE_ATTRIBUTE) == skillId then
		return true
	end
	for slot = 1, #Config.AbilitySystem.Slots do
		if player:GetAttribute(AbilityCatalog.slotAttribute(slot)) == skillId then
			return true
		end
	end
	return false
end

-- Limpa a direção mandada pelo cliente. Um exploit pode mandar qualquer coisa
-- (texto, número gigante, NaN), então só aceitamos um Vector3 de verdade, sem altura
-- e com tamanho máximo 1. Qualquer coisa estranha vira "parado".
local function sanitizeDirection(value: unknown): Vector3
	if typeof(value) ~= "Vector3" then
		return Vector3.zero
	end
	local vector = value :: Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	local magnitude = flat.Magnitude
	-- magnitude ~= magnitude é verdade só para NaN (o único número diferente de si mesmo).
	if magnitude ~= magnitude or magnitude == math.huge or magnitude < 0.01 then
		return Vector3.zero
	end
	if magnitude > 1 then
		return flat.Unit
	end
	return flat
end

local function onRequestAbility(player: Player, skillId: unknown, moveDirection: unknown)
	-- 1. Limite de frequência: barra quem manda pedidos sem parar antes de qualquer outra conta.
	local clock = os.clock()
	local last = lastRequest[player]
	if last and clock - last < Config.AbilitySystem.RequestMinIntervalSeconds then
		return
	end
	lastRequest[player] = clock

	-- 2. O nome da habilidade precisa ser um texto.
	if typeof(skillId) ~= "string" then
		return
	end
	local id = skillId :: string

	-- 3. Partida rolando e jogador na partida.
	if matchInfo:GetAttribute("State") ~= "Playing" or player:GetAttribute("InMatch") ~= true then
		return
	end

	-- 4. A habilidade precisa estar na build ATUAL dele (de rei ou de príncipe).
	if not isInBuild(player, id) then
		return
	end

	-- 5. A habilidade precisa estar feita.
	local info = AbilityCatalog.getInfo(id)
	local handler = handlers[id]
	if not info or not info.Implemented or not handler then
		return
	end

	-- 6. Recarga. A folga existe por causa do atraso de conexão.
	local cooldownAttribute = AbilityCatalog.cooldownAttribute(id)
	local readyAt = (player:GetAttribute(cooldownAttribute) :: number?) or 0
	if now() < readyAt - Config.AbilitySystem.CooldownToleranceSeconds then
		return
	end

	-- 7. Vivo e de pé (quem está caído depois de um empurrão não usa habilidade).
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	if RagdollService.isRagdolled(character) then
		return
	end

	-- 8. Tudo certo: a habilidade faz o efeito. Se ela foi usada, começa a recarga.
	local used = handler.activate({
		player = player,
		character = character,
		humanoid = humanoid,
		root = root,
		moveDirection = sanitizeDirection(moveDirection),
	})
	if used then
		player:SetAttribute(cooldownAttribute, now() + info.CooldownSeconds)
	end
end

-- Pedido para encerrar antes do fim uma habilidade que dura (ex.: a Bola de Vento).
-- Cancelar só tira poder de quem pede, mas mesmo assim o servidor confere o básico.
local function onCancelAbility(player: Player, skillId: unknown)
	local clock = os.clock()
	local last = lastCancel[player]
	if last and clock - last < Config.AbilitySystem.RequestMinIntervalSeconds then
		return
	end
	lastCancel[player] = clock

	if typeof(skillId) ~= "string" then
		return
	end
	local id = skillId :: string
	if not isInBuild(player, id) then
		return
	end
	local handler = handlers[id]
	if handler and handler.cancel then
		handler.cancel(player)
	end
end

local function watchPlayer(player: Player)
	player:GetAttributeChangedSignal("InMatch"):Connect(function()
		publishBuild(player)
	end)
	publishBuild(player)
end

function AbilityService.init()
	-- Erro de digitação na Config aparece no Output logo ao dar Play.
	for _, problem in AbilityCatalog.validateConfig() do
		warn("[Config de habilidades] " .. problem)
	end

	requestAbilityEvent.OnServerEvent:Connect(onRequestAbility)
	cancelAbilityEvent.OnServerEvent:Connect(onCancelAbility)
	-- Mudou o rei: quem virou rei ganha a build de rei e quem perdeu a coroa volta à de príncipe.
	matchInfo:GetAttributeChangedSignal("KingUserId"):Connect(publishAllBuilds)

	Players.PlayerAdded:Connect(watchPlayer)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
		lastCancel[player] = nil
		-- Se saiu em cima de uma bola (ou com outra habilidade que dura), encerra.
		for _, handler in handlers do
			if handler.cancel then
				handler.cancel(player)
			end
		end
	end)
end

return AbilityService
