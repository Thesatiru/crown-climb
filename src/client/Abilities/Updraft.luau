--!strict
-- Corrente Ascendente (lado do cliente): lança o próprio personagem para cima quando o servidor avisa.
-- Este aviso chega para QUALQUER jogador que entrar na coluna, não só para quem a criou:
-- o servidor (src/server/Abilities/Updraft.luau) confere quem está dentro e avisa o cliente de cada um.
--
-- O lançamento é só para cima. No ar, o jogador controla o movimento normalmente
-- e cai de volta na mesma área.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))

local Updraft = {}

function Updraft.apply(_character: Model, humanoid: Humanoid, root: BasePart, payload: Types.AbilityPayload)
	local verticalSpeed = payload.verticalSpeed
	if typeof(verticalSpeed) ~= "number" then
		return
	end
	-- Caído (boneco mole) não é lançado. O servidor já confere, mas o aviso pode chegar
	-- logo depois de um empurrão.
	if humanoid:GetState() == Enum.HumanoidStateType.Physics then
		return
	end
	-- Estado Jumping: sai do chão e toca a animação de pulo.
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	local velocity = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(velocity.X, verticalSpeed, velocity.Z)
	-- O pulo normal do Roblox pode trocar a nossa velocidade para cima pela dele no próximo
	-- quadro de física. Aplicamos de novo logo depois para valer a da Config.
	RunService.Heartbeat:Once(function()
		if humanoid.Health > 0 and humanoid:GetState() ~= Enum.HumanoidStateType.Physics then
			local current = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(current.X, verticalSpeed, current.Z)
		end
	end)
end

return Updraft :: Types.AbilityEffect
