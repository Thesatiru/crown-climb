--!strict
-- AbilityCatalog: consultas às tabelas de reis, habilidades e passivas da Config.
-- Usado pelo servidor e pelo cliente, para os dois lados lerem a Config do mesmo jeito.
--
-- Também guarda os nomes dos atributos que o servidor escreve no Player:
--   Ability1, Ability2, Ability3: habilidades da build atual (nome da chave na Config)
--   Passive: passiva da build atual
--   Cooldown_<Habilidade>: horário (Workspace:GetServerTimeNow) em que ela fica pronta de novo

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local AbilityCatalog = {}

AbilityCatalog.PASSIVE_ATTRIBUTE = "Passive"

-- A Config é uma tabela comum; aqui dizemos ao Luau o formato de cada parte para poder
-- procurar por nome (ex.: abilities["SuperJump"]) sem erro de tipo.
local kings = (Config.Kings :: any) :: { [string]: Types.KingDefinition }
local abilities = (Config.Abilities :: any) :: { [string]: Types.AbilityDefinition }
local passives = (Config.Passives :: any) :: { [string]: Types.SkillInfo }

function AbilityCatalog.slotAttribute(slot: number): string
	return "Ability" .. slot
end

function AbilityCatalog.cooldownAttribute(skillId: string): string
	return "Cooldown_" .. skillId
end

function AbilityCatalog.getKing(kingId: string): Types.KingDefinition?
	return kings[kingId]
end

function AbilityCatalog.getAbility(abilityId: string): Types.AbilityDefinition?
	return abilities[abilityId]
end

function AbilityCatalog.getPassive(passiveId: string): Types.SkillInfo?
	return passives[passiveId]
end

-- Serve para habilidades e passivas (os nomes não se repetem entre as duas tabelas).
function AbilityCatalog.getInfo(skillId: string): Types.SkillInfo?
	return abilities[skillId] or passives[skillId]
end

-- A build padrão da Config, de rei ou de príncipe.
function AbilityCatalog.getDefaultBuild(isKing: boolean): Types.Build
	local default = Config.AbilitySystem.DefaultBuild
	if isKing then
		return { abilities = table.clone(default.KingAbilities), passive = default.KingPassive }
	end
	return { abilities = table.clone(default.PrinceAbilities), passive = default.PrincePassive }
end

-- Confere uma lista de habilidades de uma build e anota os problemas.
local function checkBuildAbilities(problems: { string }, label: string, list: { string }, count: number, king: Types.KingDefinition)
	if #list ~= count then
		table.insert(problems, string.format("%s: precisa ter %d habilidade(s), tem %d", label, count, #list))
	end
	local seen: { [string]: boolean } = {}
	for _, abilityId in list do
		if seen[abilityId] then
			table.insert(problems, string.format("%s: '%s' aparece duas vezes", label, abilityId))
		end
		seen[abilityId] = true
		if not table.find(king.Abilities, abilityId) then
			table.insert(problems, string.format("%s: '%s' não é habilidade de %s", label, abilityId, king.Name))
		end
	end
end

-- Confere se a Config faz sentido (nomes que existem, número de habilidades, etc.).
-- Devolve a lista de problemas em português; vazia = tudo certo.
-- O servidor chama no início e mostra os problemas no Output, para um erro de digitação
-- na Config aparecer na hora em vez de virar uma habilidade que "não funciona".
function AbilityCatalog.validateConfig(): { string }
	local problems: { string } = {}

	for abilityId, ability in abilities do
		if passives[abilityId] then
			table.insert(problems, string.format("'%s' existe em Abilities e em Passives; use nomes diferentes", abilityId))
		end
		if ability.Category ~= "AttackControl" and ability.Category ~= "Mobility" then
			table.insert(problems, string.format("Abilities.%s: Category precisa ser \"AttackControl\" ou \"Mobility\"", abilityId))
		end
	end

	for kingId, king in kings do
		local perCategory = { AttackControl = 0, Mobility = 0 }
		for _, abilityId in king.Abilities do
			local ability = abilities[abilityId]
			if not ability then
				table.insert(problems, string.format("Kings.%s: habilidade '%s' não existe em Abilities", kingId, abilityId))
			elseif ability.King ~= kingId then
				table.insert(problems, string.format("Abilities.%s: King deveria ser \"%s\"", abilityId, kingId))
			elseif perCategory[ability.Category] then
				perCategory[ability.Category] += 1
			end
		end
		for _, passiveId in king.Passives do
			if not passives[passiveId] then
				table.insert(problems, string.format("Kings.%s: passiva '%s' não existe em Passives", kingId, passiveId))
			end
		end
		-- Regra do documento: 3 de ataque e controle e 3 de mobilidade. Só avisa.
		if perCategory.AttackControl ~= 3 or perCategory.Mobility ~= 3 then
			table.insert(
				problems,
				string.format(
					"Kings.%s: o documento pede 3 de ataque e controle e 3 de mobilidade (tem %d e %d)",
					kingId,
					perCategory.AttackControl,
					perCategory.Mobility
				)
			)
		end
	end

	local system = Config.AbilitySystem
	local default = system.DefaultBuild
	local king = kings[default.King]
	if not king then
		table.insert(problems, string.format("DefaultBuild: rei '%s' não existe em Kings", default.King))
		return problems
	end
	checkBuildAbilities(problems, "DefaultBuild.KingAbilities", default.KingAbilities, system.KingAbilityCount, king)
	checkBuildAbilities(problems, "DefaultBuild.PrinceAbilities", default.PrinceAbilities, system.PrinceAbilityCount, king)
	for _, passiveId in { default.KingPassive, default.PrincePassive } do
		if not table.find(king.Passives, passiveId) then
			table.insert(problems, string.format("DefaultBuild: passiva '%s' não é de %s", passiveId, king.Name))
		end
	end
	if #system.Slots < math.max(system.KingAbilityCount, system.PrinceAbilityCount) then
		table.insert(problems, "AbilitySystem.Slots: faltam teclas para todas as habilidades da build")
	end

	return problems
end

return AbilityCatalog
