--!strict
-- Ragdoll: troca as juntas do personagem entre "normal" e "mole".
-- Usado pelo servidor (RagdollService) e pelo cliente do próprio personagem (PushController).
--
-- Como funciona:
--   O corpo do personagem é preso por juntas que as animações usam para mexer braços e pernas.
--   Dependendo da versão do avatar no Roblox, essas juntas são Motor6D ou AnimationConstraint,
--   por isso o código trata as duas. Para o boneco ficar mole, desligamos essas juntas e ligamos,
--   no mesmo lugar, juntas soltas (BallSocketConstraint), que deixam cada parte balançar com a física.
--   O corpo não desmonta: as juntas soltas continuam prendendo as partes umas nas outras.

local Config = require(script.Parent.Config)

local SOCKET_PREFIX = "RagdollSocket_"

local Ragdoll = {}

local function newAttachment(name: string, cframe: CFrame, parent: Instance): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = cframe
	attachment.Parent = parent
	return attachment
end

-- Cria uma junta solta, desligada. Os limites de ângulo evitam que braços e pernas
-- girem de um jeito impossível.
local function createSocket(name: string, attachment0: Attachment, attachment1: Attachment, parent: Instance): BallSocketConstraint
	local socket = Instance.new("BallSocketConstraint")
	socket.Name = name
	socket.Attachment0 = attachment0
	socket.Attachment1 = attachment1
	socket.LimitsEnabled = true
	socket.UpperAngle = Config.Push.RagdollJointAngle
	socket.TwistLimitsEnabled = true
	socket.TwistLowerAngle = -Config.Push.RagdollTwistAngle
	socket.TwistUpperAngle = Config.Push.RagdollTwistAngle
	socket.Enabled = false
	socket.Parent = parent
	return socket
end

local function findSocket(parent: Instance, name: string): BallSocketConstraint?
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("BallSocketConstraint") then
		return existing
	end
	return nil
end

-- Acha a junta solta que substitui uma junta do corpo. Se não existir e canCreate for true, cria.
-- A junta que prende a peça central (HumanoidRootPart) fica de fora: ela continua rígida
-- para a peça central acompanhar o tronco enquanto o corpo voa.
local function getSocket(joint: Instance, root: Instance?, canCreate: boolean): BallSocketConstraint?
	local name = SOCKET_PREFIX .. joint.Name
	if joint:IsA("Motor6D") then
		local part0 = joint.Part0
		local part1 = joint.Part1
		if not part0 or not part1 or part0 == root or part1 == root then
			return nil
		end
		local socket = findSocket(part1, name)
		if socket or not canCreate then
			return socket
		end
		local attachment0 = newAttachment(name .. "_A0", joint.C0, part0)
		local attachment1 = newAttachment(name .. "_A1", joint.C1, part1)
		return createSocket(name, attachment0, attachment1, part1)
	elseif joint:IsA("AnimationConstraint") then
		local attachment0 = joint.Attachment0
		local attachment1 = joint.Attachment1
		if not attachment0 or not attachment1 then
			return nil
		end
		local part1 = attachment1.Parent
		if not part1 or attachment0.Parent == root or part1 == root then
			return nil
		end
		local socket = findSocket(part1, name)
		if socket or not canCreate then
			return socket
		end
		return createSocket(name, attachment0, attachment1, part1)
	end
	return nil
end

-- Liga (ragdolled = true) ou desliga o modo mole nas juntas do personagem.
-- canCreate: o servidor cria as juntas soltas; o cliente só usa as que o servidor criou.
function Ragdoll.setJoints(character: Model, ragdolled: boolean, canCreate: boolean)
	local root = character:FindFirstChild("HumanoidRootPart")
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("Motor6D") then
			local socket = getSocket(descendant, root, canCreate)
			if socket then
				descendant.Enabled = not ragdolled
				socket.Enabled = ragdolled
			end
		elseif descendant:IsA("AnimationConstraint") then
			local socket = getSocket(descendant, root, canCreate)
			if socket then
				descendant.Enabled = not ragdolled
				socket.Enabled = ragdolled
			end
		end
	end
end

return Ragdoll
