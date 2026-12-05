--!strict
-- Types: tipos usados tanto pelo servidor quanto pelo cliente.
-- Este módulo não tem lógica; ele só existe para os dois lados falarem a mesma língua.

-- As fases do ciclo da partida, na ordem em que acontecem.
export type MatchState =
	"Waiting" -- lobby: esperando o mínimo de jogadores
	| "Intermission" -- lobby: contagem para a partida começar
	| "Playing" -- partida rolando na montanha
	| "Results" -- ranking na tela

-- Uma linha do ranking do fim da partida.
export type RankingEntry = {
	userId: number,
	name: string,
	points: number,
}

-- ===================== HABILIDADES =====================

-- As duas categorias de habilidade de cada rei.
export type AbilityCategory =
	"AttackControl" -- ataque e controle
	| "Mobility" -- mobilidade

-- O que toda habilidade e toda passiva têm na Config (os valores próprios de cada uma ficam fora daqui).
export type SkillInfo = {
	Name: string,
	King: string,
	CooldownSeconds: number,
	Implemented: boolean,
}

-- Uma habilidade da Config.Abilities: tudo de SkillInfo mais a categoria.
export type AbilityDefinition = SkillInfo & {
	Category: AbilityCategory,
}

-- Um rei da Config.Kings.
export type KingDefinition = {
	Name: string,
	Abilities: { string },
	Passives: { string },
}

-- A build que o jogador está usando agora (de rei ou de príncipe).
export type Build = {
	abilities: { string }, -- na ordem dos espaços (tecla 1, tecla 2...)
	passive: string,
}

-- Servidor: o que o código de uma habilidade recebe quando o pedido já foi aprovado.
export type AbilityContext = {
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	-- Direção em que o jogador estava mandando andar, sem altura e com tamanho de 0 a 1.
	-- Vector3.zero = parado.
	moveDirection: Vector3,
}

-- Servidor: cada habilidade feita tem um módulo em src/server/Abilities com estas funções.
--   activate: faz a habilidade. Devolve true se ela foi usada (aí a recarga começa).
--   cancel (opcional): o jogador encerrou antes do fim (ex.: a Bola de Vento). Não mexe na recarga.
export type AbilityHandler = {
	activate: (context: AbilityContext) -> boolean,
	cancel: ((player: Player) -> ())?,
}

-- Cliente: o servidor manda estes dados quando aprova uma habilidade deste jogador.
export type AbilityPayload = { [string]: any }

-- Cliente: cada habilidade feita tem um módulo em src/client/Abilities.
--   apply: faz o efeito no próprio personagem quando o servidor aprova.
--   init (opcional): liga o que a habilidade precisa no cliente (ex.: o Pulo Duplo escuta o botão de pular).
--   cancel (opcional): chamado quando o jogador aperta a tecla da habilidade. Se ela estiver ativa,
--     encerra antes do fim e devolve true (aí a tecla não pede a habilidade de novo).
export type AbilityEffect = {
	apply: (character: Model, humanoid: Humanoid, root: BasePart, payload: AbilityPayload) -> (),
	init: ((requestUse: (abilityId: string) -> ()) -> ())?,
	cancel: (() -> boolean)?,
}

return {}
