--!strict
-- Corrente Ascendente (Rei do Ar, mobilidade, nome provisório): coluna de vento para cima,
-- na frente de quem usou, que fica ativa por alguns segundos e lança mais alto que o Super Pulo.
-- QUALQUER jogador da partida que entrar nela é lançado, não só quem criou (é uma faca de dois gumes).
--
-- Lado do servidor (o pedido já foi conferido pelo AbilityService):
--   1. Acha o chão na frente do jogador e cria a coluna (visual, todos veem).
--   2. Várias vezes por segundo, confere quem está na parte de baixo da coluna.
--   3. Para cada jogador lá dentro, avisa o cliente DELE (AbilityActivated) para se lançar:
--      cada jogador controla a física do próprio personagem, igual ao empurrão.
--   O lançamento é só para cima: no ar, o jogador controla o movimento e cai de volta na mesma área.
--   Por isso dá para criar a coluna na zona da coroa sem jogar ninguém para fora.
-- O lançamento fica em src/client/Abilities/Updraft.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local AbilityEffects = require(script.Parent.Parent.AbilityEffects)
local RagdollService = require(script.Parent.Parent.RagdollService)

local matchInfo = ReplicatedStorage:WaitForChild("MatchInfo")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local abilityActivatedEvent = remotes:WaitForChild("AbilityActivated") :: RemoteEvent

local Updraft = {}

-- Devolve a peça central do personagem de um jogador da partida, vivo e de pé.
local function getLaunchableRoot(player: Player): BasePart?
	if player:GetAttribute("InMatch") ~= true then
		return nil
	end
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil
	end
	if RagdollService.isRagdolled(character) then
		return nil
	end
	return root
end

-- Procura o chão embaixo de um ponto. Ignora os personagens (para não apoiar a coluna na
-- cabeça de alguém) e as partes que não colidem (como a TopZone, que é só uma área invisível).
local function findGroundY(origin: Vector3, fallbackY: number): number
	local settings = Config.Abilities.Updraft
	local ignore: { Instance } = { AbilityEffects.getFolder() }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local result = Workspace:Raycast(origin, Vector3.new(0, -settings.GroundSearchDistance, 0), params)
	return if result then result.Position.Y else fallbackY
end

-- Cria o visual: uma coluna transparente e, no pé dela, partículas subindo.
-- Devolve as partes para apagar no fim.
local function createVisual(base: Vector3): { Instance }
	local settings = Config.Abilities.Updraft
	local folder = AbilityEffects.getFolder()

	-- O cilindro do Roblox fica deitado (no eixo X); girando 90 graus, ele fica em pé.
	local column = AbilityEffects.createVisualPart("UpdraftColumn", settings.ColumnColor, settings.ColumnTransparency)
	column.Shape = Enum.PartType.Cylinder
	column.Anchored = true
	column.Size = Vector3.new(settings.VisualHeight, settings.Radius * 2, settings.Radius * 2)
	column.CFrame = CFrame.new(base + Vector3.new(0, settings.VisualHeight / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	column.Parent = folder

	-- Peça invisível e deitada no chão, só para soltar as partículas para cima.
	local emitterPart = AbilityEffects.createVisualPart("UpdraftBase", settings.ColumnColor, 1)
	emitterPart.Anchored = true
	emitterPart.Size = Vector3.new(settings.Radius * 2, 0.2, settings.Radius * 2)
	emitterPart.CFrame = CFrame.new(base)
	local emitter = AbilityEffects.addParticles(emitterPart, settings.ParticleColor, settings.ParticleRate)
	emitter.EmissionDirection = Enum.NormalId.Top
	-- Velocidade e duração das partículas: elas sobem até mais ou menos o topo da coluna.
	emitter.Speed = NumberRange.new(settings.VisualHeight / 2)
	emitter.Lifetime = NumberRange.new(2)
	emitterPart.Parent = folder

	return { column, emitterPart }
end

function Updraft.activate(context: Types.AbilityContext): boolean
	local settings = Config.Abilities.Updraft
	local root = context.root

	-- A coluna nasce na frente de quem usou (para onde ele olha, sem a altura).
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if look.Magnitude < 0.01 then
		return false
	end
	local origin = root.Position + look.Unit * settings.ForwardDistance
	-- Sem chão embaixo (beira da montanha), a coluna fica na altura dos pés de quem usou.
	local feetY = root.Position.Y - context.humanoid.HipHeight - root.Size.Y / 2
	local base = Vector3.new(origin.X, findGroundY(origin, feetY), origin.Z)
	local parts = createVisual(base)

	task.spawn(function()
		-- Último lançamento de cada jogador por ESTA coluna, para não lançar de novo a cada conferência.
		local lastLaunch: { [Player]: number } = {}
		local endsAt = os.clock() + settings.DurationSeconds
		while os.clock() < endsAt and matchInfo:GetAttribute("State") == "Playing" do
			local clock = os.clock()
			for _, player in Players:GetPlayers() do
				local targetRoot = getLaunchableRoot(player)
				if not targetRoot then
					continue
				end
				-- Dentro = perto do centro da coluna (sem contar a altura) e na parte de baixo dela.
				local offset = targetRoot.Position - base
				local horizontalDistance = Vector3.new(offset.X, 0, offset.Z).Magnitude
				local inside = horizontalDistance <= settings.Radius and offset.Y >= 0 and offset.Y <= settings.TriggerHeight
				local last = lastLaunch[player]
				if inside and (not last or clock - last >= settings.RelaunchSeconds) then
					lastLaunch[player] = clock
					local payload: Types.AbilityPayload = { verticalSpeed = settings.VerticalSpeed }
					abilityActivatedEvent:FireClient(player, "Updraft", payload)
				end
			end
			task.wait(settings.CheckSeconds)
		end
		for _, part in parts do
			part:Destroy()
		end
	end)
	return true
end

return Updraft :: Types.AbilityHandler
