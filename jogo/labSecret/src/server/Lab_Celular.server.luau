--!nonstrict
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Templates = require(ServerScriptService:WaitForChild("Lab_ItemTemplates"))
local _, eletronicos = Templates.obterEletronicos()
local celularTemplate = Templates.obterModelo(eletronicos, "Celular")

local remotes = ReplicatedStorage:FindFirstChild("CelularRemotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "CelularRemotes"
	remotes.Parent = ReplicatedStorage
end

local function garantirRemoteFunction(nome: string): RemoteFunction
	local existente = remotes:FindFirstChild(nome)
	if existente and existente:IsA("RemoteFunction") then
		return existente
	end
	local remote = Instance.new("RemoteFunction")
	remote.Name = nome
	remote.Parent = remotes
	return remote
end

local rfEstado = garantirRemoteFunction("EstadoCelular")
local rfAcao = garantirRemoteFunction("AcaoDisqueteCelular")

type DadosDisquete = {
	tool: Tool,
	id: string,
	nome: string,
	variante: string,
	appId: string,
}

local slotsPorJogador: { [Player]: { [number]: DadosDisquete? } } = {}

local function ferramentaCelular(player: Player, equipado: boolean?): Tool?
	local function procurar(container: Instance?): Tool?
		if container then
			for _, item in ipairs(container:GetChildren()) do
				if item:IsA("Tool") and (item.Name == "Celular" or item:GetAttribute("ItemId") == "celular") then
					return item
				end
			end
		end
		return nil
	end
	return procurar(player.Character) or (if equipado then nil else procurar(player:FindFirstChildOfClass("Backpack")))
end

local function manterEstado(player: Player): { [number]: DadosDisquete? }
	local estado = slotsPorJogador[player]
	if not estado then
		estado = {}
		slotsPorJogador[player] = estado
	end
	for numero = 1, 2 do
		local item = estado[numero]
		if item then
			player:SetAttribute(("CelularSlot%dJSON"):format(numero), HttpService:JSONEncode({
				DisqueteId = item.id,
				NomeItem = item.nome,
				Variante = item.variante,
				AppId = item.appId,
			}))
		else
			player:SetAttribute(("CelularSlot%dJSON"):format(numero), "")
		end
	end
	return estado
end

local function dadosEstado(player: Player): { any }
	local estado = manterEstado(player)
	local slots = {}
	local disponiveis = {}
	for numero = 1, 2 do
		local item = estado[numero]
		if item then
			table.insert(slots, {
				slot = numero,
				DisqueteId = item.id,
				NomeItem = item.nome,
				Variante = item.variante,
				AppId = item.appId,
			})
		end
	end

	local function listar(container: Instance?)
		if not container then return end
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") and item:GetAttribute("ItemId") == "disquete" then
				local id = item:GetAttribute("DisqueteId")
				if typeof(id) == "string" and id ~= "" then
					table.insert(disponiveis, {
						DisqueteId = id,
						NomeItem = item:GetAttribute("NomeItem") or item.Name,
						Variante = item:GetAttribute("Variante") or "",
						AppId = item:GetAttribute("AppId") or "",
					})
				end
			end
		end
	end
	listar(player.Character)
	listar(player:FindFirstChildOfClass("Backpack"))
	return { slots = slots, disponiveis = disponiveis }
end

local function celularEquipado(player: Player): boolean
	return ferramentaCelular(player, true) ~= nil
end

rfEstado.OnServerInvoke = function(player: Player)
	if not celularEquipado(player) then
		return nil
	end
	return dadosEstado(player)
end

local function localizarDisquete(player: Player, idEscolhido: string?): Tool?
	local containers: { Instance? } = { player.Character, player:FindFirstChildOfClass("Backpack") }
	for _, container in ipairs(containers) do
		if container then
			for _, item in ipairs(container:GetChildren()) do
				if item:IsA("Tool") and item:GetAttribute("ItemId") == "disquete" then
					local id = item:GetAttribute("DisqueteId")
					if typeof(id) == "string" and (not idEscolhido or id == idEscolhido) then
						return item
					end
				end
			end
		end
	end
	return nil
end

rfAcao.OnServerInvoke = function(player: Player, operacao: unknown, numero: unknown, idEscolhido: unknown)
	if not celularEquipado(player) then
		return false, "Equipe o Celular para gerenciar disquetes.", nil
	end
	if typeof(numero) ~= "number" or numero % 1 ~= 0 or numero < 1 or numero > 2 then
		return false, "Slot inválido.", dadosEstado(player)
	end
	local estado = manterEstado(player)
	local slot = numero :: number
	if operacao == "inserir" then
		if estado[slot] then
			return false, "Esse slot já está ocupado.", dadosEstado(player)
		end
		if estado[1] and estado[2] then
			return false, "Limite de 2 disquetes atingido.", dadosEstado(player)
		end
		local id = if typeof(idEscolhido) == "string" and idEscolhido ~= "" then idEscolhido else nil
		local tool = localizarDisquete(player, id)
		if not tool then
			return false, "Nenhum disquete disponível no inventário.", dadosEstado(player)
		end
		local disqueteId = tool:GetAttribute("DisqueteId")
		local nome = tool:GetAttribute("NomeItem")
		local variante = tool:GetAttribute("Variante")
		local appId = tool:GetAttribute("AppId")
		if typeof(disqueteId) ~= "string" or typeof(nome) ~= "string" or typeof(variante) ~= "string" or typeof(appId) ~= "string" then
			return false, "Os dados desse disquete são inválidos.", dadosEstado(player)
		end
		tool.Parent = ServerStorage
		estado[slot] = {
			tool = tool,
			id = disqueteId,
			nome = nome,
			variante = variante,
			appId = appId,
		}
		manterEstado(player)
		return true, "Disquete inserido.", dadosEstado(player)
	elseif operacao == "ejetar" then
		local item = estado[slot]
		if not item then
			return false, "Esse slot está vazio.", dadosEstado(player)
		end
		if item.tool.Parent ~= ServerStorage then
			return false, "O disquete armazenado não está disponível.", dadosEstado(player)
		end
		local backpack = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 3)
		if not backpack then
			return false, "Backpack indisponível; tente ejetar novamente.", dadosEstado(player)
		end
		if estado[slot] ~= item or item.tool.Parent ~= ServerStorage then
			return false, "O slot mudou durante a ejeção; tente novamente.", dadosEstado(player)
		end
		item.tool.Parent = backpack
		estado[slot] = nil
		manterEstado(player)
		return true, "Disquete ejetado.", dadosEstado(player)
	end
	return false, "Ação inválida.", dadosEstado(player)
