-- Lab_Movimento: correr, agachar e a tela (status, aviso do monstro e barra de barulho)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local RS = game:GetService("ReplicatedStorage")
local audio = RS:WaitForChild("Audio")

-- números no Lab_ConfigIA (studs e studs/s)
local cfg = require(RS:WaitForChild("Lab_ConfigIA"))
local J, G, I = cfg.JOGADOR, cfg.MINIGAME, cfg.INCLINAR
local ANDAR, CORRER, AGACHADO = J.ANDAR, J.CORRER, J.AGACHADO
local ABAIXAR, BONUS_ENERGETICO = J.ABAIXAR, J.BONUS_ENERGETICO

local player = Players.LocalPlayer
local querCorrer, querAgachar = false, false
local agachado = false
local alturaNormal = 0        -- altura do corpo em pe (HipHeight, em studs)

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "HudLaboratorio", false
gui.Enabled = player:GetAttribute("EmFocoPC") ~= true
player:GetAttributeChangedSignal("EmFocoPC"):Connect(function()
	gui.Enabled = player:GetAttribute("EmFocoPC") ~= true
end)

local function rotulo(nome, pai, posicao, tamanho, letra, cor)
	local t = Instance.new("TextLabel")
	t.Name, t.AnchorPoint = nome, Vector2.new(0.5, 0.5)
	t.Position, t.Size = posicao, tamanho
	t.BackgroundColor3, t.BackgroundTransparency = Color3.fromRGB(6, 8, 18), 0.35
	t.TextColor3, t.Font, t.TextSize = cor, Enum.Font.GothamBold, letra
	Instance.new("UICorner", t)
	t.Parent = pai
	return t
end
local status = rotulo("Status", gui, UDim2.new(0.5, 0, 1, -105), UDim2.fromOffset(520, 30), 15, Color3.fromRGB(190, 215, 255))
local aviso = rotulo("Aviso", gui, UDim2.new(0.5, 0, 0, 90), UDim2.fromOffset(520, 30), 20, Color3.fromRGB(255, 80, 80))

-- barra de barulho: 10 blocos no canto inferior direito
local quadro = Instance.new("Frame")
quadro.Name, quadro.AnchorPoint = "BarraBarulho", Vector2.new(1, 1)
quadro.Position = UDim2.new(1, -16, 1, UserInputService.TouchEnabled and -170 or -16) -- no celular fica acima do pulo
quadro.Size = UDim2.fromOffset(228, 58)
quadro.BackgroundColor3, quadro.BackgroundTransparency = Color3.fromRGB(6, 8, 18), 0.3
Instance.new("UICorner", quadro)
quadro.Parent = gui
local titulo = rotulo("Titulo", quadro, UDim2.new(0.5, 0, 0, 14), UDim2.new(1, -12, 0, 18), 13, Color3.fromRGB(190, 215, 255))
titulo.BackgroundTransparency = 1
local blocos = {}
for i = 1, 10 do
	local b = Instance.new("Frame")
	b.Name, b.BorderSizePixel = "Bloco" .. i, 0
	b.Position, b.Size = UDim2.fromOffset(9 + (i - 1) * 21.3, 27), UDim2.fromOffset(18, 23)
	b.Parent = quadro
	blocos[i] = b
end
gui.Parent = player:WaitForChild("PlayerGui")

ContextActionService:BindAction("Correr", function(_, estado)
	querCorrer = estado == Enum.UserInputState.Begin
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3)
ContextActionService:SetTitle("Correr", "Correr")

ContextActionService:BindAction("Agachar", function(_, estado)
	querAgachar = estado == Enum.UserInputState.Begin
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonB)
ContextActionService:SetTitle("Agachar", "Agachar")

-- abaixa ou levanta o personagem e avisa o servidor
local function agachar(hum, sim)
	agachado = sim
	if hum.RigType == Enum.HumanoidRigType.R15 then
		if sim then alturaNormal = hum.HipHeight end
		hum.HipHeight = sim and math.max(alturaNormal - ABAIXAR, 0.2) or alturaNormal
	else
		hum.CameraOffset = sim and Vector3.new(0, -ABAIXAR, 0) or Vector3.zero
	end
	audio.Agachar:FireServer(sim)
end
player.CharacterAdded:Connect(function()
	agachado, querAgachar, querCorrer = false, false, false
end)

