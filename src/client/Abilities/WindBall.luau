--!strict
-- Bola de Vento (lado do cliente): faz o movimento no próprio personagem depois que o servidor aprovou.
-- A direção inicial, as velocidades, o limite de curva e o tempo vêm do servidor
-- (src/server/Abilities/WindBall.luau), que também cria a bola que todos veem.
--
-- Enquanto dura:
--   - o personagem fica mais alto (em cima da bola) e não consegue pular;
--   - anda sozinho, bem mais rápido que o normal, com uma arrancada no começo;
--   - faz curva para onde o jogador manda andar (teclas ou analógico, em relação à câmera),
--     mas com limite de giro por segundo: vira como uma bola rolando, sem andar de lado de repente.
-- Termina no fim do tempo, se o jogador pular ou apertar a tecla de novo (cancela e avisa o servidor),
-- ou se ele for derrubado (boneco mole) ou morrer.
--
-- Como a bola anda: em vez de forçar a velocidade (o controle normal do personagem brigaria com isso
-- e frearia), a bola usa o próprio controle de andar do Roblox: aumenta a velocidade de andar
-- (WalkSpeed) e, a cada quadro, manda andar na direção da bola (humanoid:Move), logo DEPOIS do
-- script de controle do jogador. Assim a nossa ordem é a que vale naquele quadro.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local cancelAbilityEvent = remotes:WaitForChild("CancelAbility") :: RemoteEvent

local ABILITY_ID = "WindBall"
local RENDER_STEP_NAME = "WindBallRide"
-- Roda logo depois do controle do jogador (que roda na prioridade Input), para a nossa ordem valer.
local RENDER_PRIORITY = Enum.RenderPriority.Input.Value + 1

local player = Players.LocalPlayer

local WindBall = {}

-- Encerra a bola atual. nil = o jogador não está em cima de uma bola.
--   byPlayer: o jogador cancelou (aí avisamos o servidor para tirar a bola que todos veem)
--   withJump: cancelou pulando (aí o personagem pula de verdade ao sair da bola)
local stopRide: ((byPlayer: boolean, withJump: boolean) -> ())? = nil

-- Controles do jogador (script padrão do Roblox "PlayerModule"). Dele vem para onde o jogador
-- está mandando andar, antes da nossa ordem trocar a direção do personagem.
local controls: any = nil
local controlsLoaded = false

local function loadControls()
	controlsLoaded = true
	local playerScripts = player:FindFirstChild("PlayerScripts")
	local playerModule = playerScripts and playerScripts:FindFirstChild("PlayerModule")
	if not playerModule or not playerModule:IsA("ModuleScript") then
		return
	end
	local ok, result = pcall(function()
		local requireAny: any = require
		return requireAny(playerModule):GetControls()
	end)
	if ok then
		controls = result
	end
end

-- Para onde o jogador está mandando andar, no mundo (sem altura). Vector3.zero = sem apertar nada.
local function getInputDirection(): Vector3
	if not controlsLoaded then
		loadControls()
	end
	if not controls then
		return Vector3.zero
	end
	-- GetMoveVector vem em relação à câmera: X = para a direita, Z negativo = para a frente.
	local ok, moveVector = pcall(function(): Vector3
		return controls:GetMoveVector()
	end)
	local camera = Workspace.CurrentCamera
	if not ok or typeof(moveVector) ~= "Vector3" or moveVector.Magnitude < 0.01 or not camera then
		return Vector3.zero
	end
	local look = camera.CFrame.LookVector
	local right = camera.CFrame.RightVector
	local forward = Vector3.new(look.X, 0, look.Z)
	local side = Vector3.new(right.X, 0, right.Z)
	if forward.Magnitude < 0.01 or side.Magnitude < 0.01 then
		return Vector3.zero
	end
	local world = side.Unit * moveVector.X - forward.Unit * moveVector.Z
	if world.Magnitude < 0.01 then
		return Vector3.zero
	end
	return world.Unit
end

