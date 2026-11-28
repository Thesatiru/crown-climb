--!strict
-- Ponto de entrada do servidor.
-- Os outros arquivos desta pasta são módulos; este script só liga cada um, na ordem certa:
-- primeiro o mapa (os outros dependem dele), depois a pontuação, a coroa e por último o ciclo da partida.

local MapService = require(script.MapService)
local ScoreService = require(script.ScoreService)
local CrownService = require(script.CrownService)
local RoundService = require(script.RoundService)

MapService.init()
ScoreService.init()
CrownService.init()
RoundService.init()
