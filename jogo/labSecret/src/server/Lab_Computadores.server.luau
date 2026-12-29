-- src/server/Lab_Computadores.server.luau
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local conteudoMod = ReplicatedStorage:FindFirstChild("Lab_PCConteudo", true)
if not (conteudoMod and conteudoMod:IsA("ModuleScript")) then
	error("[Lab_Computadores] Lab_PCConteudo.luau não encontrado em ReplicatedStorage.")
end
local Conteudo = require(conteudoMod)

local TAG_PC = "ComputadorInterativo"
local DIST_MAX_SERVER = 12.5
local TEMPO_BOOT = Conteudo.TEMPO_BOOT or 4.0

local NOMES_AUTO = {
	PC_Completo = true,
	Monitor_Duplo_Suporte = true,
	Notebook = true,
}

local APPS_VALIDOS = {
	desktop = true,
	bingle = true,
	relogio = true,
	musicas = true,
	whatsup = true,
	emails = true,
	explorador = true,
	pasta = true,
	txt = true,
}

-- Remotes em ReplicatedStorage.ComputadorRemotes
local pastaRemotes = ReplicatedStorage:FindFirstChild("ComputadorRemotes")
if not pastaRemotes then
	pastaRemotes = Instance.new("Folder")
	pastaRemotes.Name = "ComputadorRemotes"
	pastaRemotes.Parent = ReplicatedStorage
end

local function garantirRemoteEvent(nome: string): RemoteEvent
	local existente = pastaRemotes:FindFirstChild(nome)
	if existente and existente:IsA("RemoteEvent") then
		return existente
	end
	local re = Instance.new("RemoteEvent")
	re.Name = nome
	re.Parent = pastaRemotes
	return re
end

local function garantirRemoteFunction(nome: string): RemoteFunction
	local existente = pastaRemotes:FindFirstChild(nome)
	if existente and existente:IsA("RemoteFunction") then
		return existente
	end
	local rf = Instance.new("RemoteFunction")
	rf.Name = nome
	rf.Parent = pastaRemotes
	return rf
end

local remoteSolicitarFoco = garantirRemoteEvent("SolicitarFocoPC")
local remoteLigarGabinete = garantirRemoteEvent("LigarGabinetePC")
local remoteDesligarGabinete = garantirRemoteEvent("DesligarGabinetePC")
local remoteFocar = garantirRemoteEvent("FocarComputador")
local remoteDesligar = garantirRemoteEvent("DesligarComputador")
local remoteVolume = garantirRemoteEvent("AjustarVolumePC")
local remoteBrilho = garantirRemoteEvent("DefinirBrilhoPC")
local remoteMusica = garantirRemoteEvent("DefinirMusicaPC")
local remoteDefinirAlarme = garantirRemoteEvent("DefinirAlarmePC")
local remoteCancelarAlarme = garantirRemoteEvent("CancelarAlarmePC")
local remoteControleAlarme = garantirRemoteEvent("ControleAlarmePC")
local remoteEstado = garantirRemoteEvent("AtualizarEstadoPC")
local remoteIniciarDownload = garantirRemoteEvent("IniciarDownloadPC")
local remoteCancelarDownload = garantirRemoteEvent("CancelarDownloadPC")
local remoteDownloadsAtualizados = garantirRemoteEvent("DownloadsAtualizadosPC")
local remoteConectarPendrive = garantirRemoteEvent("ConectarPendrivePC")
local remoteCopiarPendrive = garantirRemoteEvent("CopiarArquivoPendrivePC")
local remotePendriveAtualizado = garantirRemoteEvent("PendriveAtualizadoPC")
local remoteBusca = garantirRemoteEvent("RegistrarBuscaPC")
local remoteChatAtualizado = garantirRemoteEvent("ChatAtualizado")
local rfEnviarChat = garantirRemoteFunction("EnviarMensagemChat")
local rfObterChat = garantirRemoteFunction("ObterEstadoChat")

-- BindableEvents em ServerScriptService
local function garantirBindable(nome: string): BindableEvent
	local ev = ServerScriptService:FindFirstChild(nome)
	if ev and ev:IsA("BindableEvent") then
		return ev
	end
	local novo = Instance.new("BindableEvent")
	novo.Name = nome
	novo.Parent = ServerScriptService
	return novo
end

-- (posicao: Vector3, intensidade: number [0..1], tipo: string, modelo: Model)
local eventoSom = garantirBindable("Lab_SomComputador")
-- (ligada: boolean) -> chame Fire(false) quando os fusíveis caírem
local eventoEnergia = garantirBindable("Lab_EnergiaPC")
local eventoBarulhoMapa = ServerScriptService:WaitForChild("BarulhoNoMapa") :: BindableEvent
local eventoRecuperarSanidade = garantirBindable("RecuperarSanidadePC")

eventoSom.Event:Connect(function(posicao: unknown, intensidade: unknown, tipo: unknown, modelo: unknown)
	if typeof(posicao) ~= "Vector3" or typeof(intensidade) ~= "number" then
		return
	end
	if intensidade ~= intensidade or intensidade <= 0 then
		return
	end
	local fonte = typeof(modelo) == "Instance" and modelo:IsA("Model") and modelo:GetFullName() or "computador"
	local nivel = math.clamp(math.floor(intensidade * 10 + 0.5), 0, 10)
	if nivel > 0 then
		eventoBarulhoMapa:Fire(posicao, nivel, fonte, typeof(tipo) == "string" and tipo or "objeto")
	end
end)

local energiaLigada = true

type InfoTela = {
	tela: BasePart,
	gui: SurfaceGui,
	fundo: Frame,
	topoJanela: Frame,
	tituloJanela: TextLabel,
	corpoJanela: TextLabel,
	rodapeJanela: TextLabel,
	bootBox: Frame,
	bootFill: Frame,
	tituloCentro: TextLabel,
	subCentro: TextLabel,
	barra: Frame,
	lblTray: TextLabel,
	badgeMsg: Frame,
	badgeEmails: Frame,
	luz: PointLight,
	interferencia: Frame,
	brilhoBaixo: Frame,
	principal: boolean,
}

type EstadoPC = {
	modelo: Model,
	telaPrincipal: BasePart,
	telas: { InfoTela },
	somAlarme: Sound,
	somMsg: Sound,
	bootToken: number,
	bootInicio: number,
	proxPulsoIA: number,
	proxPulsoMusica: number,
	extras: { any },
	downloadsAtivos: { [string]: any },
	downloadsConcluidos: { any },
	somMusica: Sound,
	luzesOriginais: { [Light]: number },
	brilhoBaixoAplicado: boolean,
}

local pcs: { [Model]: EstadoPC } = {}
local chatHistorico: { [string]: { any } } = {}
local cooldownChat: { [number]: number } = {}
local pendriveConectado: { [Player]: Model } = {}
local arquivosPorPendriveId: { [string]: { any } } = {}
local sequenciaDownload = 0
local proxMsgId = 1

Players.PlayerRemoving:Connect(function(player: Player)
	pendriveConectado[player] = nil
end)

for _, canal in ipairs(Conteudo.CHAT.CANAIS) do
	chatHistorico[canal.id] = {}
end

local function dentroDePastaTemplate(inst: Instance): boolean
	local atual = inst.Parent
	while atual and atual ~= Workspace do
		local n = atual.Name:lower()
		if n == "kitmoveis" or n:find("backup") then
			return true
		end
		atual = atual.Parent
	end
	return false
end

local function encontrarTelas(modelo: Model): { BasePart }
	local lista = {}
	for _, desc in ipairs(modelo:GetDescendants()) do
		if desc:IsA("BasePart") then
			local n = desc.Name:lower()
			if n == "tela" or n == "screen" or n == "display" then
				table.insert(lista, desc)
			end
		end
	end
	table.sort(lista, function(a, b)
		local pa = a:GetAttribute("TelaPrincipal") == true
		local pb = b:GetAttribute("TelaPrincipal") == true
		if pa ~= pb then
			return pa
		end
		return a.Position.X < b.Position.X
	end)
	return lista
end

local function resolverFace(tela: BasePart): Enum.NormalId
	local attr = tela:GetAttribute("FaceTela")
	if typeof(attr) == "string" then
		local ok, normal = pcall(function()
			return Enum.NormalId[attr]
		end)
		if ok and normal then
			return normal
		end
	end
	return Enum.NormalId.Front
end

local function aplicarCorner(parent: Instance, raio: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, raio)
	c.Parent = parent
end

local function obterVolumeEfetivo(modelo: Model): number
	if modelo:GetAttribute("Mutado") == true then
		return 0
	end
	local vol = tonumber(modelo:GetAttribute("Volume")) or 70
	return math.clamp(math.floor(vol + 0.5), 0, 100)
end

local function decodificarArray(jsonStr: unknown): { any }
	if typeof(jsonStr) ~= "string" or jsonStr == "" then
		return {}
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(jsonStr)
	end)
	if ok and typeof(data) == "table" then
		return data
	end
	return {}
end

