--!strict
-- Bola de Vento (lado do cliente): faz o movimento no próprio personagem depois que o servidor aprovou.
-- A direção, a velocidade e o tempo vêm do servidor (src/server/Abilities/WindBall.luau),
-- que também cria a bola que todos veem.
--
-- Enquanto dura:
--   - o personagem fica mais alto (em cima da bola);
--   - anda sozinho em linha reta, sem o jogador conseguir virar;
--   - não consegue pular.
-- Para antes da hora se o jogador for derrubado (boneco mole) ou morrer.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))

local WindBall = {}

function WindBall.apply(character: Model, humanoid: Humanoid, root: BasePart, payload: Types.AbilityPayload)
	local direction = payload.direction
	local speed = payload.speed
	local durationSeconds = payload.durationSeconds
	local rideHeight = payload.rideHeight
	if
		typeof(direction) ~= "Vector3"
		or typeof(speed) ~= "number"
		or typeof(durationSeconds) ~= "number"
		or typeof(rideHeight) ~= "number"
	then
		return
	end

	-- HipHeight é a distância do corpo até o chão. Aumentando, o personagem fica em cima da bola.
	local originalHipHeight = humanoid.HipHeight
	humanoid.HipHeight = originalHipHeight + rideHeight
	-- Sem pulo em cima da bola (regra do documento de design).
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	-- O personagem olha para a direção da bola e não vira sozinho para onde o jogador manda andar.
	humanoid.AutoRotate = false
	root.CFrame = CFrame.lookAt(root.Position, root.Position + direction)

	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local interrupted = not character.Parent
			or humanoid.Health <= 0
			or humanoid:GetState() == Enum.HumanoidStateType.Physics
		if interrupted or os.clock() - startedAt >= durationSeconds then
			connection:Disconnect()
			humanoid.HipHeight = originalHipHeight
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
			humanoid.AutoRotate = true
			return
		end
		-- A cada quadro, repete a velocidade da bola no plano. A altura fica livre (gravidade,
		-- rampas e quedas continuam funcionando). Sem isso, o controle normal do personagem
		-- trocaria a direção pela que o jogador está apertando.
		local velocity = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(direction.X * speed, velocity.Y, direction.Z * speed)
	end)
end

return WindBall :: Types.AbilityEffect
