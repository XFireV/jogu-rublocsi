-- Lab_PortasCliente: Clique Esq. abre/fecha (segurar = silencioso), R tranca, G fechadura
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Prompts = game:GetService("ProximityPromptService")
local RS = game:GetService("ReplicatedStorage")
local cfg = require(RS:WaitForChild("Lab_ConfigIA"))
local P = cfg.PORTA
local acao = RS:WaitForChild("Portas"):WaitForChild("Acao")
local player = Players.LocalPlayer
local pasta = workspace:WaitForChild("LaboratorioSecreto"):WaitForChild("Portas")

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "HudPortas", false
local lista = Instance.new("Frame")
lista.AnchorPoint, lista.Position, lista.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0.56, 0), UDim2.fromOffset(370, 100)
lista.BackgroundTransparency, lista.Parent = 1, gui
Instance.new("UIListLayout", lista).Padding = UDim.new(0, 4)
local function linha()
	local t = Instance.new("TextLabel")
	t.Size, t.Font, t.TextSize = UDim2.new(1, 0, 0, 26), Enum.Font.GothamBold, 14
	t.BackgroundColor3, t.BackgroundTransparency = Color3.fromRGB(6, 8, 18), 0.35
	t.TextColor3, t.Visible = Color3.fromRGB(230, 220, 200), false
	Instance.new("UICorner", t)
	t.Parent = lista
	return t
end
local l1, l2, l3 = linha(), linha(), linha()

-- máscara em formato de fechadura
local mascara = Instance.new("ScreenGui")
mascara.Name, mascara.ResetOnSpawn, mascara.IgnoreGuiInset, mascara.DisplayOrder, mascara.Enabled = "Fechadura", false, true, -1, false
local quadrado = Instance.new("Frame")
quadrado.AnchorPoint, quadrado.Position, quadrado.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.9, 0.9)
quadrado.SizeConstraint, quadrado.BackgroundTransparency, quadrado.Parent = Enum.SizeConstraint.RelativeYY, 1, mascara
local function preto(pai, pos, tam, ancora)
	local f = Instance.new("Frame")
	f.BorderSizePixel, f.BackgroundColor3, f.BackgroundTransparency = 0, Color3.new(0, 0, 0), 0.03
	f.Position, f.Size, f.AnchorPoint = pos, tam, ancora or Vector2.zero
	f.Parent = pai
end
preto(quadrado, UDim2.fromScale(0, 0), UDim2.new(4, 0, 1, 0), Vector2.new(1, 0))
preto(quadrado, UDim2.fromScale(1, 0), UDim2.new(4, 0, 1, 0))
preto(quadrado, UDim2.fromScale(-4, 0), UDim2.new(9, 0, 1, 0), Vector2.new(0, 1))
preto(quadrado, UDim2.fromScale(-4, 1), UDim2.new(9, 0, 1, 0))
local N = 60
for i = 0, N - 1 do
	local v = (i + 0.5) / N
	local meia = 0
	if math.abs(v - 0.36) < 0.22 then meia = math.sqrt(0.22 ^ 2 - (v - 0.36) ^ 2) end
	if v > 0.45 and v < 0.84 then meia = math.max(meia, 0.09 + (v - 0.45) * 0.25) end
	preto(quadrado, UDim2.fromScale(0, i / N), UDim2.new(0.5 - meia, 0, 1 / N, 1))
	preto(quadrado, UDim2.fromScale(0.5 + meia, i / N), UDim2.new(0.5 - meia, 0, 1 / N, 1))
end
local espiarRemoto = RS:WaitForChild("Portas"):WaitForChild("Espiar")
local espiarCF = CFrame.identity
local tremor = 0
local pg = player:WaitForChild("PlayerGui")
gui.Parent, mascara.Parent = pg, pg

