--!nonstrict
-- ProgressaoHUD: roleta horizontal de 1 bloco (global) + contagem de evolução + barra/escolhas do player
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Catalogo = require(ReplicatedStorage:WaitForChild("Lab_SkillsCatalogo"))
local remotes = ReplicatedStorage:WaitForChild("ProgressaoRemotes")
local evMonstroLevelUp = remotes:WaitForChild("MonstroLevelUp")
local evPlayerLevelUp = remotes:WaitForChild("PlayerLevelUp")
local evEscolherSkill = remotes:WaitForChild("EscolherSkillPlayer")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Teclas de atalho para escolher rápido (ajuste se usar 1/2/3 no Backpack)
local TECLAS_ESCOLHA = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
}

local NOMES_ATTR = {
	velocidade = "VELOCIDADE",
	visao = "VISÃO",
	audicao = "AUDIÇÃO",
	sorte = "SORTE",
}

local CORES_ATTR = {
	velocidade = Color3.fromRGB(56, 189, 248),
	visao = Color3.fromRGB(250, 204, 21),
	audicao = Color3.fromRGB(74, 222, 128),
	sorte = Color3.fromRGB(192, 132, 252),
}

local function arredondar(inst, raio)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, raio)
	c.Parent = inst
	return c
end

local function borda(inst, cor, espessura)
	local s = Instance.new("UIStroke")
	s.Color = cor
	s.Thickness = espessura
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

local gui = Instance.new("ScreenGui")
gui.Name = "ProgressaoHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = playerGui

---------------------------------------------------------------- BANNER DA ROLETA (1 BLOCO, TOPO)
local JANELA_W, JANELA_H = 340, 104
local TILE_W, TILE_H, TILE_GAP = 148, 84, 10
local PASSO = TILE_W + TILE_GAP
local TOTAL_TILES = 36
local IDX_ALVO = 29

local banner = Instance.new("Frame")
banner.Name = "BannerRoleta"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 16)
banner.Size = UDim2.fromOffset(384, 198)
banner.BackgroundColor3 = Color3.fromRGB(15, 18, 26)
banner.BackgroundTransparency = 0.08
banner.BorderSizePixel = 0
banner.Visible = false
banner.Parent = gui
arredondar(banner, 14)
local bannerBorda = borda(banner, Color3.fromRGB(239, 68, 68), 2)

local titulo = Instance.new("TextLabel")
titulo.BackgroundTransparency = 1
titulo.Position = UDim2.fromOffset(14, 10)
titulo.Size = UDim2.new(1, -28, 0, 24)
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 18
titulo.TextColor3 = Color3.fromRGB(248, 250, 252)
titulo.Text = "MONSTRO EVOLUIU"
titulo.Parent = banner

local subAttrs = Instance.new("TextLabel")
subAttrs.BackgroundTransparency = 1
subAttrs.Position = UDim2.fromOffset(14, 34)
subAttrs.Size = UDim2.new(1, -28, 0, 20)
subAttrs.Font = Enum.Font.GothamBold
subAttrs.TextSize = 13
subAttrs.TextColor3 = Color3.fromRGB(56, 189, 248)
subAttrs.Text = ""
subAttrs.Parent = banner

local janela = Instance.new("Frame")
janela.Name = "JanelaSlot"
janela.AnchorPoint = Vector2.new(0.5, 0)
janela.Position = UDim2.new(0.5, 0, 0, 60)
janela.Size = UDim2.fromOffset(JANELA_W, JANELA_H)
janela.BackgroundColor3 = Color3.fromRGB(9, 11, 17)
janela.BorderSizePixel = 0
janela.ClipsDescendants = true
janela.Parent = banner
arredondar(janela, 10)
local janelaBorda = borda(janela, Color3.fromRGB(71, 85, 105), 2)

local faixa = Instance.new("Frame")
faixa.Name = "Faixa"
faixa.BackgroundTransparency = 1
faixa.Position = UDim2.fromOffset(0, math.floor((JANELA_H - TILE_H) * 0.5))
faixa.Size = UDim2.fromOffset(TOTAL_TILES * PASSO, TILE_H)
faixa.Parent = janela