RunService.Heartbeat:Connect(function()
	-- barra de barulho
	local barulho = player:GetAttribute("Barulho") or 0
	for i, b in blocos do
		local cor = i <= 3 and Color3.fromRGB(60, 220, 120) or i <= 6 and Color3.fromRGB(240, 200, 60) or Color3.fromRGB(240, 60, 60)
		b.BackgroundColor3 = i <= barulho and cor or Color3.fromRGB(30, 36, 52)
	end
	titulo.Text = "BARULHO  •  " .. (player:GetAttribute("MicLigado") and "MIC LIGADO" or "SEM MICROFONE")

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	status.Visible = hum ~= nil
	if not hum then
		aviso.Visible = false
		return
	end
	if hum.Health <= 0 then
		status.Text = "VOCÊ FOI PEGO!"
		aviso.Visible = false
		return
	end
	if querAgachar ~= agachado then agachar(hum, querAgachar) end

	local agora = workspace:GetServerTimeNow()
	local boost = (char:GetAttribute("BoostAte") or 0) - agora
	local camuflagem = (char:GetAttribute("CamuflagemAte") or 0) - agora
	local exausto = (player:GetAttribute("ExaustoAte") or 0) > agora
	local lutando = player:GetAttribute("Minigame") == true
	local velocidade = agachado and AGACHADO or querCorrer and CORRER or ANDAR
	if lutando then -- resiste no limite, conforme a barra
		velocidade = G.VEL_MIN + (G.VEL_MAX - G.VEL_MIN) * (player:GetAttribute("Luta") or 0)
		if agachado then velocidade = math.min(velocidade, AGACHADO) end
		boost = 0
	elseif exausto then -- sem corrida e mais lento
		velocidade = math.min(velocidade, ANDAR * (player:GetAttribute("ExaustoFator") or 0.4))
		boost = 0
	end
	hum.WalkSpeed = char:GetAttribute("Espiando") and 0 or velocidade + (boost > 0 and BONUS_ENERGETICO or 0)

	local texto = lutando and "RESISTINDO!" or exausto and "EXAUSTO" or agachado and "AGACHADO" or querCorrer and "CORRENDO" or ""
	local bp = player:FindFirstChildOfClass("Backpack")
	if char:FindFirstChildOfClass("Tool") then
		texto ..= "  |  Clique para usar"
	elseif bp and #bp:GetChildren() > 0 then
		texto ..= "  |  1-9: item"
	end
	if boost > 0 then texto ..= ("  |  ENERGÉTICO %ds"):format(math.ceil(boost)) end
	if camuflagem > 0 then texto ..= ("  |  INVISÍVEL %ds"):format(math.ceil(camuflagem)) end
	status.Text = texto
	status.Visible = texto ~= ""

	local lab = workspace:FindFirstChild("LaboratorioSecreto")
	local monstro = lab and lab:FindFirstChild("Monstro")
	local estado = monstro and monstro:GetAttribute("Estado")
	aviso.Visible = estado == "carregando" or estado == "frenesi"
	aviso.Text = estado == "carregando" and "O MONSTRO VAI ENTRAR EM FRENESI!" or "FRENESI!"
end)

-- INCLINAR (Q/E): câmera para o lado, sem atravessar parede
local inclinarRemoto = audio:WaitForChild("Inclinar")
local atual, enviado = 0, 0 -- -1 (esquerda) a 1 (direita)
local lateral = RaycastParams.new()
lateral.FilterType = Enum.RaycastFilterType.Include -- paredes, teto e portas (inclusive folha aberta)

RunService:BindToRenderStep("Inclinar", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root then return end
	local lado = 0
	if hum.Health > 0 and not char:GetAttribute("Espiando") and not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.Q) then lado -= 1 end
		if UserInputService:IsKeyDown(Enum.KeyCode.E) then lado += 1 end
	end
	if lado ~= 0 then
		local lab = workspace:FindFirstChild("LaboratorioSecreto")
		if lab then
			lateral.FilterDescendantsInstances = { lab.Estrutura, lab.Teto, lab.Portas }
			local origem = root.Position + Vector3.new(0, 1.5, 0)
			local hit = workspace:Spherecast(origem, I.FOLGA, root.CFrame.RightVector * lado * I.DESLOCA, lateral)
			if hit then
				lado *= math.clamp(hit.Distance / I.DESLOCA, 0, 1)
			end
		end
	end
	atual += (lado - atual) * math.min(dt / I.TEMPO, 1)
	if math.abs(atual) < 0.005 then atual = 0 end
	hum.CameraOffset = Vector3.new(atual * I.DESLOCA, hum.CameraOffset.Y, 0)
	if atual ~= 0 and not char:GetAttribute("Espiando") then
		workspace.CurrentCamera.CFrame *= CFrame.Angles(0, 0, math.rad(-I.ANGULO_CAMERA * atual))
	end
	if math.abs(lado - enviado) > 0.15 or (lado == 0 and enviado ~= 0) then
		enviado = lado
		inclinarRemoto:FireServer(lado)
	end
end)
player.CharacterAdded:Connect(function() atual, enviado = 0, 0 end)