--!strict
-- PushController: o empurrão básico (lado do cliente).
--
-- Faz duas coisas:
--   1. Lê os controles e PEDE o empurrão ao servidor:
--        PC: botão esquerdo do mouse | Celular: botão "Empurrar" na tela | Controle: R2
--      Quem decide se o empurrão vale e quem é atingido é o servidor (PushService).
--   2. Quando o servidor avisa que ESTE jogador foi empurrado:
--        - deixa o boneco mole e lança o corpo (este cliente controla a física do próprio personagem);
--        - o boneco fica caído pelo menos o tempo do atordoamento;
--        - depois disso, quando o jogador anda ou pula, o personagem levanta e o servidor é avisado.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Ragdoll = require(Shared:WaitForChild("Ragdoll"))

local PUSH_ACTION = "Push"
local BUTTON_TEXT = "Empurrar"
-- A partir de quanto movimento no controle conta como "o jogador quer levantar".
local MOVE_THRESHOLD = 0.1

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestPushEvent = remotes:WaitForChild("RequestPush") :: RemoteEvent
local applyKnockbackEvent = remotes:WaitForChild("ApplyKnockback") :: RemoteEvent
local recoverEvent = remotes:WaitForChild("RecoverFromRagdoll") :: RemoteEvent

local PushController = {}

local random = Random.new()
local lastRequest = -math.huge
-- Estado do boneco mole deste jogador.
local ragdolled = false
-- Antes deste horário o jogador não consegue levantar (atordoamento).
local stunnedUntil = 0
-- Neste horário o personagem levanta sozinho, mesmo sem o jogador se mexer.
local autoRecoverAt = 0

local function requestPush()
	-- Tempo de espera também no cliente, só para não mandar pedidos que o servidor vai recusar.
	-- A conferência que vale de verdade é a do servidor.
	local clock = os.clock()
	if clock - lastRequest < Config.Push.CooldownSeconds then
		return
	end
	lastRequest = clock
	requestPushEvent:FireServer()
end

-- PC: clique esquerdo.
local function onInputBegan(input: InputObject, gameProcessed: boolean)
	-- gameProcessed = o clique foi num botão da interface ou no chat. Aí não empurra.
	if gameProcessed or player:GetAttribute("InMatch") ~= true then
		return
	end
	if input.UserInputType == Config.Push.MouseInput then
		requestPush()
	end
end

-- Celular (botão na tela) e controle (R2). O ContextActionService cria o botão da tela sozinho.
local function onPushAction(_actionName: string, inputState: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	if inputState == Enum.UserInputState.Begin then
		requestPush()
	end
	return Enum.ContextActionResult.Sink
end

-- O botão "Empurrar" só aparece enquanto o jogador está na partida.
local function updateBinding()
	if player:GetAttribute("InMatch") == true then
		ContextActionService:BindAction(PUSH_ACTION, onPushAction, true, Config.Push.GamepadKey)
		ContextActionService:SetTitle(PUSH_ACTION, BUTTON_TEXT)
	else
		ContextActionService:UnbindAction(PUSH_ACTION)
	end
end

-- O servidor avisou que este jogador foi empurrado.
local function onKnockback(velocity: Vector3, stunSeconds: number)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end

	-- Solta as juntas aqui também. O servidor já soltou, mas é este cliente que simula a física
	-- do próprio personagem, então fazer aqui garante o efeito na hora, sem esperar a rede.
	Ragdoll.setJoints(character, true, false)

	-- Para as animações (correr, pular...). Sem isso, o boneco poderia continuar "correndo" no ar.
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in animator:GetPlayingAnimationTracks() do
			track:Stop(0)
		end
	end

	-- O estado "Physics" desliga o controle do personagem: ele não anda, não se equilibra
	-- e deixa a física levar o corpo. Ele só sai desse estado quando a gente mandar levantar.
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	-- Lança o corpo INTEIRO. Com o boneco mole, braços e pernas são peças soltas; se só o tronco
	-- recebesse a velocidade, os membros parados funcionariam como freio e ele voaria bem menos.
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") then
			child.AssemblyLinearVelocity = velocity
		end
	end
	-- Um giro para um lado sorteado, para cada empurrão cair de um jeito diferente.
	root.AssemblyAngularVelocity = random:NextUnitVector() * Config.Push.RagdollSpinSpeed

	local clock = os.clock()
	ragdolled = true
	stunnedUntil = clock + stunSeconds
	autoRecoverAt = clock + Config.Push.MaxRagdollSeconds
end

-- Levanta o personagem: juntas normais de volta, controle de volta, e avisa o servidor.
local function getUp(character: Model, humanoid: Humanoid)
	ragdolled = false
	Ragdoll.setJoints(character, false, false)
	humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	recoverEvent:FireServer()
end

-- Confere a cada quadro se o jogador caído já pode levantar e se quer levantar.
local function onHeartbeat()
	if not ragdolled then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		ragdolled = false
		return
	end
	local clock = os.clock()
	if clock < stunnedUntil then
		return -- ainda atordoado
	end
	-- MoveDirection: para onde o jogador está mandando andar (teclado, analógico ou celular).
	local wantsToMove = humanoid.MoveDirection.Magnitude > MOVE_THRESHOLD or humanoid.Jump
	if wantsToMove or clock >= autoRecoverAt then
		getUp(character, humanoid)
	end
end

function PushController.init()
	UserInputService.InputBegan:Connect(onInputBegan)
	player:GetAttributeChangedSignal("InMatch"):Connect(updateBinding)
	updateBinding()
	applyKnockbackEvent.OnClientEvent:Connect(onKnockback)
	RunService.Heartbeat:Connect(onHeartbeat)
	-- Personagem novo (depois de morrer) sempre começa normal.
	player.CharacterAdded:Connect(function()
		ragdolled = false
	end)
end

return PushController
