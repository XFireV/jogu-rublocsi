local pasta = workspace:WaitForChild("LaboratorioSecreto"):WaitForChild("Iluminacao")
local rng = Random.new()

-- lampadas com defeito piscam de vez em quando
for _, lamp in pasta:GetChildren() do
	if lamp:GetAttribute("Pisca") then
		local luz = lamp:FindFirstChildWhichIsA("SurfaceLight", true)
		local cor = lamp.Color
		task.spawn(function()
			while true do
				task.wait(rng:NextNumber(2, 7))
				for _ = 1, rng:NextInteger(2, 5) do
					luz.Enabled, lamp.Color = false, Color3.fromRGB(30, 34, 45)
					task.wait(rng:NextNumber(0.05, 0.18))
					luz.Enabled, lamp.Color = true, cor
					task.wait(rng:NextNumber(0.05, 0.12))
				end
			end
		end)
	end
end

local ligado = true
while true do
	ligado = not ligado
	for _, a in pasta:GetChildren() do
		if a:GetAttribute("Alarme") then
			a.Color = ligado and Color3.fromRGB(220, 30, 30) or Color3.fromRGB(60, 8, 8)
			local luz = a:FindFirstChildOfClass("PointLight")
			if luz then luz.Enabled = ligado end
		end
	end
	task.wait(0.8)
end