-- Vira a direção atual na direção desejada, mas no máximo maxAngle (radianos) de uma vez.
local function turnTowards(current: Vector3, desired: Vector3, maxAngle: number): Vector3
	local angle = math.acos(math.clamp(current:Dot(desired), -1, 1))
	if angle <= maxAngle then
		return desired
	end
	-- Para que lado virar: o produto vetorial diz se a direção desejada está à esquerda ou à direita.
	local sign = if current:Cross(desired).Y >= 0 then 1 else -1
	local rotated = CFrame.fromAxisAngle(Vector3.yAxis, sign * maxAngle):VectorToWorldSpace(current)
	return rotated.Unit
end

function WindBall.apply(character: Model, humanoid: Humanoid, root: BasePart, payload: Types.AbilityPayload)
	local startDirection = payload.direction
	local speed = payload.speed
	local launchSpeed = payload.launchSpeed
	local launchSeconds = payload.launchSeconds
	local turnRateDegrees = payload.turnRateDegrees
	local durationSeconds = payload.durationSeconds
	local rideHeight = payload.rideHeight
	if
		typeof(startDirection) ~= "Vector3"
		or typeof(speed) ~= "number"
		or typeof(launchSpeed) ~= "number"
		or typeof(launchSeconds) ~= "number"
		or typeof(turnRateDegrees) ~= "number"
		or typeof(durationSeconds) ~= "number"
		or typeof(rideHeight) ~= "number"
	then
		return
	end
	if stopRide then
		stopRide(false, false) -- segurança: nunca duas bolas ao mesmo tempo
	end

	local direction: Vector3 = startDirection
	local maxTurnPerSecond = math.rad(turnRateDegrees)
	local launchDuration = math.max(launchSeconds, 0.01)

	-- Guarda como o personagem era, para devolver igual no fim.
	local originalHipHeight = humanoid.HipHeight
	local originalWalkSpeed = humanoid.WalkSpeed
	-- HipHeight é a distância do corpo até o chão. Aumentando, o personagem fica em cima da bola.
	humanoid.HipHeight = originalHipHeight + rideHeight
	-- Sem pulo em cima da bola: apertar pular cancela a bola (logo abaixo).
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)

	local startedAt = os.clock()
	local jumpConnection: RBXScriptConnection? = nil

	local function stop(byPlayer: boolean, withJump: boolean)
		if stopRide ~= stop then
			return -- já terminou
		end
		stopRide = nil
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
		if jumpConnection then
			jumpConnection:Disconnect()
		end
		humanoid.HipHeight = originalHipHeight
		humanoid.WalkSpeed = originalWalkSpeed
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		if byPlayer then
			cancelAbilityEvent:FireServer(ABILITY_ID)
		end
		if withJump and character.Parent and humanoid.Health > 0 then
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end
	stopRide = stop

	-- Apertar pular (teclado, celular ou controle) cancela e o personagem pula para fora da bola.
	jumpConnection = UserInputService.JumpRequest:Connect(function()
		if os.clock() - startedAt >= Config.Abilities.WindBall.JumpCancelGraceSeconds then
			stop(true, true)
		end
	end)

	RunService:BindToRenderStep(RENDER_STEP_NAME, RENDER_PRIORITY, function(deltaTime: number)
		local elapsed = os.clock() - startedAt
		-- Para tudo se morreu ou foi empurrado (estado Physics = boneco mole) ou se o tempo acabou.
		local interrupted = not character.Parent
			or humanoid.Health <= 0
			or humanoid:GetState() == Enum.HumanoidStateType.Physics
		if interrupted or elapsed >= durationSeconds then
			stop(false, false)
			return
		end

		-- Curva: vira na direção que o jogador manda, com limite de giro. Sem apertar nada, segue reto.
		local desired = getInputDirection()
		if desired.Magnitude > 0 then
			direction = turnTowards(direction, desired, maxTurnPerSecond * deltaTime)
		end

		-- Arrancada: começa na LaunchSpeed e vai baixando até a Speed durante LaunchSeconds.
		local launchProgress = math.min(elapsed / launchDuration, 1)
		humanoid.WalkSpeed = launchSpeed + (speed - launchSpeed) * launchProgress
		-- Manda andar na direção da bola. Isto substitui, neste quadro, a ordem do controle do jogador.
		humanoid:Move(direction, false)
	end)
end

-- O jogador apertou a tecla da Bola de Vento. Se estiver em cima da bola, cancela.
function WindBall.cancel(): boolean
	if stopRide then
		stopRide(true, false)
		return true
	end
	return false
end

return WindBall :: Types.AbilityEffect
