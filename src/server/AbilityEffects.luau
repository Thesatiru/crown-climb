--!strict
-- AbilityEffects: ajuda para os visuais das habilidades criados pelo servidor
-- (a bola da Bola de Vento, a coluna da Corrente Ascendente...).
--
-- Por que o servidor cria os visuais? O que o servidor coloca no Workspace aparece para TODOS.
-- Os visuais ficam numa pasta própria (Workspace.AbilityEffects), e não dentro do personagem:
-- o boneco mole (RagdollService) mexe na colisão de todas as partes dentro do personagem
-- e ligaria a colisão da bola.

local Workspace = game:GetService("Workspace")

local FOLDER_NAME = "AbilityEffects"

local AbilityEffects = {}

function AbilityEffects.getFolder(): Folder
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	folder.Parent = Workspace
	return folder
end

-- Cria uma parte só de enfeite: não colide, não é achada por raios (Raycast) nem dispara Touched.
-- Assim ela nunca atrapalha a física nem as habilidades.
function AbilityEffects.createVisualPart(name: string, color: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Color = color
	part.Transparency = transparency
	part.Material = Enum.Material.ForceField
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Partículas provisórias (a textura padrão do Roblox, só com a cor trocada).
function AbilityEffects.addParticles(parent: BasePart, color: Color3, rate: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.Rate = rate
	emitter.Parent = parent
	return emitter
end

return AbilityEffects
