--!strict
-- Super Pulo (Rei do Ar, mobilidade): pulo giratório alto para a direção que o jogador escolher.
-- Lado do servidor: o pedido já foi conferido pelo AbilityService. Aqui o servidor decide a força
-- do pulo e manda o cliente do jogador aplicar (ele controla a física do próprio personagem).
-- O efeito no personagem fica em src/client/Abilities/SuperJump.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local abilityActivatedEvent = remotes:WaitForChild("AbilityActivated") :: RemoteEvent

local SuperJump = {}

function SuperJump.activate(context: Types.AbilityContext): boolean
	local settings = Config.Abilities.SuperJump
	-- moveDirection já vem limpa (sem altura, tamanho de 0 a 1). Parado = pulo reto para cima.
	local payload: Types.AbilityPayload = {
		horizontalVelocity = context.moveDirection * settings.HorizontalSpeed,
		verticalSpeed = settings.VerticalSpeed,
		boostSeconds = settings.BoostSeconds,
	}
	abilityActivatedEvent:FireClient(context.player, "SuperJump", payload)
	return true
end

return SuperJump :: Types.AbilityHandler
