--!strict
-- PushService: o empurrão básico entre jogadores (lado do servidor).
--
-- Como funciona (o servidor decide, o cliente do alvo aplica):
--   1. O atacante clica (PC), aperta o botão na tela (celular) ou o R2 (controle).
--      O cliente dele só PEDE o empurrão pelo RemoteEvent RequestPush.
--   2. O servidor confere: partida rolando, atacante na partida e vivo, tempo de espera.
--   3. O servidor procura TODOS os jogadores da partida dentro do cone na frente do atacante.
--   4. Para cada alvo, o servidor avisa o cliente DELE (ApplyKnockback) com a velocidade do empurrão.
--
-- Por que o cliente do alvo é quem aplica?
--   Cada jogador controla a física do próprio personagem (network ownership). Se o servidor
--   mudasse a velocidade do alvo direto, o cliente do alvo poderia desfazer na hora.
--   Então o servidor decide SE o empurrão vale e com QUE força, e o alvo só executa.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RagdollService = require(script.Parent.RagdollService)

local matchInfo = ReplicatedStorage:WaitForChild("MatchInfo")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestPushEvent = remotes:WaitForChild("RequestPush") :: RemoteEvent
local applyKnockbackEvent = remotes:WaitForChild("ApplyKnockback") :: RemoteEvent

local PushService = {}

-- Último empurrão aceito de cada jogador, para o tempo de espera.
local lastPush: { [Player]: number } = {}

-- Só empurra e só é empurrado quem está na partida, com a partida rolando.
-- Os dois atributos são escritos pelo servidor (RoundService), então dá para confiar neles.
local function isInPlayingMatch(player: Player): boolean
	return matchInfo:GetAttribute("State") == "Playing" and player:GetAttribute("InMatch") == true
end

-- Devolve a peça central do personagem, mas só se ele estiver vivo.
local function getAliveRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil
	end
	return root
end

-- Tira a altura de um vetor. Assim o cone funciona igual mesmo se o alvo estiver
-- um degrau acima ou abaixo do atacante.
local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function onRequestPush(attacker: Player)
	-- 1. Tempo de espera. A folga existe porque, com atraso de conexão, dois pedidos
	--    enviados com 1,5 s de diferença podem chegar um pouco mais próximos.
	local clock = os.clock()
	local last = lastPush[attacker]
	if last and clock - last < Config.Push.CooldownSeconds - Config.Push.CooldownToleranceSeconds then
		return
	end

	-- 2. O atacante precisa estar na partida e vivo.
	if not isInPlayingMatch(attacker) then
		return
	end
	local attackerRoot = getAliveRoot(attacker)
	if not attackerRoot then
		return
	end
	local look = flat(attackerRoot.CFrame.LookVector)
	if look.Magnitude < 0.01 then
		return
	end
	look = look.Unit
	lastPush[attacker] = clock

	-- 3. Procura todos os alvos dentro do cone.
	-- O alcance tem uma folga porque o servidor vê as posições com um pouco de atraso:
	-- sem ela, empurrões que pareciam certos na tela do atacante seriam recusados.
	local maxDistance = Config.Push.Range + Config.Push.RangeTolerance
	-- Para estar dentro do cone, o ângulo entre "para onde olho" e "onde o alvo está"
	-- precisa ser no máximo metade da abertura. Comparar com o cosseno é o jeito rápido de conferir isso.
	local minDot = math.cos(math.rad(Config.Push.ConeAngleDegrees / 2))

	for _, target in Players:GetPlayers() do
		if target == attacker or not isInPlayingMatch(target) then
			continue
		end
		local targetRoot = getAliveRoot(target)
		if not targetRoot then
			continue
		end
		local offset = targetRoot.Position - attackerRoot.Position
		if offset.Magnitude > maxDistance then
			continue
		end

		local flatOffset = flat(offset)
		local direction: Vector3
		if flatOffset.Magnitude < 0.1 then
			-- Um em cima do outro: empurra para onde o atacante está olhando.
			direction = look
		else
			direction = flatOffset.Unit
			if direction:Dot(look) < minDot then
				continue -- fora do cone
			end
		end

		-- 4. Deixa o alvo mole (todo mundo vê) e avisa o cliente dele para fazer o voo:
		--    para longe do atacante e um pouco para cima.
		local targetCharacter = targetRoot.Parent
		if targetCharacter and targetCharacter:IsA("Model") then
			RagdollService.ragdoll(targetCharacter, Config.Push.StunSeconds)
		end
		local velocity = direction * Config.Push.HorizontalSpeed + Vector3.new(0, Config.Push.VerticalSpeed, 0)
		applyKnockbackEvent:FireClient(target, velocity, Config.Push.StunSeconds)
	end
end

function PushService.init()
	requestPushEvent.OnServerEvent:Connect(onRequestPush)
	Players.PlayerRemoving:Connect(function(player)
		lastPush[player] = nil
	end)
end

return PushService
