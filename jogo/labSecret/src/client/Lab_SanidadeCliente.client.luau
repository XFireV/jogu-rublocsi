-- Lab_SanidadeCliente: HUD da sanidade, detecção de visão pela câmera e efeitos sutis
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")

local cfg = require(RS:WaitForChild("Lab_ConfigIA"))
local VISAO_DIST = (cfg.SANIDADE and cfg.SANIDADE.VISAO_DIST) or 65
local player = Players.LocalPlayer
local vendoRemoto = RS:WaitForChild("Sanidade"):WaitForChild("Vendo")

-- HUD acima da estamina / barra de barulho (mesma largura 228 do Lab_Movimento)
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "HudSanidade", false, 1

local quadro = Instance.new("Frame")
quadro.Name = "BarraSanidade"
quadro.AnchorPoint = Vector2.new(1, 1)
quadro.Position = UDim2.new(1, -16, 1, UserInputService.TouchEnabled and -282 or -128)
quadro.Size = UDim2.fromOffset(228, 30)
quadro.BackgroundColor3, quadro.BackgroundTransparency = Color3.fromRGB(6, 8, 18), 0.3
Instance.new("UICorner", quadro)
quadro.Parent = gui

local titulo = Instance.new("TextLabel")
titulo.Size, titulo.Position = UDim2.new(1, -12, 0, 14), UDim2.fromOffset(6, 2)
titulo.BackgroundTransparency, titulo.Font, titulo.TextSize = 1, Enum.Font.GothamBold, 11
titulo.TextColor3, titulo.TextXAlignment = Color3.fromRGB(195, 190, 255), Enum.TextXAlignment.Left
titulo.Text = "SANIDADE"
titulo.Parent = quadro

local fundo = Instance.new("Frame")
fundo.Position, fundo.Size = UDim2.fromOffset(8, 18), UDim2.new(1, -16, 0, 7)
fundo.BackgroundColor3, fundo.BorderSizePixel = Color3.fromRGB(30, 34, 48), 0
Instance.new("UICorner", fundo)
fundo.Parent = quadro

local barra = Instance.new("Frame")
barra.Size, barra.BorderSizePixel = UDim2.fromScale(1, 1), 0
barra.BackgroundColor3 = Color3.fromRGB(130, 115, 255)
Instance.new("UICorner", barra)
barra.Parent = fundo

gui.Parent = player:WaitForChild("PlayerGui")
gui.Enabled = player:GetAttribute("EmFocoPC") ~= true
player:GetAttributeChangedSignal("EmFocoPC"):Connect(function()
	gui.Enabled = player:GetAttribute("EmFocoPC") ~= true
end)

-- efeito visual local (dessaturação progressiva quando a sanidade cai)
local corTela = Lighting:FindFirstChild("EfeitoSanidade")
if not corTela then
	corTela = Instance.new("ColorCorrectionEffect")
	corTela.Name = "EfeitoSanidade"
	corTela.Parent = Lighting
end

local filtro = RaycastParams.new()
filtro.FilterType = Enum.RaycastFilterType.Include
filtro.RespectCanCollide = true

local ultimoEnvio, ultimoEstado = 0, false
local exibido = 100

local function checarVisao()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local lab = workspace:FindFirstChild("LaboratorioSecreto")
	local monstro = lab and lab:FindFirstChild("Monstro")
	local rootM = monstro and monstro:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	if not hum or hum.Health <= 0 or not rootM or not cam then return false end

	local lista = {}
	for _, nome in { "Estrutura", "Decoracao", "Portas" } do
		local obj = lab:FindFirstChild(nome)
		if obj then table.insert(lista, obj) end
	end
	filtro.FilterDescendantsInstances = lista

	for _, parte in { monstro:FindFirstChild("Head"), rootM } do
		if not parte then continue end
		local d = parte.Position - cam.CFrame.Position
		if d.Magnitude > VISAO_DIST or d.Magnitude < 0.05 then continue end
		local vp, naTela = cam:WorldToViewportPoint(parte.Position)
		if naTela and vp.Z > 0 and cam.CFrame.LookVector:Dot(d.Unit) > 0.35 then
			if not workspace:Raycast(cam.CFrame.Position, d, filtro) then
				return true
			end
		end
	end
	return false
end

task.spawn(function()
	while true do
		task.wait(0.15)
		local vendo = checarVisao()
		local agora = os.clock()
		if vendo ~= ultimoEstado or (vendo and agora - ultimoEnvio > 0.8) then
			ultimoEstado, ultimoEnvio = vendo, agora
			vendoRemoto:FireServer(vendo)
		end
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local alvo = player:GetAttribute("Sanidade") or 100
	local descendo = player:GetAttribute("SanidadeDescendo") == true
	exibido += (alvo - exibido) * math.min(dt * 8, 1)
	local frac = math.clamp(exibido / 100, 0, 1)
	barra.Size = UDim2.fromScale(frac, 1)

	if frac > 0.5 then
		barra.BackgroundColor3 = Color3.fromRGB(130, 115, 255)
		titulo.TextColor3 = Color3.fromRGB(195, 190, 255)
	elseif frac > 0.25 then
		barra.BackgroundColor3 = Color3.fromRGB(235, 175, 70)
		titulo.TextColor3 = Color3.fromRGB(255, 210, 120)
	else
		local pulso = 0.5 + 0.5 * math.sin(os.clock() * 10)
		barra.BackgroundColor3 = Color3.fromRGB(240, 55, 55):Lerp(Color3.fromRGB(150, 20, 35), pulso)
		titulo.TextColor3 = Color3.fromRGB(255, 95, 95)
	end
	titulo.Text = descendo and ("SANIDADE %d%%  ▼"):format(math.floor(alvo)) or ("SANIDADE %d%%"):format(math.floor(alvo))

	local medo = math.clamp((50 - exibido) / 50, 0, 1)
	corTela.Saturation = -0.55 * medo
	corTela.Contrast = 0.12 * medo
end)

-- tremor leve em sanidade crítica (empilha depois do Inclinar e do Tremor de porta)
RunService:BindToRenderStep("SanidadeTremor", Enum.RenderPriority.Camera.Value + 3, function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or char:GetAttribute("Espiando") then return end
	local s = player:GetAttribute("Sanidade") or 100
	if s > 25 then return end
	local forca = ((25 - s) / 25) * 0.012
	workspace.CurrentCamera.CFrame *= CFrame.Angles(
		(math.random() - 0.5) * forca,
		(math.random() - 0.5) * forca,
		0
	)
end)