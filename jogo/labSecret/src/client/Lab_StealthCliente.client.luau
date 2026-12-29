--!nonstrict
-- Lab_StealthCliente: informa estado agachado e acompanha a câmera ao abaixar sob mesas/balcões
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local cfg = require(RS:WaitForChild("Lab_ConfigIA") :: ModuleScript)
local S = cfg.STEALTH
local estadoEvent = RS:WaitForChild("Stealth"):WaitForChild("Estado") :: RemoteEvent
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "HudStealth"
gui.ResetOnSpawn = false

local selo = Instance.new("TextLabel")
selo.AnchorPoint = Vector2.new(0.5, 1)
selo.Position = UDim2.new(0.5, 0, 0.9, 0)
selo.Size = UDim2.fromOffset(180, 26)
selo.Font = Enum.Font.GothamBold
selo.TextSize = 13
selo.BackgroundColor3 = Color3.fromRGB(6, 12, 16)
selo.BackgroundTransparency = 0.4
selo.TextColor3 = Color3.fromRGB(165, 225, 190)
selo.Text = "Escondido"
selo.Visible = false
Instance.new("UICorner", selo)
selo.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local ultimoAgachado: boolean? = nil
local camDropAtual = 0

local function detectarAgachado(char: Model, hum: Humanoid): boolean
	local attrChar = char:GetAttribute("Agachado")
	if typeof(attrChar) == "boolean" then
		return attrChar
	end
	local attrPlr = player:GetAttribute("Agachado")
	if typeof(attrPlr) == "boolean" then
		return attrPlr
	end
	if hum.CameraOffset.Y < -0.5 then
		return true
	end
	local exausto = char:GetAttribute("Exausto") == true or player:GetAttribute("Exausto") == true
	if not exausto and hum.WalkSpeed > 0 and hum.WalkSpeed <= cfg.JOGADOR.AGACHADO + 1.5 then
		return true
	end
	return false
end

RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local agachado = if char and hum and hum.Health > 0 then detectarAgachado(char, hum) else false

	if agachado ~= ultimoAgachado then
		ultimoAgachado = agachado
		estadoEvent:FireServer(agachado)
	end

	if S.MOSTRAR_HUD and char then
		local escondido = char:GetAttribute("Escondido") == true
		selo.Visible = escondido
		if escondido then
			selo.Text = if char:GetAttribute("StealthSobTeto") == true then "Escondido (saia p/ levantar)" else "Escondido"
		end
	else
		selo.Visible = false
	end
end)

player.CharacterAdded:Connect(function()
	ultimoAgachado = nil
	camDropAtual = 0
end)

RunService:BindToRenderStep("StealthCamera", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera

	if not char or not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 or not cam then
		camDropAtual = 0
		return
	end

	local alvoRaw = char:GetAttribute("StealthRebaixoAlvo")
	local alvo = if typeof(alvoRaw) == "number" then alvoRaw else 0
	local passo = 1 - math.exp(-dt * S.VEL_SUAVIZAR)
	camDropAtual += (alvo - camDropAtual) * passo
	if math.abs(camDropAtual - alvo) <= 0.004 then
		camDropAtual = alvo
	end

	if camDropAtual <= 0.005 or char:GetAttribute("Espiando") == true or cam.CameraType == Enum.CameraType.Scriptable then
		return
	end

	local chaoY = root.Position.Y - (if hum.RigType == Enum.HumanoidRigType.R6 then 3.0 else (hum.HipHeight + root.Size.Y * 0.5))
	local crouchDrop = math.max(0, -hum.CameraOffset.Y)
	local extraDrop = math.max(0, camDropAtual - crouchDrop)
	if extraDrop > 0.005 then
		local pos = cam.CFrame.Position
		local novaY = math.max(chaoY + S.CAM_ALTURA_MIN, pos.Y - extraDrop)
		local ajuste = pos.Y - novaY
		if ajuste > 0 then
			cam.CFrame -= Vector3.new(0, ajuste, 0)
		end
	end
end)