end

local function criarCelular(player: Player)
	if ferramentaCelular(player, false) then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 5)
	if not backpack or ferramentaCelular(player, false) then
		return
	end

	local tool = Instance.new("Tool")
	tool.Name = "Celular"
	tool.ToolTip = "Abrir o celular"
	tool.CanBeDropped = false
	tool:SetAttribute("ItemId", "celular")
	if celularTemplate and Templates.montarVisualTool(tool, celularTemplate) then
		tool.Parent = backpack
		return
	end

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.35, 0.65, 0.08)
	handle.Color = Color3.fromRGB(28, 32, 40)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	tool.RequiresHandle = true
	tool.Parent = backpack
	warn("[Celular] Template Celular ausente ou sem BasePart; Tool simples de fallback entregue.")
end

if not celularTemplate then
	warn(("[Celular] Filho Celular não encontrado em %s; será usado o fallback."):format(
		eletronicos and eletronicos:GetFullName() or "ServerStorage.KitMoveis.Eletronicos"
	))
end

local function conectarJogador(player: Player)
	player.CharacterAdded:Connect(function()
		task.defer(criarCelular, player)
	end)
	if player.Character then
		task.defer(criarCelular, player)
	end
end

Players.PlayerAdded:Connect(conectarJogador)
for _, player in ipairs(Players:GetPlayers()) do
	conectarJogador(player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	local estado = slotsPorJogador[player]
	if estado then
		for _, item in pairs(estado) do
			if item and item.tool.Parent then
				item.tool:Destroy()
			end
		end
		slotsPorJogador[player] = nil
	end
end)
