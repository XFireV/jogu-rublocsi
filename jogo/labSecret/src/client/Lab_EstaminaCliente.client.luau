-- Lab_EstaminaCliente: barra de estamina, V (prender o ar) e minigame (botão direito)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local RS = game:GetService("ReplicatedStorage")
local remotos = RS:WaitForChild("Estamina")
local folego, clique = remotos:WaitForChild("Folego"), remotos:WaitForChild("Clique")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = "HudEstamina", false

local function quadro(pai, pos, tam, cor, transparencia, ancora)
	local f = Instance.new("Frame")
	f.Position, f.Size, f.AnchorPoint = pos, tam, ancora or Vector2.zero
	f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = cor, transparencia, 0
	f.Parent = pai
	return f
end
local function texto(pai, pos, tam, letra, cor)
	local t = Instance.new("TextLabel")
	t.Position, t.Size, t.BackgroundTransparency = pos, tam, 1
	t.Font, t.TextSize, t.TextColor3, t.Text = Enum.Font.GothamBold, letra, cor, ""
	t.Parent = pai
	return t
end

-- vinheta de quem prende o ar
local vinheta = Instance.new("ScreenGui")
vinheta.Name, vinheta.ResetOnSpawn, vinheta.IgnoreGuiInset, vinheta.DisplayOrder, vinheta.Enabled = "Vinheta", false, true, -2, false
for _, b in {
	{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.28), 90 }, { UDim2.fromScale(0, 0.72), UDim2.fromScale(1, 0.28), 270 },
	{ UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1), 0 }, { UDim2.fromScale(0.78, 0), UDim2.fromScale(0.22, 1), 180 } } do
	local f = quadro(vinheta, b[1], b[2], Color3.new(0, 0, 0), 0)
	local g = Instance.new("UIGradient")
	g.Rotation, g.Transparency, g.Parent = b[3], NumberSequence.new(0.05, 1), f
end

local base = UDim2.new(1, -16, 1, UIS.TouchEnabled and -234 or -80) -- acima da barra de barulho
local fundo = quadro(gui, base, UDim2.fromOffset(228, 10), Color3.fromRGB(30, 36, 52), 0.3, Vector2.new(1, 1))
local cheio = quadro(fundo, UDim2.new(), UDim2.fromScale(1, 1), Color3.fromRGB(120, 200, 255), 0)
local rotulo = texto(fundo, UDim2.fromOffset(0, -18), UDim2.new(1, 0, 0, 16), 12, Color3.fromRGB(190, 215, 255))
local ar = quadro(gui, base - UDim2.fromOffset(0, 32), UDim2.fromOffset(228, 6), Color3.fromRGB(30, 36, 52), 0.3, Vector2.new(1, 1))
local arCheio = quadro(ar, UDim2.new(), UDim2.fromScale(1, 1), Color3.fromRGB(235, 235, 245), 0)

-- cabo de guerra
local luta = quadro(gui, UDim2.fromScale(0.5, 0.7), UDim2.fromOffset(360, 22), Color3.fromRGB(150, 30, 30), 0.1, Vector2.new(0.5, 0.5))
luta.Visible = false
local minha = quadro(luta, UDim2.new(), UDim2.fromScale(0.5, 1), Color3.fromRGB(70, 210, 120), 0)
local chamada = texto(luta, UDim2.fromOffset(0, -30), UDim2.new(1, 0, 0, 24), 18, Color3.fromRGB(255, 255, 255))
chamada.TextStrokeTransparency = 0.3
chamada.Text = "RESISTA! CLIQUE COM O BOTÃO DIREITO"

local pg = player:WaitForChild("PlayerGui")
gui.Parent, vinheta.Parent = pg, pg

UIS.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.V and not UIS:GetFocusedTextBox() then folego:FireServer(true) end
end)
UIS.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.V then folego:FireServer(false) end
end)

local ativo = false
local function resistir(_, estado)
	if estado == Enum.UserInputState.Begin then clique:FireServer() end
	return Enum.ContextActionResult.Pass
end

RunService.RenderStepped:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local vivo = hum ~= nil and hum.Health > 0
	local est, f = player:GetAttribute("Estamina") or 100, player:GetAttribute("Folego") or 100
	local escuro = player:GetAttribute("Escuro") == true
	local exausto = (player:GetAttribute("ExaustoAte") or 0) > workspace:GetServerTimeNow()
	gui.Enabled = vivo and player:GetAttribute("EmFocoPC") ~= true
	cheio.Size = UDim2.fromScale(est / 100, 1)
	cheio.BackgroundColor3 = (exausto or est < 20) and Color3.fromRGB(240, 70, 60) or escuro and Color3.fromRGB(110, 110, 190) or Color3.fromRGB(120, 200, 255)
	rotulo.Text = exausto and "EXAUSTO" or escuro and "ESTAMINA  •  ESCURO" or "ESTAMINA"
	local preso = vivo and char:GetAttribute("PrendendoAr") == true
	ar.Visible = preso or f < 100
	arCheio.Size = UDim2.fromScale(f / 100, 1)
	vinheta.Enabled = preso

	local lutando = vivo and player:GetAttribute("Minigame") == true
	luta.Visible = lutando
	if lutando then
		minha.Size = UDim2.fromScale(math.clamp(player:GetAttribute("Luta") or 0, 0, 1), 1)
		chamada.TextSize = 17 + math.floor(math.abs(math.sin(os.clock() * 8)) * 3)
	end
	if lutando ~= ativo then
		ativo = lutando
		if lutando then
			CAS:BindAction("Resistir", resistir, true, Enum.UserInputType.MouseButton2)
			CAS:SetTitle("Resistir", "Resistir")
		else
			CAS:UnbindAction("Resistir")
		end
	end
end)
