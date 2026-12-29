-- Lab_Interruptores: cada caixa liga/desliga as luzes da própria Sala
-- (o Lab_Estamina já ignora luz com Enabled = false, então apagar = Escuro)
local lab = workspace:WaitForChild("LaboratorioSecreto")
local interruptores = lab:WaitForChild("Interruptores")
local iluminacao = lab:WaitForChild("Iluminacao")

local COR_APAGADA = Color3.fromRGB(95, 85, 40)

local function aplicar(botao, prompt)
	local ligado = botao:GetAttribute("Ligado")
	local sala = botao:GetAttribute("Sala")
	for _, lampada in iluminacao:GetChildren() do
		if lampada:GetAttribute("Sala") ~= sala then continue end
		for _, item in lampada:GetDescendants() do
			if item:IsA("Light") or item:IsA("Beam") then
				item.Enabled = ligado
			elseif item:IsA("BasePart") and item:GetAttribute("CorNeonBase") then
				item.Material = ligado and Enum.Material.Neon or Enum.Material.SmoothPlastic
				item.Color = ligado and item:GetAttribute("CorNeonBase") or Color3.fromRGB(45, 47, 52)
			end
		end
		lampada.Material = ligado and lampada:GetAttribute("MaterialAceso") or Enum.Material.SmoothPlastic
	end
	botao.Material = ligado and Enum.Material.Neon or Enum.Material.SmoothPlastic
	botao.Color = ligado and botao:GetAttribute("CorAcesa") or COR_APAGADA
	prompt.ActionText = ligado and "Desligar luz" or "Ligar luz"
end

for _, lampada in iluminacao:GetChildren() do
	lampada:SetAttribute("MaterialAceso", lampada.Material.Name)
end

for _, botao in interruptores:GetChildren() do
	botao:SetAttribute("CorAcesa", botao.Color)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = botao:GetAttribute("Sala")
	prompt.MaxActivationDistance, prompt.HoldDuration, prompt.RequiresLineOfSight = 3.5, 0, true
	prompt.KeyboardKeyCode = Enum.KeyCode.R -- F é das portas e E é inclinar
	prompt.Parent = botao

	local clique = Instance.new("Sound")
	clique.SoundId, clique.Volume, clique.PlaybackSpeed, clique.RollOffMaxDistance = "rbxassetid://9112997947", 0.4, 1.8, 25
	clique.Parent = botao

	local ultimo = 0
	prompt.Triggered:Connect(function(player)
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 or os.clock() - ultimo < 0.3 then return end
		ultimo = os.clock()
		botao:SetAttribute("Ligado", not botao:GetAttribute("Ligado"))
		aplicar(botao, prompt)
		clique:Play()
	end)

	aplicar(botao, prompt)
end
