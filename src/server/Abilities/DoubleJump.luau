--!strict
-- Pulo Duplo (Rei do Ar, passiva): um pulo extra no ar.
-- Lado do servidor: o pedido já foi conferido pelo AbilityService (partida, build, recarga, vivo).
-- Quem percebe que o jogador apertou pular NO AR é o cliente (src/client/Abilities/DoubleJump.luau):
-- o servidor não sabe com certeza se o personagem está no chão, porque a física do personagem
-- roda no computador do jogador. Por isso o limite que vale aqui é a recarga.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local abilityActivatedEvent = remotes:WaitForChild("AbilityActivated") :: RemoteEvent

local DoubleJump = {}

function DoubleJump.activate(context: Types.AbilityContext): boolean
	local payload: Types.AbilityPayload = {
		verticalSpeed = Config.Passives.DoubleJump.VerticalSpeed,
	}
	abilityActivatedEvent:FireClient(context.player, "DoubleJump", payload)
	return true
end

return DoubleJump :: Types.AbilityHandler
