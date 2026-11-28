--!strict
-- MapService: encontra o mapa (ou cria o blocão de teste) e teleporta os jogadores.
--
-- Estrutura que o código espera no Workspace:
--   Map (Folder)
--     LobbySpawn (SpawnLocation)  -- onde os jogadores nascem e esperam
--     TopZone (Part)              -- área do topo que dá pontos
--     BaseSpawns (Folder)         -- Parts na base de cada face da montanha
--
-- Se não existir uma pasta "Map" no Workspace, o blocão é criado por código.
-- Quando você montar o mapa de verdade no Studio, é só seguir os mesmos nomes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local MapService = {}

type MapRefs = {
	lobbySpawn: SpawnLocation,
	topZone: BasePart,
	baseSpawns: { BasePart },
}

local refs: MapRefs? = nil
local random = Random.new()

-- Cria uma Part ancorada com o visual básico. Usada só pelo blocão de teste.
local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function buildLobby(map: Folder)
	local cfg = Config.Map.Placeholder
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"
	lobby.Parent = map

	local floorCFrame = CFrame.new(cfg.LobbyPosition)
	makePart("Floor", cfg.LobbySize, floorCFrame, cfg.LobbyColor, lobby)

	-- Quatro paredes em volta do chão, para ninguém cair do lobby.
	local halfX = cfg.LobbySize.X / 2
	local halfZ = cfg.LobbySize.Z / 2
	local wallY = cfg.LobbySize.Y / 2 + cfg.LobbyWallHeight / 2
	local t = cfg.LobbyWallThickness
	local walls = {
		{ Vector3.new(cfg.LobbySize.X, cfg.LobbyWallHeight, t), Vector3.new(0, wallY, halfZ) },
		{ Vector3.new(cfg.LobbySize.X, cfg.LobbyWallHeight, t), Vector3.new(0, wallY, -halfZ) },
		{ Vector3.new(t, cfg.LobbyWallHeight, cfg.LobbySize.Z), Vector3.new(halfX, wallY, 0) },
		{ Vector3.new(t, cfg.LobbyWallHeight, cfg.LobbySize.Z), Vector3.new(-halfX, wallY, 0) },
	}
	for index, wall in walls do
		local wallPart = makePart("Wall" .. index, wall[1], floorCFrame + wall[2], cfg.LobbyColor, lobby)
		wallPart.Transparency = 0.5
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = floorCFrame + Vector3.new(0, cfg.LobbySize.Y / 2 + 0.5, 0)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0 -- sem campo de força ao nascer
	spawn.Parent = map
end

local function buildMountain(map: Folder)
	local cfg = Config.Map.Placeholder
	local mountain = Instance.new("Model")
	mountain.Name = "Mountain"
	mountain.Parent = map

	-- Degraus empilhados: cada um menor que o de baixo, formando uma pirâmide com 4 faces.
	for i = 0, cfg.TierCount - 1 do
		local width = cfg.BaseWidth - i * cfg.TierStep
		local centerY = i * cfg.TierHeight + cfg.TierHeight / 2
		makePart(
			"Tier" .. (i + 1),
			Vector3.new(width, cfg.TierHeight, width),
			CFrame.new(0, centerY, 0),
			cfg.MountainColor,
			mountain
		)
	end

	-- Área do topo: transparente e sem colisão, só serve para o servidor saber quem está lá.
	local topWidth = cfg.BaseWidth - (cfg.TierCount - 1) * cfg.TierStep
	local summitY = cfg.TierCount * cfg.TierHeight
	local topZone = makePart(
		"TopZone",
		Vector3.new(topWidth, cfg.TopZoneHeight, topWidth),
		CFrame.new(0, summitY + cfg.TopZoneHeight / 2, 0),
		cfg.TopZoneColor,
		map
	)
	topZone.Transparency = cfg.TopZoneTransparency
	topZone.CanCollide = false
	topZone.CanTouch = false
	topZone.CanQuery = false

	-- Um spawn na base de cada face (frente, trás, esquerda, direita).
	local baseSpawns = Instance.new("Folder")
	baseSpawns.Name = "BaseSpawns"
	baseSpawns.Parent = map
	local directions = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
	for index, direction in directions do
		local position = direction * cfg.BaseSpawnDistance + Vector3.new(0, cfg.BaseSpawnSize.Y / 2, 0)
		local spawnPart = makePart("BaseSpawn" .. index, cfg.BaseSpawnSize, CFrame.new(position), cfg.TopZoneColor, baseSpawns)
		spawnPart.Transparency = 1
		spawnPart.CanCollide = false
		spawnPart.CanTouch = false
		spawnPart.CanQuery = false
	end