local mirada, porRaio, espiando = nil, false, nil
local promptsVisiveis = {}
local function temPromptVisivel()
	for p in promptsVisiveis do
		if p and p.Parent and p.Enabled then
			return true
		end
		promptsVisiveis[p] = nil
	end
	return false
end
Prompts.PromptShown:Connect(function(p)
	promptsVisiveis[p] = true
	p.PromptHidden:Once(function() promptsVisiveis[p] = nil end)
	p.AncestryChanged:Connect(function(_, parent)
		if not parent then promptsVisiveis[p] = nil end
	end)
end)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace:WaitForChild("LaboratorioSecreto") }

local function personagem()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if root and hum and hum.Health > 0 then return char, root, hum end
	return nil, nil, nil
end

local function procurarPorta(root)
	if player:GetAttribute("MirandoMovel") then return nil, false end
	local cam = workspace.CurrentCamera
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * P.ALCANCE, params)
	if hit and hit.Instance:IsDescendantOf(pasta) then
		return hit.Instance:FindFirstAncestorOfClass("Model"), true
	end
	for _, porta in pasta:GetChildren() do
		local cf = porta:GetAttribute("Fechada")
		if cf then
			local d = cf.Position - root.Position
			if d.Magnitude > 0.01 and d.Magnitude < P.ALCANCE - 2 and cam.CFrame.LookVector:Dot(d.Unit) > 0.5 then
				return porta, false
			end
		end
	end
	return nil, false
end

local function ladoDe(porta, pos)
	local cf, dentro = porta:GetAttribute("Fechada"), porta:GetAttribute("LadoDentro")
	if not cf or not dentro then return 0 end
	return (pos - cf.Position):Dot(dentro)
end

local function sairDaFechadura()
	if not espiando then return end
	espiando = nil
	espiarRemoto:FireServer(nil)
	mascara.Enabled = false
	local cam = workspace.CurrentCamera
	cam.CameraType, cam.FieldOfView = Enum.CameraType.Custom, 70
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if char then char:SetAttribute("Espiando", false) end
	if hum then hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true) end
end

local function espiar(porta, char, root, hum)
	local cf, dentro = porta:GetAttribute("Fechada"), porta:GetAttribute("LadoDentro")
	if not cf or not dentro then return end
	local fora = ladoDe(porta, root.Position) > 0 and -dentro or dentro
	local olho = cf.Position + Vector3.new(0, -0.9, 0) + fora * 0.9
	espiando = porta
	char:SetAttribute("Espiando", true)
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	local cam = workspace.CurrentCamera
	cam.CameraType, cam.FieldOfView = Enum.CameraType.Scriptable, P.ESPIAR_FOV
	espiarCF = CFrame.lookAt(olho, olho + fora)
	cam.CFrame = espiarCF
	mascara.Enabled = true
	espiarRemoto:FireServer(porta)
end

local ANDAR = { [Enum.KeyCode.W] = true, [Enum.KeyCode.A] = true, [Enum.KeyCode.S] = true, [Enum.KeyCode.D] = true,
	[Enum.KeyCode.Up] = true, [Enum.KeyCode.Down] = true, [Enum.KeyCode.Left] = true, [Enum.KeyCode.Right] = true }
local aperto = nil

UIS.InputBegan:Connect(function(input, processado)
	if processado or UIS:GetFocusedTextBox() then return end
	local key = input.KeyCode
	local char, root, hum = personagem()
	if not char then return end
	if espiando then
		if key == Enum.KeyCode.G or ANDAR[key] then sairDaFechadura() end
		return
	end
	local porta = mirada
	if not porta or porta:GetAttribute("Quebrada") then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local este = { porta = porta }
		aperto = este
		task.delay(P.SEGURAR, function()
			if aperto == este and porta.Parent then
				este.feito = true
				acao:FireServer(porta, "lento")
			end
		end)
	elseif key == Enum.KeyCode.R then
		if not porRaio and temPromptVisivel() then return end -- R é do interruptor
		acao:FireServer(porta, "trancar")
	elseif key == Enum.KeyCode.G and not porta:GetAttribute("Aberta") then
		espiar(porta, char, root, hum)
	end
end)