local function garantirVisualTela(tela: BasePart, principal: boolean): InfoTela
	local guiName = principal and "TelaUI" or "TelaSecundariaUI"
	local antiga = tela:FindFirstChild(guiName)
	if antiga then
		antiga:Destroy()
	end

	local gui = Instance.new("SurfaceGui")
	gui.Name = guiName
	gui.Face = resolverFace(tela)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(960, 540)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.LightInfluence = 0
	gui.Brightness = 1
	gui.ZOffset = 1
	gui.Parent = tela

	-- Wallpaper cinza grafite (nada de preto chapado)
	local fundo = Instance.new("Frame")
	fundo.Name = "FundoTela"
	fundo.Size = UDim2.fromScale(1, 1)
	fundo.BorderSizePixel = 0
	fundo.BackgroundColor3 = Color3.fromRGB(64, 69, 78)
	fundo.Parent = gui

	local grad = Instance.new("UIGradient")
	grad.Rotation = 135
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(78, 84, 94)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(58, 63, 72)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(66, 68, 78)),
	})
	grad.Parent = fundo

	-- Mini ícones estáticos da Área de Trabalho (visíveis atrás ou quando app = desktop)
	local iconesCol = Instance.new("Frame")
	iconesCol.Position = UDim2.fromOffset(22, 22)
	iconesCol.Size = UDim2.fromOffset(80, 420)
	iconesCol.BackgroundTransparency = 1
	iconesCol.ZIndex = 2
	iconesCol.Parent = fundo

	local coresIco = {
		{ cor = Color3.fromRGB(37, 99, 235), txt = "B" },
		{ cor = Color3.fromRGB(217, 119, 6), txt = "◷" },
		{ cor = Color3.fromRGB(109, 40, 217), txt = "♪" },
		{ cor = Color3.fromRGB(22, 163, 74), txt = "W" },
		{ cor = Color3.fromRGB(37, 99, 235), txt = "@" },
	}
	for i, item in ipairs(coresIco) do
		local badge = Instance.new("Frame")
		badge.Position = UDim2.fromOffset(10, (i - 1) * 76)
		badge.Size = UDim2.fromOffset(44, 44)
		badge.BackgroundColor3 = item.cor
		badge.BorderSizePixel = 0
		badge.Parent = iconesCol
		aplicarCorner(badge, 10)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 20
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.Text = item.txt
		lbl.Parent = badge
	end

	-- Ponto de notificação não-lida sobre o ícone do What's Up
	local badgeMsg = Instance.new("Frame")
	badgeMsg.Position = UDim2.fromOffset(46, 3 * 76 - 2)
	badgeMsg.Size = UDim2.fromOffset(14, 14)
	badgeMsg.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	badgeMsg.BorderSizePixel = 0
	badgeMsg.Visible = false
	badgeMsg.ZIndex = 5
	badgeMsg.Parent = iconesCol
	aplicarCorner(badgeMsg, 7)

	local badgeEmails = Instance.new("Frame")
	badgeEmails.Position = UDim2.fromOffset(46, 4 * 76 - 2)
	badgeEmails.Size = UDim2.fromOffset(14, 14)
	badgeEmails.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	badgeEmails.BorderSizePixel = 0
	badgeEmails.Visible = false
	badgeEmails.ZIndex = 5
	badgeEmails.Parent = iconesCol
	aplicarCorner(badgeEmails, 7)

	-- Janela espelho da última tela ativa (para persistência visual visível a todos)
	local topoJanela = Instance.new("Frame")
	topoJanela.AnchorPoint = Vector2.new(0.5, 0.5)
	topoJanela.Position = UDim2.fromScale(0.54, 0.46)
	topoJanela.Size = UDim2.fromOffset(700, 390)
	topoJanela.BackgroundColor3 = Color3.fromRGB(50, 54, 62)
	topoJanela.BorderSizePixel = 0
	topoJanela.Visible = false
	topoJanela.ZIndex = 4
	topoJanela.Parent = fundo
	aplicarCorner(topoJanela, 12)

	local headerEspelho = Instance.new("Frame")
	headerEspelho.Size = UDim2.new(1, 0, 0, 42)
	headerEspelho.BackgroundColor3 = Color3.fromRGB(66, 72, 82)
	headerEspelho.BorderSizePixel = 0
	headerEspelho.Parent = topoJanela
	aplicarCorner(headerEspelho, 12)

	local tituloJanela = Instance.new("TextLabel")
	tituloJanela.Position = UDim2.fromOffset(18, 0)
	tituloJanela.Size = UDim2.new(1, -36, 1, 0)
	tituloJanela.BackgroundTransparency = 1
	tituloJanela.Font = Enum.Font.GothamBold
	tituloJanela.TextSize = 20
	tituloJanela.TextXAlignment = Enum.TextXAlignment.Left
	tituloJanela.TextTruncate = Enum.TextTruncate.AtEnd
	tituloJanela.TextColor3 = Color3.fromRGB(240, 244, 250)
	tituloJanela.Text = ""
	tituloJanela.Parent = headerEspelho

	local corpoJanela = Instance.new("TextLabel")
	corpoJanela.Position = UDim2.fromOffset(22, 58)
	corpoJanela.Size = UDim2.new(1, -44, 1, -108)
	corpoJanela.BackgroundTransparency = 1
	corpoJanela.Font = Enum.Font.Gotham
	corpoJanela.TextSize = 18
	corpoJanela.TextWrapped = true
	corpoJanela.TextXAlignment = Enum.TextXAlignment.Left
	corpoJanela.TextYAlignment = Enum.TextYAlignment.Top
	corpoJanela.TextColor3 = Color3.fromRGB(224, 230, 240)
	corpoJanela.Text = ""
	corpoJanela.Parent = topoJanela

	local rodapeJanela = Instance.new("TextLabel")
	rodapeJanela.Position = UDim2.new(0, 22, 1, -40)
	rodapeJanela.Size = UDim2.new(1, -44, 0, 28)
	rodapeJanela.BackgroundTransparency = 1
	rodapeJanela.Font = Enum.Font.Code
	rodapeJanela.TextSize = 14
	rodapeJanela.TextXAlignment = Enum.TextXAlignment.Left
	rodapeJanela.TextColor3 = Color3.fromRGB(165, 195, 230)
	rodapeJanela.Text = ""
	rodapeJanela.Parent = topoJanela

	-- Texto central (para Monitor 2 ou alerta de despertador)
	local tituloCentro = Instance.new("TextLabel")
	tituloCentro.AnchorPoint = Vector2.new(0.5, 0.5)
	tituloCentro.Position = UDim2.fromScale(0.5, 0.42)
	tituloCentro.Size = UDim2.fromScale(0.84, 0.22)
	tituloCentro.BackgroundTransparency = 1
	tituloCentro.Font = Enum.Font.GothamBold
	tituloCentro.TextScaled = true
	tituloCentro.TextColor3 = Color3.fromRGB(240, 244, 250)
	tituloCentro.Text = ""
	tituloCentro.ZIndex = 6
	tituloCentro.Visible = false
	tituloCentro.Parent = fundo

	local subCentro = Instance.new("TextLabel")
	subCentro.AnchorPoint = Vector2.new(0.5, 0.5)
	subCentro.Position = UDim2.fromScale(0.5, 0.60)
	subCentro.Size = UDim2.fromScale(0.76, 0.14)
	subCentro.BackgroundTransparency = 1
	subCentro.Font = Enum.Font.GothamMedium
	subCentro.TextScaled = true
	subCentro.TextColor3 = Color3.fromRGB(200, 212, 228)
	subCentro.Text = ""
	subCentro.ZIndex = 6
	subCentro.Visible = false
	subCentro.Parent = fundo

	-- Overlay de boot
	local bootBox = Instance.new("Frame")
	bootBox.Size = UDim2.fromScale(1, 1)
	bootBox.BackgroundColor3 = Color3.fromRGB(34, 38, 46)
	bootBox.BorderSizePixel = 0
	bootBox.ZIndex = 8
	bootBox.Visible = false
	bootBox.Parent = fundo

	local bootTitulo = Instance.new("TextLabel")
	bootTitulo.AnchorPoint = Vector2.new(0.5, 0.5)
	bootTitulo.Position = UDim2.fromScale(0.5, 0.42)
	bootTitulo.Size = UDim2.fromOffset(420, 64)
	bootTitulo.BackgroundTransparency = 1
	bootTitulo.Font = Enum.Font.GothamBold
	bootTitulo.TextSize = 44
	bootTitulo.TextColor3 = Color3.fromRGB(230, 238, 250)
	bootTitulo.Text = "⊞  TerrorOS"
	bootTitulo.Parent = bootBox

	local bootTrack = Instance.new("Frame")
	bootTrack.AnchorPoint = Vector2.new(0.5, 0.5)
	bootTrack.Position = UDim2.fromScale(0.5, 0.56)
	bootTrack.Size = UDim2.fromOffset(320, 10)
	bootTrack.BackgroundColor3 = Color3.fromRGB(64, 70, 82)
	bootTrack.BorderSizePixel = 0
	bootTrack.Parent = bootBox
	aplicarCorner(bootTrack, 5)

	local bootFill = Instance.new("Frame")
	bootFill.Size = UDim2.fromScale(0.2, 1)
	bootFill.BackgroundColor3 = Color3.fromRGB(59, 130, 246)
	bootFill.BorderSizePixel = 0
	bootFill.Parent = bootTrack
	aplicarCorner(bootFill, 5)

	-- Barra de tarefas discreta com apenas as instruções de controle.
	local barra = Instance.new("Frame")
	barra.Name = "BarraInferior"
	barra.AnchorPoint = Vector2.new(0, 1)
	barra.Position = UDim2.fromScale(0, 1)
	barra.Size = UDim2.fromScale(1, 0.09)
	barra.BorderSizePixel = 0
	barra.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
	barra.ZIndex = 7
	barra.Parent = fundo

	local lblTray = Instance.new("TextLabel")
	lblTray.AnchorPoint = Vector2.new(0.5, 0.5)
	lblTray.Position = UDim2.fromScale(0.5, 0.5)
	lblTray.Size = UDim2.new(1, -24, 1, -8)
	lblTray.BackgroundTransparency = 1
	lblTray.Font = Enum.Font.GothamMedium
	lblTray.TextSize = 12
	lblTray.TextXAlignment = Enum.TextXAlignment.Center
	lblTray.TextColor3 = Color3.fromRGB(230, 236, 245)
	lblTray.Text = "Q / andar: sair   •   X: desligar"
	lblTray.Parent = barra

	local interferencia = Instance.new("Frame")
	interferencia.Name = "Interferencia"
	interferencia.Size = UDim2.fromScale(1, 1)
	interferencia.BackgroundColor3 = Color3.fromRGB(160, 205, 255)
	interferencia.BackgroundTransparency = 1
	interferencia.BorderSizePixel = 0
	interferencia.ZIndex = 70
	interferencia.Visible = false
	interferencia.Parent = fundo
	local interferenciaLabel = Instance.new("TextLabel")
	interferenciaLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	interferenciaLabel.Position = UDim2.fromScale(0.5, 0.78)
	interferenciaLabel.Size = UDim2.fromOffset(260, 28)
	interferenciaLabel.BackgroundTransparency = 1
	interferenciaLabel.Font = Enum.Font.GothamMedium
	interferenciaLabel.TextSize = 13
	interferenciaLabel.TextColor3 = Color3.fromRGB(220, 230, 245)
	interferenciaLabel.Text = "SINAL INSTÁVEL"
	interferenciaLabel.Visible = false
	interferenciaLabel.Parent = interferencia
	for i = 1, 7 do
		local line = Instance.new("Frame")
		line.Name = "Linha" .. i
		line.Position = UDim2.new(0, 0, (i - 1) / 7, 0)
		line.Size = UDim2.new(1, 0, 0, 2)
		line.BackgroundColor3 = Color3.fromRGB(205, 225, 255)
		line.BackgroundTransparency = 0.65
		line.BorderSizePixel = 0
		line.Parent = interferencia
	end
	local brilhoBaixo = Instance.new("Frame")
	brilhoBaixo.Name = "BrilhoBaixoOverlay"
	brilhoBaixo.Size = UDim2.fromScale(1, 1)
	brilhoBaixo.BackgroundColor3 = Color3.new(0, 0, 0)
	brilhoBaixo.BackgroundTransparency = 1
	brilhoBaixo.BorderSizePixel = 0
	brilhoBaixo.ZIndex = 80
	brilhoBaixo.Visible = false
	brilhoBaixo.Parent = fundo

	local luz = tela:FindFirstChild("LuzTela")
	if not (luz and luz:IsA("PointLight")) then
		luz = Instance.new("PointLight")
		luz.Name = "LuzTela"
		luz.Color = Color3.fromRGB(165, 195, 225)
		luz.Brightness = 0.65
		luz.Range = 9
		luz.Shadows = false
		luz.Enabled = false
		luz.Parent = tela
	end

	return {
		tela = tela,
		gui = gui,
		fundo = fundo,
		topoJanela = topoJanela,
		tituloJanela = tituloJanela,
		corpoJanela = corpoJanela,
		rodapeJanela = rodapeJanela,
		bootBox = bootBox,
		bootFill = bootFill,
		tituloCentro = tituloCentro,
		subCentro = subCentro,
		barra = barra,
		lblTray = lblTray,
		badgeMsg = badgeMsg,
		badgeEmails = badgeEmails,
		luz = luz :: PointLight,
		interferencia = interferencia,
		brilhoBaixo = brilhoBaixo,
		principal = principal,
	}
