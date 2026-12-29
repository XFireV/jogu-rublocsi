--!nonstrict
-- Lab_MoveisCliente: Clique Esquerdo abre/fecha gaveta, porta de correr ou porta de móvel (segurar = devagar)
local CS = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")

local cfg = require(RS:WaitForChild("Lab_ConfigIA") :: ModuleScript)
local M = cfg.MOVEL
local acao = RS:WaitForChild("Moveis"):WaitForChild("Acao") :: RemoteEvent
local player = Players.LocalPlayer

local TAG = "MovelInterativo"
local TIPOS_VALIDOS: { [string]: boolean } = {
	Gaveta = true,
	Correr = true,
	Dobradica = true,
}

local gui = Instance.new("ScreenGui")
gui.Name = "HudMoveis"
gui.ResetOnSpawn = false

local rotulo = Instance.new("TextLabel")
rotulo.AnchorPoint = Vector2.new(0.5, 0)
rotulo.Position = UDim2.new(0.5, 0, 0.56, 0)
rotulo.Size = UDim2.fromOffset(370, 26)
rotulo.Font = Enum.Font.GothamBold
rotulo.TextSize = 14
rotulo.BackgroundColor3 = Color3.fromRGB(6, 8, 18)
rotulo.BackgroundTransparency = 0.35
rotulo.TextColor3 = Color3.fromRGB(230, 220, 200)
rotulo.Visible = false
Instance.new("UICorner", rotulo)
rotulo.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local destaque = Instance.new("Highlight")
destaque.Name = "DestaqueMovel"
destaque.FillTransparency = 1
destaque.OutlineColor = Color3.fromRGB(235, 220, 190)
destaque.OutlineTransparency = 0.45
destaque.DepthMode = Enum.HighlightDepthMode.Occluded
destaque.Enabled = false
destaque.Parent = gui

local function nomeTipo(tipo: string): string
	if tipo == "Gaveta" then
		return "gaveta"
	elseif tipo == "Correr" then
		return "porta de correr"
	end
	return "porta"
end

local function personagem(): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if char and root and root:IsA("BasePart") and hum and hum.Health > 0 then
		return char, root, hum
	end
	return nil, nil, nil
end

local function deveIgnorar(inst: BasePart): boolean
	if inst.Name == "Eixo" or inst.Name == "ZonaStealth" or inst.Transparency >= 0.99 then
		return true
	end
	local p: Instance? = inst
	while p and p ~= workspace do
		if p.Name == "ZonaStealth" or p.Name == "SlotsDeItens" then
			return true
		end
		p = p.Parent
	end
	return false
end

local function encontrarMovel(inst: BasePart): Model?
	local p: Instance? = inst
	while p and p ~= workspace do
		if p:IsA("Model") then
			local tipo = p:GetAttribute("TipoAbertura")
			if CS:HasTag(p, TAG) or (typeof(tipo) == "string" and TIPOS_VALIDOS[tipo] and p.PrimaryPart ~= nil) then
				return p
			end
		end
		p = p.Parent
	end
	return nil
end

local function procurarMovel(char: Model): Model?
	local cam = workspace.CurrentCamera
	if not cam then
		return nil
	end

	local filtro: { Instance } = { char }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true

	local origem = cam.CFrame.Position
	local direcao = cam.CFrame.LookVector * M.ALCANCE

	for _ = 1, 8 do
		params.FilterDescendantsInstances = filtro
		local hit = workspace:Raycast(origem, direcao, params)
		if not hit then
			return nil
		end
		local inst = hit.Instance
		if inst:IsA("BasePart") and deveIgnorar(inst) then
			table.insert(filtro, inst)
			continue
		end
		if inst:IsA("BasePart") then
			return encontrarMovel(inst)
		end
		return nil
	end
	return nil
end

local mirada: Model? = nil
local aperto: { movel: Model, feito: boolean? }? = nil

local function limparMira()
	mirada = nil
	rotulo.Visible = false
	destaque.Enabled = false
	destaque.Adornee = nil
	if player:GetAttribute("MirandoMovel") then
		player:SetAttribute("MirandoMovel", false)
	end
end

UIS.InputBegan:Connect(function(input: InputObject, processado: boolean)
	if processado or UIS:GetFocusedTextBox() then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end

	local char = personagem()
	if not char or char:GetAttribute("Espiando") then
		return
	end

	local alvo = mirada
	if not alvo or not alvo.Parent or alvo:GetAttribute("Movendo") then
		return
	end
	if alvo:GetAttribute("Trancado") == true then
		acao:FireServer(alvo, "lento")
		return
	end

	local este = { movel = alvo, feito = false }
	aperto = este
	task.delay(M.SEGURAR, function()
		if aperto == este and alvo.Parent then
			este.feito = true
			acao:FireServer(alvo, "lento")
		end
	end)
end)

UIS.InputEnded:Connect(function(input: InputObject)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 or not aperto then
		return
	end
	local atual = aperto
	aperto = nil
	if not atual.feito and atual.movel.Parent and atual.movel:GetAttribute("Trancado") ~= true then
		acao:FireServer(atual.movel, "rapido")
	end
end)

player.CharacterAdded:Connect(function()
	aperto = nil
	limparMira()
end)

RunService.RenderStepped:Connect(function()
	local char = personagem()
	if not char or char:GetAttribute("Espiando") then
		aperto = nil
		limparMira()
		return
	end

	local alvo = procurarMovel(char)
	mirada = alvo
	local tem = alvo ~= nil
	if player:GetAttribute("MirandoMovel") ~= tem then
		player:SetAttribute("MirandoMovel", tem)
	end

	if not alvo then
		rotulo.Visible = false
		destaque.Enabled = false
		destaque.Adornee = nil
		return
	end

	local tipo = alvo:GetAttribute("TipoAbertura")
	local nome = if typeof(tipo) == "string" then nomeTipo(tipo) else "móvel"
	local trancado = alvo:GetAttribute("Trancado") == true
	local aberta = alvo:GetAttribute("Aberta") == true

	rotulo.Visible = true
	if trancado then
		rotulo.Text = "Trancado"
	elseif aberta then
		rotulo.Text = string.format("[Clique Esq.] Fechar %s  (segure: devagar)", nome)
	else
		rotulo.Text = string.format("[Clique Esq.] Abrir %s  (segure: devagar)", nome)
	end

	if M.DESTACAR then
		destaque.Adornee = alvo
		destaque.Enabled = true
	else
		destaque.Enabled = false
	end
end)