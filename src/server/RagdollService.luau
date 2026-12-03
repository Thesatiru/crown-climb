--!strict
-- RagdollService: deixa o personagem "mole" (ragdoll) depois de um empurrão (lado do servidor).
--
-- Como funciona:
--   1. O empurrão chama RagdollService.ragdoll: o servidor solta as juntas do corpo
--      (módulo compartilhado Ragdoll). O que o servidor muda chega para TODOS, então todo mundo vê.
--   2. O boneco fica mole pelo menos Config.Push.StunSeconds.
--   3. Depois disso, quando o jogador mexe o personagem, o cliente dele levanta e avisa o servidor
--      (RemoteEvent RecoverFromRagdoll). O servidor confere se o tempo mínimo já passou e religa as juntas.
--   4. Se o jogador não mexer, o servidor levanta o personagem sozinho depois de Config.Push.MaxRagdollSeconds.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ragdoll = require(ReplicatedStorage.Shared.Ragdoll)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local recoverEvent = remotes:WaitForChild("RecoverFromRagdoll") :: RemoteEvent

-- Grupo de colisão das partes de quem está mole. Partes desse grupo não batem umas nas outras:
-- sem isso, braços e pernas ficariam batendo no próprio tronco e o boneco tremeria.
local RAGDOLL_GROUP = "Ragdoll"

local RagdollService = {}

type SavedPart = { canCollide: boolean, group: string }
type RagdollState = {
	-- Antes deste horário o jogador ainda não pode levantar.
	minUntil: number,
	-- Muda a cada empurrão; serve para o "levantar sozinho" saber se ainda é o empurrão mais recente.
	pushId: number,
	-- Como cada parte do corpo era antes, para devolver igual depois.
	saved: { [BasePart]: SavedPart },
}

local states: { [Model]: RagdollState } = {}

local function endRagdoll(character: Model)
	local state = states[character]
	if not state then
		return
	end
	states[character] = nil
	if not character.Parent then
		return
	end
	Ragdoll.setJoints(character, false, false)
	for part, saved in state.saved do
		part.CanCollide = saved.canCollide
		part.CollisionGroup = saved.group
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.RequiresNeck = true
	end
end

-- Deixa o personagem mole. Se ele já estiver mole, só renova o tempo mínimo.
function RagdollService.ragdoll(character: Model, minSeconds: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local clock = os.clock()
	local state = states[character]
	if state then
		state.minUntil = math.max(state.minUntil, clock + minSeconds)
		state.pushId += 1
	else
		-- Sem isto, o Roblox mataria o personagem ao soltar a junta do pescoço.
		humanoid.RequiresNeck = false
		Ragdoll.setJoints(character, true, true)

		-- Colisão das partes do corpo (só as filhas diretas; acessórios como chapéu ficam de fora).
		-- O corpo mole precisa bater no chão; a peça central (uma caixa invisível) não.
		local root = character:FindFirstChild("HumanoidRootPart")
		local saved: { [BasePart]: SavedPart } = {}
		for _, child in character:GetChildren() do
			if child:IsA("BasePart") then
				saved[child] = { canCollide = child.CanCollide, group = child.CollisionGroup }
				child.CanCollide = child ~= root
				child.CollisionGroup = RAGDOLL_GROUP
			end
		end
		-- Com as juntas soltas, braços e pernas viram peças separadas, e o Roblox escolheria
		-- sozinho qual computador calcula a física de cada uma (normalmente o jogador mais perto,
		-- que é quem empurrou). Aí o corpo "briga" entre dois computadores e o voo sai travado.
		-- Por isso o servidor deixa todas as partes com o dono do personagem.
		local owner = Players:GetPlayerFromCharacter(character)
		if owner then
			for part in saved do
				if part:CanSetNetworkOwnership() then
					part:SetNetworkOwner(owner)
				end
			end
		end

		state = { minUntil = clock + minSeconds, pushId = 1, saved = saved }
		states[character] = state
	end

	-- Levanta sozinho se o jogador não se mexer, para ninguém ficar caído para sempre.
	local currentState = state :: RagdollState
	local pushId = currentState.pushId
	task.delay(Config.Push.MaxRagdollSeconds, function()
		if states[character] == currentState and currentState.pushId == pushId then
			endRagdoll(character)
		end
	end)
end

-- Diz se o personagem está mole agora. Quem está caído não usa habilidades (AbilityService).
function RagdollService.isRagdolled(character: Model): boolean
	return states[character] ~= nil
end

-- O cliente avisou que o jogador mexeu o personagem e levantou.
-- Nunca confiar no cliente: só aceita se o tempo mínimo caído já passou.
local function onRecoverRequest(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local state = states[character]
	if not state then
		return
	end
	if os.clock() < state.minUntil - Config.Push.RecoverToleranceSeconds then
		return
	end
	endRagdoll(character)
end

function RagdollService.init()
	if not PhysicsService:IsCollisionGroupRegistered(RAGDOLL_GROUP) then
		PhysicsService:RegisterCollisionGroup(RAGDOLL_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(RAGDOLL_GROUP, RAGDOLL_GROUP, false)
	recoverEvent.OnServerEvent:Connect(onRecoverRequest)
end

return RagdollService