-- Sombra sutil nas bordas laterais do slot
local function criarFade(ladoEsquerdo)
	local fade = Instance.new("Frame")
	fade.Size = UDim2.new(0, 46, 1, 0)
	fade.Position = ladoEsquerdo and UDim2.fromScale(0, 0) or UDim2.new(1, -46, 0, 0)
	fade.BackgroundColor3 = Color3.fromRGB(9, 11, 17)
	fade.BorderSizePixel = 0
	fade.ZIndex = 7
	fade.Parent = janela
	local g = Instance.new("UIGradient")
	g.Transparency = ladoEsquerdo
		and NumberSequence.new(0, 1)
		or NumberSequence.new(1, 0)
	g.Parent = fade
end
criarFade(true)
criarFade(false)

-- Agulha central fixa do cassino
local agulha = Instance.new("Frame")
agulha.AnchorPoint = Vector2.new(0.5, 0)
agulha.Position = UDim2.new(0.5, 0, 0, 0)
agulha.Size = UDim2.fromOffset(3, JANELA_H)
agulha.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
agulha.BorderSizePixel = 0
agulha.ZIndex = 10
agulha.Parent = janela

local rodape = Instance.new("TextLabel")
rodape.BackgroundTransparency = 1
rodape.Position = UDim2.fromOffset(14, 169)
rodape.Size = UDim2.new(1, -28, 0, 22)
rodape.Font = Enum.Font.Gotham
rodape.TextSize = 12
rodape.TextColor3 = Color3.fromRGB(203, 213, 225)
rodape.Text = ""
rodape.Parent = banner

-- Pill discreto para contagem regressiva dos 30s após a roleta fechar
local pillEvolucao = Instance.new("Frame")
pillEvolucao.AnchorPoint = Vector2.new(0.5, 0)
pillEvolucao.Position = UDim2.new(0.5, 0, 0, 14)
pillEvolucao.Size = UDim2.fromOffset(230, 32)
pillEvolucao.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
pillEvolucao.BackgroundTransparency = 0.12
pillEvolucao.BorderSizePixel = 0
pillEvolucao.Visible = false
pillEvolucao.Parent = gui
arredondar(pillEvolucao, 16)
borda(pillEvolucao, Color3.fromRGB(239, 68, 68), 1.5)

local pillTexto = Instance.new("TextLabel")
pillTexto.BackgroundTransparency = 1
pillTexto.Size = UDim2.fromScale(1, 1)
pillTexto.Font = Enum.Font.GothamBold
pillTexto.TextSize = 13
pillTexto.TextColor3 = Color3.fromRGB(252, 165, 165)
pillTexto.Text = "Monstro evoluindo: 30s"
pillTexto.Parent = pillEvolucao

local function criarTile(idx, nome, raridade)
	local cor = Catalogo.CORES_RARIDADE[raridade] or Catalogo.CORES_RARIDADE.nada
	local rotuloRar = Catalogo.NOMES_RARIDADE[raridade] or "NENHUMA"

	local tile = Instance.new("Frame")
	tile.Position = UDim2.fromOffset((idx - 1) * PASSO, 0)
	tile.Size = UDim2.fromOffset(TILE_W, TILE_H)
	tile.BackgroundColor3 = Color3.fromRGB(22, 27, 38)
	tile.BorderSizePixel = 0
	tile.Parent = faixa
	arredondar(tile, 8)
	borda(tile, cor, 2)

	local topo = Instance.new("TextLabel")
	topo.BackgroundTransparency = 1
	topo.Position = UDim2.fromOffset(6, 8)
	topo.Size = UDim2.new(1, -12, 0, 16)
	topo.Font = Enum.Font.GothamBlack
	topo.TextSize = 11
	topo.TextColor3 = cor
	topo.Text = rotuloRar
	topo.Parent = tile

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromOffset(8, 28)
	lbl.Size = UDim2.new(1, -16, 0, 48)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.TextWrapped = true
	lbl.TextColor3 = Color3.fromRGB(241, 245, 249)
	lbl.Text = nome
	lbl.Parent = tile
