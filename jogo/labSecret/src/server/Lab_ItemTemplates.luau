local ServerStorage = game:GetService("ServerStorage")

local Lab_ItemTemplates = {}

local function temBackupNoCaminho(inst: Instance): boolean
	local atual: Instance? = inst
	while atual and atual ~= ServerStorage do
		if string.find(string.lower(atual.Name), "backup", 1, true) then
			return true
		end
		atual = atual.Parent
	end
	return false
end

function Lab_ItemTemplates.obterEletronicos(): (Instance?, Instance?)
	local kit = ServerStorage:FindFirstChild("KitMoveis", true)
	if not kit or temBackupNoCaminho(kit) then
		kit = nil
		for _, inst in ipairs(ServerStorage:GetDescendants()) do
			if inst.Name == "KitMoveis" and not temBackupNoCaminho(inst) then
				kit = inst
				break
			end
		end
	end
	if not kit then
		return nil, nil
	end

	local eletronicos = kit:FindFirstChild("Eletronicos")
	if eletronicos and not temBackupNoCaminho(eletronicos) then
		return kit, eletronicos
	end
	for _, child in ipairs(kit:GetChildren()) do
		local nome = string.lower(child.Name)
		if (nome == "eletronicos" or nome == "eletrônicos") and not temBackupNoCaminho(child) then
			return kit, child
		end
	end
	return kit, nil
end

function Lab_ItemTemplates.obterModelo(eletronicos: Instance?, nome: string): Model?
	local modelo = eletronicos and eletronicos:FindFirstChild(nome)
	if modelo and modelo:IsA("Model") and not temBackupNoCaminho(modelo) then
		return modelo
	end
	return nil
end

function Lab_ItemTemplates.montarVisualTool(tool: Tool, template: Instance): boolean
	local visual = template:Clone()
	local partes: { BasePart } = {}
	if visual:IsA("BasePart") then
		table.insert(partes, visual)
	elseif visual:IsA("Model") then
		for _, desc in ipairs(visual:GetDescendants()) do
			if desc:IsA("BasePart") then
				table.insert(partes, desc)
			elseif desc:IsA("ProximityPrompt") or desc:IsA("Script") or desc:IsA("LocalScript") then
				desc:Destroy()
			end
		end
	else
		visual:Destroy()
		return false
	end
	if #partes == 0 then
		visual:Destroy()
		return false
	end

	local handle = partes[1]
	local origem = handle.CFrame
	handle.Name = "Handle"
	if visual ~= handle then
		handle.Parent = tool
		visual.Parent = tool
	else
		handle.Parent = tool
	end
	for _, parte in ipairs(partes) do
		parte.Anchored = false
		parte.CanCollide = false
		parte.CanTouch = false
		parte.CanQuery = false
		parte.Massless = true
		if parte ~= handle then
			parte.CFrame = handle.CFrame * origem:ToObjectSpace(parte.CFrame)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = parte
			weld.Parent = handle
		end
	end
	tool.RequiresHandle = true
	return true
end

return Lab_ItemTemplates
