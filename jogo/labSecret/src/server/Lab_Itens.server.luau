--!nonstrict
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local barulho = ServerScriptService:WaitForChild("BarulhoAcao") -- avisa o sistema de barulho

-- AJUSTES DOS ITENS (números no Lab_ConfigIA)
local cfg = require(ReplicatedStorage:WaitForChild("Lab_ConfigIA"))
local Conteudo = require(ReplicatedStorage:WaitForChild("Lab_PCConteudo"))
local Templates = require(ServerScriptService:WaitForChild("Lab_ItemTemplates"))
local MULTIPLICADOR_QTD = 2 -- dobra a quantidade vinda do Lab_ConfigIA
local ESCALA = 0.52 -- tamanho dos itens (1.0 = tamanho antigo; 0.52 = cabe em gavetas e prateleiras)
local kitMoveis, eletronicos = Templates.obterEletronicos()

if not kitMoveis then
	warn("[Itens] ServerStorage.KitMoveis não encontrado fora de caminhos backup.")
elseif not eletronicos then
	warn(("[Itens] Filho Eletronicos/Eletrônicos ausente em %s."):format(kitMoveis:GetFullName()))
else
	print(("[Itens] Pasta de eletrônicos encontrada: %s"):format(eletronicos:GetFullName()))
end

local nomesTemplates = { "Pendrive", "Disquete", "Disquete_Verde", "Disquete_Ambar", "Celular" }
local templates: { [string]: Model? } = {}
for _, nome in ipairs(nomesTemplates) do
	local template = Templates.obterModelo(eletronicos, nome)
	templates[nome] = template
	if template then
		print(("[Itens] Template %s encontrado: %s"):format(nome, template:GetFullName()))
	else
		warn(("[Itens] Filho %s não encontrado diretamente em %s."):format(nome, eletronicos and eletronicos:GetFullName() or "ServerStorage.KitMoveis.Eletronicos"))
	end
end

local ITENS: { [string]: any } = {
	Energetico = {
		nome = "Energético",
		quantidade = math.max(cfg.ITENS.ENERGETICO_QTD * MULTIPLICADOR_QTD, 10),
		duracao = cfg.ITENS.ENERGETICO_DURACAO,
		atributo = "BoostAte",
		cor = Color3.fromRGB(0, 220, 255),
	},
	Soro = {
		nome = "Soro Fantasma",
		quantidade = math.max(cfg.ITENS.SORO_QTD * MULTIPLICADOR_QTD, 8),
		duracao = cfg.ITENS.SORO_DURACAO,
		atributo = "CamuflagemAte",
		cor = Color3.fromRGB(50, 255, 120),
	},
	Disquete = {
		nome = "Disquete",
		quantidade = 2,
		template = templates.Disquete,
		tipoItem = "disquete",
		variante = "Padrao",
		cor = Color3.fromRGB(190, 195, 205),
	},
	Disquete_Verde = {
		nome = "Disquete Verde",
		quantidade = 2,
		template = templates.Disquete_Verde,
		tipoItem = "disquete",
		variante = "Verde",
		cor = Color3.fromRGB(90, 205, 125),
	},
	Disquete_Ambar = {
		nome = "Disquete Âmbar",
		quantidade = 2,
		template = templates.Disquete_Ambar,
		tipoItem = "disquete",
		variante = "Ambar",
		cor = Color3.fromRGB(230, 170, 75),
	},
}
if templates.Pendrive then
	ITENS.Pendrive = {
		nome = "Pendrive",
		quantidade = 4,
		duracao = 0,
		atributo = "",
		cor = Color3.fromRGB(80, 190, 220),
		template = templates.Pendrive,
		tipoItem = "pendrive",
	}
else
	warn("[Itens] Spawn de pendrives desativado: faltou o filho Pendrive no caminho informado acima.")
end
for _, tipo in ipairs({ "Disquete", "Disquete_Verde", "Disquete_Ambar" }) do
	if not ITENS[tipo].template then
		warn(("[Itens] Spawn de %s desativado: faltou o filho %s."):format(tipo, tipo))
		ITENS[tipo] = nil
	end
end
local REAPARECE_EM = cfg.ITENS.REAPARECE

local lab = workspace:WaitForChild("LaboratorioSecreto")
local pasta = lab:WaitForChild("Consumiveis")
local rng = Random.new()

