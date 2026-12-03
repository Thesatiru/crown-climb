--!strict
-- Pulo Duplo (lado do cliente, passiva): um pulo extra no ar.
--
-- Duas partes:
--   init: escuta o botão de pular. Se o jogador apertar NO AR, com a passiva na build e pronta,
--         PEDE ao servidor (pela função requestUse do AbilityController).
--   apply: quando o servidor aprova, dá o impulso para cima no próprio personagem.
--
-- Quem percebe "está no ar" é este cliente, porque a física do personagem roda aqui.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local AbilityCatalog = require(Shared:WaitForChild("AbilityCatalog"))

local PASSIVE_ID = "DoubleJump"

local player = Players.LocalPlayer

local DoubleJump = {}

-- Último horário (os.clock) em que o personagem estava no chão.
local lastGroundedAt = 0
-- Só um pulo extra por vez no ar: volta a valer ao tocar o chão.
local usedThisAir = false

local function getHumanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

function DoubleJump.init(requestUse: (abilityId: string) -> ())
	-- A cada quadro, anota se o personagem está no chão. FloorMaterial = Air quer dizer "no ar".
	RunService.Heartbeat:Connect(function()
		local humanoid = getHumanoid()
		if humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
			lastGroundedAt = os.clock()
			usedThisAir = false
		end
	end)

	-- JumpRequest dispara quando o jogador aperta pular (teclado, controle ou botão do celular).
	UserInputService.JumpRequest:Connect(function()
		if player:GetAttribute(AbilityCatalog.PASSIVE_ATTRIBUTE) ~= PASSIVE_ID or usedThisAir then
			return
		end
		local humanoid = getHumanoid()
		if not humanoid or humanoid:GetState() ~= Enum.HumanoidStateType.Freefall then
			return
		end
		-- Precisa estar no ar há um tempinho. Sem isso, um toque só no botão de pular
		-- (que às vezes dispara mais de uma vez) gastaria os dois pulos juntos.
		if os.clock() - lastGroundedAt < Config.Passives.DoubleJump.MinAirSeconds then
			return
		end
		usedThisAir = true
		requestUse(PASSIVE_ID)
	end)
end

function DoubleJump.apply(_character: Model, humanoid: Humanoid, root: BasePart, payload: Types.AbilityPayload)
	local verticalSpeed = payload.verticalSpeed
	if typeof(verticalSpeed) ~= "number" then
		return
	end
	-- Estado Jumping no ar: toca a animação de pulo de novo.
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

return DoubleJump :: Types.AbilityEffect
