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

return {}
