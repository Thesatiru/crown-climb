--!strict
-- Bola de Vento (Rei do Ar, mobilidade): o jogador sobe numa bola de vento bem mais rápida que andar,
-- com uma arrancada no início. Dá para fazer curva (com limite de giro, como uma bola rolando),
-- não dá para pular em cima dela e ela não leva ninguém junto.
-- Pular ou apertar a tecla de novo cancela antes do fim.
--
-- Lado do servidor (o pedido já foi conferido pelo AbilityService):
--   1. Decide a direção inicial: para onde o jogador anda; parado, para onde ele olha.
--   2. Cria a bola (visual) presa no personagem, para todos verem.
--   3. Avisa o cliente do jogador para fazer o movimento (ele controla a física do próprio personagem).
--   4. Tira a bola no fim do tempo, se o jogador cancelar, ou antes se ele for derrubado ou morrer.
-- O movimento fica em src/client/Abilities/WindBall.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local AbilityEffects = require(script.Parent.Parent.AbilityEffects)
local RagdollService = require(script.Parent.Parent.RagdollService)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local abilityActivatedEvent = remotes:WaitForChild("AbilityActivated") :: RemoteEvent

local WindBall = {}

-- A bola de cada jogador que está em cima de uma agora. Serve para o cancelamento achar a bola certa.
local activeBalls: { [Player]: Part } = {}

-- Altura do centro da peça central (HumanoidRootPart) até o chão, com o personagem de pé.
-- No avatar R15, o HipHeight já conta as pernas; no R6 ele é 0 e as pernas têm 2 studs.
local R6_LEG_HEIGHT = 2
local function getRootHeight(humanoid: Humanoid, root: BasePart): number
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then R6_LEG_HEIGHT else 0
	return humanoid.HipHeight + legs + root.Size.Y / 2
end

-- Cria a bola presa embaixo do personagem.
local function createBall(humanoid: Humanoid, root: BasePart): Part
	local settings = Config.Abilities.WindBall
	local ball = AbilityEffects.createVisualPart("WindBall", settings.BallColor, settings.BallTransparency)
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * settings.BallDiameter
	-- Massless: a bola não pesa, então não muda a física do personagem.
	ball.Massless = true
	ball.CFrame = root.CFrame
	AbilityEffects.addParticles(ball, settings.ParticleColor, settings.ParticleRate)

	-- O cliente vai subir o personagem RideHeight studs. Com ele já lá em cima, a bola encosta no chão:
	-- o chão fica (altura do personagem + RideHeight) abaixo do centro, e o centro da bola, meio diâmetro acima do chão.
	local groundBelowRoot = getRootHeight(humanoid, root) + settings.RideHeight
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = ball
	weld.C0 = CFrame.new(0, -groundBelowRoot + settings.BallDiameter / 2, 0)
	weld.Parent = ball

	ball.Parent = AbilityEffects.getFolder()
	return ball
end

-- Tira a bola do jogador (se ele estiver em cima de uma).
local function removeBall(player: Player)
	local ball = activeBalls[player]
	if ball then
		activeBalls[player] = nil
		ball:Destroy()
	end
end

function WindBall.activate(context: Types.AbilityContext): boolean
	local settings = Config.Abilities.WindBall

	-- Direção inicial: para onde anda; parado, para onde olha (sem a altura).
	-- Depois disso, quem faz as curvas é o cliente, com o limite de giro da Config.
	local direction = context.moveDirection
	if direction.Magnitude < 0.01 then
		local look = context.root.CFrame.LookVector
		direction = Vector3.new(look.X, 0, look.Z)
	end
	if direction.Magnitude < 0.01 then
		return false -- olhando reto para cima ou para baixo: não dá para saber a direção
	end
	direction = direction.Unit

	local player = context.player
	removeBall(player) -- segurança: nunca duas bolas no mesmo jogador
	local ball = createBall(context.humanoid, context.root)
	activeBalls[player] = ball

	local payload: Types.AbilityPayload = {
		direction = direction,
		speed = settings.Speed,
		launchSpeed = settings.LaunchSpeed,
		launchSeconds = settings.LaunchSeconds,
		turnRateDegrees = settings.TurnRateDegrees,
		durationSeconds = settings.DurationSeconds,
		rideHeight = settings.RideHeight,
	}
	abilityActivatedEvent:FireClient(player, "WindBall", payload)

	-- Tira a bola no fim do tempo, ou antes se o jogador for derrubado, morrer ou sair.
	-- Se ele cancelar, a bola já some no cancel (logo abaixo) e este laço só termina.
	local character = context.character
	local humanoid = context.humanoid
	task.spawn(function()
		local endsAt = os.clock() + settings.DurationSeconds
		while os.clock() < endsAt and activeBalls[player] == ball do
			if not character.Parent or humanoid.Health <= 0 or RagdollService.isRagdolled(character) then
				break
			end
			task.wait(settings.CheckSeconds)
		end
		if activeBalls[player] == ball then
			removeBall(player)
		end
	end)
	return true
end

-- O jogador cancelou (apertou a tecla de novo ou pulou). A recarga continua contando normalmente.
function WindBall.cancel(player: Player)
	removeBall(player)
end

return WindBall :: Types.AbilityHandler