end

local function buildPlaceholder(): Folder
	local cfg = Config.Map.Placeholder
	local map = Instance.new("Folder")
	map.Name = "Map"

	-- Lugares criados com o modelo "Baseplate" já têm chão. Nos outros, criamos um.
	if not Workspace:FindFirstChild("Baseplate") then
		makePart("Ground", cfg.GroundSize, CFrame.new(0, -cfg.GroundSize.Y / 2, 0), cfg.GroundColor, map)
	end

	buildMountain(map)
	buildLobby(map)
	map.Parent = Workspace
	return map
end

-- Lê o mapa e confere se tem tudo que o jogo precisa. Se faltar algo, o erro diz o quê.
local function readMap(map: Instance): MapRefs
	local lobbySpawn = map:FindFirstChild("LobbySpawn")
	assert(lobbySpawn and lobbySpawn:IsA("SpawnLocation"), "Map precisa de uma SpawnLocation chamada LobbySpawn")

	local topZone = map:FindFirstChild("TopZone")
	assert(topZone and topZone:IsA("BasePart"), "Map precisa de uma Part chamada TopZone")

	local spawnsFolder = map:FindFirstChild("BaseSpawns")
	assert(spawnsFolder, "Map precisa de uma pasta chamada BaseSpawns")
	local baseSpawns: { BasePart } = {}
	for _, child in spawnsFolder:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(baseSpawns, child)
		end
	end
	assert(#baseSpawns > 0, "BaseSpawns precisa ter pelo menos uma Part")

	return {
		lobbySpawn = lobbySpawn,
		topZone = topZone,
		baseSpawns = baseSpawns,
	}
end

local function getRefs(): MapRefs
	assert(refs, "MapService.init() precisa ser chamado antes")
	return refs
end

-- Move o personagem do jogador para um ponto, um pouco acima dele. Sem personagem, não faz nada.
local function teleport(player: Player, target: CFrame)
	local character = player.Character
	if not character or not character:FindFirstChild("HumanoidRootPart") then
		return
	end
	character:PivotTo(target + Vector3.new(0, Config.Map.SpawnHeightOffset, 0))
end

function MapService.init()
	local map = Workspace:FindFirstChild("Map") or buildPlaceholder()
	refs = readMap(map)
end

function MapService.getLobbySpawn(): SpawnLocation
	return getRefs().lobbySpawn
end

function MapService.sendToLobby(player: Player)
	teleport(player, getRefs().lobbySpawn.CFrame)
end

-- Manda para a base de uma face sorteada, para os jogadores não começarem todos juntos.
function MapService.sendToBase(player: Player)
	local spawns = getRefs().baseSpawns
	teleport(player, spawns[random:NextInteger(1, #spawns)].CFrame)
end

-- Manda para o centro do topo, na altura do chão da área do topo. Usado na coroação do rei.
function MapService.sendToSummit(player: Player)
	local zone = getRefs().topZone
	teleport(player, zone.CFrame * CFrame.new(0, -zone.Size.Y / 2, 0))
end

-- Diz se uma posição está dentro da área do topo (funciona mesmo se a Part estiver girada).
function MapService.isInTopZone(position: Vector3): boolean
	local zone = getRefs().topZone
	local localPosition = zone.CFrame:PointToObjectSpace(position)
	local half = zone.Size / 2
	return math.abs(localPosition.X) <= half.X
		and math.abs(localPosition.Y) <= half.Y
		and math.abs(localPosition.Z) <= half.Z
end

return MapService