local slotsOcupados: { [BasePart]: boolean } = {}
local spawnados: { [string]: number } = {}

local function meiaAlturaMundo(part: BasePart): number
	local cf, s = part.CFrame, part.Size
	return (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) * 0.5
end

-- encontra a gaveta/porta interativa dona do slot (ou o móvel/tampo estático)
local function encontrarSuporte(slot: BasePart, posBase: Vector3): (Instance, Model?)
	local movelPai: Model? = nil
	local p: Instance? = slot.Parent

	while p and p ~= lab do
		if p:IsA("Model") then
			if p:GetAttribute("TipoAbertura") ~= nil then
				return p, p
			end
			if not movelPai then
				movelPai = p
			end
		end
		p = p.Parent
	end

	-- se o slot estiver em SlotsDeItens fora da gaveta, mas dentro do volume de uma gaveta/porta
	if movelPai then
		for _, desc in movelPai:GetDescendants() do
			if desc:IsA("Model") and desc:GetAttribute("TipoAbertura") == "Gaveta" then
				local cf, size = desc:GetBoundingBox()
				local lp = cf:PointToObjectSpace(posBase + Vector3.new(0, 0.25, 0))
				local hs = size * 0.5
				if math.abs(lp.X) <= hs.X + 0.15
					and math.abs(lp.Y) <= hs.Y + 0.35
					and math.abs(lp.Z) <= hs.Z + 0.15
				then
					return desc, desc
				end
			end
		end
		return movelPai, nil
	end

	return pasta, nil
end

-- verifica se o compartimento (gaveta/porta) está fechado
local function compartimentoFechado(movelInterativo: Model?): boolean
	local p: Instance? = movelInterativo
	while p and p ~= lab do
		if p:IsA("Model") and p:GetAttribute("TipoAbertura") ~= nil then
			if p:GetAttribute("Aberta") ~= true then
				return true
			end
		end
		p = p.Parent
	end
	return false
end

