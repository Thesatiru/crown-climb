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
-- Como a bola anda:
--   - O controle do jogador continua funcionando normalmente. Assim o Roblox continua dizendo
--     para onde o jogador quer ir (humanoid.MoveDirection, já em relação à câmera).
--   - A bola empurra o personagem com uma força física própria (LinearVelocity), bem mais forte
--     que o andar normal. Ela só mexe na horizontal: gravidade, degraus e quedas continuam valendo.
--   - A cada quadro, a direção da bola vira um pouco na direção que o jogador quer (com limite).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local cancelAbilityEvent = remotes:WaitForChild("CancelAbility") :: RemoteEvent

local ABILITY_ID = "WindBall"
local FORCE_NAME = "WindBallForce"

local WindBall = {}

-- Encerra a bola atual. nil = o jogador não está em cima de uma bola.
--   byPlayer: o jogador cancelou (aí avisamos o servidor para tirar a bola que todos veem)
--   withJump: cancelou pulando (aí o personagem pula de verdade ao sair da bola)
local stopRide: ((byPlayer: boolean, withJump: boolean) -> ())? = nil

-- Tira a altura de um vetor e deixa com tamanho 1. Vector3.zero se não der.
local function flatUnit(vector: Vector3): Vector3
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < 0.01 then
		return Vector3.zero
	end
	return flat.Unit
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
	return flatUnit(rotated)
end

-- Cria a força que move o personagem só na horizontal (modo "plano": os eixos X e Z do mundo).
local function createForce(root: BasePart): (LinearVelocity, Attachment)
	local attachment = Instance.new("Attachment")
	attachment.Name = FORCE_NAME
	attachment.Parent = root

	local force = Instance.new("LinearVelocity")
	force.Name = FORCE_NAME
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	force.PrimaryTangentAxis = Vector3.xAxis
	force.SecondaryTangentAxis = Vector3.zAxis
	force.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	force.MaxForce = Config.Abilities.WindBall.MaxForce
	force.Parent = root
	return force, attachment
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
	local direction = flatUnit(startDirection)
	if direction.Magnitude == 0 then
		return
	end

	local maxTurnPerSecond = math.rad(turnRateDegrees)
	local launchDuration = math.max(launchSeconds, 0.01)

	-- Guarda como o personagem era, para devolver igual no fim.
	local originalHipHeight = humanoid.HipHeight
	-- HipHeight é a distância do corpo até o chão. Aumentando, o personagem fica em cima da bola.
	humanoid.HipHeight = originalHipHeight + rideHeight
	-- Sem pulo em cima da bola: apertar pular cancela a bola (logo abaixo).
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	-- Sem isso, o personagem viraria o corpo para onde o jogador aperta (de lado, por exemplo).
	-- Quem vira o corpo agora é a bola, para a direção em que ela anda.
	humanoid.AutoRotate = false

	local force, attachment = createForce(root)
	local startedAt = os.clock()
	local jumpConnection: RBXScriptConnection? = nil
	local stepConnection: RBXScriptConnection? = nil

	local function stop(byPlayer: boolean, withJump: boolean)
		if stopRide ~= stop then
			return -- já terminou
		end
		stopRide = nil
		if stepConnection then
			stepConnection:Disconnect()
		end
		if jumpConnection then
			jumpConnection:Disconnect()
		end
		force:Destroy()
		attachment:Destroy()
		humanoid.HipHeight = originalHipHeight
		humanoid.AutoRotate = true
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

	local function step(deltaTime: number)
		local elapsed = os.clock() - startedAt
		-- Para tudo se morreu ou foi empurrado (estado Physics = boneco mole) ou se o tempo acabou.
		local interrupted = not character.Parent
			or not root.Parent
			or humanoid.Health <= 0
			or humanoid:GetState() == Enum.HumanoidStateType.Physics
		if interrupted or elapsed >= durationSeconds then
			stop(false, false)
			return
		end

		-- Curva: vira na direção que o jogador manda, com limite de giro. Sem apertar nada, segue reto.
		local desired = flatUnit(humanoid.MoveDirection)
		if desired.Magnitude > 0 then
			direction = turnTowards(direction, desired, maxTurnPerSecond * deltaTime)
		end

		-- Arrancada: começa na LaunchSpeed e vai baixando até a Speed durante LaunchSeconds.
		local launchProgress = math.min(elapsed / launchDuration, 1)
		local currentSpeed = launchSpeed + (speed - launchSpeed) * launchProgress
		-- PlaneVelocity: X = eixo X do mundo, Y = eixo Z do mundo (os dois eixos do plano).
		force.PlaneVelocity = Vector2.new(direction.X * currentSpeed, direction.Z * currentSpeed)
		-- O corpo olha para onde a bola anda.
		root.CFrame = CFrame.lookAt(root.Position, root.Position + direction)
	end
	step(0) -- já aplica no primeiro quadro, sem esperar
	stepConnection = RunService.Heartbeat:Connect(step)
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
