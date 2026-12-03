--!strict
-- Super Pulo (lado do cliente): faz o pulo no próprio personagem depois que o servidor aprovou.
-- A força vem do servidor (src/server/Abilities/SuperJump.luau); aqui só aplicamos.
--
-- Por que o cliente aplica? Cada jogador controla a física do próprio personagem.
-- Se o servidor mudasse a velocidade, o cliente desfaria na hora.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

local SuperJump = {}

function SuperJump.apply(character: Model, humanoid: Humanoid, root: BasePart, payload: Types.AbilityPayload)
	local horizontal = payload.horizontalVelocity
	local verticalSpeed = payload.verticalSpeed
	local boostSeconds = payload.boostSeconds
	if typeof(horizontal) ~= "Vector3" or typeof(verticalSpeed) ~= "number" or typeof(boostSeconds) ~= "number" then
		return
	end
	local settings = Config.Abilities.SuperJump
	local totalAngle = math.pi * 2 * settings.SpinTurns
	local duration = math.max(boostSeconds, settings.SpinSeconds)
	-- Só seguramos a direção se o jogador escolheu uma. Parado, ele pula reto e controla no ar.
	local keepsDirection = horizontal.Magnitude > 0.01

	-- Estado Jumping: o personagem sai do chão e toca a animação de pulo.
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	root.AssemblyLinearVelocity = Vector3.new(horizontal.X, verticalSpeed, horizontal.Z)
	-- Desliga o giro automático (o personagem virar para onde anda) enquanto ele gira no ar.
	humanoid.AutoRotate = false

	local startedAt = os.clock()
	local spun = 0
	local firstFrame = true
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local elapsed = os.clock() - startedAt
		-- Para tudo se morreu ou foi empurrado no meio do pulo (estado Physics = boneco mole).
		local interrupted = not character.Parent
			or humanoid.Health <= 0
			or humanoid:GetState() == Enum.HumanoidStateType.Physics
		if not interrupted then
			local velocity = root.AssemblyLinearVelocity
			-- No primeiro quadro, o pulo normal do Roblox pode ter trocado a nossa velocidade para cima
			-- pela dele (mais fraca). Aplicamos a nossa de novo para garantir a altura do Super Pulo.
			local y = if firstFrame then verticalSpeed else velocity.Y
			firstFrame = false
			if keepsDirection and elapsed < boostSeconds then
				-- O controle normal do personagem no ar frearia o pulo para a velocidade de andar.
				-- Por isso repetimos a velocidade escolhida a cada quadro, só no plano (a altura é livre).
				root.AssemblyLinearVelocity = Vector3.new(horizontal.X, y, horizontal.Z)
			else
				root.AssemblyLinearVelocity = Vector3.new(velocity.X, y, velocity.Z)
			end
			-- Giro: calcula quanto já devia ter girado até agora e gira só a diferença.
			local target = math.min(elapsed / settings.SpinSeconds, 1) * totalAngle
			root.CFrame *= CFrame.Angles(0, target - spun, 0)
			spun = target
		end
		if interrupted or elapsed >= duration then
			connection:Disconnect()
			humanoid.AutoRotate = true
		end
	end)
end

return SuperJump :: Types.AbilityEffect