-- coleta apenas as peças marcadoras livres dentro de pastas "SlotsDeItens"
local function sortearSlot(): (BasePart?, Vector3?)
	local livres = {}
	for _, inst in lab:GetDescendants() do
		if inst:IsA("Folder") and inst.Name == "SlotsDeItens" then
			for _, slot in inst:GetChildren() do
				if slot:IsA("BasePart") and not slotsOcupados[slot] then
					table.insert(livres, slot)
				end
			end
		end
	end

	if #livres == 0 then
		warn("[Itens] Nenhum slot livre encontrado em pastas 'SlotsDeItens' dentro de LaboratorioSecreto!")
		return nil, nil
	end

	local slot = livres[rng:NextInteger(1, #livres)]
	local margem = 0.55 * ESCALA
	local folgaX = math.max(0, slot.Size.X * 0.5 - margem)
	local folgaZ = math.max(0, slot.Size.Z * 0.5 - margem)
	local lx = if folgaX > 0 then rng:NextNumber(-folgaX, folgaX) else 0
	local lz = if folgaZ > 0 then rng:NextNumber(-folgaZ, folgaZ) else 0

	local p = (slot.CFrame * CFrame.new(lx, 0, lz)).Position
	local baseY = slot.Position.Y - meiaAlturaMundo(slot)
	return slot, Vector3.new(p.X, baseY, p.Z)
end

local function cilindro(modelo, altura, diametro, posicao, cor, material, transparencia)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(altura * ESCALA, diametro * ESCALA, diametro * ESCALA)
	p.CFrame = CFrame.new(posicao) * CFrame.Angles(0, 0, math.rad(90))
	p.Color, p.Material, p.Transparency = cor, material, transparencia or 0
	p.Anchored, p.CanCollide, p.CanQuery = true, false, false
	p.Parent = modelo
	return p
end

local function bola(modelo, diametro, posicao, cor, material, transparencia)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(diametro * ESCALA, diametro * ESCALA, diametro * ESCALA)
	p.CFrame = CFrame.new(posicao)
	p.Color, p.Material, p.Transparency = cor, material, transparencia or 0
	p.Anchored, p.CanCollide, p.CanQuery = true, false, false
	p.Parent = modelo
	return p
end

local function darItem(player, tipo, unidadeId: string?, arquivosJSON: string?)
	local backpack = player:FindFirstChildOfClass("Backpack") or player:WaitForChild("Backpack", 2)
	if not backpack then return false end
	local info = ITENS[tipo]
	local tool = Instance.new("Tool")
	tool.Name = info.nome
	tool.CanBeDropped = false
	if info.template then
		if not Templates.montarVisualTool(tool, info.template) then
			tool:Destroy()
			return false
		end
		local id = unidadeId or HttpService:GenerateGUID(false)
		tool:SetAttribute("ItemId", info.tipoItem)
		if tipo == "Pendrive" then
			local json = arquivosJSON or HttpService:JSONEncode(Conteudo.criarArquivosPendrive(id))
			tool:SetAttribute("PendriveId", id)
			tool:SetAttribute("ArquivosPendriveJSON", json)
			tool.ToolTip = "Conecte a um computador para transferir arquivos"
		elseif info.tipoItem == "disquete" then
			tool:SetAttribute("TipoItem", "disquete")
			tool:SetAttribute("DisqueteId", id)
			tool:SetAttribute("NomeItem", info.nome)
			tool:SetAttribute("Variante", info.variante)
			tool:SetAttribute("AppId", "")
			tool.ToolTip = "Disquete"
		end
		tool.Parent = backpack
		return true
	end
	tool.RequiresHandle = false
	tool.ToolTip = "Clique para usar"
	tool.Activated:Connect(function()
		local char = tool.Parent
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 or tool:GetAttribute("Usado") then return end
		tool:SetAttribute("Usado", true)
		barulho:Fire(player, cfg.BARULHO.USAR, "usar_item")
		char:SetAttribute(info.atributo, workspace:GetServerTimeNow() + info.duracao)
		tool:Destroy()
	end)
	tool.Parent = backpack
	return true
end

local function criar(tipo)
	local slot, pos = sortearSlot()
	if not slot or not pos then
		task.delay(5, criar, tipo)
		return
	end
	slotsOcupados[slot] = true

	local suporte, movelInterativo = encontrarSuporte(slot, pos)
	local info = ITENS[tipo]
	local modelo: Model
	local corpo
	local unidadeId: string? = nil
	local arquivosJSON: string? = nil

	if info.template then
		modelo = info.template:Clone()
		modelo.Name = tipo
		for _, part in ipairs(modelo:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = true
				corpo = corpo or part
			end
			if part:IsA("ProximityPrompt") then part:Destroy() end
		end
		if not corpo then
			modelo:Destroy()
			slotsOcupados[slot] = nil
			return
		end
		modelo:PivotTo(CFrame.new(pos + Vector3.new(0, 0.25, 0)))
		if tipo == "Pendrive" then
			local pendriveId = HttpService:GenerateGUID(false)
			unidadeId = pendriveId
			arquivosJSON = HttpService:JSONEncode(Conteudo.criarArquivosPendrive(pendriveId))
			modelo:SetAttribute("ItemId", "pendrive")
			modelo:SetAttribute("PendriveId", unidadeId)
			modelo:SetAttribute("ArquivosPendriveJSON", arquivosJSON)
		elseif info.tipoItem == "disquete" then
			unidadeId = HttpService:GenerateGUID(false)
			modelo:SetAttribute("ItemId", "disquete")
			modelo:SetAttribute("TipoItem", "disquete")
			modelo:SetAttribute("DisqueteId", unidadeId)
			modelo:SetAttribute("NomeItem", info.nome)
			modelo:SetAttribute("Variante", info.variante)
			modelo:SetAttribute("AppId", "")
		end
	elseif tipo == "Energetico" then
		modelo = Instance.new("Model")
		modelo.Name = tipo
		-- lata de energético reduzida: corpo metálico, faixas neon, tampa com argola e brilho na base
		corpo = cilindro(modelo, 1.7, 0.9, pos + Vector3.new(0, 0.85 * ESCALA, 0), Color3.fromRGB(25, 45, 95), Enum.Material.Metal)
		cilindro(modelo, 0.55, 0.93, pos + Vector3.new(0, 0.95 * ESCALA, 0), info.cor, Enum.Material.Neon)
		cilindro(modelo, 0.1, 0.93, pos + Vector3.new(0, 1.38 * ESCALA, 0), info.cor, Enum.Material.Neon)
		cilindro(modelo, 0.12, 0.88, pos + Vector3.new(0, 1.72 * ESCALA, 0), Color3.fromRGB(185, 185, 195), Enum.Material.Metal)
		cilindro(modelo, 0.05, 0.28, pos + Vector3.new(0, 1.8 * ESCALA, 0), Color3.fromRGB(210, 210, 220), Enum.Material.Metal)
		cilindro(modelo, 0.08, 0.94, pos + Vector3.new(0, 0.06 * ESCALA, 0), info.cor, Enum.Material.Neon)
	else
		modelo = Instance.new("Model")
		modelo.Name = tipo
		-- frasco de soro reduzido: vidro translúcido, líquido neon com bolhas, gargalo e tampa
		corpo = cilindro(modelo, 1.5, 0.75, pos + Vector3.new(0, 0.75 * ESCALA, 0), Color3.fromRGB(220, 240, 255), Enum.Material.Glass, 0.55)
		cilindro(modelo, 1.05, 0.55, pos + Vector3.new(0, 0.58 * ESCALA, 0), info.cor, Enum.Material.Neon, 0.08)
		bola(modelo, 0.16, pos + Vector3.new(0, 0.34 * ESCALA, 0), info.cor, Enum.Material.Neon, 0.3)
		bola(modelo, 0.11, pos + Vector3.new(0, 0.88 * ESCALA, 0), info.cor, Enum.Material.Neon, 0.3)
		cilindro(modelo, 0.26, 0.38, pos + Vector3.new(0, 1.62 * ESCALA, 0), Color3.fromRGB(220, 240, 255), Enum.Material.Glass, 0.4)
		cilindro(modelo, 0.32, 0.52, pos + Vector3.new(0, 1.9 * ESCALA, 0), Color3.fromRGB(235, 240, 250), Enum.Material.SmoothPlastic)
		cilindro(modelo, 0.08, 0.79, pos + Vector3.new(0, 0.06 * ESCALA, 0), info.cor, Enum.Material.Neon)
	end

	local luz = Instance.new("PointLight")
	luz.Color, luz.Range, luz.Brightness = info.cor, 6, 1.4
	luz.Parent = corpo

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText, prompt.ActionText = info.nome, "Pegar"
	prompt.MaxActivationDistance = 5.5
	prompt.RequiresLineOfSight = true
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.Enabled = not compartimentoFechado(movelInterativo)
	prompt.Parent = corpo

	-- acompanha a abertura/fechamento da gaveta ou porta dona do slot
	local conexoes: { RBXScriptConnection } = {}
	local pAnc: Instance? = movelInterativo
	while pAnc and pAnc ~= lab do
		if pAnc:IsA("Model") and pAnc:GetAttribute("TipoAbertura") ~= nil then
			table.insert(conexoes, pAnc:GetAttributeChangedSignal("Aberta"):Connect(function()
				if prompt.Parent then
					prompt.Enabled = not compartimentoFechado(movelInterativo)
				end
			end))
		end
		pAnc = pAnc.Parent
	end

	modelo.PrimaryPart = corpo
	-- prende diretamente à gaveta/porta (se mover) ou ao armário/tampo
	modelo.Parent = suporte
	spawnados[tipo] = (spawnados[tipo] or 0) + 1

	local pego = false
	prompt.Triggered:Connect(function(player)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if pego or not hum or hum.Health <= 0 then return end
		if compartimentoFechado(movelInterativo) then return end
		pego = true
		if not darItem(player, tipo, unidadeId, arquivosJSON) then
			pego = false
			return
		end
		for _, c in conexoes do
			c:Disconnect()
		end
		slotsOcupados[slot] = nil
		barulho:Fire(player, cfg.BARULHO.PEGAR, "pegar_item")
		modelo:Destroy()
		task.delay(REAPARECE_EM, criar, tipo)
	end)
end

for tipo, info in pairs(ITENS) do
	spawnados[tipo] = 0
	for _ = 1, info.quantidade do
		criar(tipo)
	end
end
task.delay(0.5, function()
	print(("[Itens] Spawn inicial: %d Pendrives e %d Disquetes (somando as variantes)."):format(
		spawnados.Pendrive or 0,
		(spawnados.Disquete or 0) + (spawnados.Disquete_Verde or 0) + (spawnados.Disquete_Ambar or 0)
	))
end)