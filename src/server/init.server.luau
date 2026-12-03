--!strict
-- Ponto de entrada do servidor.
-- Os outros arquivos desta pasta são módulos; este script só liga cada um, na ordem certa:
-- primeiro o mapa (os outros dependem dele), depois a pontuação, a coroa, o empurrão,
-- as habilidades e por último o ciclo da partida.

local MapService = require(script.MapService)
local ScoreService = require(script.ScoreService)
local CrownService = require(script.CrownService)
local RagdollService = require(script.RagdollService)
local PushService = require(script.PushService)
local AbilityService = require(script.AbilityService)
local RoundService = require(script.RoundService)

MapService.init()
ScoreService.init()
CrownService.init()
RagdollService.init()
PushService.init()
AbilityService.init()
RoundService.init()