end

local rng = Random.new()
local filaRoletas = {}
local rodandoRoleta = false

local function sortearTileDecorativo()
	local r = rng:NextNumber()
	if r < 0.34 then
		return "Sem Skill", "nada"
	end
	local lista = Catalogo.MONSTRO
	local pick = lista[rng:NextInteger(1, #lista)]
	return pick.nome, pick.raridade
end

local function exibirRoleta(dados)
	rodandoRoleta = true
	faixa:ClearAllChildren()

	titulo.Text = ("MONSTRO • NÍVEL %d"):format(dados.nivel)

	local partes = {}
	local corPrincipal = Color3.fromRGB(56, 189, 248)
	for i, up in dados.upgrades or {} do
		local nomeAttr = NOMES_ATTR[up.atributo] or string.upper(up.atributo)
		table.insert(partes, ("+%d %s (%d)"):format(up.delta, nomeAttr, up.valor))
		if i == 1 and CORES_ATTR[up.atributo] then
			corPrincipal = CORES_ATTR[up.atributo]
		end
	end
	subAttrs.Text = #partes > 0 and table.concat(partes, "  •  ") or "Atributos no máximo"
	subAttrs.TextColor3 = corPrincipal

	local nomeVencedor = (dados.ganhouSkill and dados.skill) and dados.skill.nome or "Sem Skill"
	local rarVencedora = (dados.ganhouSkill and dados.skill) and dados.skill.raridade or "nada"
	local corVencedora = Catalogo.CORES_RARIDADE[rarVencedora] or Catalogo.CORES_RARIDADE.nada

	for i = 1, TOTAL_TILES do
		if i == IDX_ALVO then
			criarTile(i, nomeVencedor, rarVencedora)
		else
			local n, rar = sortearTileDecorativo()
			criarTile(i, n, rar)
		end
	end

	local centroJanela = JANELA_W * 0.5
	local xInicio = centroJanela - (1 * PASSO + TILE_W * 0.5)
	local xDestino = centroJanela - ((IDX_ALVO - 1) * PASSO + TILE_W * 0.5)

	faixa.Position = UDim2.fromOffset(xInicio, math.floor((JANELA_H - TILE_H) * 0.5))
	janelaBorda.Color = Color3.fromRGB(71, 85, 105)
	bannerBorda.Color = Color3.fromRGB(239, 68, 68)
	agulha.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
	rodape.Text = ("Chance: %.1f%% (Base %.1f%% + Pity %.1f%% + Sorte %.1f%%)"):format(
		dados.chance or 0,
		dados.base or 0,
		dados.bonusPity or 0,
		dados.bonusSorte or 0
	)

	banner.Visible = true
	pillEvolucao.Visible = false

	local tween = TweenService:Create(
		faixa,
		TweenInfo.new(4.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(xDestino, math.floor((JANELA_H - TILE_H) * 0.5)) }
	)
	tween:Play()
	tween.Completed:Wait()

	janelaBorda.Color = corVencedora
	bannerBorda.Color = corVencedora
	agulha.BackgroundColor3 = corVencedora

	if dados.ganhouSkill and dados.skill then
		rodape.Text = ("OBTEVE: %s [%s]  •  Chance %.1f%%"):format(
			dados.skill.nome,
			Catalogo.NOMES_RARIDADE[dados.skill.raridade] or "",
			dados.chance or 0
		)
	else
		rodape.Text = ("Nenhuma skill obtida  •  Pity acumulado (Chance era %.1f%%)"):format(dados.chance or 0)
	end

	task.wait(2.2)
	banner.Visible = false
	rodandoRoleta = false

	if #filaRoletas > 0 then
		local prox = table.remove(filaRoletas, 1)
		task.spawn(exibirRoleta, prox)
	end
end

evMonstroLevelUp.OnClientEvent:Connect(function(dados)
	if rodandoRoleta then
		table.insert(filaRoletas, dados)
	else
		task.spawn(exibirRoleta, dados)
	end
end)

---------------------------------------------------------------- BARRA DE XP E 3 ESCOLHAS DO PLAYER
local barraFrame = Instance.new("Frame")
barraFrame.AnchorPoint = Vector2.new(0, 1)
barraFrame.Position = UDim2.new(0, 18, 1, -18)
barraFrame.Size = UDim2.fromOffset(220, 28)
barraFrame.BackgroundColor3 = Color3.fromRGB(15, 18, 26)
barraFrame.BackgroundTransparency = 0.2
barraFrame.BorderSizePixel = 0
barraFrame.Parent = gui
arredondar(barraFrame, 8)
borda(barraFrame, Color3.fromRGB(51, 65, 85), 1.5)

local barraFill = Instance.new("Frame")
barraFill.Position = UDim2.fromOffset(2, 2)
barraFill.Size = UDim2.new(0, 0, 1, -4)
barraFill.BackgroundColor3 = Color3.fromRGB(34, 211, 238)
barraFill.BorderSizePixel = 0
barraFill.Parent = barraFrame
arredondar(barraFill, 6)

local barraTxt = Instance.new("TextLabel")
barraTxt.BackgroundTransparency = 1
barraTxt.Size = UDim2.fromScale(1, 1)
barraTxt.Font = Enum.Font.GothamBold
barraTxt.TextSize = 12
barraTxt.TextColor3 = Color3.fromRGB(248, 250, 252)
barraTxt.ZIndex = 3
barraTxt.Text = "NV 0 • 0 / 80 XP"
barraTxt.Parent = barraFrame

local painelEscolhas = Instance.new("Frame")
painelEscolhas.AnchorPoint = Vector2.new(0.5, 1)
painelEscolhas.Position = UDim2.new(0.5, 0, 1, -24)
painelEscolhas.Size = UDim2.fromOffset(556, 134)
painelEscolhas.BackgroundTransparency = 1
painelEscolhas.Visible = false
painelEscolhas.Parent = gui

local tituloEscolhas = Instance.new("TextLabel")
tituloEscolhas.BackgroundTransparency = 1
tituloEscolhas.Size = UDim2.new(1, 0, 0, 22)
tituloEscolhas.Font = Enum.Font.GothamBlack
tituloEscolhas.TextSize = 14
tituloEscolhas.TextColor3 = Color3.fromRGB(34, 211, 238)
tituloEscolhas.Text = "SUBIU DE NÍVEL! ESCOLHA UMA MELHORIA (1, 2 ou 3)"
tituloEscolhas.Parent = painelEscolhas

local containerCards = Instance.new("Frame")
containerCards.BackgroundTransparency = 1
containerCards.Position = UDim2.fromOffset(0, 26)
containerCards.Size = UDim2.fromOffset(556, 108)
containerCards.Parent = painelEscolhas

local layoutCards = Instance.new("UIListLayout")
layoutCards.FillDirection = Enum.FillDirection.Horizontal
layoutCards.HorizontalAlignment = Enum.HorizontalAlignment.Center
layoutCards.Padding = UDim.new(0, 12)
layoutCards.Parent = containerCards

local opcoesAtuais = nil

local function confirmarEscolha(idx)
	if not opcoesAtuais or not opcoesAtuais[idx] then
		return
	end
	local escolha = opcoesAtuais[idx]
	opcoesAtuais = nil
	painelEscolhas.Visible = false
	containerCards:ClearAllChildren()
	layoutCards.Parent = containerCards
	evEscolherSkill:FireServer(escolha.id)
end

evPlayerLevelUp.OnClientEvent:Connect(function(dados)
	opcoesAtuais = dados.opcoes
	tituloEscolhas.Text = ("NÍVEL %d • ESCOLHA UMA OPÇÃO (1, 2 ou 3)"):format(dados.nivel)

	for _, child in containerCards:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	for i, op in dados.opcoes do
		local cor = Catalogo.CORES_RARIDADE[op.raridade] or Catalogo.CORES_RARIDADE.comum
		local card = Instance.new("TextButton")
		card.AutoButtonColor = true
		card.Size = UDim2.fromOffset(176, 104)
		card.BackgroundColor3 = Color3.fromRGB(15, 18, 26)
		card.BackgroundTransparency = 0.08
		card.BorderSizePixel = 0
		card.Text = ""
		card.Parent = containerCards
		arredondar(card, 10)
		borda(card, cor, 2)

		local tag = Instance.new("TextLabel")
		tag.BackgroundTransparency = 1
		tag.Position = UDim2.fromOffset(10, 8)
		tag.Size = UDim2.new(1, -20, 0, 16)
		tag.Font = Enum.Font.GothamBlack
		tag.TextSize = 11
		tag.TextXAlignment = Enum.TextXAlignment.Left
		tag.TextColor3 = cor
		tag.Text = ("[%d] %s"):format(i, Catalogo.NOMES_RARIDADE[op.raridade] or "COMUM")
		tag.Parent = card

		local nome = Instance.new("TextLabel")
		nome.BackgroundTransparency = 1
		nome.Position = UDim2.fromOffset(10, 28)
		nome.Size = UDim2.new(1, -20, 0, 26)
		nome.Font = Enum.Font.GothamBold
		nome.TextSize = 13
		nome.TextWrapped = true
		nome.TextXAlignment = Enum.TextXAlignment.Left
		nome.TextColor3 = Color3.fromRGB(248, 250, 252)
		nome.Text = op.nome
		nome.Parent = card

		local desc = Instance.new("TextLabel")
		desc.BackgroundTransparency = 1
		desc.Position = UDim2.fromOffset(10, 56)
		desc.Size = UDim2.new(1, -20, 0, 40)
		desc.Font = Enum.Font.Gotham
		desc.TextSize = 11
		desc.TextWrapped = true
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextYAlignment = Enum.TextYAlignment.Top
		desc.TextColor3 = Color3.fromRGB(203, 213, 225)
		desc.Text = op.descricao
		desc.Parent = card

		card.Activated:Connect(function()
			confirmarEscolha(i)
		end)
	end

	painelEscolhas.Visible = true
end)

UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe or not opcoesAtuais then
		return
	end
	for idx, key in TECLAS_ESCOLHA do
		if input.KeyCode == key then
			confirmarEscolha(idx)
			break
		end
	end
end)

---------------------------------------------------------------- ATUALIZAÇÃO CONTÍNUA (XP + COUNTDOWN 30s)
local lab = workspace:FindFirstChild("LaboratorioSecreto")
local monstro = lab and lab:FindFirstChild("Monstro")

RunService.Heartbeat:Connect(function()
	local nv = player:GetAttribute("NivelPlayer") or 0
	local xp = player:GetAttribute("XPPlayer") or 0
	local nec = player:GetAttribute("XPNecessarioPlayer") or 80
	local frac = nec > 0 and math.clamp(xp / nec, 0, 1) or 0
	barraFill.Size = UDim2.new(frac, -4, 1, -4)
	barraTxt.Text = ("NV %d • %d / %d XP"):format(nv, xp, nec)

	if not monstro or not monstro.Parent then
		lab = workspace:FindFirstChild("LaboratorioSecreto")
		monstro = lab and lab:FindFirstChild("Monstro")
	end
	if monstro then
		local evol = monstro:GetAttribute("Evoluindo") == true
		local ate = monstro:GetAttribute("EvoluindoAte") or 0
		local resta = math.max(0, ate - workspace:GetServerTimeNow())
		if evol and resta > 0 and not rodandoRoleta then
			pillEvolucao.Visible = true
			pillTexto.Text = ("Monstro evoluindo: %ds"):format(math.ceil(resta))
		elseif not evol then
			pillEvolucao.Visible = false
		end
	end
end)