UIS.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 or not aperto then return end
	if not aperto.feito and aperto.porta.Parent then acao:FireServer(aperto.porta, "rapido") end
	aperto = nil
end)

player.CharacterAdded:Connect(function()
	aperto = nil
	sairDaFechadura()
end)

RunService.RenderStepped:Connect(function()
	local char, root = personagem()
	if espiando and (not char or not espiando.Parent or espiando:GetAttribute("Aberta")) then sairDaFechadura() end
	if not char or espiando then
		mirada = nil
		aperto = nil
		l1.Visible, l2.Visible, l3.Visible = espiando ~= nil, false, false
		if espiando then l1.Text = "[G] ou andar: sair da fechadura" end
		Prompts.Enabled = not espiando
		return
	end
	mirada, porRaio = procurarPorta(root)
	Prompts.Enabled = true
	l1.Visible, l2.Visible, l3.Visible = false, false, false
	if not mirada then return end
	local aberta, trancada = mirada:GetAttribute("Aberta"), mirada:GetAttribute("Trancada")
	l1.Visible = true
	if mirada:GetAttribute("Quebrada") then
		l1.Text = "Porta arrombada"
		return
	end
	l1.Text = trancada and "Trancada" or (aberta and "[Clique Esq.] Fechar" or "[Clique Esq.] Abrir") .. "  (segure: silencioso)"
	l2.Visible, l2.Text = not aberta, "[G] Olhar pela fechadura"
	l3.Visible = not aberta and ladoDe(mirada, root.Position) > 0.3
	l3.Text = trancada and "[R] Destrancar" or "[R] Trancar"
end)

-- TREMOR das pancadas e aviso de que o monstro te viu (inclui portas carregadas depois)
local AR = cfg.ARROMBAR
local aviso = Instance.new("TextLabel")
aviso.AnchorPoint, aviso.Position, aviso.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.28), UDim2.fromOffset(300, 34)
aviso.BackgroundTransparency, aviso.Font, aviso.TextSize, aviso.Visible = 1, Enum.Font.GothamBlack, 24, false
aviso.TextColor3, aviso.Text, aviso.Parent = Color3.fromRGB(255, 70, 60), "ELE TE VIU!", gui

local function perto(porta)
	local _, root = personagem()
	local cf = porta:GetAttribute("Fechada")
	if not root or not cf then return 0 end
	local d = (cf.Position - root.Position).Magnitude
	return math.max(0, 1 - d / AR.TREMOR_RAIO)
end

local conectadas = {}
local function conectarPorta(porta)
	if conectadas[porta] or not porta:IsA("Model") then return end
	conectadas[porta] = true
	porta:GetAttributeChangedSignal("Golpe"):Connect(function() tremor = math.max(tremor, AR.TREMOR_FORCA * perto(porta)) end)
	porta:GetAttributeChangedSignal("Viu"):Connect(function()
		if perto(porta) <= 0 then return end
		sairDaFechadura()
		aviso.Visible = true
		task.delay(1.2, function() aviso.Visible = false end)
	end)
end
for _, porta in pasta:GetChildren() do conectarPorta(porta) end
pasta.ChildAdded:Connect(conectarPorta)

RunService:BindToRenderStep("Tremor", Enum.RenderPriority.Camera.Value + 2, function(dt)
	local cam = workspace.CurrentCamera
	local desvio = CFrame.identity
	if tremor > 0.005 then
		desvio = CFrame.new((math.random() - 0.5) * tremor, (math.random() - 0.5) * tremor, 0)
		tremor *= math.exp(-dt * 9)
	end
	if espiando then cam.CFrame = espiarCF * desvio elseif desvio ~= CFrame.identity then cam.CFrame *= desvio end
end)