end

local function resumirJanelaEspelho(info: EstadoPC): (boolean, string, string, string)
	local m = info.modelo
	local app = tostring(m:GetAttribute("AppAberto") or "desktop")
	local vol = obterVolumeEfetivo(m)

	if app == "desktop" or app == "" then
		return false, "", "", ""
	elseif app == "bingle" then
		local siteId = tostring(m:GetAttribute("UltimoSiteId") or "")
		local busca = tostring(m:GetAttribute("UltimaBusca") or "")
		if siteId ~= "" then
			local art = Conteudo.buscarArtigoPorId(siteId)
			if art then
				return true, "Bingle Search — " .. art.titulo, art.conteudo, art.url
			end
		end
		if busca ~= "" then
			return true, "Bingle Search", "Pesquisa atual: \"" .. busca .. "\"\n\nClique no monitor para continuar navegando.", "bingle.lab"
		end
		return true, "Bingle Search", "Pesquise protocolos, fusíveis, portas e incidentes na intranet do laboratório.", "bingle.lab"
	elseif app == "relogio" then
		local ativo = m:GetAttribute("AlarmeAtivo") == true
		local rotulo = tostring(m:GetAttribute("AlarmeRotulo") or "Alarme")
		if ativo then
			local rest = math.max(0, math.ceil((tonumber(m:GetAttribute("AlarmeAlvo")) or 0) - Workspace:GetServerTimeNow()))
			return true, "Relógio & Despertador", string.format("ARMADO: \"%s\"\n\nDispara em: %ds", rotulo, rest), string.format("Volume atual: %d%%", vol)
		end
		return true, "Relógio & Despertador", "Pronto para armar um despertador sonoro.", string.format("Volume atual: %d%%", vol)
	elseif app == "musicas" then
		local tocando = m:GetAttribute("MusicaLigada") == true
		local estacaoId = tostring(m:GetAttribute("MusicaEstacao") or "")
		local estacao
		for _, item in ipairs(Conteudo.MUSICAS) do
			if item.id == estacaoId then estacao = item; break end
		end
		return true, "Música / Rádio", estacao and (estacao.nome .. (tocando and "\n\nReproduzindo" or "\n\nPausado")) or "Selecione uma estação.", "Efeito: recuperação lenta • ruído audível"
	elseif app == "whatsup" then
		local canalId = tostring(m:GetAttribute("ConversaAberta") or "geral")
		local canal = Conteudo.obterCanal(canalId) or Conteudo.CHAT.CANAIS[1]
		local msgs = chatHistorico[canal.id] or {}
		local linhas = {}
		local inicio = math.max(1, #msgs - 3)
		for i = inicio, #msgs do
			local msg = msgs[i]
			table.insert(linhas, string.format("[%s] %s: %s", msg.hora, msg.autor, msg.texto))
		end
		local corpo = #linhas > 0 and table.concat(linhas, "\n\n") or "Nenhuma mensagem ainda neste canal."
		return true, "What's Up — #" .. canal.nome, corpo, string.format("%d mensagem(ns)", #msgs)
	elseif app == "emails" then
		local lidos = decodificarArray(m:GetAttribute("EmailsLidosJSON"))
		local lidosPorId = {}
		for _, id in ipairs(lidos) do lidosPorId[id] = true end
		local naoLidos = 0
		for _, email in ipairs(Conteudo.EMAILS) do
			if not lidosPorId[email.id] then naoLidos += 1 end
		end
		return true, "E-mails", string.format("%d mensagem(ns) não lida(s). Abra o aplicativo para ler a caixa de entrada.", naoLidos), "Caixa de entrada do laboratório"
	elseif app == "pasta" then
		local pastaId = tostring(m:GetAttribute("PastaAbertaId") or "")
		local pasta = Conteudo.buscarExtraPorId(info.extras, pastaId, "")
		if pasta and pasta.tipo == "pasta" then
			local nomes = {}
			for _, arq in ipairs(pasta.arquivos or {}) do
				table.insert(nomes, "📄  " .. arq.nome)
			end
			return true, "Pasta — " .. pasta.nome, table.concat(nomes, "\n"), "Arquivos locais"
		end
	elseif app == "txt" then
		local extraId = tostring(m:GetAttribute("ExtraAbertoId") or "")
		local pastaId = tostring(m:GetAttribute("PastaAbertaId") or "")
		local downloadId = tostring(m:GetAttribute("DownloadAbertoId") or "")
		for _, arquivo in ipairs(info.downloadsConcluidos) do
			if arquivo.id == downloadId and downloadId ~= "" then
				return true, "Bloco de Notas — " .. arquivo.nomeArquivo, arquivo.conteudoTexto, arquivo.nomeArquivo
			end
		end
		local arq = Conteudo.buscarExtraPorId(info.extras, extraId, pastaId)
		if arq and arq.tipo == "txt" then
			return true, "Bloco de Notas — " .. arq.nome, arq.conteudo, pastaId ~= "" and ("/" .. pastaId .. "/" .. arq.nome) or arq.nome
		end
	end

	return false, "", "", ""
end

local aplicarBrilhoBaixo: (EstadoPC) -> ()

local function atualizarVisual(info: EstadoPC, flashOn: boolean?)
	local m = info.modelo
	local botaoLigar = m:FindFirstChild("Botao_Ligar", true)
	if botaoLigar and botaoLigar:IsA("BasePart") then
		botaoLigar.Color = m:GetAttribute("Ligado") == true and Color3.fromRGB(55, 235, 105)
			or Color3.fromRGB(235, 55, 55)
	end
	local estado = m:GetAttribute("EstadoTela") or "desligado"
	local tocando = m:GetAttribute("AlarmeTocando") == true
	local naoLido = m:GetAttribute("NaoLidoWhatsUp") == true
	local agora = Workspace:GetServerTimeNow()

	if estado == "desligado" then
		for _, t in ipairs(info.telas) do
			t.gui.Enabled = false
			t.luz.Enabled = false
		end
		aplicarBrilhoBaixo(info)
		return
	end

	local mostrarJanela, tit, corpo, rodape = resumirJanelaEspelho(info)
	local progressoBoot = math.clamp((agora - info.bootInicio) / math.max(0.5, TEMPO_BOOT), 0.08, 1)

	for _, t in ipairs(info.telas) do
		t.gui.Enabled = true
		t.luz.Enabled = true
		t.badgeMsg.Visible = naoLido and (estado == "ligado") and not tocando
		local emailLidos = decodificarArray(m:GetAttribute("EmailsLidosJSON"))
		t.badgeEmails.Visible = #emailLidos < #Conteudo.EMAILS
		local brilhoBaixo = m:GetAttribute("BrilhoBaixo") == true
		t.brilhoBaixo.Visible = brilhoBaixo
		t.brilhoBaixo.BackgroundTransparency = brilhoBaixo and 0.58 or 1
		t.lblTray.Text = "Q / andar: sair   •   X: desligar"

		if tocando then
			t.bootBox.Visible = false
			t.topoJanela.Visible = false
			t.tituloCentro.Visible = true
			t.subCentro.Visible = true
			t.fundo.BackgroundColor3 = flashOn and Color3.fromRGB(165, 36, 36) or Color3.fromRGB(58, 28, 32)
			t.tituloCentro.Text = "DESPERTADOR TOCANDO"
			t.subCentro.Text = "Desligue o gabinete para interromper"
			t.luz.Color = Color3.fromRGB(255, 86, 76)
			t.luz.Brightness = flashOn and 1.25 or 0.35
		elseif estado == "boot" then
			t.bootBox.Visible = true
			t.bootFill.Size = UDim2.fromScale(progressoBoot, 1)
			t.topoJanela.Visible = false
			t.tituloCentro.Visible = false
			t.subCentro.Visible = false
			t.luz.Color = Color3.fromRGB(140, 175, 220)
			t.luz.Brightness = 0.45
		else
			t.bootBox.Visible = false
			t.fundo.BackgroundColor3 = Color3.fromRGB(64, 69, 78)
			t.luz.Color = Color3.fromRGB(165, 195, 225)
			t.luz.Brightness = 0.65
			if t.principal then
				t.tituloCentro.Visible = false
				t.subCentro.Visible = false
				t.topoJanela.Visible = mostrarJanela
				if mostrarJanela then
					t.tituloJanela.Text = tit
					t.corpoJanela.Text = corpo
					t.rodapeJanela.Text = rodape
				end
			else
				t.topoJanela.Visible = false
				t.tituloCentro.Visible = true
				t.subCentro.Visible = true
				t.tituloCentro.Text = "Monitor 2"
				t.subCentro.Text = m:GetAttribute("AlarmeAtivo") == true and "Despertador armado" or "Área estendida"
			end
		end
		info.luzesOriginais[t.luz] = t.luz.Brightness
	end

	aplicarBrilhoBaixo(info)
end

aplicarBrilhoBaixo = function(info: EstadoPC)
	local brilhoBaixo = info.modelo:GetAttribute("BrilhoBaixo") == true
	for light, brilhoOriginal in pairs(info.luzesOriginais) do
		if light.Parent then
			if brilhoBaixo then
				light.Brightness = brilhoOriginal * 0.08
			elseif info.brilhoBaixoAplicado then
				light.Brightness = brilhoOriginal
			else
				info.luzesOriginais[light] = light.Brightness
			end
		end
	end
	info.brilhoBaixoAplicado = brilhoBaixo
end

local function atualizarAudioAlarme(info: EstadoPC)
	local tocando = info.modelo:GetAttribute("AlarmeTocando") == true
	local soundId = Conteudo.SOM_DESPERTADOR_ID ~= "" and Conteudo.SOM_DESPERTADOR_ID or info.somAlarme.SoundId

	if tocando and soundId ~= "" then
		if info.somAlarme.SoundId ~= soundId then
			info.somAlarme.SoundId = soundId
		end
		info.somAlarme.Looped = true
		info.somAlarme.Volume = 0.8
		info.somAlarme.RollOffMode = Enum.RollOffMode.InverseTapered
		info.somAlarme.RollOffMinDistance = Conteudo.ALARME.ROLLOFF_MIN
		info.somAlarme.RollOffMaxDistance = Conteudo.ALARME.ROLLOFF_MAX_BASE
		if not info.somAlarme.IsPlaying then
			info.somAlarme:Play()
		end
	else
		if info.somAlarme.IsPlaying then
			info.somAlarme:Stop()
		end
	end
end

local function atualizarAudioMusica(info: EstadoPC)
	local tocando = info.modelo:GetAttribute("MusicaLigada") == true
	local estacaoId = tostring(info.modelo:GetAttribute("MusicaEstacao") or "")
	local estacao
	for _, item in ipairs(Conteudo.MUSICAS) do
		if item.id == estacaoId then
			estacao = item
			break
		end
	end
	local soundId = (estacao and estacao.soundId ~= "" and estacao.soundId) or info.somMusica.SoundId
	if tocando and soundId ~= "" then
		if info.somMusica.SoundId ~= soundId then
			info.somMusica.SoundId = soundId
		end
		info.somMusica.Looped = true
		info.somMusica.Volume = 0.35
		info.somMusica.RollOffMode = Enum.RollOffMode.InverseTapered
		if not info.somMusica.IsPlaying then
			info.somMusica:Play()
		end
	elseif info.somMusica.IsPlaying then
		info.somMusica:Stop()
	end
end

local function atualizarListaDownloads(info: EstadoPC)
	info.modelo:SetAttribute("DownloadsJSON", HttpService:JSONEncode(info.downloadsConcluidos))
	local ativos = {}
	for _, download in pairs(info.downloadsAtivos) do
		table.insert(ativos, {
			id = download.id,
			nomeArquivo = download.nomeArquivo,
			progresso = download.progresso,
			taxa = download.taxa or 1,
			ordemInicio = download.ordemInicio,
		})
	end
	table.sort(ativos, function(a, b)
		return (a.ordemInicio or 0) < (b.ordemInicio or 0)
	end)
	info.modelo:SetAttribute("DownloadsAtivosJSON", HttpService:JSONEncode(ativos))
	remoteDownloadsAtualizados:FireAllClients(info.modelo, info.downloadsConcluidos, ativos)
end

local function cancelarDownloads(info: EstadoPC)
	table.clear(info.downloadsAtivos)
	atualizarListaDownloads(info)
end

local function obterPendrive(player: Player): (Tool?, { any })
	local function encontrar(container: Instance?): Tool?
		if not container then return nil end
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") and (item.Name == "Pendrive" or item:GetAttribute("ItemId") == "pendrive") then
				return item
			end
		end
		return nil
	end
	local tool = encontrar(player.Character) or encontrar(player:FindFirstChildOfClass("Backpack"))
	if not tool then
		return nil, {}
	end
	local id = tool:GetAttribute("PendriveId")
	if typeof(id) ~= "string" or id == "" then
		id = HttpService:GenerateGUID(false)
		tool:SetAttribute("PendriveId", id)
	end
	local files = arquivosPorPendriveId[id]
	if not files then
		local encoded = tool:GetAttribute("ArquivosPendriveJSON")
		if typeof(encoded) == "string" and encoded ~= "" then
			local ok, decoded = pcall(function()
				return HttpService:JSONDecode(encoded)
			end)
			if ok and typeof(decoded) == "table" and #decoded > 0 then
				files = decoded
			end
		end
		if not files then
			files = Conteudo.criarArquivosPendrive(id)
		end
		arquivosPorPendriveId[id] = files
		tool:SetAttribute("ArquivosPendriveJSON", HttpService:JSONEncode(files))
	end
	return tool, files
end

local function serializarArquivosPendrive(player: Player, files: { any }): boolean
	local tool = obterPendrive(player)
	if not tool then return false end
	local id = tool:GetAttribute("PendriveId")
	if typeof(id) ~= "string" then return false end
	arquivosPorPendriveId[id] = files
	tool:SetAttribute("ArquivosPendriveJSON", HttpService:JSONEncode(files))
	return true
end

local function obterDownload(info: EstadoPC, player: Player, downloadId: string): any?
	local base = Conteudo.obterDownloadPorId(downloadId)
	if base then
		return base
	end
	if pendriveConectado[player] ~= info.modelo then
		return nil
	end
	local _, files = obterPendrive(player)
	for _, arquivo in ipairs(files) do
		if arquivo.id == downloadId and typeof(arquivo.conteudoTexto) == "string" then
			return arquivo
		end
	end
	return nil
end

local function iniciarDownload(info: EstadoPC, player: Player, downloadId: unknown)
	if typeof(downloadId) ~= "string" or #downloadId > 64 then return end
	if info.modelo:GetAttribute("Ligado") ~= true then return end
	if info.downloadsAtivos[downloadId] then
		atualizarListaDownloads(info)
		return
	end
	for _, arquivo in ipairs(info.downloadsConcluidos) do
		if arquivo.id == downloadId then
			atualizarListaDownloads(info)
			return
		end
	end
	local ativos = 0
	for _ in pairs(info.downloadsAtivos) do ativos += 1 end
	if ativos >= (Conteudo.MAX_DOWNLOADS_SIMULTANEOS or 6) then return end
	local source = obterDownload(info, player, downloadId)
	if not source or typeof(source.conteudoTexto) ~= "string" or source.tipo == "exe" then return end
	local duracao = math.clamp(tonumber(source.tempoSegundos) or 8, 5, 18)
	sequenciaDownload += 1
	info.downloadsAtivos[downloadId] = {
		id = downloadId,
		nomeArquivo = string.sub(tostring(source.nomeArquivo or "arquivo.txt"), 1, 64),
		tamanhoLabel = string.sub(tostring(source.tamanhoLabel or "arquivo"), 1, 24),
		conteudoTexto = source.conteudoTexto,
		duracao = duracao,
		progresso = 0,
		ordemInicio = sequenciaDownload,
	}
	atualizarListaDownloads(info)
end

local function pararAlarme(info: EstadoPC)
	info.modelo:SetAttribute("AlarmeAtivo", false)
	info.modelo:SetAttribute("AlarmeTocando", false)
	info.modelo:SetAttribute("AlarmePausado", false)
	info.modelo:SetAttribute("AlarmeAlvo", 0)
	info.modelo:SetAttribute("AlarmeFimToque", 0)
	atualizarAudioAlarme(info)
	atualizarVisual(info, false)
end

local function desligarPC(info: EstadoPC)
	info.bootToken += 1
	pararAlarme(info)
	info.modelo:SetAttribute("MusicaLigada", false)
	atualizarAudioMusica(info)
	cancelarDownloads(info)
	for player, conectado in pairs(pendriveConectado) do
		if conectado == info.modelo then
			pendriveConectado[player] = nil
			local _, files = obterPendrive(player)
			remotePendriveAtualizado:FireClient(player, info.modelo, false, files)
		end
	end
	info.modelo:SetAttribute("Ligado", false)
	info.modelo:SetAttribute("EstadoTela", "desligado")
	atualizarVisual(info, false)
end

local function jogadorPerto(player: Player, tela: BasePart): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not (hrp and hrp:IsA("BasePart")) then
		return false
	end
	return (hrp.Position - tela.Position).Magnitude <= DIST_MAX_SERVER
end

local function iniciarBoot(info: EstadoPC)
	info.bootToken += 1
	local token = info.bootToken
	info.bootInicio = Workspace:GetServerTimeNow()
	info.modelo:SetAttribute("Ligado", true)
	info.modelo:SetAttribute("EstadoTela", "boot")
	atualizarVisual(info, false)
	eventoSom:Fire(info.telaPrincipal.Position, 0.3, "objeto", info.modelo)

	task.delay(TEMPO_BOOT, function()
		if info.bootToken == token and info.modelo.Parent and info.modelo:GetAttribute("Ligado") then
			info.modelo:SetAttribute("EstadoTela", "ligado")
			atualizarVisual(info, false)
		end
	end)
end

local function sortearExtrasParaLista(apenasPista: boolean, jaUsados: { [string]: boolean }?): { any }
	local candidatos = {}
	for _, item in ipairs(Conteudo.EXTRAS_POOL) do
		if (not apenasPista or item.pista == true) and (not jaUsados or not jaUsados[item.id]) then
			table.insert(candidatos, item)
		end
	end
	if #candidatos == 0 then
		return {}
	end
	local escolhido = candidatos[math.random(1, #candidatos)]
	return { escolhido }
end

local function atribuirExtras(info: EstadoPC, lista: { any })
	info.extras = lista
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(lista)
	end)
	info.modelo:SetAttribute("ExtrasJSON", ok and encoded or "[]")
end

local function garantirGabinete(modelo: Model, telaPrincipal: BasePart): BasePart?
	if modelo.Name == "Notebook" then
		modelo:SetAttribute("TemGabinete", false)
		return nil
	end

	modelo:SetAttribute("TemGabinete", true)
	local gabineteExistente: BasePart? = nil
	for _, desc in ipairs(modelo:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name == "Gabinete" then
			gabineteExistente = desc
			break
		end
	end
	if gabineteExistente then
		gabineteExistente.CanQuery = true
		local botaoExistente = modelo:FindFirstChild("Botao_Ligar", true)
		if botaoExistente and botaoExistente:IsA("BasePart") then
			botaoExistente.CanQuery = true
		end
		return gabineteExistente
	end

	local gabinete = Instance.new("Part")
	gabinete.Name = "Gabinete"
	gabinete.Size = Vector3.new(1.25, 2.2, 0.9)
	gabinete.Anchored = true
	gabinete.CanQuery = true
	gabinete.CanCollide = false
	gabinete.Material = Enum.Material.Metal
	gabinete.Color = Color3.fromRGB(35, 39, 46)
	gabinete.CFrame = telaPrincipal.CFrame
		* CFrame.new(telaPrincipal.Size.X * 0.5 + gabinete.Size.X * 0.5 + 0.18, -telaPrincipal.Size.Y * 0.25, 0)
	gabinete.Parent = modelo

	local botao = Instance.new("Part")
	botao.Name = "Botao_Ligar"
	botao.Shape = Enum.PartType.Ball
	botao.Size = Vector3.new(0.28, 0.28, 0.28)
	botao.Anchored = true
	botao.CanQuery = true
	botao.CanCollide = false
	botao.Material = Enum.Material.Neon
	botao.Color = modelo:GetAttribute("Ligado") == true and Color3.fromRGB(55, 235, 105)
		or Color3.fromRGB(235, 55, 55)
	botao.CFrame = gabinete.CFrame
		* CFrame.new(0, gabinete.Size.Y * 0.5 - 0.35, -gabinete.Size.Z * 0.5 - botao.Size.Z * 0.25)
	botao.Parent = modelo

	return gabinete
end

local function configurarPC(modelo: Model, permitirRollImediato: boolean)
	if pcs[modelo] or dentroDePastaTemplate(modelo) then
		return
	end

	local listaTelas = encontrarTelas(modelo)
	if #listaTelas == 0 then
		warn("[Lab_Computadores] Modelo sem peça 'Tela': " .. modelo:GetFullName())
		return
	end

	-- Remove qualquer ProximityPrompt antigo ("E") e garante CanQuery = true para clique com mouse
	for _, desc in ipairs(modelo:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and desc.Name == "PromptPC" then
			desc:Destroy()
		end
	end
	for _, t in ipairs(listaTelas) do
		t.CanQuery = true
	end

	local telaPrincipal = listaTelas[1]
	local infosTelas: { InfoTela } = {}
	for i, t in ipairs(listaTelas) do
		table.insert(infosTelas, garantirVisualTela(t, i == 1))
	end

	if modelo:GetAttribute("Ligado") == nil then
		modelo:SetAttribute("Ligado", false)
	end
	if modelo:GetAttribute("EstadoTela") == nil then
		modelo:SetAttribute("EstadoTela", "desligado")
	end
	garantirGabinete(modelo, telaPrincipal)
	if modelo:GetAttribute("Volume") == nil then
		modelo:SetAttribute("Volume", 70)
	end
	if modelo:GetAttribute("Mutado") == nil then
		modelo:SetAttribute("Mutado", false)
	end
	if modelo:GetAttribute("AlarmeAtivo") == nil then
		modelo:SetAttribute("AlarmeAtivo", false)
	end
	if modelo:GetAttribute("AlarmeTocando") == nil then
		modelo:SetAttribute("AlarmeTocando", false)
	end
	if modelo:GetAttribute("AlarmeAlvo") == nil then
		modelo:SetAttribute("AlarmeAlvo", 0)
	end
	if modelo:GetAttribute("AlarmeFimToque") == nil then
		modelo:SetAttribute("AlarmeFimToque", 0)
	end
	if modelo:GetAttribute("AlarmeRotulo") == nil then
		modelo:SetAttribute("AlarmeRotulo", "Alarme")
	end
	if modelo:GetAttribute("AppAberto") == nil then
		modelo:SetAttribute("AppAberto", "desktop")
	end
	if modelo:GetAttribute("UltimaBusca") == nil then
		modelo:SetAttribute("UltimaBusca", "")
	end
	if modelo:GetAttribute("UltimoSiteId") == nil then
		modelo:SetAttribute("UltimoSiteId", "")
	end
	if modelo:GetAttribute("BuscasRecentesJSON") == nil then
		modelo:SetAttribute("BuscasRecentesJSON", "[]")
	end
	if modelo:GetAttribute("PastaAbertaId") == nil then
		modelo:SetAttribute("PastaAbertaId", "")
	end
	if modelo:GetAttribute("ExtraAbertoId") == nil then
		modelo:SetAttribute("ExtraAbertoId", "")
	end
	if modelo:GetAttribute("ConversaAberta") == nil then
		modelo:SetAttribute("ConversaAberta", "geral")
	end
	if modelo:GetAttribute("NaoLidoWhatsUp") == nil then
		modelo:SetAttribute("NaoLidoWhatsUp", false)
	end
	if modelo:GetAttribute("ExtrasJSON") == nil then
		modelo:SetAttribute("ExtrasJSON", "[]")
	end
	if modelo:GetAttribute("EmailsLidosJSON") == nil then
		modelo:SetAttribute("EmailsLidosJSON", "[]")
	end
	if modelo:GetAttribute("BrilhoBaixo") == nil then modelo:SetAttribute("BrilhoBaixo", false) end
	if modelo:GetAttribute("MusicaLigada") == nil then modelo:SetAttribute("MusicaLigada", false) end
	if modelo:GetAttribute("MusicaEstacao") == nil then
		modelo:SetAttribute("MusicaEstacao", Conteudo.MUSICAS[1] and Conteudo.MUSICAS[1].id or "")
	end
	if modelo:GetAttribute("DownloadsJSON") == nil then modelo:SetAttribute("DownloadsJSON", "[]") end
	if modelo:GetAttribute("DownloadsAtivosJSON") == nil then modelo:SetAttribute("DownloadsAtivosJSON", "[]") end

	local somAlarme = telaPrincipal:FindFirstChild("DespertadorSom")
	if not (somAlarme and somAlarme:IsA("Sound")) then
		somAlarme = Instance.new("Sound")
		somAlarme.Name = "DespertadorSom"
		somAlarme.Looped = true
		somAlarme.RollOffMode = Enum.RollOffMode.InverseTapered
		somAlarme.RollOffMinDistance = Conteudo.ALARME.ROLLOFF_MIN
		somAlarme.RollOffMaxDistance = Conteudo.ALARME.ROLLOFF_MAX_BASE
		if Conteudo.SOM_DESPERTADOR_ID ~= "" then
			somAlarme.SoundId = Conteudo.SOM_DESPERTADOR_ID
		end
		somAlarme.Parent = telaPrincipal
	end

	local somMusica = telaPrincipal:FindFirstChild("MusicaSom")
	if not (somMusica and somMusica:IsA("Sound")) then
		somMusica = Instance.new("Sound")
		somMusica.Name = "MusicaSom"
		somMusica.Looped = true
		somMusica.RollOffMode = Enum.RollOffMode.InverseTapered
		somMusica.RollOffMinDistance = 5
		somMusica.RollOffMaxDistance = 34
		somMusica.Parent = telaPrincipal
	end

	local somMsg = telaPrincipal:FindFirstChild("MensagemSom")
	if not (somMsg and somMsg:IsA("Sound")) then
		somMsg = Instance.new("Sound")
		somMsg.Name = "MensagemSom"
		somMsg.Looped = false
		somMsg.RollOffMode = Enum.RollOffMode.InverseTapered
		somMsg.RollOffMinDistance = 6
		somMsg.RollOffMaxDistance = 42
		if Conteudo.SOM_MENSAGEM_ID ~= "" then
			somMsg.SoundId = Conteudo.SOM_MENSAGEM_ID
		end
		somMsg.Parent = telaPrincipal
	end

	local info: EstadoPC = {
		modelo = modelo,
		telaPrincipal = telaPrincipal,
		telas = infosTelas,
		somAlarme = somAlarme :: Sound,
		somMsg = somMsg :: Sound,
		bootToken = 0,
		bootInicio = 0,
		proxPulsoIA = 0,
		proxPulsoMusica = 0,
		extras = decodificarArray(modelo:GetAttribute("ExtrasJSON")),
		downloadsAtivos = {},
		downloadsConcluidos = decodificarArray(modelo:GetAttribute("DownloadsJSON")),
		somMusica = somMusica :: Sound,
		luzesOriginais = {},
		brilhoBaixoAplicado = false,
	}
	for _, desc in ipairs(modelo:GetDescendants()) do
		if desc:IsA("Light") then
			info.luzesOriginais[desc] = desc.Brightness
		end
	end
	pcs[modelo] = info

	if permitirRollImediato and math.random() <= Conteudo.CHANCE_ARQUIVOS_EXTRAS then
		atribuirExtras(info, sortearExtrasParaLista(false, nil))
	end

	atualizarVisual(info, false)

	modelo.AncestryChanged:Connect(function(_, parent)
		if not parent then
			info.somAlarme:Stop()
			info.somMusica:Stop()
			pcs[modelo] = nil
		end
	end)
end

-- Sorteia 30% em todos os PCs iniciais e garante pelo menos MIN_PCS_COM_PISTA com pista útil
local function distribuirArquivosExtrasIniciais()
	local todos: { EstadoPC } = {}
	local comPista = 0
	for _, info in pairs(pcs) do
		table.insert(todos, info)
		if math.random() <= Conteudo.CHANCE_ARQUIVOS_EXTRAS then
			local qtd = math.random() <= 0.35 and 2 or 1
			local escolhidos = {}
			local usados = {}
			for _ = 1, qtd do
				local lote = sortearExtrasParaLista(false, usados)
				if lote[1] then
					usados[lote[1].id] = true
					table.insert(escolhidos, lote[1])
					if lote[1].pista then
						comPista += 1
					end
				end
			end
			atribuirExtras(info, escolhidos)
		end
	end

	if comPista < Conteudo.MIN_PCS_COM_PISTA and #todos > 0 then
		local semPista = {}
		for _, info in ipairs(todos) do
			local tem = false
			for _, ex in ipairs(info.extras) do
				if ex.pista then
					tem = true
					break
				end
			end
			if not tem then
				table.insert(semPista, info)
			end
		end
		while comPista < Conteudo.MIN_PCS_COM_PISTA and #semPista > 0 do
			local idx = math.random(1, #semPista)
			local alvo = table.remove(semPista, idx)
			local pistaItem = sortearExtrasParaLista(true, nil)[1]
			if alvo and pistaItem then
				local lista = alvo.extras
				table.insert(lista, pistaItem)
				atribuirExtras(alvo, lista)
				comPista += 1
			end
		end
	end
end

-- Validação central de requisições
local function validarRequisicao(player: Player, modelo: unknown): EstadoPC?
	if typeof(modelo) ~= "Instance" or not modelo:IsA("Model") then
		return nil
	end
	local info = pcs[modelo]
	if not info or not jogadorPerto(player, info.telaPrincipal) then
		return nil
	end
	return info
end

-- Clique esquerdo para entrar no PC
remoteSolicitarFoco.OnServerEvent:Connect(function(player: Player, modelo: unknown)
	if not energiaLigada then
		return
	end
	local info = validarRequisicao(player, modelo)
	if not info then
		return
	end

	local ligado = info.modelo:GetAttribute("Ligado") == true
	if info.modelo:GetAttribute("TemGabinete") == true and not ligado then
		return
	end
	if info.modelo:GetAttribute("TemGabinete") == false and not ligado then
		iniciarBoot(info)
	end

	remoteFocar:FireClient(player, info.modelo, info.telaPrincipal)
	local _, files = obterPendrive(player)
	remotePendriveAtualizado:FireClient(player, info.modelo, pendriveConectado[player] == info.modelo, files)
end)

remoteLigarGabinete.OnServerEvent:Connect(function(player: Player, modelo: unknown)
	if not energiaLigada then
		return
	end
	local info = validarRequisicao(player, modelo)
	if not info then
		return
	end
	if info.modelo:GetAttribute("TemGabinete") == true and not info.modelo:GetAttribute("Ligado") then
		iniciarBoot(info)
	end
end)

remoteDesligarGabinete.OnServerEvent:Connect(function(player: Player, modelo: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or info.modelo:GetAttribute("TemGabinete") ~= true then return end
	if info.modelo:GetAttribute("Ligado") == true then
		desligarPC(info)
	elseif energiaLigada then
		iniciarBoot(info)
	end
end)

remoteDesligar.OnServerEvent:Connect(function(player: Player, modelo: unknown)
	local info = validarRequisicao(player, modelo)
	if not info then
		return
	end
	desligarPC(info)
end)

remoteBrilho.OnServerEvent:Connect(function(player: Player, modelo: unknown, ativo: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or typeof(ativo) ~= "boolean" then return end
	info.modelo:SetAttribute("BrilhoBaixo", ativo)
	atualizarVisual(info, false)
end)

remoteMusica.OnServerEvent:Connect(function(player: Player, modelo: unknown, ativa: unknown, estacaoId: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or typeof(ativa) ~= "boolean" or not info.modelo:GetAttribute("Ligado") then return end
	if typeof(estacaoId) == "string" then
		for _, estacao in ipairs(Conteudo.MUSICAS) do
			if estacao.id == estacaoId then
				info.modelo:SetAttribute("MusicaEstacao", estacaoId)
				break
			end
		end
	end
	info.modelo:SetAttribute("MusicaLigada", ativa)
	atualizarAudioMusica(info)
end)

remoteIniciarDownload.OnServerEvent:Connect(function(player: Player, modelo: unknown, downloadId: unknown)
	local info = validarRequisicao(player, modelo)
	if info then iniciarDownload(info, player, downloadId) end
end)

remoteCancelarDownload.OnServerEvent:Connect(function(player: Player, modelo: unknown, downloadId: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or typeof(downloadId) ~= "string" then return end
	if info.downloadsAtivos[downloadId] then
		info.downloadsAtivos[downloadId] = nil
		atualizarListaDownloads(info)
	end
end)

remoteConectarPendrive.OnServerEvent:Connect(function(player: Player, modelo: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or info.modelo:GetAttribute("Ligado") ~= true then return end
	local tool, files = obterPendrive(player)
	if not tool then return end
	if pendriveConectado[player] == info.modelo then
		pendriveConectado[player] = nil
		remotePendriveAtualizado:FireClient(player, info.modelo, false, files)
	else
		pendriveConectado[player] = info.modelo
		remotePendriveAtualizado:FireClient(player, info.modelo, true, files)
	end
end)

remoteCopiarPendrive.OnServerEvent:Connect(function(player: Player, modelo: unknown, downloadId: unknown, direcao: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or pendriveConectado[player] ~= info.modelo or typeof(downloadId) ~= "string" then return end
	local _, files = obterPendrive(player)
	if direcao == "paraPC" then
		local sourceFile = nil
		for _, file in ipairs(files) do
			if file.id == downloadId then
				sourceFile = file
			elseif file.tipo == "pasta" then
				for _, nested in ipairs(file.arquivos or {}) do
					if nested.id == downloadId then
						sourceFile = {
							id = nested.id,
							tipo = nested.tipo,
							nomeArquivo = nested.nome,
							conteudoTexto = nested.conteudo,
						}
						break
					end
				end
			end
		end
		if sourceFile and sourceFile.tipo ~= "exe" and typeof(sourceFile.conteudoTexto) == "string" then
			for _, existente in ipairs(info.downloadsConcluidos) do
				if existente.id == sourceFile.id then return end
			end
			if #info.downloadsConcluidos >= 50 then return end
			table.insert(info.downloadsConcluidos, {
				id = sourceFile.id,
				nomeArquivo = sourceFile.nomeArquivo,
				tamanhoLabel = sourceFile.tamanhoLabel or "1 KB",
				conteudoTexto = sourceFile.conteudoTexto,
				tipo = sourceFile.tipo or "txt",
			})
			atualizarListaDownloads(info)
		end
		return
	end
	if #files >= 25 then return end
	for _, file in ipairs(files) do
		if file.id == downloadId then return end
	end
	local arquivoOrigem = nil
	for _, file in ipairs(info.downloadsConcluidos) do
		if file.id == downloadId then
			arquivoOrigem = file
			break
		end
	end
	if not arquivoOrigem then
		for _, extra in ipairs(info.extras) do
			if extra.id == downloadId and extra.tipo == "txt" then
				arquivoOrigem = { id = extra.id, nomeArquivo = extra.nome, conteudoTexto = extra.conteudo, tipo = "txt" }
				break
			elseif extra.tipo == "pasta" then
				for _, nested in ipairs(extra.arquivos or {}) do
					if nested.id == downloadId then
						arquivoOrigem = { id = nested.id, nomeArquivo = nested.nome, conteudoTexto = nested.conteudo, tipo = nested.tipo }
						break
					end
				end
			end
		end
	end
	if arquivoOrigem and typeof(arquivoOrigem.conteudoTexto) == "string" then
		local atualizados = table.clone(files)
		table.insert(atualizados, {
			id = arquivoOrigem.id,
			tipo = arquivoOrigem.tipo or "txt",
			nomeArquivo = arquivoOrigem.nomeArquivo,
			conteudoTexto = arquivoOrigem.conteudoTexto,
			tamanhoLabel = arquivoOrigem.tamanhoLabel or "1 KB",
		})
		if serializarArquivosPendrive(player, atualizados) then
			remotePendriveAtualizado:FireClient(player, info.modelo, true, atualizados)
		end
	end
end)

remoteVolume.OnServerEvent:Connect(function(player: Player, modelo: unknown, volume: unknown, mutado: unknown)
	local info = validarRequisicao(player, modelo)
	if not info then
		return
	end
	if typeof(volume) == "number" and volume == volume then
		info.modelo:SetAttribute("Volume", math.clamp(math.floor(volume + 0.5), 0, 100))
	end
	if typeof(mutado) == "boolean" then
		info.modelo:SetAttribute("Mutado", mutado)
	end
	atualizarAudioAlarme(info)
	atualizarVisual(info, false)
end)

remoteDefinirAlarme.OnServerEvent:Connect(function(player: Player, modelo: unknown, duracaoSeg: unknown, rotulo: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or not info.modelo:GetAttribute("Ligado") then
		return
	end
	if typeof(duracaoSeg) ~= "number" or duracaoSeg ~= duracaoSeg then
		return
	end
	local seg = math.clamp(math.floor(duracaoSeg + 0.5), Conteudo.ALARME.DURACAO_MIN, Conteudo.ALARME.DURACAO_MAX)
	local nome = typeof(rotulo) == "string" and string.sub(rotulo, 1, 24) or "Alarme"
	if nome == "" then
		nome = "Alarme"
	end

	local agora = Workspace:GetServerTimeNow()
	info.modelo:SetAttribute("AlarmeTocando", false)
	info.modelo:SetAttribute("AlarmePausado", false)
	info.modelo:SetAttribute("AlarmeAtivo", true)
	info.modelo:SetAttribute("AlarmeAlvo", agora + seg)
	info.modelo:SetAttribute("AlarmeFimToque", 0)
	info.modelo:SetAttribute("AlarmeRotulo", nome)
	atualizarAudioAlarme(info)
	atualizarVisual(info, false)
end)

remoteControleAlarme.OnServerEvent:Connect(function(player: Player, modelo: unknown, acao: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or typeof(acao) ~= "string" or not info.modelo:GetAttribute("Ligado") then return end
	local agora = Workspace:GetServerTimeNow()
	if acao == "pausar" and info.modelo:GetAttribute("AlarmeAtivo") == true then
		local restante = math.max(1, math.ceil((tonumber(info.modelo:GetAttribute("AlarmeAlvo")) or agora) - agora))
		info.modelo:SetAttribute("AlarmeRestante", restante)
		info.modelo:SetAttribute("AlarmeAtivo", false)
		info.modelo:SetAttribute("AlarmePausado", true)
	elseif acao == "iniciar" and info.modelo:GetAttribute("AlarmePausado") == true then
		local restante = math.clamp(tonumber(info.modelo:GetAttribute("AlarmeRestante")) or Conteudo.ALARME.DURACAO_PADRAO, Conteudo.ALARME.DURACAO_MIN, Conteudo.ALARME.DURACAO_MAX)
		info.modelo:SetAttribute("AlarmeAlvo", agora + restante)
		info.modelo:SetAttribute("AlarmePausado", false)
		info.modelo:SetAttribute("AlarmeAtivo", true)
	end
end)

remoteCancelarAlarme.OnServerEvent:Connect(function(player: Player, modelo: unknown)
	local info = validarRequisicao(player, modelo)
	if not info then
		return
	end
	pararAlarme(info)
end)

remoteEstado.OnServerEvent:Connect(function(player: Player, modelo: unknown, payload: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or typeof(payload) ~= "table" then
		return
	end
	local p = payload :: { [string]: unknown }
	local m = info.modelo

	if typeof(p.app) == "string" and APPS_VALIDOS[p.app] then
		m:SetAttribute("AppAberto", p.app)
		if p.app == "whatsup" then
			m:SetAttribute("NaoLidoWhatsUp", false)
		end
	end
	if typeof(p.siteId) == "string" then
		m:SetAttribute("UltimoSiteId", string.sub(p.siteId, 1, 48))
	end
	if typeof(p.busca) == "string" then
		m:SetAttribute("UltimaBusca", string.sub(p.busca, 1, 64))
	end
	if typeof(p.pastaId) == "string" then
		m:SetAttribute("PastaAbertaId", string.sub(p.pastaId, 1, 48))
	end
	if typeof(p.extraId) == "string" then
		m:SetAttribute("ExtraAbertoId", string.sub(p.extraId, 1, 48))
	end
	if typeof(p.canal) == "string" and Conteudo.obterCanal(p.canal) then
		m:SetAttribute("ConversaAberta", p.canal)
	end
	if typeof(p.emailId) == "string" and Conteudo.obterEmailPorId(p.emailId) then
		local lidos = decodificarArray(m:GetAttribute("EmailsLidosJSON"))
		if not table.find(lidos, p.emailId) then
			table.insert(lidos, p.emailId)
			m:SetAttribute("EmailsLidosJSON", HttpService:JSONEncode(lidos))
		end
	end
	atualizarVisual(info, false)
end)

remoteBusca.OnServerEvent:Connect(function(player: Player, modelo: unknown, termo: unknown)
	local info = validarRequisicao(player, modelo)
	if not info or typeof(termo) ~= "string" then
		return
	end
	local limpo = string.sub(termo, 1, 64)
	limpo = string.gsub(limpo, "^%s+", "")
	limpo = string.gsub(limpo, "%s+$", "")

	info.modelo:SetAttribute("UltimaBusca", limpo)
	info.modelo:SetAttribute("UltimoSiteId", "")

	if limpo ~= "" then
		local lista = decodificarArray(info.modelo:GetAttribute("BuscasRecentesJSON"))
		local nova = { limpo }
		local norm = Conteudo.normalizar(limpo)
		for _, item in ipairs(lista) do
			if typeof(item) == "string" and Conteudo.normalizar(item) ~= norm then
				table.insert(nova, item)
				if #nova >= (Conteudo.MAX_BUSCAS_RECENTES or 5) then
					break
				end
			end
		end
		local ok, encoded = pcall(function()
			return HttpService:JSONEncode(nova)
		end)
		if ok then
			info.modelo:SetAttribute("BuscasRecentesJSON", encoded)
		end
	end

	atualizarVisual(info, false)
end)

-- Chat multiplayer What's Up (com filtro obrigatório TextService + cooldown)
local function possuiCelular(player: Player): boolean
	local char = player.Character
	if not char then
		return false
	end
	for _, item in ipairs(char:GetChildren()) do
		if item:IsA("Tool") and (item.Name == "Celular" or item:GetAttribute("ItemId") == "celular") then
			return true
		end
	end
	return false
end

rfObterChat.OnServerInvoke = function()
	return chatHistorico
end

rfEnviarChat.OnServerInvoke = function(player: Player, modelo: unknown, canalId: unknown, texto: unknown)
	local peloCelular = modelo == "Celular" and possuiCelular(player)
	local info = if peloCelular then nil else validarRequisicao(player, modelo)
	if not peloCelular and (not info or not info.modelo:GetAttribute("Ligado")) then
		return false, "Terminal offline ou longe demais."
	end
	if typeof(canalId) ~= "string" or not Conteudo.obterCanal(canalId) then
		return false, "Canal inválido."
	end
	if typeof(texto) ~= "string" then
		return false, "Mensagem inválida."
	end

	local limpo = string.gsub(texto, "^%s+", "")
	limpo = string.gsub(limpo, "%s+$", "")
	if limpo == "" then
		return false, "Digite uma mensagem."
	end
	limpo = string.sub(limpo, 1, Conteudo.CHAT.MAX_CHARS)

	local agora = Workspace:GetServerTimeNow()
	local proxPermitido = cooldownChat[player.UserId] or 0
	if agora < proxPermitido then
		return false, "Aguarde um instante antes de enviar novamente."
	end
	cooldownChat[player.UserId] = agora + Conteudo.CHAT.COOLDOWN_SEG

	-- Filtragem obrigatória do Roblox
	local textoFiltrado = nil
	local ok, resultado = pcall(function()
		local filterObj = TextService:FilterStringAsync(limpo, player.UserId, Enum.TextFilterContext.PublicChat)
		return filterObj:GetNonChatStringForBroadcastAsync()
	end)

	if ok and typeof(resultado) == "string" then
		textoFiltrado = resultado
	elseif RunService:IsStudio() then
		warn("[Lab_Computadores] TextService indisponível no Studio; usando texto sem filtro apenas em teste local.")
		textoFiltrado = limpo
	else
		return false, "Não foi possível filtrar a mensagem agora."
	end

	local lista = chatHistorico[canalId]
	local entry = {
		id = proxMsgId,
		autor = player.DisplayName,
		userId = player.UserId,
		texto = textoFiltrado,
		hora = os.date("%H:%M"),
	}
	proxMsgId += 1
	table.insert(lista, entry)
	while #lista > Conteudo.CHAT.MAX_MENSAGENS_POR_CANAL do
		table.remove(lista, 1)
	end

	remoteChatAtualizado:FireAllClients(canalId, lista, player.UserId, info and info.modelo or nil)

	-- Marca badge não-lido e emite bip leve (regulado pelo volume) nos PCs ligados
	for _, outro in pairs(pcs) do
		if outro.modelo.Parent and outro.modelo:GetAttribute("Ligado") then
			if not info or outro.modelo ~= info.modelo then
				outro.modelo:SetAttribute("NaoLidoWhatsUp", true)
				local volEf = obterVolumeEfetivo(outro.modelo)
				if volEf > 0 and Conteudo.SOM_MENSAGEM_ID ~= "" then
					outro.somMsg.Volume = 0.06 + (volEf / 100) * 0.28
					outro.somMsg:Play()
				end
				if volEf >= 30 then
					eventoSom:Fire(outro.telaPrincipal.Position, (volEf / 100) * 0.25, "mensagem_pc", outro.modelo)
				end
			end
			atualizarVisual(outro, false)
		end
	end

	return true, nil
end

-- Queda/retorno de energia da sala elétrica
eventoEnergia.Event:Connect(function(ligada: unknown)
	local novoEstado = (ligada == true)
	energiaLigada = novoEstado
	if not energiaLigada then
		for _, info in pairs(pcs) do
			desligarPC(info)
		end
	end
end)

-- Loop leve para barra de boot, contagem do despertador e pulso de som para a IA
task.spawn(function()
	local passo = 0
	while true do
		task.wait(0.45)
		passo += 1
		local flashOn = (passo % 2 == 0)
		local agora = Workspace:GetServerTimeNow()

		for _, info in pairs(pcs) do
			local m = info.modelo
			local downloadsMudaram = false
			local quantidadeAtiva = 0
			for _ in pairs(info.downloadsAtivos) do quantidadeAtiva += 1 end
			for id, download in pairs(info.downloadsAtivos) do
				local delta = math.max(0, agora - (download.ultimaAtualizacao or agora))
				download.ultimaAtualizacao = agora
				download.taxa = 1 / (math.max(1, quantidadeAtiva) ^ (Conteudo.EXPOENTE_VELOCIDADE_DOWNLOAD or 1.15))
				download.progresso = math.min(1, download.progresso + delta * download.taxa / download.duracao)
				if download.progresso >= 1 then
					info.downloadsAtivos[id] = nil
					table.insert(info.downloadsConcluidos, {
						id = download.id,
						nomeArquivo = download.nomeArquivo,
						tamanhoLabel = download.tamanhoLabel,
						conteudoTexto = download.conteudoTexto,
						tipo = "txt",
					})
					downloadsMudaram = true
				else
					downloadsMudaram = true
				end
			end
			if downloadsMudaram then
				atualizarListaDownloads(info)
			end
			if m.Parent and m:GetAttribute("Ligado") then
				atualizarAudioMusica(info)
				if m:GetAttribute("MusicaLigada") == true and agora >= info.proxPulsoMusica then
					info.proxPulsoMusica = agora + 1
					eventoSom:Fire(info.telaPrincipal.Position, 0.1, "musica_pc", m)
					eventoRecuperarSanidade:Fire(info.telaPrincipal.Position, 22, 0.6)
				end
				local estado = m:GetAttribute("EstadoTela")
				if estado == "boot" then
					atualizarVisual(info, false)
				end

				local ativo = m:GetAttribute("AlarmeAtivo") == true
				local tocando = m:GetAttribute("AlarmeTocando") == true

				if ativo and not tocando then
					local alvo = tonumber(m:GetAttribute("AlarmeAlvo")) or 0
					if agora >= alvo then
						m:SetAttribute("AlarmeAtivo", false)
						m:SetAttribute("AlarmeTocando", true)
						m:SetAttribute("AlarmeFimToque", agora + Conteudo.ALARME.TEMPO_TOCANDO)
						info.proxPulsoIA = agora
						tocando = true
						atualizarAudioAlarme(info)
						eventoSom:Fire(info.telaPrincipal.Position, 0.8, "despertador_pc", m)
					elseif flashOn then
						atualizarVisual(info, false)
					end
				end

				if tocando then
					local fim = tonumber(m:GetAttribute("AlarmeFimToque")) or 0
					if agora >= fim then
						pararAlarme(info)
					else
						atualizarVisual(info, flashOn)
						if agora >= info.proxPulsoIA then
							info.proxPulsoIA = agora + Conteudo.ALARME.INTERVALO_SOM_IA
							eventoSom:Fire(info.telaPrincipal.Position, 0.8, "despertador_pc", m)
						end
					end
				end
			end
		end
	end
end)

-- Inicialização dos PCs existentes + sorteio de 30% com garantia de pistas
for _, inst in ipairs(CollectionService:GetTagged(TAG_PC)) do
	if inst:IsA("Model") then
		configurarPC(inst, false)
	end
end
for _, desc in ipairs(Workspace:GetDescendants()) do
	if desc:IsA("Model") and NOMES_AUTO[desc.Name] then
		configurarPC(desc, false)
	end
end
distribuirArquivosExtrasIniciais()

CollectionService:GetInstanceAddedSignal(TAG_PC):Connect(function(inst: Instance)
	if inst:IsA("Model") then
		configurarPC(inst, true)
	end
end)
Workspace.DescendantAdded:Connect(function(desc: Instance)
	if desc:IsA("Model") and NOMES_AUTO[desc.Name] then
		task.defer(configurarPC, desc, true)
	end
end)