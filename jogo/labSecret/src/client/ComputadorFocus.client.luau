-- src/client/ComputadorFocus.client.luau
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local conteudoMod = ReplicatedStorage:FindFirstChild("Lab_PCConteudo", true)
if not (conteudoMod and conteudoMod:IsA("ModuleScript")) then
	error("[ComputadorFocus] Lab_PCConteudo.luau não encontrado em ReplicatedStorage.")
end
local Conteudo = require(conteudoMod)
local exploradorMod = ReplicatedStorage:FindFirstChild("PC_ExploradorUI", true)
if not (exploradorMod and exploradorMod:IsA("ModuleScript")) then
	error("[ComputadorFocus] PC_ExploradorUI.luau não encontrado em ReplicatedStorage.")
end
local ExploradorUI = require(exploradorMod)

local remotes = ReplicatedStorage:WaitForChild("ComputadorRemotes")
local remoteSolicitarFoco = remotes:WaitForChild("SolicitarFocoPC") :: RemoteEvent
local remoteDesligarGabinete = remotes:WaitForChild("DesligarGabinetePC") :: RemoteEvent
local remoteFocar = remotes:WaitForChild("FocarComputador") :: RemoteEvent
local remoteDesligar = remotes:WaitForChild("DesligarComputador") :: RemoteEvent
local remoteVolume = remotes:WaitForChild("AjustarVolumePC") :: RemoteEvent
local remoteBrilho = remotes:WaitForChild("DefinirBrilhoPC") :: RemoteEvent
local remoteMusica = remotes:WaitForChild("DefinirMusicaPC") :: RemoteEvent
local remoteDefinirAlarme = remotes:WaitForChild("DefinirAlarmePC") :: RemoteEvent
local remoteCancelarAlarme = remotes:WaitForChild("CancelarAlarmePC") :: RemoteEvent
local remoteControleAlarme = remotes:WaitForChild("ControleAlarmePC") :: RemoteEvent
local remoteEstado = remotes:WaitForChild("AtualizarEstadoPC") :: RemoteEvent
local remoteIniciarDownload = remotes:WaitForChild("IniciarDownloadPC") :: RemoteEvent
local remoteCancelarDownload = remotes:WaitForChild("CancelarDownloadPC") :: RemoteEvent
local remoteDownloadsAtualizados = remotes:WaitForChild("DownloadsAtualizadosPC") :: RemoteEvent
local remoteConectarPendrive = remotes:WaitForChild("ConectarPendrivePC") :: RemoteEvent
local remoteCopiarPendrive = remotes:WaitForChild("CopiarArquivoPendrivePC") :: RemoteEvent
local remotePendriveAtualizado = remotes:WaitForChild("PendriveAtualizadoPC") :: RemoteEvent
local remoteBusca = remotes:WaitForChild("RegistrarBuscaPC") :: RemoteEvent
local remoteChatAtualizado = remotes:WaitForChild("ChatAtualizado") :: RemoteEvent
local rfEnviarChat = remotes:WaitForChild("EnviarMensagemChat") :: RemoteFunction
local rfObterChat = remotes:WaitForChild("ObterEstadoChat") :: RemoteFunction

-- Require seguro para PlayerModule (evita Unknown require no Luau LSP)
local controls: any = nil
task.spawn(function()
	local ok, mod = pcall(function()
		local ps = player:WaitForChild("PlayerScripts")
		local pm = ps:WaitForChild("PlayerModule", 10)
		if not pm then
			return nil
		end
		return (require :: any)(pm)
	end)
	if ok and mod and mod.GetControls then
		controls = mod:GetControls()
	end
end)

local TAG_PC = "ComputadorInterativo"
local NOMES_AUTO = {
	PC_Completo = true,
	Monitor_Duplo_Suporte = true,
	Notebook = true,
}

local DIST_INTERACAO = 8.5
local FOV_FOCO = 50
local TEMPO_ENTRADA = 0.50
local TEMPO_SAIDA = 0.28
local MARGEM_TELA = 1.12
local TECLA_SAIR = Enum.KeyCode.Q
local TECLA_DESLIGAR = Enum.KeyCode.X

local TECLAS_ANDAR = {
	[Enum.KeyCode.W] = true,
	[Enum.KeyCode.A] = true,
	[Enum.KeyCode.S] = true,
	[Enum.KeyCode.D] = true,
	[Enum.KeyCode.Up] = true,
	[Enum.KeyCode.Down] = true,
	[Enum.KeyCode.Left] = true,
	[Enum.KeyCode.Right] = true,
}

-- Helpers visuais
local function corner(parent: Instance, raio: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, raio)
	c.Parent = parent
end

local function stroke(parent: Instance, cor: Color3, transp: number, espessura: number?)
	local s = Instance.new("UIStroke")
	s.Color = cor
	s.Transparency = transp
	s.Thickness = espessura or 1
	s.Parent = parent
end

local function criarBotaoPlano(props: {
	parent: Instance,
	size: UDim2,
	pos: UDim2?,
	anchor: Vector2?,
	bg: Color3,
	bgTransp: number?,
	text: string,
	textColor: Color3?,
	textSize: number?,
	font: Enum.Font?,
	radius: number?,
	name: string?,
}): TextButton
	local b = Instance.new("TextButton")
	b.Name = props.name or "Botao"
	b.Size = props.size
	b.Position = props.pos or UDim2.new()
	b.AnchorPoint = props.anchor or Vector2.zero
	b.BackgroundColor3 = props.bg
	b.BackgroundTransparency = props.bgTransp or 0
	b.BorderSizePixel = 0
	b.Text = props.text
	b.TextColor3 = props.textColor or Color3.fromRGB(240, 244, 250)
	b.TextSize = props.textSize or 15
	b.Font = props.font or Enum.Font.GothamMedium
	b.AutoButtonColor = true
	b.Parent = props.parent
	if props.radius then
		corner(b, props.radius)
	end
	return b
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

local function ehPastaTemplate(inst: Instance): boolean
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

local function acharPCNoHit(inst: Instance?): Model?
	local atual = inst
	while atual and atual ~= Workspace do
		if atual:IsA("Model") then
			if (CollectionService:HasTag(atual, TAG_PC) or NOMES_AUTO[atual.Name]) and not ehPastaTemplate(atual) then
				return atual
			end
		end
		atual = atual.Parent
	end
	return nil
end

local function ehParteGabinete(inst: Instance): boolean
	return inst.Name == "Gabinete" or inst.Name == "Botao_Ligar" or string.sub(inst.Name, 1, 9) == "Gabinete_"
end

local function possuiPendrive(): boolean
	local function containerTem(container: Instance?): boolean
		if not container then return false end
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") and (item.Name == "Pendrive" or item:GetAttribute("ItemId") == "pendrive") then
				return true
			end
		end
		return false
	end
	return containerTem(player.Character) or containerTem(player:FindFirstChildOfClass("Backpack"))
end

-- HUD externo: pill de topo (não cobre a barra de tarefas) + indicador discreto de clique esquerdo
local function criarHudsExternos(): (ScreenGui, ScreenGui, TextLabel)
	local guiFoco = Instance.new("ScreenGui")
	guiFoco.Name = "ComputadorFocusHUD"
	guiFoco.ResetOnSpawn = false
	guiFoco.DisplayOrder = 25
	guiFoco.Enabled = false
	guiFoco.Parent = playerGui

	local instrucoes = Instance.new("TextLabel")
	instrucoes.AnchorPoint = Vector2.new(0.5, 0)
	instrucoes.Position = UDim2.new(0.5, 0, 0, 8)
	instrucoes.Size = UDim2.fromOffset(310, 22)
	instrucoes.BackgroundTransparency = 1
	instrucoes.Font = Enum.Font.GothamMedium
	instrucoes.TextSize = 12
	instrucoes.TextColor3 = Color3.fromRGB(245, 247, 250)
	instrucoes.Text = "Q / andar: sair   •   X: desligar"
	instrucoes.Parent = guiFoco

	local guiMira = Instance.new("ScreenGui")
	guiMira.Name = "ComputadorMiraHUD"
	guiMira.ResetOnSpawn = false
	guiMira.DisplayOrder = 10
	guiMira.Enabled = false
	guiMira.Parent = playerGui

	local miraPill = Instance.new("TextLabel")
	miraPill.AnchorPoint = Vector2.new(0.5, 0.5)
	miraPill.Position = UDim2.fromScale(0.5, 0.57)
	miraPill.Size = UDim2.fromOffset(210, 28)
	miraPill.BackgroundColor3 = Color3.fromRGB(38, 42, 50)
	miraPill.BackgroundTransparency = 0.16
	miraPill.BorderSizePixel = 0
	miraPill.Font = Enum.Font.GothamMedium
	miraPill.TextSize = 13
	miraPill.TextColor3 = Color3.fromRGB(238, 242, 248)
	miraPill.Text = "Clique para usar o PC"
	miraPill.Parent = guiMira
	corner(miraPill, 14)
	stroke(miraPill, Color3.fromRGB(130, 142, 160), 0.45, 1)

	return guiFoco, guiMira, miraPill
end

local hudFoco, hudMira, miraLabel = criarHudsExternos()

-- Geometria do visor
local function obterGeometriaTela(tela: BasePart)
	local guiPassiva = tela:FindFirstChild("TelaUI")
	local faceAttr = tela:GetAttribute("FaceTela")
	local face = (guiPassiva and guiPassiva:IsA("SurfaceGui") and guiPassiva.Face)
		or (typeof(faceAttr) == "string" and Enum.NormalId[faceAttr])
		or Enum.NormalId.Front

	local normalLocal = Vector3.FromNormalId(face)
	local normalMundo = tela.CFrame:VectorToWorldSpace(normalLocal).Unit

	local upBase = math.abs(normalMundo.Y) > 0.95 and Vector3.new(0, 0, -1) or Vector3.yAxis
	local rightBase = normalMundo:Cross(upBase).Unit
	local upDir = rightBase:Cross(normalMundo).Unit
	if upDir.Y < 0 then
		upDir = -upDir
	end
	local screenRight = (-normalMundo):Cross(upDir).Unit

	local cf = tela.CFrame
	local sx, sy, sz = tela.Size.X, tela.Size.Y, tela.Size.Z
	local largura = math.abs(cf.RightVector:Dot(screenRight)) * sx
		+ math.abs(cf.UpVector:Dot(screenRight)) * sy
		+ math.abs(cf.LookVector:Dot(screenRight)) * sz
	local altura = math.abs(cf.RightVector:Dot(upDir)) * sx
		+ math.abs(cf.UpVector:Dot(upDir)) * sy
		+ math.abs(cf.LookVector:Dot(upDir)) * sz
	local espessura = math.abs(cf.RightVector:Dot(normalMundo)) * sx
		+ math.abs(cf.UpVector:Dot(normalMundo)) * sy
		+ math.abs(cf.LookVector:Dot(normalMundo)) * sz

	return {
		face = face,
		normalMundo = normalMundo,
		screenRight = screenRight,
		upDir = upDir,
		largura = largura,
		altura = altura,
		espessura = espessura,
		planoOrigem = tela.Position + normalMundo * (espessura * 0.5),
	}
end

local function calcularCFrameFoco(modelo: Model, tela: BasePart, camera: Camera): CFrame
	local pontoCam = modelo:FindFirstChild("PontoCamera", true)
	if pontoCam and pontoCam:IsA("Attachment") then
		return pontoCam.WorldCFrame
	end

	local g = obterGeometriaTela(tela)
	local vp = camera.ViewportSize
	local aspect = vp.X / math.max(1, vp.Y)
	local tanV = math.tan(math.rad(FOV_FOCO * 0.5))
	local tanH = tanV * aspect

	local distV = (g.altura * 0.5) / tanV
	local distH = (g.largura * 0.5) / tanH
	local dist = math.clamp(math.max(distV, distH) * MARGEM_TELA, 0.95, 5.2)

	local posCam = g.planoOrigem + g.normalMundo * dist
	return CFrame.lookAt(posCam, g.planoOrigem, g.upDir)
end

-- Estado da sessão
local emFoco = false
local sessaoId = 0
local pcMirado: Model? = nil
local mirandoGabinete = false
local modeloAtual: Model? = nil
local osGuiAtual: SurfaceGui? = nil
local guiPassivaOculta: SurfaceGui? = nil
local tweenAtual: Tween? = nil
local conexoes: { RBXScriptConnection } = {}
local transparenciaSalva: { [BasePart]: number } = {}
local canQuerySalvo: { [BasePart]: boolean } = {}
local chatCache: { [string]: { any } } = {}
local atualizarChatGlobal: (() -> ())? = nil
local atualizarDownloadsGlobal: (() -> ())? = nil
local atualizarPendriveGlobal: ((boolean, { any }) -> ())? = nil
local atualizarExploradorGlobal: (() -> ())? = nil
local estadosPendrivePC: { [Model]: { conectado: boolean, arquivos: { any } } } = {}

for _, canal in ipairs(Conteudo.CHAT.CANAIS) do
	chatCache[canal.id] = {}
end

local camTipoAnt: Enum.CameraType = Enum.CameraType.Custom
local camSubjectAnt: Instance? = nil
local camCFrameAnt: CFrame? = nil
local fovAnt = 70
local mouseBehavAnt: Enum.MouseBehavior = Enum.MouseBehavior.Default
local mouseIconAnt = true

local function limparConexoes()
	for _, conn in ipairs(conexoes) do
		conn:Disconnect()
	end
	table.clear(conexoes)
end

local function cancelarTween()
	if tweenAtual then
		tweenAtual:Cancel()
		tweenAtual = nil
	end
end

local function ocultarPersonagemLocal(ocultar: boolean)
	if ocultar then
		table.clear(transparenciaSalva)
		local char = player.Character
		if not char then
			return
		end
		for _, desc in ipairs(char:GetDescendants()) do
			if desc:IsA("BasePart") then
				transparenciaSalva[desc] = desc.LocalTransparencyModifier
				desc.LocalTransparencyModifier = 1
			end
		end
	else
		for part, orig in pairs(transparenciaSalva) do
			if part.Parent then
				part.LocalTransparencyModifier = orig
			end
		end
		table.clear(transparenciaSalva)
	end
end

-- Corrige cliques bloqueados no Notebook/PC: apenas a peça Tela recebe raycast da SurfaceGui enquanto focado
local function ajustarCanQueryModelo(modelo: Model, tela: BasePart, ativar: boolean)
	if ativar then
		table.clear(canQuerySalvo)
		for _, desc in ipairs(modelo:GetDescendants()) do
			if desc:IsA("BasePart") then
				canQuerySalvo[desc] = desc.CanQuery
				desc.CanQuery = (desc == tela)
			end
		end
	else
		for part, orig in pairs(canQuerySalvo) do
			if part.Parent then
				part.CanQuery = orig
			end
		end
		table.clear(canQuerySalvo)
	end
end

local sairFoco: (boolean) -> ()

-- Constrói o desktop estilo Windows (tons cinza, barra inferior limpa, Bingle dropdown, Extras e What's Up)
local function construirWindowsOS(modelo: Model, tela: BasePart)
	local pendrivePopup: TextLabel? = nil
	local g = obterGeometriaTela(tela)
	local canvasH = 600
	local canvasW = math.clamp(math.floor(canvasH * (g.largura / math.max(0.1, g.altura)) + 0.5), 760, 1280)

	local osGui = Instance.new("SurfaceGui")
	osGui.Name = "TerrorOS_Interativo"
	osGui.Adornee = tela
	osGui.Face = g.face
	osGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	osGui.CanvasSize = Vector2.new(canvasW, canvasH)
	osGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	osGui.LightInfluence = 0
	osGui.Brightness = 1
	osGui.AlwaysOnTop = true
	osGui.ZOffset = 6
	osGui.Active = true
	osGui.ResetOnSpawn = false
	osGui.Parent = playerGui
	osGuiAtual = osGui

	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.fromRGB(64, 69, 78)
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Parent = osGui

	local grad = Instance.new("UIGradient")
	grad.Rotation = 135
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(80, 86, 96)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(58, 63, 72)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(66, 68, 78)),
	})
	grad.Parent = root

	local brilhoFundo = Instance.new("Frame")
	brilhoFundo.AnchorPoint = Vector2.new(0.5, 0.5)
	brilhoFundo.Position = UDim2.fromScale(0.58, 0.44)
	brilhoFundo.Size = UDim2.fromOffset(380, 380)
	brilhoFundo.BackgroundColor3 = Color3.fromRGB(165, 180, 205)
	brilhoFundo.BackgroundTransparency = 0.90
	brilhoFundo.BorderSizePixel = 0
	brilhoFundo.ZIndex = 1
	brilhoFundo.Parent = root
	corner(brilhoFundo, 190)

	local alturaTaskbar = 50
	local desktop = Instance.new("Frame")
	desktop.Name = "Desktop"
	desktop.Size = UDim2.new(1, 0, 1, -alturaTaskbar)
	desktop.BackgroundTransparency = 1
	desktop.ZIndex = 2
	desktop.Parent = root

	-- Estado local restaurado a partir do servidor
	local extrasPC = decodificarArray(modelo:GetAttribute("ExtrasJSON"))
	local appAberto = tostring(modelo:GetAttribute("AppAberto") or "desktop")
	if appAberto == "desktop" then
		appAberto = ""
	end
	local ultimoSiteId = tostring(modelo:GetAttribute("UltimoSiteId") or "")
	local ultimaBusca = tostring(modelo:GetAttribute("UltimaBusca") or "")
	local pastaAbertaId = tostring(modelo:GetAttribute("PastaAbertaId") or "")
	local extraAbertoId = tostring(modelo:GetAttribute("ExtraAbertoId") or "")
	local downloadsConcluidosLocal = decodificarArray(modelo:GetAttribute("DownloadsJSON"))
	local arquivosPendriveLocal: { any } = {}
	local pendriveConectadoLocal = false
	local arquivoTextoAtual: string? = nil
	local canalAtual = tostring(modelo:GetAttribute("ConversaAberta") or "geral")
	if not Conteudo.obterCanal(canalAtual) then
		canalAtual = "geral"
	end

	local duracaoAlarme = Conteudo.ALARME.DURACAO_PADRAO
	local arrastandoVolume = false
	local ultimoVolumeLocal = tonumber(modelo:GetAttribute("Volume")) or 70
	local ultimoNaoZero = math.max(10, ultimoVolumeLocal)
	local mutadoLocal = modelo:GetAttribute("Mutado") == true
	local menuIniciarAberto = false
	local popupVolAberto = false

	local janelas: { [string]: Frame } = {}
	local atualizarVolumeUI: () -> ()
	local atualizarAlarmeUI: () -> ()
	local atualizarMenuPopup: () -> ()
	local badgeWhatsUp: Frame? = nil

	local function sincronizarEstado(app: string)
		remoteEstado:FireServer(modelo, {
			app = (app == "" and "desktop" or app),
			siteId = ultimoSiteId,
			busca = ultimaBusca,
			pastaId = pastaAbertaId,
			extraId = extraAbertoId,
			canal = canalAtual,
		})
	end

	local function abrirApp(id: string)
		appAberto = id
		for nome, win in pairs(janelas) do
			win.Visible = (nome == id)
		end
		menuIniciarAberto = false
		popupVolAberto = false
		atualizarMenuPopup()
		if id == "whatsup" and badgeWhatsUp then
			badgeWhatsUp.Visible = false
		end
		sincronizarEstado(id)
	end

	-- Grade de ícones da Área de Trabalho (4 apps padrão + extras do PC em coluna 2)
	local function criarIconeDesktop(col: number, lin: number, corBadge: Color3, simbolo: string, rotulo: string, callback: () -> ()): (Frame, TextButton)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(102, 98)
		btn.Position = UDim2.fromOffset(18 + (col - 1) * 112, 18 + (lin - 1) * 108)
		btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		btn.BackgroundTransparency = 0.90
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.ZIndex = 3
		btn.Parent = desktop
		corner(btn, 10)

		local badge = Instance.new("Frame")
		badge.AnchorPoint = Vector2.new(0.5, 0)
		badge.Position = UDim2.new(0.5, 0, 0, 10)
		badge.Size = UDim2.fromOffset(48, 48)
		badge.BackgroundColor3 = corBadge
		badge.BorderSizePixel = 0
		badge.Parent = btn
		corner(badge, 12)

		local sym = Instance.new("TextLabel")
		sym.Size = UDim2.fromScale(1, 1)
		sym.BackgroundTransparency = 1
		sym.Font = Enum.Font.GothamBold
		sym.TextSize = 23
		sym.TextColor3 = Color3.new(1, 1, 1)
		sym.Text = simbolo
		sym.Parent = badge

		local lbl = Instance.new("TextLabel")
		lbl.AnchorPoint = Vector2.new(0.5, 1)
		lbl.Position = UDim2.new(0.5, 0, 1, -6)
		lbl.Size = UDim2.new(1, -6, 0, 30)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 12
		lbl.TextWrapped = true
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.TextColor3 = Color3.fromRGB(244, 247, 252)
		lbl.TextStrokeTransparency = 0.65
		lbl.Text = rotulo
		lbl.Parent = btn

		local notif = Instance.new("Frame")
		notif.AnchorPoint = Vector2.new(1, 0)
		notif.Position = UDim2.new(1, -18, 0, 6)
		notif.Size = UDim2.fromOffset(14, 14)
		notif.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
		notif.BorderSizePixel = 0
		notif.Visible = false
		notif.ZIndex = 5
		notif.Parent = btn
		corner(notif, 7)

		btn.Activated:Connect(callback)
		return notif, btn
	end

	-- Janelas estilo Windows em cinza grafite
	local function criarJanela(id: string, titulo: string, corIcone: Color3, simbolo: string): (Frame, TextLabel)
		local win = Instance.new("Frame")
		win.Name = "Win_" .. id
		win.AnchorPoint = Vector2.new(0.5, 0.5)
		win.Position = UDim2.fromScale(0.57, 0.5)
		win.Size = UDim2.new(0.76, 0, 0.87, 0)
		win.BackgroundColor3 = Color3.fromRGB(50, 54, 62)
		win.BorderSizePixel = 0
		win.Visible = false
		win.ClipsDescendants = true
		win.ZIndex = 10
		win.Parent = desktop
		corner(win, 12)
		stroke(win, Color3.fromRGB(118, 128, 144), 0.4, 1.5)

		local titleBar = Instance.new("Frame")
		titleBar.Size = UDim2.new(1, 0, 0, 42)
		titleBar.BackgroundColor3 = Color3.fromRGB(66, 71, 80)
		titleBar.BorderSizePixel = 0
		titleBar.Parent = win

		local ico = Instance.new("Frame")
		ico.AnchorPoint = Vector2.new(0, 0.5)
		ico.Position = UDim2.new(0, 12, 0.5, 0)
		ico.Size = UDim2.fromOffset(22, 22)
		ico.BackgroundColor3 = corIcone
		ico.BorderSizePixel = 0
		ico.Parent = titleBar
		corner(ico, 6)

		local icoTxt = Instance.new("TextLabel")
		icoTxt.Size = UDim2.fromScale(1, 1)
		icoTxt.BackgroundTransparency = 1
		icoTxt.Font = Enum.Font.GothamBold
		icoTxt.TextSize = 13
		icoTxt.TextColor3 = Color3.new(1, 1, 1)
		icoTxt.Text = simbolo
		icoTxt.Parent = ico

		local ttl = Instance.new("TextLabel")
		ttl.Position = UDim2.fromOffset(42, 0)
		ttl.Size = UDim2.new(1, -135, 1, 0)
		ttl.BackgroundTransparency = 1
		ttl.Font = Enum.Font.GothamMedium
		ttl.TextSize = 15
		ttl.TextXAlignment = Enum.TextXAlignment.Left
		ttl.TextTruncate = Enum.TextTruncate.AtEnd
		ttl.TextColor3 = Color3.fromRGB(240, 244, 250)
		ttl.Text = titulo
		ttl.Parent = titleBar

		local btnMin = criarBotaoPlano({
			parent = titleBar,
			size = UDim2.fromOffset(38, 30),
			pos = UDim2.new(1, -82, 0.5, 0),
			anchor = Vector2.new(0, 0.5),
			bg = Color3.fromRGB(82, 88, 98),
			text = "—",
			textSize = 14,
			radius = 6,
		})
		local btnFechar = criarBotaoPlano({
			parent = titleBar,
			size = UDim2.fromOffset(38, 30),
			pos = UDim2.new(1, -40, 0.5, 0),
			anchor = Vector2.new(0, 0.5),
			bg = Color3.fromRGB(168, 52, 56),
			text = "×",
			textSize = 18,
			radius = 6,
		})

		btnMin.Activated:Connect(function()
			abrirApp("")
		end)
		btnFechar.Activated:Connect(function()
			abrirApp("")
		end)

		local body = Instance.new("Frame")
		body.Name = "Body"
		body.Position = UDim2.fromOffset(0, 42)
		body.Size = UDim2.new(1, 0, 1, -42)
		body.BackgroundTransparency = 1
		body.Parent = win

		janelas[id] = win
		return body, ttl
	end

	-- Ícones padrão na coluna 1
	criarIconeDesktop(1, 1, Color3.fromRGB(37, 99, 235), "B", "Bingle Search", function()
		abrirApp("bingle")
	end)
	criarIconeDesktop(1, 2, Color3.fromRGB(217, 119, 6), "◷", "Relógio", function()
		abrirApp("relogio")
	end)
	criarIconeDesktop(1, 3, Color3.fromRGB(109, 40, 217), "♪", "Músicas", function()
		abrirApp("musicas")
	end)
	local notifWhatsUp = criarIconeDesktop(1, 4, Color3.fromRGB(22, 163, 74), "W", "What's Up", function()
		abrirApp("whatsup")
	end)
	notifWhatsUp.Visible = (modelo:GetAttribute("NaoLidoWhatsUp") == true)
	badgeWhatsUp = notifWhatsUp

	local function criarAppEmails(): Frame
		local badge = criarIconeDesktop(1, 5, Color3.fromRGB(180, 95, 55), "@", "E-mails", function()
			abrirApp("emails")
		end)
		local body = criarJanela("emails", "E-mails do laboratório", Color3.fromRGB(180, 95, 55), "@")
		local lista = Instance.new("ScrollingFrame")
		lista.Position = UDim2.fromOffset(10, 10)
		lista.Size = UDim2.new(0, 205, 1, -20)
		lista.BackgroundColor3 = Color3.fromRGB(38, 42, 50)
		lista.BorderSizePixel = 0
		lista.ScrollBarThickness = 4
		lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
		lista.CanvasSize = UDim2.new()
		lista.Parent = body
		corner(lista, 8)
		local listLayout = Instance.new("UIListLayout")
		listLayout.Padding = UDim.new(0, 5)
		listLayout.Parent = lista
		local details = Instance.new("Frame")
		details.Position = UDim2.new(0, 224, 0, 10)
		details.Size = UDim2.new(1, -234, 1, -20)
		details.BackgroundColor3 = Color3.fromRGB(38, 42, 50)
		details.BorderSizePixel = 0
		details.Parent = body
		corner(details, 8)
		local sender = Instance.new("TextLabel")
		sender.Position = UDim2.fromOffset(14, 12)
		sender.Size = UDim2.new(1, -28, 0, 24)
		sender.BackgroundTransparency = 1
		sender.Font = Enum.Font.GothamBold
		sender.TextSize = 14
		sender.TextXAlignment = Enum.TextXAlignment.Left
		sender.TextColor3 = Color3.fromRGB(235, 240, 248)
		sender.Parent = details
		local subject = Instance.new("TextLabel")
		subject.Position = UDim2.fromOffset(14, 42)
		subject.Size = UDim2.new(1, -28, 0, 42)
		subject.BackgroundTransparency = 1
		subject.Font = Enum.Font.GothamBold
		subject.TextSize = 18
		subject.TextWrapped = true
		subject.TextXAlignment = Enum.TextXAlignment.Left
		subject.TextColor3 = Color3.fromRGB(165, 205, 255)
		subject.Parent = details
		local date = Instance.new("TextLabel")
		date.Position = UDim2.fromOffset(14, 84)
		date.Size = UDim2.new(1, -28, 0, 18)
		date.BackgroundTransparency = 1
		date.Font = Enum.Font.Gotham
		date.TextSize = 11
		date.TextXAlignment = Enum.TextXAlignment.Left
		date.TextColor3 = Color3.fromRGB(155, 165, 180)
		date.Parent = details
		local content = Instance.new("TextLabel")
		content.Position = UDim2.fromOffset(14, 110)
		content.Size = UDim2.new(1, -28, 1, -166)
		content.BackgroundTransparency = 1
		content.Font = Enum.Font.Gotham
		content.TextSize = 14
		content.TextWrapped = true
		content.TextXAlignment = Enum.TextXAlignment.Left
		content.TextYAlignment = Enum.TextYAlignment.Top
		content.TextColor3 = Color3.fromRGB(225, 232, 242)
		content.Parent = details
		local attachment = criarBotaoPlano({
			parent = details,
			size = UDim2.new(1, -28, 0, 38),
			pos = UDim2.new(0, 14, 1, -48),
			bg = Color3.fromRGB(45, 93, 150),
			text = "Baixar anexo",
			textSize = 12,
			radius = 8,
		})
		attachment.Visible = false
		local anexoIdAtual: string? = nil
		local readIds = decodificarArray(modelo:GetAttribute("EmailsLidosJSON"))
		local function atualizarBadge()
			badge.Visible = #readIds < #Conteudo.EMAILS
		end
		local function selecionar(email: any, marcarComoLido: boolean)
			sender.Text = email.remetente
			subject.Text = email.assunto
			date.Text = email.data
			content.Text = email.corpo
			local file = email.anexoId and Conteudo.obterDownloadPorId(email.anexoId)
			anexoIdAtual = file and file.id or nil
			attachment.Visible = file ~= nil
			if file then
				attachment.Text = string.format("Baixar %s  •  %s", file.nomeArquivo, file.tamanhoLabel)
			end
			if marcarComoLido and not table.find(readIds, email.id) then
				table.insert(readIds, email.id)
				remoteEstado:FireServer(modelo, { emailId = email.id })
			end
			atualizarBadge()
		end
		local function atualizarLista()
			for _, child in ipairs(lista:GetChildren()) do
				if child:IsA("GuiObject") and child ~= listLayout then child:Destroy() end
			end
			for index, email in ipairs(Conteudo.EMAILS) do
				local button = criarBotaoPlano({
					parent = lista,
					size = UDim2.new(1, -8, 0, 58),
					bg = table.find(readIds, email.id) and Color3.fromRGB(48, 54, 64) or Color3.fromRGB(63, 76, 96),
					text = (table.find(readIds, email.id) and "  " or "● ")
						.. (email.anexoId and "📎 " or "")
						.. email.remetente .. "\n" .. email.assunto,
					textSize = 11,
					radius = 7,
				})
				button.LayoutOrder = index
				button.TextXAlignment = Enum.TextXAlignment.Left
				button.TextWrapped = true
				button.Activated:Connect(function() selecionar(email, true) end)
			end
		end
		attachment.Activated:Connect(function()
			if anexoIdAtual then remoteIniciarDownload:FireServer(modelo, anexoIdAtual) end
		end)
		table.insert(conexoes, modelo:GetAttributeChangedSignal("EmailsLidosJSON"):Connect(function()
			readIds = decodificarArray(modelo:GetAttribute("EmailsLidosJSON"))
			atualizarBadge()
			atualizarLista()
		end))
		atualizarBadge()
		atualizarLista()
		if Conteudo.EMAILS[1] then
			selecionar(Conteudo.EMAILS[1], false)
		end
		return badge
	end
	local _badgeEmails = criarAppEmails()
	criarIconeDesktop(3, 1, Color3.fromRGB(75, 96, 123), "▣", "Explorador", function()
		abrirApp("explorador")
	end)
	-- =====================================================================
	-- APP 1: BINGLE SEARCH (COM DROPDOWN DE PESQUISAS RECENTES POR PC)
	-- =====================================================================
	local bodyBingle = criarJanela("bingle", "Bingle Search — Intranet", Color3.fromRGB(37, 99, 235), "B")

	local logoBingle = Instance.new("TextLabel")
	logoBingle.AnchorPoint = Vector2.new(0.5, 0)
	logoBingle.Position = UDim2.new(0.5, 0, 0.22, 0)
	logoBingle.Size = UDim2.new(1, -48, 0, 48)
	logoBingle.BackgroundTransparency = 1
	logoBingle.Font = Enum.Font.GothamBlack
	logoBingle.TextSize = 32
	logoBingle.TextColor3 = Color3.fromRGB(130, 185, 255)
	logoBingle.Text = "Bingle"
	logoBingle.TextXAlignment = Enum.TextXAlignment.Center
	logoBingle.Parent = bodyBingle

	local buscaBox = Instance.new("TextBox")
	buscaBox.AnchorPoint = Vector2.new(0.5, 0)
	buscaBox.Position = UDim2.new(0.5, 0, 0.40, 0)
	buscaBox.Size = UDim2.new(0.62, 0, 0, 40)
	buscaBox.BackgroundColor3 = Color3.fromRGB(38, 42, 50)
	buscaBox.BorderSizePixel = 0
	buscaBox.ClearTextOnFocus = false
	buscaBox.Font = Enum.Font.Gotham
	buscaBox.TextSize = 15
	buscaBox.TextXAlignment = Enum.TextXAlignment.Left
	buscaBox.PlaceholderText = "Pesquisar no Bingle..."
	buscaBox.PlaceholderColor3 = Color3.fromRGB(152, 162, 178)
	buscaBox.TextColor3 = Color3.fromRGB(242, 246, 252)
	buscaBox.Text = ultimaBusca
	buscaBox.ZIndex = 4
	buscaBox.Parent = bodyBingle
	corner(buscaBox, 20)
	stroke(buscaBox, Color3.fromRGB(115, 128, 148), 0.35, 1)

	local padBusca = Instance.new("UIPadding")
	padBusca.PaddingLeft = UDim.new(0, 16)
	padBusca.PaddingRight = UDim.new(0, 12)
	padBusca.Parent = buscaBox

	local btnPesquisar = criarBotaoPlano({
		parent = bodyBingle,
		size = UDim2.fromOffset(122, 40),
		pos = UDim2.new(0.5, 0, 0.52, 0),
		anchor = Vector2.new(0.5, 0),
		bg = Color3.fromRGB(37, 99, 235),
		text = "Pesquisar",
		textSize = 15,
		radius = 20,
	})
	local dropdownSugestoes = Instance.new("Frame")
	dropdownSugestoes.Position = UDim2.new(0.5, 0, 0.40, 44)
	dropdownSugestoes.AnchorPoint = Vector2.new(0.5, 0)
	dropdownSugestoes.Size = UDim2.new(0.62, 0, 0, 132)
	dropdownSugestoes.BackgroundColor3 = Color3.fromRGB(38, 42, 50)
	dropdownSugestoes.BorderSizePixel = 0
	dropdownSugestoes.Visible = false
	dropdownSugestoes.ZIndex = 8
	dropdownSugestoes.Parent = bodyBingle
	corner(dropdownSugestoes, 10)
	local sugestoesLayout = Instance.new("UIListLayout")
	sugestoesLayout.Padding = UDim.new(0, 2)
	sugestoesLayout.Parent = dropdownSugestoes
	local renderizarBusca: (string, boolean) -> ()

	local listaRes = Instance.new("ScrollingFrame")
	listaRes.Position = UDim2.fromOffset(24, 148)
	listaRes.Size = UDim2.new(1, -48, 1, -162)
	listaRes.BackgroundTransparency = 1
	listaRes.BorderSizePixel = 0
	listaRes.ScrollBarThickness = 6
	listaRes.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listaRes.CanvasSize = UDim2.new()
	listaRes.Parent = bodyBingle
	listaRes.Visible = false

	local resLayout = Instance.new("UIListLayout")
	resLayout.Padding = UDim.new(0, 10)
	resLayout.Parent = listaRes

	local painelArtigo = Instance.new("Frame")
	painelArtigo.Position = UDim2.fromOffset(24, 148)
	painelArtigo.Size = UDim2.new(1, -48, 1, -162)
	painelArtigo.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
	painelArtigo.BorderSizePixel = 0
	painelArtigo.Visible = false
	painelArtigo.Parent = bodyBingle
	corner(painelArtigo, 10)
	stroke(painelArtigo, Color3.fromRGB(115, 126, 144), 0.5, 1)

	local btnVoltarRes = criarBotaoPlano({
		parent = painelArtigo,
		size = UDim2.fromOffset(102, 30),
		pos = UDim2.fromOffset(14, 12),
		bg = Color3.fromRGB(68, 76, 90),
		text = "← Voltar",
		textSize = 13,
		radius = 8,
	})
	local artTitulo = Instance.new("TextLabel")
	artTitulo.Position = UDim2.fromOffset(16, 48)
	artTitulo.Size = UDim2.new(1, -32, 0, 32)
	artTitulo.BackgroundTransparency = 1
	artTitulo.Font = Enum.Font.GothamBold
	artTitulo.TextSize = 19
	artTitulo.TextXAlignment = Enum.TextXAlignment.Left
	artTitulo.TextWrapped = true
	artTitulo.TextColor3 = Color3.fromRGB(165, 212, 255)
	artTitulo.Parent = painelArtigo

	local artUrl = Instance.new("TextLabel")
	artUrl.Position = UDim2.fromOffset(16, 80)
	artUrl.Size = UDim2.new(1, -190, 0, 20)
	artUrl.BackgroundTransparency = 1
	artUrl.Font = Enum.Font.Code
	artUrl.TextSize = 12
	artUrl.TextXAlignment = Enum.TextXAlignment.Left
	artUrl.TextColor3 = Color3.fromRGB(120, 220, 165)
	artUrl.Parent = painelArtigo

	local btnDownloadArtigo = criarBotaoPlano({
		parent = painelArtigo,
		size = UDim2.fromOffset(150, 28),
		pos = UDim2.new(1, -16, 0, 76),
		anchor = Vector2.new(1, 0),
		bg = Color3.fromRGB(37, 99, 235),
		text = "Baixar arquivo",
		textSize = 12,
		radius = 8,
	})
	btnDownloadArtigo.Visible = false
	btnDownloadArtigo.Activated:Connect(function()
		local artigo = Conteudo.buscarArtigoPorId(ultimoSiteId)
		if artigo and artigo.downloadId then
			remoteIniciarDownload:FireServer(modelo, artigo.downloadId)
		end
	end)

	local artCorpo = Instance.new("TextLabel")
	artCorpo.Position = UDim2.fromOffset(16, 112)
	artCorpo.Size = UDim2.new(1, -32, 1, -124)
	artCorpo.BackgroundTransparency = 1
	artCorpo.Font = Enum.Font.Gotham
	artCorpo.TextSize = 14
	artCorpo.TextXAlignment = Enum.TextXAlignment.Left
	artCorpo.TextYAlignment = Enum.TextYAlignment.Top
	artCorpo.TextWrapped = true
	artCorpo.TextColor3 = Color3.fromRGB(232, 238, 246)
	artCorpo.Parent = painelArtigo

	local function abrirArtigo(art: any, persistir: boolean)
		logoBingle.AnchorPoint = Vector2.new(0, 0)
		logoBingle.Position = UDim2.fromOffset(24, 10)
		logoBingle.Size = UDim2.new(1, -48, 0, 38)
		logoBingle.TextXAlignment = Enum.TextXAlignment.Left
		buscaBox.AnchorPoint = Vector2.zero
		buscaBox.Position = UDim2.fromOffset(24, 58)
		buscaBox.Size = UDim2.new(1, -162, 0, 40)
		btnPesquisar.Position = UDim2.new(1, -24, 0, 58)
		btnPesquisar.AnchorPoint = Vector2.new(1, 0)
		listaRes.Position = UDim2.fromOffset(24, 112)
		listaRes.Size = UDim2.new(1, -48, 1, -126)
		painelArtigo.Position = UDim2.fromOffset(24, 112)
		painelArtigo.Size = UDim2.new(1, -48, 1, -126)
		ultimoSiteId = art.id
		artTitulo.Text = art.titulo
		artUrl.Text = art.url
		artCorpo.Text = art.conteudo
		btnDownloadArtigo.Visible = typeof(art.downloadId) == "string"
		listaRes.Visible = false
		painelArtigo.Visible = true
		if persistir then
			sincronizarEstado(appAberto)
		end
	end

	btnVoltarRes.Activated:Connect(function()
		ultimoSiteId = ""
		painelArtigo.Visible = false
		listaRes.Visible = true
		sincronizarEstado(appAberto)
	end)

	renderizarBusca = function(termo: string, registrarNoServidor: boolean)
		dropdownSugestoes.Visible = false
		btnPesquisar.Visible = true
		logoBingle.AnchorPoint = Vector2.new(0, 0)
		logoBingle.Position = UDim2.fromOffset(24, 10)
		logoBingle.Size = UDim2.new(1, -48, 0, 38)
		logoBingle.TextXAlignment = Enum.TextXAlignment.Left
		buscaBox.AnchorPoint = Vector2.zero
		buscaBox.Position = UDim2.fromOffset(24, 58)
		buscaBox.Size = UDim2.new(1, -162, 0, 40)
		btnPesquisar.Position = UDim2.new(1, -24, 0, 58)
		btnPesquisar.AnchorPoint = Vector2.new(1, 0)
		ultimaBusca = termo
		ultimoSiteId = ""
		painelArtigo.Visible = false
		listaRes.Visible = true
		listaRes.Position = UDim2.fromOffset(24, 112)
		listaRes.Size = UDim2.new(1, -48, 1, -126)
		for _, ch in ipairs(listaRes:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end

		if registrarNoServidor then
			remoteBusca:FireServer(modelo, termo)
		end

		local achados = Conteudo.buscar(termo)
		if #achados == 0 then
			local vazio = Instance.new("TextLabel")
			vazio.Size = UDim2.new(1, -8, 0, 72)
			vazio.BackgroundTransparency = 1
			vazio.Font = Enum.Font.Gotham
			vazio.TextSize = 15
			vazio.TextWrapped = true
			vazio.TextColor3 = Color3.fromRGB(190, 200, 214)
			vazio.Text = "Nenhum resultado encontrado"
			vazio.Parent = listaRes
			return
		end

		for i, art in ipairs(achados) do
			local card = Instance.new("TextButton")
			card.LayoutOrder = i
			card.Size = UDim2.new(1, -8, 0, 82)
			card.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
			card.BorderSizePixel = 0
			card.Text = ""
			card.AutoButtonColor = true
			card.Parent = listaRes
			corner(card, 10)
			stroke(card, Color3.fromRGB(108, 120, 138), 0.5, 1)

			local t = Instance.new("TextLabel")
			t.Position = UDim2.fromOffset(14, 10)
			t.Size = UDim2.new(1, -28, 0, 24)
			t.BackgroundTransparency = 1
			t.Font = Enum.Font.GothamMedium
			t.TextSize = 16
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.TextTruncate = Enum.TextTruncate.AtEnd
			t.TextColor3 = Color3.fromRGB(145, 200, 255)
			t.Text = art.titulo
			t.Parent = card

			local u = Instance.new("TextLabel")
			u.Position = UDim2.fromOffset(14, 32)
			u.Size = UDim2.new(1, -28, 0, 16)
			u.BackgroundTransparency = 1
			u.Font = Enum.Font.Code
			u.TextSize = 11
			u.TextXAlignment = Enum.TextXAlignment.Left
			u.TextColor3 = Color3.fromRGB(115, 215, 160)
			u.Text = art.url
			u.Parent = card

			local r = Instance.new("TextLabel")
			r.Position = UDim2.fromOffset(14, 49)
			r.Size = UDim2.new(1, -28, 0, 28)
			r.BackgroundTransparency = 1
			r.Font = Enum.Font.Gotham
			r.TextSize = 12
			r.TextXAlignment = Enum.TextXAlignment.Left
			r.TextWrapped = true
			r.TextColor3 = Color3.fromRGB(205, 214, 226)
			r.Text = art.resumo
			r.Parent = card

			card.Activated:Connect(function()
				abrirArtigo(art, true)
			end)
		end
	end

	local function abrirSugestoes()
		for _, child in ipairs(dropdownSugestoes:GetChildren()) do
			if child:IsA("GuiObject") and child ~= sugestoesLayout then child:Destroy() end
		end
		for index, termo in ipairs(Conteudo.obterSugestoesBuscaAleatorias(4)) do
			local suggestion = criarBotaoPlano({
				parent = dropdownSugestoes,
				size = UDim2.new(1, -8, 0, 30),
				bg = Color3.fromRGB(48, 54, 64),
				text = "⌕  " .. termo,
				textSize = 13,
				radius = 6,
			})
			suggestion.LayoutOrder = index
			suggestion.ZIndex = 9
			suggestion.TextXAlignment = Enum.TextXAlignment.Left
			suggestion.Activated:Connect(function()
				buscaBox.Text = termo
				renderizarBusca(termo, true)
			end)
		end
		dropdownSugestoes.Visible = true
		btnPesquisar.Visible = false
	end

	buscaBox.Focused:Connect(abrirSugestoes)

	buscaBox.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			renderizarBusca(buscaBox.Text, true)
		else
			task.defer(function()
				dropdownSugestoes.Visible = false
				btnPesquisar.Visible = true
			end)
		end
	end)

	btnPesquisar.Activated:Connect(function()
		renderizarBusca(buscaBox.Text, true)
	end)

	if ultimaBusca ~= "" then
		renderizarBusca(ultimaBusca, false)
	end
	if ultimoSiteId ~= "" then
		local artSalvo = Conteudo.buscarArtigoPorId(ultimoSiteId)
		if artSalvo then
			abrirArtigo(artSalvo, false)
		end
	end

	-- =====================================================================
	-- APP 2: RELÓGIO & DESPERTADOR
	-- =====================================================================
	local bodyRelogio = criarJanela("relogio", "Despertador", Color3.fromRGB(217, 119, 6), "◷")
	local ringTimer = Instance.new("Frame")
	ringTimer.AnchorPoint = Vector2.new(0.5, 0)
	ringTimer.Position = UDim2.new(0.5, 0, 0, 30)
	ringTimer.Size = UDim2.fromOffset(204, 204)
	ringTimer.BackgroundColor3 = Color3.fromRGB(31, 37, 46)
	ringTimer.BorderSizePixel = 0
	ringTimer.Parent = bodyRelogio
	corner(ringTimer, 102)
	stroke(ringTimer, Color3.fromRGB(46, 155, 210), 0.1, 7)
	local displayTimer = Instance.new("TextLabel")
	displayTimer.AnchorPoint = Vector2.new(0.5, 0.5)
	displayTimer.Position = UDim2.fromScale(0.5, 0.5)
	displayTimer.Size = UDim2.new(1, -24, 0, 72)
	displayTimer.BackgroundTransparency = 1
	displayTimer.Font = Enum.Font.Code
	displayTimer.TextSize = 42
	displayTimer.TextColor3 = Color3.fromRGB(252, 228, 175)
	displayTimer.Text = "00:15"
	displayTimer.Parent = ringTimer
	local statusAlarme = Instance.new("TextLabel")
	statusAlarme.Position = UDim2.new(0, 20, 0, 246)
	statusAlarme.Size = UDim2.new(1, -40, 0, 28)
	statusAlarme.BackgroundTransparency = 1
	statusAlarme.Font = Enum.Font.GothamMedium
	statusAlarme.TextSize = 13
	statusAlarme.TextColor3 = Color3.fromRGB(210, 220, 234)
	statusAlarme.Text = "Nenhum temporizador configurado"
	statusAlarme.TextTruncate = Enum.TextTruncate.AtEnd
	statusAlarme.Parent = bodyRelogio
	local btnTimerStart = criarBotaoPlano({
		parent = bodyRelogio,
		size = UDim2.fromOffset(106, 38),
		pos = UDim2.new(0.5, -168, 0, 296),
		bg = Color3.fromRGB(0, 132, 108),
		text = "Iniciar",
		textSize = 13,
		font = Enum.Font.GothamBold,
		radius = 10,
	})
	local btnTimerEdit = criarBotaoPlano({
		parent = bodyRelogio,
		size = UDim2.fromOffset(86, 38),
		pos = UDim2.new(0.5, -45, 0, 296),
		bg = Color3.fromRGB(65, 81, 103),
		text = "Editar",
		textSize = 13,
		radius = 10,
	})
	local btnTimerCancel = criarBotaoPlano({
		parent = bodyRelogio,
		size = UDim2.fromOffset(92, 38),
		pos = UDim2.new(0.5, 53, 0, 296),
		bg = Color3.fromRGB(114, 65, 65),
		text = "Cancelar",
		textSize = 12,
		radius = 10,
	})
	local modalTimer = Instance.new("Frame")
	modalTimer.AnchorPoint = Vector2.new(0.5, 0.5)
	modalTimer.Position = UDim2.fromScale(0.5, 0.5)
	modalTimer.Size = UDim2.new(0.82, 0, 0, 310)
	modalTimer.BackgroundColor3 = Color3.fromRGB(30, 35, 43)
	modalTimer.BorderSizePixel = 0
	modalTimer.Visible = false
	modalTimer.ZIndex = 20
	modalTimer.Parent = bodyRelogio
	corner(modalTimer, 14)
	stroke(modalTimer, Color3.fromRGB(88, 102, 122), 0.25, 1)
	local modalTitle = Instance.new("TextLabel")
	modalTitle.Position = UDim2.fromOffset(18, 14)
	modalTitle.Size = UDim2.new(1, -36, 0, 30)
	modalTitle.BackgroundTransparency = 1
	modalTitle.Text = "Adicionar novo temporizador"
	modalTitle.TextColor3 = Color3.fromRGB(239, 243, 250)
	modalTitle.TextSize = 17
	modalTitle.Font = Enum.Font.GothamBold
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.ZIndex = 21
	modalTitle.Parent = modalTimer
	local timerFields = {}
	for index, unit in ipairs({ "MM", "SS" }) do
		local x = index == 1 and 36 or 166
		local field = Instance.new("TextBox")
		field.Position = UDim2.fromOffset(x, 100)
		field.Size = UDim2.fromOffset(86, 54)
		field.BackgroundColor3 = Color3.fromRGB(44, 51, 61)
		field.BorderSizePixel = 0
		field.ClearTextOnFocus = false
		field.Text = index == 1 and "00" or string.format("%02d", duracaoAlarme % 60)
		field.PlaceholderText = unit
		field.TextColor3 = Color3.fromRGB(248, 250, 255)
		field.TextSize = 28
		field.Font = Enum.Font.Code
		field.ZIndex = 21
		field.Parent = modalTimer
		corner(field, 8)
		table.insert(timerFields, field)
		local editandoNumero = false
		field:GetPropertyChangedSignal("Text"):Connect(function()
			if editandoNumero then return end
			local digits = string.sub(string.gsub(field.Text, "%D", ""), 1, 2)
			if digits ~= field.Text then
				editandoNumero = true
				field.Text = digits
				editandoNumero = false
			end
		end)
		local label = Instance.new("TextLabel")
		label.Position = UDim2.fromOffset(x, 72)
		label.Size = UDim2.fromOffset(86, 22)
		label.BackgroundTransparency = 1
		label.Text = unit
		label.TextColor3 = Color3.fromRGB(169, 180, 195)
		label.TextSize = 12
		label.Font = Enum.Font.GothamMedium
		label.ZIndex = 21
		label.Parent = modalTimer
		local up = criarBotaoPlano({ parent = modalTimer, size = UDim2.fromOffset(34, 26), pos = UDim2.fromOffset(x + 26, 42), bg = Color3.fromRGB(55, 67, 82), text = "^", textSize = 16, radius = 6 })
		up.ZIndex = 21
		local down = criarBotaoPlano({ parent = modalTimer, size = UDim2.fromOffset(34, 26), pos = UDim2.fromOffset(x + 26, 158), bg = Color3.fromRGB(55, 67, 82), text = "v", textSize = 15, radius = 6 })
		down.ZIndex = 21
		local fieldIndex = index
		up.Activated:Connect(function()
			local current = tonumber(timerFields[fieldIndex].Text) or 0
			timerFields[fieldIndex].Text = string.format("%02d", math.min(fieldIndex == 1 and 99 or 59, current + 1))
		end)
		down.Activated:Connect(function()
			local current = tonumber(timerFields[fieldIndex].Text) or 0
			timerFields[fieldIndex].Text = string.format("%02d", math.max(0, current - 1))
		end)
		field.FocusLost:Connect(function()
			local digits = string.gsub(field.Text, "%D", "")
			field.Text = string.format("%02d", math.clamp(tonumber(digits) or 0, 0, fieldIndex == 1 and 99 or 59))
		end)
	end
	local timerColon = Instance.new("TextLabel")
	timerColon.Position = UDim2.fromOffset(128, 104)
	timerColon.Size = UDim2.fromOffset(28, 44)
	timerColon.BackgroundTransparency = 1
	timerColon.Text = ":"
	timerColon.TextColor3 = Color3.fromRGB(230, 235, 244)
	timerColon.TextSize = 30
	timerColon.Font = Enum.Font.Code
	timerColon.ZIndex = 21
	timerColon.Parent = modalTimer
	local timerLabel = Instance.new("TextBox")
	timerLabel.Position = UDim2.fromOffset(24, 204)
	timerLabel.Size = UDim2.new(1, -48, 0, 36)
	timerLabel.BackgroundColor3 = Color3.fromRGB(44, 51, 61)
	timerLabel.BorderSizePixel = 0
	timerLabel.ClearTextOnFocus = false
	timerLabel.Text = "Alarme (1)"
	timerLabel.PlaceholderText = "Rótulo"
	timerLabel.TextColor3 = Color3.fromRGB(240, 244, 250)
	timerLabel.TextSize = 14
	timerLabel.Font = Enum.Font.Gotham
	timerLabel.ZIndex = 21
	timerLabel.Parent = modalTimer
	corner(timerLabel, 8)
	local saveTimer = criarBotaoPlano({ parent = modalTimer, size = UDim2.new(0.46, -8, 0, 38), pos = UDim2.new(0, 18, 1, -52), bg = Color3.fromRGB(38, 111, 190), text = "Salvar", textSize = 14, radius = 8 })
	saveTimer.ZIndex = 21
	local cancelTimer = criarBotaoPlano({ parent = modalTimer, size = UDim2.new(0.46, -8, 0, 38), pos = UDim2.new(1, -18, 1, -52), anchor = Vector2.new(1, 0), bg = Color3.fromRGB(78, 84, 94), text = "Cancelar", textSize = 14, radius = 8 })
	cancelTimer.ZIndex = 21
	local function abrirModalTimer()
		local initialSeconds = duracaoAlarme
		if modelo:GetAttribute("AlarmeAtivo") == true then
			initialSeconds = math.max(1, math.ceil((tonumber(modelo:GetAttribute("AlarmeAlvo")) or Workspace:GetServerTimeNow()) - Workspace:GetServerTimeNow()))
		elseif modelo:GetAttribute("AlarmePausado") == true then
			initialSeconds = math.max(1, tonumber(modelo:GetAttribute("AlarmeRestante")) or duracaoAlarme)
		end
		timerFields[1].Text = string.format("%02d", math.floor(initialSeconds / 60))
		timerFields[2].Text = string.format("%02d", initialSeconds % 60)
		timerLabel.Text = tostring(modelo:GetAttribute("AlarmeRotulo") or "Alarme (1)")
		modalTimer.Visible = true
	end
	btnTimerEdit.Activated:Connect(abrirModalTimer)
	saveTimer.Activated:Connect(function()
		local mm = tonumber(timerFields[1].Text)
		local ss = tonumber(timerFields[2].Text)
		local total = mm and ss and mm * 60 + ss
		if not total or total < Conteudo.ALARME.DURACAO_MIN or total > Conteudo.ALARME.DURACAO_MAX then
			statusAlarme.Text = "Use um tempo entre 00:05 e 05:00."
			return
		end
		duracaoAlarme = total
		remoteDefinirAlarme:FireServer(modelo, total, timerLabel.Text)
		modalTimer.Visible = false
	end)
	cancelTimer.Activated:Connect(function() modalTimer.Visible = false end)
	btnTimerStart.Activated:Connect(function()
		if modelo:GetAttribute("AlarmeAtivo") == true then
			remoteControleAlarme:FireServer(modelo, "pausar")
		elseif modelo:GetAttribute("AlarmePausado") == true then
			remoteControleAlarme:FireServer(modelo, "iniciar")
		else
			abrirModalTimer()
		end
	end)
	btnTimerCancel.Activated:Connect(function() remoteCancelarAlarme:FireServer(modelo) end)

	local bodyMusicas = criarJanela("musicas", "Música / Rádio", Color3.fromRGB(109, 40, 217), "♪")
	local musicaTitulo = Instance.new("TextLabel")
	musicaTitulo.Position = UDim2.fromOffset(24, 34)
	musicaTitulo.Size = UDim2.new(1, -48, 0, 42)
	musicaTitulo.BackgroundTransparency = 1
	musicaTitulo.Font = Enum.Font.GothamBold
	musicaTitulo.TextSize = 22
	musicaTitulo.TextColor3 = Color3.fromRGB(238, 230, 255)
	musicaTitulo.Text = "Rádio do laboratório"
	musicaTitulo.Parent = bodyMusicas
	local musicaEfeito = Instance.new("TextLabel")
	musicaEfeito.Position = UDim2.fromOffset(24, 82)
	musicaEfeito.Size = UDim2.new(1, -48, 0, 58)
	musicaEfeito.BackgroundTransparency = 1
	musicaEfeito.Font = Enum.Font.Gotham
	musicaEfeito.TextSize = 14
	musicaEfeito.TextWrapped = true
	musicaEfeito.TextXAlignment = Enum.TextXAlignment.Left
	musicaEfeito.TextColor3 = Color3.fromRGB(190, 200, 214)
	musicaEfeito.Text = Conteudo.MUSICAS[1] and Conteudo.MUSICAS[1].efeito or ""
	musicaEfeito.Parent = bodyMusicas
	local musicaSelect = Instance.new("TextButton")
	musicaSelect.Position = UDim2.fromOffset(24, 150)
	musicaSelect.Size = UDim2.new(1, -48, 0, 42)
	musicaSelect.BackgroundColor3 = Color3.fromRGB(54, 58, 70)
	musicaSelect.BorderSizePixel = 0
	musicaSelect.TextColor3 = Color3.fromRGB(238, 244, 252)
	musicaSelect.TextSize = 14
	musicaSelect.Font = Enum.Font.GothamMedium
	musicaSelect.Text = Conteudo.MUSICAS[1] and Conteudo.MUSICAS[1].nome or "Estação"
	musicaSelect.Parent = bodyMusicas
	corner(musicaSelect, 10)
	local musicaPlay = criarBotaoPlano({
		parent = bodyMusicas,
		size = UDim2.fromOffset(150, 44),
		pos = UDim2.new(0.5, 0, 0, 214),
		anchor = Vector2.new(0.5, 0),
		bg = Color3.fromRGB(109, 40, 217),
		text = "Ligar",
		textSize = 15,
		radius = 12,
	})
	local musicaId = tostring(modelo:GetAttribute("MusicaEstacao") or (Conteudo.MUSICAS[1] and Conteudo.MUSICAS[1].id) or "")
	local function selecionarMusica(incrementar: boolean)
		local index = 1
		for i, station in ipairs(Conteudo.MUSICAS) do
			if station.id == musicaId then
				index = i
				break
			end
		end
		if incrementar and #Conteudo.MUSICAS > 0 then
			index = index % #Conteudo.MUSICAS + 1
		end
		local station = Conteudo.MUSICAS[index]
		if station then
			musicaId = station.id
			musicaTitulo.Text = station.nome
			musicaSelect.Text = station.nome .. "  •  trocar estação"
			musicaEfeito.Text = station.efeito
				.. (station.soundId == "" and "\nÁudio da estação não configurado." or "")
				.. (modelo:GetAttribute("MusicaLigada") == true and "\nEfeito ativo neste PC." or "")
		end
	end
	musicaSelect.Activated:Connect(function() selecionarMusica(true) end)
	musicaPlay.Activated:Connect(function()
		local ativa = modelo:GetAttribute("MusicaLigada") == true
		remoteMusica:FireServer(modelo, not ativa, musicaId)
		musicaPlay.Text = ativa and "Ligar" or "Pausar"
		selecionarMusica(false)
	end)
	selecionarMusica(false)
	musicaPlay.Text = modelo:GetAttribute("MusicaLigada") == true and "Pausar" or "Ligar"
	table.insert(conexoes, modelo:GetAttributeChangedSignal("MusicaLigada"):Connect(function()
		musicaPlay.Text = modelo:GetAttribute("MusicaLigada") == true and "Pausar" or "Ligar"
		selecionarMusica(false)
	end))

	-- =====================================================================
	-- APP 4: WHAT'S UP (CONVERSAS + BASE MULTIPLAYER)
	-- =====================================================================
	local bodyChat = criarJanela("whatsup", "What's Up — Mensagens", Color3.fromRGB(22, 163, 74), "W")

	local colCanais = Instance.new("Frame")
	colCanais.Size = UDim2.new(0, 200, 1, 0)
	colCanais.BackgroundColor3 = Color3.fromRGB(17, 27, 33)
	colCanais.BorderSizePixel = 0
	colCanais.Parent = bodyChat

	local titCanais = Instance.new("TextLabel")
	titCanais.Position = UDim2.fromOffset(12, 12)
	titCanais.Size = UDim2.new(1, -24, 0, 22)
	titCanais.BackgroundTransparency = 1
	titCanais.Font = Enum.Font.GothamBold
	titCanais.TextSize = 13
	titCanais.TextXAlignment = Enum.TextXAlignment.Left
	titCanais.TextColor3 = Color3.fromRGB(190, 204, 220)
	titCanais.Text = "WhatsApp"
	titCanais.Parent = colCanais

	local painelMsgs = Instance.new("Frame")
	painelMsgs.Position = UDim2.fromOffset(200, 0)
	painelMsgs.Size = UDim2.new(1, -200, 1, 0)
	painelMsgs.BackgroundColor3 = Color3.fromRGB(11, 20, 26)
	painelMsgs.BackgroundTransparency = 1
	painelMsgs.Parent = bodyChat

	local lblCanalHeader = Instance.new("TextLabel")
	lblCanalHeader.Position = UDim2.fromOffset(56, 7)
	lblCanalHeader.Size = UDim2.new(1, -70, 0, 22)
	lblCanalHeader.BackgroundTransparency = 1
	lblCanalHeader.Font = Enum.Font.GothamBold
	lblCanalHeader.TextSize = 15
	lblCanalHeader.TextXAlignment = Enum.TextXAlignment.Left
	lblCanalHeader.TextColor3 = Color3.fromRGB(232, 238, 242)
	lblCanalHeader.Parent = painelMsgs
	local chatAvatar = Instance.new("Frame")
	chatAvatar.Position = UDim2.fromOffset(12, 6)
	chatAvatar.Size = UDim2.fromOffset(36, 36)
	chatAvatar.BackgroundColor3 = Color3.fromRGB(0, 132, 108)
	chatAvatar.BorderSizePixel = 0
	chatAvatar.Parent = painelMsgs
	corner(chatAvatar, 18)
	local avatarLabel = Instance.new("TextLabel")
	avatarLabel.Size = UDim2.fromScale(1, 1)
	avatarLabel.BackgroundTransparency = 1
	avatarLabel.Text = "G"
	avatarLabel.TextColor3 = Color3.fromRGB(240, 250, 246)
	avatarLabel.Font = Enum.Font.GothamBold
	avatarLabel.TextSize = 16
	avatarLabel.Parent = chatAvatar
	local chatSubtitle = Instance.new("TextLabel")
	chatSubtitle.Position = UDim2.fromOffset(56, 26)
	chatSubtitle.Size = UDim2.new(1, -70, 0, 16)
	chatSubtitle.BackgroundTransparency = 1
	chatSubtitle.Text = "mensagens da equipe"
	chatSubtitle.TextColor3 = Color3.fromRGB(146, 160, 168)
	chatSubtitle.TextSize = 10
	chatSubtitle.Font = Enum.Font.Gotham
	chatSubtitle.TextXAlignment = Enum.TextXAlignment.Left
	chatSubtitle.Parent = painelMsgs

	local scrollMsgs = Instance.new("ScrollingFrame")
	scrollMsgs.Position = UDim2.fromOffset(0, 48)
	scrollMsgs.Size = UDim2.new(1, 0, 1, -126)
	scrollMsgs.BackgroundColor3 = Color3.fromRGB(11, 20, 26)
	scrollMsgs.BorderSizePixel = 0
	scrollMsgs.ScrollBarThickness = 6
	scrollMsgs.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollMsgs.CanvasSize = UDim2.new()
	scrollMsgs.Parent = painelMsgs
	corner(scrollMsgs, 10)

	local msgsPad = Instance.new("UIPadding")
	msgsPad.PaddingTop = UDim.new(0, 8)
	msgsPad.PaddingBottom = UDim.new(0, 8)
	msgsPad.PaddingLeft = UDim.new(0, 8)
	msgsPad.PaddingRight = UDim.new(0, 8)
	msgsPad.Parent = scrollMsgs

	local msgsLayout = Instance.new("UIListLayout")
	msgsLayout.Padding = UDim.new(0, 6)
	msgsLayout.Parent = scrollMsgs

	local lblChatAviso = Instance.new("TextLabel")
	lblChatAviso.Position = UDim2.new(0, 14, 1, -72)
	lblChatAviso.Size = UDim2.new(1, -28, 0, 18)
	lblChatAviso.BackgroundTransparency = 1
	lblChatAviso.Font = Enum.Font.Gotham
	lblChatAviso.TextSize = 11
	lblChatAviso.TextXAlignment = Enum.TextXAlignment.Left
	lblChatAviso.TextColor3 = Color3.fromRGB(252, 180, 170)
	lblChatAviso.Text = ""
	lblChatAviso.Parent = painelMsgs

	local chatBox = Instance.new("TextBox")
	chatBox.Position = UDim2.new(0, 14, 1, -52)
	chatBox.Size = UDim2.new(1, -118, 0, 38)
	chatBox.BackgroundColor3 = Color3.fromRGB(32, 44, 51)
	chatBox.BorderSizePixel = 0
	chatBox.ClearTextOnFocus = false
	chatBox.Font = Enum.Font.Gotham
	chatBox.TextSize = 13
	chatBox.TextXAlignment = Enum.TextXAlignment.Left
	chatBox.PlaceholderText = "Escreva uma mensagem..."
	chatBox.PlaceholderColor3 = Color3.fromRGB(152, 162, 178)
	chatBox.TextColor3 = Color3.fromRGB(240, 244, 250)
	chatBox.Text = ""
	chatBox.Parent = painelMsgs
	corner(chatBox, 8)
	stroke(chatBox, Color3.fromRGB(71, 84, 92), 0.45, 1)

	local padChat = Instance.new("UIPadding")
	padChat.PaddingLeft = UDim.new(0, 10)
	padChat.PaddingRight = UDim.new(0, 8)
	padChat.Parent = chatBox

	local btnEnviarChat = criarBotaoPlano({
		parent = painelMsgs,
		size = UDim2.fromOffset(86, 36),
		pos = UDim2.new(1, -14, 1, -50),
		anchor = Vector2.new(1, 0),
		bg = Color3.fromRGB(0, 168, 132),
		text = "Enviar",
		textSize = 13,
		font = Enum.Font.GothamBold,
		radius = 8,
	})

	local botoesCanal: { [string]: TextButton } = {}

	local function renderizarChat()
		local canal = Conteudo.obterCanal(canalAtual) or Conteudo.CHAT.CANAIS[1]
		lblCanalHeader.Text = canal.nome
		local lastMessage = (chatCache[canalAtual] or {})[#(chatCache[canalAtual] or {})]
		if lastMessage then
			chatSubtitle.Text = tostring(lastMessage.autor) .. ": " .. string.sub(tostring(lastMessage.texto), 1, 44)
		else
			chatSubtitle.Text = canal.descricao
		end
		for cid, btn in pairs(botoesCanal) do
			btn.BackgroundColor3 = (cid == canalAtual) and Color3.fromRGB(43, 62, 70) or Color3.fromRGB(32, 44, 51)
			local messages = chatCache[cid] or {}
			local last = messages[#messages]
			local previewLabel = btn:FindFirstChild("Preview")
			local timeLabel = btn:FindFirstChild("Time")
			local unread = btn:FindFirstChild("UnreadBadge")
			if previewLabel and previewLabel:IsA("TextLabel") then
				previewLabel.Text = last and (tostring(last.autor) .. ": " .. tostring(last.texto)) or "Toque para conversar"
			end
			if timeLabel and timeLabel:IsA("TextLabel") then
				timeLabel.Text = last and tostring(last.hora) or ""
			end
			if unread and unread:IsA("TextLabel") then
				unread.Visible = modelo:GetAttribute("NaoLidoWhatsUp") == true and appAberto ~= "whatsup"
			end
		end

		for _, ch in ipairs(scrollMsgs:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end

		local lista = chatCache[canalAtual] or {}
		if #lista == 0 then
			local vazio = Instance.new("TextLabel")
			vazio.Size = UDim2.new(1, -8, 0, 48)
			vazio.BackgroundTransparency = 1
			vazio.Font = Enum.Font.Gotham
			vazio.TextSize = 13
			vazio.TextWrapped = true
			vazio.TextColor3 = Color3.fromRGB(172, 184, 200)
			vazio.Text = "Nenhuma mensagem neste canal ainda. Diga algo para a equipe!"
			vazio.Parent = scrollMsgs
			return
		end

		for i, msg in ipairs(lista) do
			local ehMeu = (msg.userId == player.UserId)
			local bolha = Instance.new("Frame")
			bolha.LayoutOrder = i
			bolha.Position = UDim2.new(ehMeu and 1 or 0, ehMeu and -4 or 4, 0, 0)
			bolha.AnchorPoint = Vector2.new(ehMeu and 1 or 0, 0)
			bolha.Size = UDim2.new(0.82, -8, 0, 0)
			bolha.AutomaticSize = Enum.AutomaticSize.Y
			bolha.BackgroundColor3 = ehMeu and Color3.fromRGB(0, 92, 75) or Color3.fromRGB(32, 44, 51)
			bolha.BorderSizePixel = 0
			bolha.Parent = scrollMsgs
			corner(bolha, 8)

			local bp = Instance.new("UIPadding")
			bp.PaddingTop = UDim.new(0, 6)
			bp.PaddingBottom = UDim.new(0, 6)
			bp.PaddingLeft = UDim.new(0, 10)
			bp.PaddingRight = UDim.new(0, 10)
			bp.Parent = bolha

			local bl = Instance.new("UIListLayout")
			bl.Padding = UDim.new(0, 2)
			bl.Parent = bolha

			local meta = Instance.new("TextLabel")
			meta.Size = UDim2.new(1, 0, 0, 15)
			meta.BackgroundTransparency = 1
			meta.Font = Enum.Font.GothamBold
			meta.TextSize = 11
			meta.TextXAlignment = Enum.TextXAlignment.Left
			meta.TextColor3 = ehMeu and Color3.fromRGB(191, 224, 214) or Color3.fromRGB(87, 190, 166)
			meta.Text = ehMeu and "" or tostring(msg.autor)
			meta.Parent = bolha

			local txt = Instance.new("TextLabel")
			txt.Size = UDim2.new(1, 0, 0, 0)
			txt.AutomaticSize = Enum.AutomaticSize.Y
			txt.BackgroundTransparency = 1
			txt.Font = Enum.Font.Gotham
			txt.TextSize = 13
			txt.TextWrapped = true
			txt.TextXAlignment = Enum.TextXAlignment.Left
			txt.TextColor3 = Color3.fromRGB(240, 244, 250)
			txt.Text = tostring(msg.texto)
			txt.Parent = bolha
			local time = Instance.new("TextLabel")
			time.Size = UDim2.new(1, 0, 0, 13)
			time.BackgroundTransparency = 1
			time.Font = Enum.Font.Gotham
			time.TextSize = 9
			time.TextXAlignment = Enum.TextXAlignment.Right
			time.TextColor3 = Color3.fromRGB(160, 181, 178)
			time.Text = tostring(msg.hora)
			time.Parent = bolha
		end

		task.defer(function()
			if scrollMsgs.Parent then
				scrollMsgs.CanvasPosition = Vector2.new(0, math.max(0, scrollMsgs.AbsoluteCanvasSize.Y))
			end
		end)
	end

	for i, canal in ipairs(Conteudo.CHAT.CANAIS) do
		local b = criarBotaoPlano({
			parent = colCanais,
			size = UDim2.new(1, -12, 0, 66),
			pos = UDim2.fromOffset(6, 42 + (i - 1) * 68),
			bg = Color3.fromRGB(32, 44, 51),
			text = "",
			textSize = 13,
			radius = 5,
		})
		local avatar = Instance.new("Frame")
		avatar.Position = UDim2.fromOffset(8, 10)
		avatar.Size = UDim2.fromOffset(42, 42)
		avatar.BackgroundColor3 = Color3.fromRGB(0, 132, 108)
		avatar.BorderSizePixel = 0
		avatar.Parent = b
		corner(avatar, 21)
		local avatarText = Instance.new("TextLabel")
		avatarText.Size = UDim2.fromScale(1, 1)
		avatarText.BackgroundTransparency = 1
		avatarText.Text = "G"
		avatarText.TextColor3 = Color3.fromRGB(240, 250, 246)
		avatarText.Font = Enum.Font.GothamBold
		avatarText.TextSize = 15
		avatarText.Parent = avatar
		local title = Instance.new("TextLabel")
		title.Position = UDim2.fromOffset(58, 9)
		title.Size = UDim2.new(1, -66, 0, 19)
		title.BackgroundTransparency = 1
		title.Text = canal.nome
		title.TextColor3 = Color3.fromRGB(230, 238, 242)
		title.TextSize = 13
		title.Font = Enum.Font.GothamMedium
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Parent = b
		local preview = Instance.new("TextLabel")
		preview.Name = "Preview"
		preview.Position = UDim2.fromOffset(58, 32)
		preview.Size = UDim2.new(1, -66, 0, 18)
		preview.BackgroundTransparency = 1
		preview.Text = "Toque para conversar"
		preview.TextTruncate = Enum.TextTruncate.AtEnd
		preview.TextColor3 = Color3.fromRGB(151, 167, 174)
		preview.TextSize = 10
		preview.Font = Enum.Font.Gotham
		preview.TextXAlignment = Enum.TextXAlignment.Left
		preview.Parent = b
		local timeLabel = Instance.new("TextLabel")
		timeLabel.Name = "Time"
		timeLabel.Position = UDim2.new(1, -48, 0, 7)
		timeLabel.Size = UDim2.fromOffset(42, 14)
		timeLabel.BackgroundTransparency = 1
		timeLabel.Text = ""
		timeLabel.TextColor3 = Color3.fromRGB(143, 161, 168)
		timeLabel.TextSize = 9
		timeLabel.Font = Enum.Font.Gotham
		timeLabel.TextXAlignment = Enum.TextXAlignment.Right
		timeLabel.Parent = b
		local unread = Instance.new("TextLabel")
		unread.Name = "UnreadBadge"
		unread.Position = UDim2.new(1, -31, 0, 43)
		unread.Size = UDim2.fromOffset(16, 16)
		unread.BackgroundColor3 = Color3.fromRGB(0, 168, 132)
		unread.Text = "1"
		unread.TextColor3 = Color3.fromRGB(245, 255, 250)
		unread.TextSize = 9
		unread.Font = Enum.Font.GothamBold
		unread.Visible = false
		unread.Parent = b
		corner(unread, 8)
		botoesCanal[canal.id] = b
		b.Activated:Connect(function()
			canalAtual = canal.id
			lblChatAviso.Text = ""
			renderizarChat()
			sincronizarEstado(appAberto)
		end)
	end

	local enviando = false
	local function dispararMensagem()
		if enviando then
			return
		end
		local texto = chatBox.Text
		if string.gsub(texto, "%s+", "") == "" then
			return
		end
		enviando = true
		lblChatAviso.Text = "Enviando..."
		task.spawn(function()
			local ok, errMsg = rfEnviarChat:InvokeServer(modelo, canalAtual, texto)
			enviando = false
			if not lblChatAviso.Parent then
				return
			end
			if ok then
				chatBox.Text = ""
				lblChatAviso.Text = ""
			else
				lblChatAviso.Text = typeof(errMsg) == "string" and errMsg or "Falha ao enviar."
			end
		end)
	end

	btnEnviarChat.Activated:Connect(dispararMensagem)
	chatBox.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed then
			dispararMensagem()
		end
	end)

	atualizarChatGlobal = renderizarChat
	renderizarChat()
	task.spawn(function()
		local ok, hist = pcall(function()
			return rfObterChat:InvokeServer()
		end)
		if ok and typeof(hist) == "table" and osGui.Parent then
			chatCache = hist
			renderizarChat()
		end
	end)

	-- =====================================================================
	-- ARQUIVOS EXTRAS (PASTA E BLOCO DE NOTAS .TXT — 30% POR PC)
	-- =====================================================================
	local bodyPasta, tituloPasta = criarJanela("pasta", "Pasta", Color3.fromRGB(202, 138, 4), "▤")
	local gridPasta = Instance.new("Frame")
	gridPasta.Position = UDim2.fromOffset(20, 20)
	gridPasta.Size = UDim2.new(1, -40, 1, -40)
	gridPasta.BackgroundTransparency = 1
	gridPasta.Parent = bodyPasta

	local pastaLayout = Instance.new("UIListLayout")
	pastaLayout.Padding = UDim.new(0, 10)
	pastaLayout.Parent = gridPasta

	local bodyTxt, tituloTxt = criarJanela("txt", "Bloco de Notas", Color3.fromRGB(100, 116, 139), "≡")
	local btnVoltarPasta = criarBotaoPlano({
		parent = bodyTxt,
		size = UDim2.fromOffset(145, 30),
		pos = UDim2.fromOffset(18, 12),
		bg = Color3.fromRGB(70, 78, 92),
		text = "← Voltar à pasta",
		textSize = 12,
		radius = 8,
	})
	btnVoltarPasta.Visible = false

	local scrollTxt = Instance.new("ScrollingFrame")
	scrollTxt.Position = UDim2.fromOffset(18, 50)
	scrollTxt.Size = UDim2.new(1, -36, 1, -66)
	scrollTxt.BackgroundColor3 = Color3.fromRGB(38, 42, 50)
	scrollTxt.BorderSizePixel = 0
	scrollTxt.ScrollBarThickness = 6
	scrollTxt.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollTxt.CanvasSize = UDim2.new()
	scrollTxt.Parent = bodyTxt
	corner(scrollTxt, 8)

	local txtPad = Instance.new("UIPadding")
	txtPad.PaddingTop = UDim.new(0, 14)
	txtPad.PaddingBottom = UDim.new(0, 14)
	txtPad.PaddingLeft = UDim.new(0, 16)
	txtPad.PaddingRight = UDim.new(0, 16)
	txtPad.Parent = scrollTxt

	local lblConteudoTxt = Instance.new("TextLabel")
	lblConteudoTxt.Size = UDim2.new(1, 0, 0, 0)
	lblConteudoTxt.AutomaticSize = Enum.AutomaticSize.Y
	lblConteudoTxt.BackgroundTransparency = 1
	lblConteudoTxt.Font = Enum.Font.Code
	lblConteudoTxt.TextSize = 15
	lblConteudoTxt.TextWrapped = true
	lblConteudoTxt.TextXAlignment = Enum.TextXAlignment.Left
	lblConteudoTxt.TextYAlignment = Enum.TextYAlignment.Top
	lblConteudoTxt.TextColor3 = Color3.fromRGB(234, 240, 248)
	lblConteudoTxt.Text = ""
	lblConteudoTxt.Parent = scrollTxt

	local btnCopiarPendrive = criarBotaoPlano({
		parent = bodyTxt,
		size = UDim2.fromOffset(132, 28),
		pos = UDim2.new(1, -18, 0, 12),
		anchor = Vector2.new(1, 0),
		bg = Color3.fromRGB(45, 93, 150),
		text = "Copiar para USB",
		textSize = 11,
		radius = 8,
	})
	btnCopiarPendrive.Visible = false
	btnCopiarPendrive.Activated:Connect(function()
		if arquivoTextoAtual and pendriveConectadoLocal then
			remoteCopiarPendrive:FireServer(modelo, arquivoTextoAtual, "paraPendrive")
		end
	end)

	local function abrirTxt(arq: any, origemPastaId: string, persistir: boolean)
		arquivoTextoAtual = tostring(arq.id)
		extraAbertoId = arq.id
		pastaAbertaId = origemPastaId
		tituloTxt.Text = "Bloco de Notas — " .. tostring(arq.nome)
		lblConteudoTxt.Text = tostring(arq.conteudo)
		local arquivoBaixado = false
		for _, file in ipairs(downloadsConcluidosLocal) do
			if file.id == arq.id then
				arquivoBaixado = true
				break
			end
		end
		for _, file in ipairs(arquivosPendriveLocal) do
			if file.id == arq.id then
				arquivoBaixado = true
				break
			end
		end
		btnCopiarPendrive.Visible = pendriveConectadoLocal and arquivoBaixado
		btnVoltarPasta.Visible = (origemPastaId ~= "")
		scrollTxt.Position = UDim2.fromOffset(18, origemPastaId ~= "" and 50 or 16)
		scrollTxt.Size = UDim2.new(1, -36, 1, origemPastaId ~= "" and -66 or -32)
		appAberto = "txt"
		for nome, win in pairs(janelas) do
			win.Visible = (nome == "txt")
		end
		if persistir then
			sincronizarEstado("txt")
		end
	end

	local bodyExplorador = criarJanela("explorador", "Explorador de Arquivos", Color3.fromRGB(75, 96, 123), "▣")
	local atualizarExplorador = ExploradorUI.criar(bodyExplorador, {
		extras = extrasPC,
		downloads = downloadsConcluidosLocal,
		usbConnected = pendriveConectadoLocal,
		usbFiles = arquivosPendriveLocal,
		abrirTxt = function(arquivo: any)
			abrirTxt(arquivo, "", true)
		end,
		copiar = function(id: string, direction: string)
			remoteCopiarPendrive:FireServer(modelo, id, direction)
		end,
	})
	atualizarExploradorGlobal = function()
		atualizarExplorador(extrasPC, downloadsConcluidosLocal, pendriveConectadoLocal, arquivosPendriveLocal)
	end

	local arquivosIcones: { [string]: TextButton } = {}
	local function atualizarIconesDownloads()
		downloadsConcluidosLocal = decodificarArray(modelo:GetAttribute("DownloadsJSON"))
		local files = table.clone(downloadsConcluidosLocal)
		local ids: { [string]: boolean } = {}
		for _, file in ipairs(files) do
			if typeof(file.id) == "string" then ids[file.id] = true end
		end
		local disponiveis: { [string]: boolean } = {}
		for _, file in ipairs(files) do
			if typeof(file.id) == "string" then disponiveis[file.id] = true end
		end
		for id, button in pairs(arquivosIcones) do
			button.Visible = disponiveis[id] == true
		end
		for index, file in ipairs(files) do
			if typeof(file.id) == "string" and not arquivosIcones[file.id] then
				local arquivo = file
				local slot = #extrasPC + index - 1
				local _, icon = criarIconeDesktop(2 + math.floor(slot / 5), slot % 5 + 1, Color3.fromRGB(70, 125, 165), "TXT", tostring(arquivo.nomeArquivo), function()
					abrirTxt({
						id = arquivo.id,
						nome = arquivo.nomeArquivo,
						conteudo = arquivo.conteudoTexto,
					}, "", true)
				end)
				arquivosIcones[file.id] = icon
			end
		end
		if arquivoTextoAtual then
			local disponivel = false
			for _, file in ipairs(files) do
				if file.id == arquivoTextoAtual then
					disponivel = true
					break
				end
			end
			btnCopiarPendrive.Visible = pendriveConectadoLocal and disponivel
		end
		if atualizarExploradorGlobal then atualizarExploradorGlobal() end
	end
	atualizarDownloadsGlobal = atualizarIconesDownloads
	atualizarPendriveGlobal = function(conectado: boolean, files: { any })
		pendriveConectadoLocal = conectado
		arquivosPendriveLocal = files
		if pendrivePopup then
			pendrivePopup.Text = conectado and "Pendrive conectado  •  [F] Ejetar" or "[F] Conectar pendrive"
		end
		atualizarIconesDownloads()
	end
	local estadoUSB = estadosPendrivePC[modelo]
	if estadoUSB and atualizarPendriveGlobal then
		atualizarPendriveGlobal(estadoUSB.conectado, estadoUSB.arquivos)
	end
	atualizarIconesDownloads()

	local function abrirPasta(pasta: any, persistir: boolean)
		pastaAbertaId = pasta.id
		extraAbertoId = ""
		tituloPasta.Text = "Pasta — " .. tostring(pasta.nome)
		for _, ch in ipairs(gridPasta:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		for i, arq in ipairs(pasta.arquivos or {}) do
			local b = criarBotaoPlano({
				parent = gridPasta,
				size = UDim2.new(1, 0, 0, 46),
				bg = Color3.fromRGB(40, 44, 52),
				text = "   📄  " .. tostring(arq.nome),
				textSize = 15,
				radius = 8,
			})
			b.LayoutOrder = i
			b.TextXAlignment = Enum.TextXAlignment.Left
			b.Activated:Connect(function()
				abrirTxt(arq, pasta.id, true)
			end)
		end
		appAberto = "pasta"
		for nome, win in pairs(janelas) do
			win.Visible = (nome == "pasta")
		end
		if persistir then
			sincronizarEstado("pasta")
		end
	end

	btnVoltarPasta.Activated:Connect(function()
		local pasta = Conteudo.buscarExtraPorId(extrasPC, pastaAbertaId, "")
		if pasta and pasta.tipo == "pasta" then
			abrirPasta(pasta, true)
		else
			abrirApp("")
		end
	end)

	-- Cria ícones dos arquivos extras na coluna 2 da Área de Trabalho
	for idx, item in ipairs(extrasPC) do
		if item.tipo == "pasta" then
			criarIconeDesktop(2, idx, Color3.fromRGB(202, 138, 4), "▤", tostring(item.nome), function()
				abrirPasta(item, true)
			end)
		else
			criarIconeDesktop(2, idx, Color3.fromRGB(100, 116, 139), "TXT", tostring(item.nome), function()
				abrirTxt(item, "", true)
			end)
		end
	end

	-- Restaura pasta ou txt salvo anteriormente
	if appAberto == "pasta" and pastaAbertaId ~= "" then
		local pSalva = Conteudo.buscarExtraPorId(extrasPC, pastaAbertaId, "")
		if pSalva and pSalva.tipo == "pasta" then
			abrirPasta(pSalva, false)
		else
			appAberto = ""
		end
	elseif appAberto == "txt" and extraAbertoId ~= "" then
		local tSalvo = Conteudo.buscarExtraPorId(extrasPC, extraAbertoId, pastaAbertaId)
		if tSalvo and tSalvo.tipo == "txt" then
			abrirTxt(tSalvo, pastaAbertaId, false)
		else
			appAberto = ""
		end
	end

	-- =====================================================================
	-- BARRA DE TAREFAS LIMPA (SEM ÍCONES DE APP AO LADO DO ⊞)
	-- =====================================================================
	local taskbar = Instance.new("Frame")
	taskbar.Name = "Taskbar"
	taskbar.AnchorPoint = Vector2.new(0, 1)
	taskbar.Position = UDim2.fromScale(0, 1)
	taskbar.Size = UDim2.new(1, 0, 0, alturaTaskbar)
	taskbar.BackgroundColor3 = Color3.fromRGB(40, 44, 52)
	taskbar.BorderSizePixel = 0
	taskbar.ZIndex = 30
	taskbar.Parent = root

	local linhaTopo = Instance.new("Frame")
	linhaTopo.Size = UDim2.new(1, 0, 0, 1)
	linhaTopo.BackgroundColor3 = Color3.fromRGB(115, 126, 144)
	linhaTopo.BackgroundTransparency = 0.5
	linhaTopo.BorderSizePixel = 0
	linhaTopo.Parent = taskbar

	local btnIniciar = criarBotaoPlano({
		parent = taskbar,
		size = UDim2.fromOffset(44, 36),
		pos = UDim2.new(0, 10, 0.5, 0),
		anchor = Vector2.new(0, 0.5),
		bg = Color3.fromRGB(37, 99, 235),
		text = "⊞",
		textSize = 20,
		radius = 8,
	})

	local btnBrilho = criarBotaoPlano({
		parent = taskbar,
		size = UDim2.fromOffset(104, 32),
		pos = UDim2.new(0, 62, 0.5, 0),
		anchor = Vector2.new(0, 0.5),
		bg = Color3.fromRGB(58, 64, 76),
		text = modelo:GetAttribute("BrilhoBaixo") == true and "Brilho baixo: sim" or "Brilho baixo",
		textSize = 11,
		radius = 8,
	})
	btnBrilho.Activated:Connect(function()
		local ativo = modelo:GetAttribute("BrilhoBaixo") == true
		remoteBrilho:FireServer(modelo, not ativo)
		btnBrilho.Text = not ativo and "Brilho baixo: sim" or "Brilho baixo"
	end)

	local lblAtalhos = Instance.new("TextLabel")
	lblAtalhos.AnchorPoint = Vector2.new(0.5, 0.5)
	lblAtalhos.Position = UDim2.fromScale(0.5, 0.5)
	lblAtalhos.Size = UDim2.new(0.6, 0, 1, 0)
	lblAtalhos.BackgroundTransparency = 1
	lblAtalhos.Font = Enum.Font.GothamMedium
	lblAtalhos.TextSize = 12
	lblAtalhos.TextColor3 = Color3.fromRGB(245, 247, 250)
	lblAtalhos.Text = "Q / andar: sair   •   X: desligar"
	lblAtalhos.Parent = taskbar

	local btnVolTray = criarBotaoPlano({
		parent = taskbar,
		size = UDim2.fromOffset(92, 34),
		pos = UDim2.new(1, -108, 0.5, 0),
		anchor = Vector2.new(1, 0.5),
		bg = Color3.fromRGB(58, 64, 76),
		text = "🔊 70%",
		textSize = 13,
		radius = 8,
	})

	local lblRelogioTray = Instance.new("TextLabel")
	lblRelogioTray.AnchorPoint = Vector2.new(1, 0.5)
	lblRelogioTray.Position = UDim2.new(1, -12, 0.5, 0)
	lblRelogioTray.Size = UDim2.fromOffset(86, 38)
	lblRelogioTray.BackgroundTransparency = 1
	lblRelogioTray.Font = Enum.Font.GothamMedium
	lblRelogioTray.TextSize = 12
	lblRelogioTray.TextXAlignment = Enum.TextXAlignment.Right
	lblRelogioTray.TextColor3 = Color3.fromRGB(238, 244, 252)
	lblRelogioTray.Text = os.date("%H:%M\n%d/%m/%Y")
	lblRelogioTray.Parent = taskbar
	btnIniciar.Visible = false
	btnVolTray.Visible = false
	lblRelogioTray.Visible = false

	local popup = Instance.new("TextLabel")
	popup.AnchorPoint = Vector2.new(1, 1)
	popup.Position = UDim2.new(1, -18, 1, -68)
	popup.Size = UDim2.fromOffset(212, 30)
	popup.BackgroundColor3 = Color3.fromRGB(32, 38, 48)
	popup.BackgroundTransparency = 0.08
	popup.BorderSizePixel = 0
	popup.Font = Enum.Font.GothamMedium
	popup.TextSize = 12
	popup.TextColor3 = Color3.fromRGB(235, 240, 248)
	popup.Text = "[F] Conectar pendrive"
	popup.Visible = false
	popup.ZIndex = 35
	popup.Parent = root
	corner(popup, 9)
	popup.Text = pendriveConectadoLocal and "Pendrive conectado  •  [F] Ejetar" or "[F] Conectar pendrive"
	pendrivePopup = popup

	local downloadsPanel = Instance.new("ScrollingFrame")
	downloadsPanel.AnchorPoint = Vector2.new(1, 1)
	downloadsPanel.Position = UDim2.new(1, -18, 1, -102)
	downloadsPanel.Size = UDim2.fromOffset(286, 130)
	downloadsPanel.BackgroundColor3 = Color3.fromRGB(32, 38, 48)
	downloadsPanel.BackgroundTransparency = 0.08
	downloadsPanel.BorderSizePixel = 0
	downloadsPanel.ScrollBarThickness = 4
	downloadsPanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
	downloadsPanel.CanvasSize = UDim2.new()
	downloadsPanel.Visible = false
	downloadsPanel.ZIndex = 35
	downloadsPanel.Parent = root
	corner(downloadsPanel, 8)
	local downloadsLayout = Instance.new("UIListLayout")
	downloadsLayout.Padding = UDim.new(0, 4)
	downloadsLayout.Parent = downloadsPanel
	local function atualizarDownloadsVisuais()
		for _, child in ipairs(downloadsPanel:GetChildren()) do
			if child:IsA("GuiObject") and child ~= downloadsLayout then child:Destroy() end
		end
		local active = decodificarArray(modelo:GetAttribute("DownloadsAtivosJSON"))
		downloadsPanel.Visible = #active > 0
		for index, item in ipairs(active) do
			local id = tostring(item.id)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -6, 0, 38)
			row.BackgroundColor3 = Color3.fromRGB(44, 51, 61)
			row.BorderSizePixel = 0
			row.LayoutOrder = index
			row.ZIndex = 36
			row.Parent = downloadsPanel
			local progress = math.clamp(tonumber(item.progresso) or 0, 0, 1)
			local label = Instance.new("TextLabel")
			label.Position = UDim2.fromOffset(7, 2)
			label.Size = UDim2.new(1, -34, 0, 18)
			label.BackgroundTransparency = 1
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextTruncate = Enum.TextTruncate.AtEnd
			label.TextColor3 = Color3.fromRGB(232, 238, 246)
			label.TextSize = 10
			label.Font = Enum.Font.GothamMedium
			label.Text = string.format("%s  •  %d%%  •  %.0f%%", tostring(item.nomeArquivo), math.floor(progress * 100), (tonumber(item.taxa) or 1) * 100)
			label.ZIndex = 37
			label.Parent = row
			local track = Instance.new("Frame")
			track.Position = UDim2.new(0, 7, 0, 25)
			track.Size = UDim2.new(1, -30, 0, 5)
			track.BackgroundColor3 = Color3.fromRGB(77, 86, 100)
			track.BorderSizePixel = 0
			track.ZIndex = 37
			track.Parent = row
			local fill = Instance.new("Frame")
			fill.Size = UDim2.fromScale(progress, 1)
			fill.BackgroundColor3 = Color3.fromRGB(73, 151, 221)
			fill.BorderSizePixel = 0
			fill.ZIndex = 38
			fill.Parent = track
			local cancel = criarBotaoPlano({ parent = row, size = UDim2.fromOffset(20, 20), pos = UDim2.new(1, -24, 0, 8), bg = Color3.fromRGB(120, 63, 63), text = "×", textSize = 14, radius = 6 })
			cancel.ZIndex = 38
			cancel.Activated:Connect(function() remoteCancelarDownload:FireServer(modelo, id) end)
		end
	end

	local escurecerOverlay = Instance.new("Frame")
	escurecerOverlay.Name = "BrilhoBaixoOverlay"
	escurecerOverlay.Size = UDim2.fromScale(1, 1)
	escurecerOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
	escurecerOverlay.BackgroundTransparency = modelo:GetAttribute("BrilhoBaixo") == true and 0.58 or 1
	escurecerOverlay.BorderSizePixel = 0
	escurecerOverlay.ZIndex = 80
	escurecerOverlay.Parent = root

	local interferenciaFoco = Instance.new("Frame")
	interferenciaFoco.Name = "InterferenciaFoco"
	interferenciaFoco.Size = UDim2.fromScale(1, 1)
	interferenciaFoco.BackgroundColor3 = Color3.fromRGB(160, 205, 255)
	interferenciaFoco.BackgroundTransparency = 1
	interferenciaFoco.BorderSizePixel = 0
	interferenciaFoco.Visible = false
	interferenciaFoco.ZIndex = 75
	interferenciaFoco.Parent = root
	local avisoInterferencia = Instance.new("TextLabel")
	avisoInterferencia.AnchorPoint = Vector2.new(0.5, 0.5)
	avisoInterferencia.Position = UDim2.fromScale(0.5, 0.78)
	avisoInterferencia.Size = UDim2.fromOffset(260, 28)
	avisoInterferencia.BackgroundTransparency = 1
	avisoInterferencia.Font = Enum.Font.GothamMedium
	avisoInterferencia.TextSize = 13
	avisoInterferencia.TextColor3 = Color3.fromRGB(228, 236, 248)
	avisoInterferencia.Text = "SINAL INSTÁVEL"
	avisoInterferencia.Visible = false
	avisoInterferencia.Parent = interferenciaFoco
	for lineIndex = 1, 7 do
		local line = Instance.new("Frame")
		line.Position = UDim2.new(0, 0, (lineIndex - 1) / 7, 0)
		line.Size = UDim2.new(1, 0, 0, 2)
		line.BackgroundColor3 = Color3.fromRGB(205, 225, 255)
		line.BackgroundTransparency = 0.65
		line.BorderSizePixel = 0
		line.Parent = interferenciaFoco
	end

	-- =====================================================================
	-- MENU INICIAR
	-- =====================================================================
	local menuIniciar = Instance.new("Frame")
	menuIniciar.AnchorPoint = Vector2.new(0, 1)
	menuIniciar.Position = UDim2.new(0, 12, 1, -(alturaTaskbar + 10))
	menuIniciar.Size = UDim2.fromOffset(252, 370)
	menuIniciar.BackgroundColor3 = Color3.fromRGB(46, 50, 58)
	menuIniciar.BorderSizePixel = 0
	menuIniciar.Visible = false
	menuIniciar.ZIndex = 40
	menuIniciar.Parent = root
	corner(menuIniciar, 12)
	stroke(menuIniciar, Color3.fromRGB(125, 136, 154), 0.4, 1)

	local tituloMenu = Instance.new("TextLabel")
	tituloMenu.Position = UDim2.fromOffset(16, 12)
	tituloMenu.Size = UDim2.new(1, -32, 0, 24)
	tituloMenu.BackgroundTransparency = 1
	tituloMenu.Font = Enum.Font.GothamBold
	tituloMenu.TextSize = 15
	tituloMenu.TextXAlignment = Enum.TextXAlignment.Left
	tituloMenu.TextColor3 = Color3.fromRGB(240, 244, 250)
	tituloMenu.Text = "Aplicativos"
	tituloMenu.Parent = menuIniciar

	local function criarItemMenu(ordem: number, texto: string, callback: () -> (), cor: Color3?)
		local b = criarBotaoPlano({
			parent = menuIniciar,
			size = UDim2.new(1, -24, 0, 36),
			pos = UDim2.fromOffset(12, 42 + (ordem - 1) * 42),
			bg = cor or Color3.fromRGB(64, 70, 82),
			text = texto,
			textSize = 14,
			radius = 8,
		})
		b.Activated:Connect(callback)
	end

	criarItemMenu(1, "B  Bingle Search", function()
		abrirApp("bingle")
	end)
	criarItemMenu(2, "◷  Relógio / Despertador", function()
		abrirApp("relogio")
	end)
	criarItemMenu(3, "♪  Músicas", function()
		abrirApp("musicas")
	end)
	criarItemMenu(4, "W  What's Up", function()
		abrirApp("whatsup")
	end)
	criarItemMenu(5, "@  E-mails", function()
		abrirApp("emails")
	end)
	criarItemMenu(6, "▣  Explorador", function()
		abrirApp("explorador")
	end)
	criarItemMenu(7, "⏻  Desligar PC", function()
		remoteDesligar:FireServer(modelo)
		sairFoco(false)
	end, Color3.fromRGB(132, 48, 54))

	-- =====================================================================
	-- POPUP DE VOLUME (COR PADRÃO AZUL/CINZA, SEM VERDE/ÂMBAR/VERMELHO)
	-- =====================================================================
	local popupVol = Instance.new("Frame")
	popupVol.Name = "PopupVolume"
	popupVol.AnchorPoint = Vector2.new(1, 1)
	popupVol.Position = UDim2.new(1, -14, 1, -(alturaTaskbar + 10))
	popupVol.Size = UDim2.fromOffset(312, 128)
	popupVol.BackgroundColor3 = Color3.fromRGB(46, 50, 58)
	popupVol.BorderSizePixel = 0
	popupVol.Visible = false
	popupVol.ZIndex = 40
	popupVol.Parent = root
	corner(popupVol, 12)
	stroke(popupVol, Color3.fromRGB(125, 136, 154), 0.4, 1)

	local lblTituloVol = Instance.new("TextLabel")
	lblTituloVol.Position = UDim2.fromOffset(16, 12)
	lblTituloVol.Size = UDim2.new(1, -80, 0, 20)
	lblTituloVol.BackgroundTransparency = 1
	lblTituloVol.Font = Enum.Font.GothamMedium
	lblTituloVol.TextSize = 14
	lblTituloVol.TextXAlignment = Enum.TextXAlignment.Left
	lblTituloVol.TextColor3 = Color3.fromRGB(238, 244, 252)
	lblTituloVol.Text = "Alto-falante (Terminal)"
	lblTituloVol.Parent = popupVol

	local lblPctVol = Instance.new("TextLabel")
	lblPctVol.AnchorPoint = Vector2.new(1, 0)
	lblPctVol.Position = UDim2.new(1, -16, 0, 12)
	lblPctVol.Size = UDim2.fromOffset(52, 20)
	lblPctVol.BackgroundTransparency = 1
	lblPctVol.Font = Enum.Font.GothamBold
	lblPctVol.TextSize = 14
	lblPctVol.TextXAlignment = Enum.TextXAlignment.Right
	lblPctVol.TextColor3 = Color3.fromRGB(130, 190, 255)
	lblPctVol.Text = "70%"
	lblPctVol.Parent = popupVol

	local btnMute = criarBotaoPlano({
		parent = popupVol,
		size = UDim2.fromOffset(36, 32),
		pos = UDim2.fromOffset(14, 48),
		bg = Color3.fromRGB(64, 70, 82),
		text = "🔊",
		textSize = 16,
		radius = 8,
	})

	local sliderHit = Instance.new("Frame")
	sliderHit.Name = "SliderTrack"
	sliderHit.Active = true
	sliderHit.Position = UDim2.fromOffset(60, 50)
	sliderHit.Size = UDim2.fromOffset(180, 28)
	sliderHit.BackgroundTransparency = 1
	sliderHit.ZIndex = 42
	sliderHit.Parent = popupVol

	local trackBg = Instance.new("Frame")
	trackBg.AnchorPoint = Vector2.new(0, 0.5)
	trackBg.Position = UDim2.fromScale(0, 0.5)
	trackBg.Size = UDim2.new(1, 0, 0, 6)
	trackBg.BackgroundColor3 = Color3.fromRGB(88, 96, 112)
	trackBg.BorderSizePixel = 0
	trackBg.ZIndex = 43
	trackBg.Parent = sliderHit
	corner(trackBg, 3)

	local trackFill = Instance.new("Frame")
	trackFill.Size = UDim2.fromScale(0.7, 1)
	trackFill.BackgroundColor3 = Color3.fromRGB(59, 130, 246)
	trackFill.BorderSizePixel = 0
	trackFill.ZIndex = 44
	trackFill.Parent = trackBg
	corner(trackFill, 3)

	local sliderKnob = Instance.new("Frame")
	sliderKnob.Active = true
	sliderKnob.AnchorPoint = Vector2.new(0.5, 0.5)
	sliderKnob.Position = UDim2.fromScale(0.7, 0.5)
	sliderKnob.Size = UDim2.fromOffset(18, 18)
	sliderKnob.BackgroundColor3 = Color3.fromRGB(245, 248, 255)
	sliderKnob.BorderSizePixel = 0
	sliderKnob.ZIndex = 45
	sliderKnob.Parent = trackBg
	corner(sliderKnob, 9)
	stroke(sliderKnob, Color3.fromRGB(59, 130, 246), 0.15, 2)

	local btnVolMenos = criarBotaoPlano({
		parent = popupVol,
		size = UDim2.fromOffset(26, 26),
		pos = UDim2.fromOffset(248, 51),
		bg = Color3.fromRGB(64, 70, 82),
		text = "-",
		textSize = 16,
		radius = 6,
	})
	local btnVolMais = criarBotaoPlano({
		parent = popupVol,
		size = UDim2.fromOffset(26, 26),
		pos = UDim2.fromOffset(278, 51),
		bg = Color3.fromRGB(64, 70, 82),
		text = "+",
		textSize = 16,
		radius = 6,
	})

	local lblDicaVol = Instance.new("TextLabel")
	lblDicaVol.Position = UDim2.fromOffset(16, 88)
	lblDicaVol.Size = UDim2.new(1, -32, 0, 28)
	lblDicaVol.BackgroundTransparency = 1
	lblDicaVol.Font = Enum.Font.Gotham
	lblDicaVol.TextSize = 11
	lblDicaVol.TextWrapped = true
	lblDicaVol.TextXAlignment = Enum.TextXAlignment.Left
	lblDicaVol.TextColor3 = Color3.fromRGB(190, 200, 214)
	lblDicaVol.Text = "Controla o volume e o alcance do despertador."
	lblDicaVol.Parent = popupVol

	-- Overlay de boot (4 s com barra animada)
	local bootOverlay = Instance.new("Frame")
	bootOverlay.Name = "BootOverlay"
	bootOverlay.Size = UDim2.fromScale(1, 1)
	bootOverlay.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
	bootOverlay.BorderSizePixel = 0
	bootOverlay.ZIndex = 60
	bootOverlay.Visible = (modelo:GetAttribute("EstadoTela") == "boot")
	bootOverlay.Parent = root

	local bootTitulo = Instance.new("TextLabel")
	bootTitulo.AnchorPoint = Vector2.new(0.5, 0.5)
	bootTitulo.Position = UDim2.fromScale(0.5, 0.40)
	bootTitulo.Size = UDim2.fromOffset(360, 60)
	bootTitulo.BackgroundTransparency = 1
	bootTitulo.Font = Enum.Font.GothamBold
	bootTitulo.TextSize = 42
	bootTitulo.TextColor3 = Color3.fromRGB(235, 242, 252)
	bootTitulo.Text = "⊞  TerrorOS"
	bootTitulo.Parent = bootOverlay

	local bootTrack = Instance.new("Frame")
	bootTrack.AnchorPoint = Vector2.new(0.5, 0.5)
	bootTrack.Position = UDim2.fromScale(0.5, 0.53)
	bootTrack.Size = UDim2.fromOffset(290, 10)
	bootTrack.BackgroundColor3 = Color3.fromRGB(68, 74, 86)
	bootTrack.BorderSizePixel = 0
	bootTrack.Parent = bootOverlay
	corner(bootTrack, 5)

	local bootFill = Instance.new("Frame")
	bootFill.Size = UDim2.fromScale(0.08, 1)
	bootFill.BackgroundColor3 = Color3.fromRGB(59, 130, 246)
	bootFill.BorderSizePixel = 0
	bootFill.Parent = bootTrack
	corner(bootFill, 5)

	local bootSub = Instance.new("TextLabel")
	bootSub.AnchorPoint = Vector2.new(0.5, 0.5)
	bootSub.Position = UDim2.fromScale(0.5, 0.61)
	bootSub.Size = UDim2.fromOffset(340, 28)
	bootSub.BackgroundTransparency = 1
	bootSub.Font = Enum.Font.GothamMedium
	bootSub.TextSize = 15
	bootSub.TextColor3 = Color3.fromRGB(185, 198, 218)
	bootSub.Text = "Iniciando serviços..."
	bootSub.Parent = bootOverlay

	local bootLocalInicio = os.clock()
	local mensagensBoot = {
		"Iniciando serviços...",
		"Verificando rede interna...",
		"Carregando arquivos locais...",
		"Finalizando sistema...",
	}

	-- Atualizadores
	local function iconeVolume(efetivo: number): string
		if efetivo <= 0 then
			return "🔇"
		elseif efetivo <= 33 then
			return "🔈"
		elseif efetivo <= 66 then
			return "🔉"
		end
		return "🔊"
	end

	atualizarMenuPopup = function()
		menuIniciar.Visible = menuIniciarAberto
		popupVol.Visible = popupVolAberto
	end

	atualizarVolumeUI = function()
		local efetivo = mutadoLocal and 0 or math.clamp(ultimoVolumeLocal, 0, 100)
		local frac = efetivo / 100
		local ico = iconeVolume(efetivo)
		btnVolTray.Text = string.format("%s %d%%", ico, efetivo)
		btnMute.Text = ico
		lblPctVol.Text = string.format("%d%%", efetivo)
		trackFill.Size = UDim2.fromScale(frac, 1)
		trackFill.BackgroundColor3 = efetivo == 0 and Color3.fromRGB(120, 130, 145) or Color3.fromRGB(59, 130, 246)
		sliderKnob.Position = UDim2.fromScale(frac, 0.5)
	end

	local function formatarMMSS(segTotal: number): string
		local s = math.max(0, math.floor(segTotal + 0.5))
		return string.format("%02d:%02d", math.floor(s / 60), s % 60)
	end

	atualizarAlarmeUI = function()
		local ativo = modelo:GetAttribute("AlarmeAtivo") == true
		local tocando = modelo:GetAttribute("AlarmeTocando") == true
		local pausado = modelo:GetAttribute("AlarmePausado") == true
		local agora = Workspace:GetServerTimeNow()
		local rotulo = tostring(modelo:GetAttribute("AlarmeRotulo") or "Alarme")
		local ringStroke = ringTimer:FindFirstChildOfClass("UIStroke")

		if tocando then
			local restToque = math.max(0, math.ceil((tonumber(modelo:GetAttribute("AlarmeFimToque")) or 0) - agora))
			displayTimer.Text = "TOCANDO"
			displayTimer.TextColor3 = Color3.fromRGB(255, 118, 110)
			statusAlarme.Text = string.format("%s • Alarme disparado (%ds)", rotulo, restToque)
			statusAlarme.TextColor3 = Color3.fromRGB(255, 155, 145)
			btnTimerStart.Text = "Tocando"
			btnTimerStart.BackgroundColor3 = Color3.fromRGB(110, 67, 67)
			if ringStroke then ringStroke.Color = Color3.fromRGB(210, 78, 70) end
		elseif ativo then
			local rest = math.max(0, math.ceil((tonumber(modelo:GetAttribute("AlarmeAlvo")) or 0) - agora))
			displayTimer.Text = formatarMMSS(rest)
			displayTimer.TextColor3 = Color3.fromRGB(252, 211, 77)
			statusAlarme.Text = rotulo .. " • Temporizador em andamento"
			statusAlarme.TextColor3 = Color3.fromRGB(216, 224, 236)
			btnTimerStart.Text = "Pausar"
			btnTimerStart.BackgroundColor3 = Color3.fromRGB(0, 132, 108)
			if ringStroke then ringStroke.Color = Color3.fromRGB(46, 155, 210) end
		elseif pausado then
			local rest = math.max(0, tonumber(modelo:GetAttribute("AlarmeRestante")) or duracaoAlarme)
			displayTimer.Text = formatarMMSS(rest)
			displayTimer.TextColor3 = Color3.fromRGB(214, 218, 228)
			statusAlarme.Text = rotulo .. " • Temporizador pausado"
			statusAlarme.TextColor3 = Color3.fromRGB(190, 199, 212)
			btnTimerStart.Text = "Continuar"
			btnTimerStart.BackgroundColor3 = Color3.fromRGB(0, 132, 108)
			if ringStroke then ringStroke.Color = Color3.fromRGB(111, 121, 139) end
		else
			displayTimer.Text = formatarMMSS(duracaoAlarme)
			displayTimer.TextColor3 = Color3.fromRGB(252, 228, 175)
			statusAlarme.Text = rotulo
			statusAlarme.TextColor3 = Color3.fromRGB(210, 220, 234)
			btnTimerStart.Text = "Iniciar"
			btnTimerStart.BackgroundColor3 = Color3.fromRGB(0, 132, 108)
			if ringStroke then ringStroke.Color = Color3.fromRGB(46, 155, 210) end
		end
		btnTimerCancel.Visible = ativo or pausado or tocando
	end

	btnIniciar.Activated:Connect(function()
		menuIniciarAberto = not menuIniciarAberto
		popupVolAberto = false
		atualizarMenuPopup()
	end)
	btnVolTray.Activated:Connect(function()
		popupVolAberto = not popupVolAberto
		menuIniciarAberto = false
		atualizarMenuPopup()
	end)

	local function enviarVolume(novoVol: number, novoMutado: boolean)
		ultimoVolumeLocal = math.clamp(math.floor(novoVol + 0.5), 0, 100)
		if ultimoVolumeLocal > 0 then
			ultimoNaoZero = ultimoVolumeLocal
		end
		mutadoLocal = novoMutado
		atualizarVolumeUI()
		remoteVolume:FireServer(modelo, ultimoVolumeLocal, mutadoLocal)
	end

	btnMute.Activated:Connect(function()
		if mutadoLocal or ultimoVolumeLocal == 0 then
			enviarVolume(math.max(10, ultimoNaoZero), false)
		else
			enviarVolume(ultimoVolumeLocal, true)
		end
	end)
	btnVolMenos.Activated:Connect(function()
		local base = mutadoLocal and 0 or ultimoVolumeLocal
		enviarVolume(base - 10, (base - 10) <= 0)
	end)
	btnVolMais.Activated:Connect(function()
		local base = mutadoLocal and 0 or ultimoVolumeLocal
		enviarVolume(base + 10, false)
	end)

	local function atualizarSliderPeloMouse(enviarAoServidor: boolean)
		local camera = Workspace.CurrentCamera
		if not camera or not popupVol.Visible then
			return
		end
		local mousePos = UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
		local denom = ray.Direction:Dot(g.normalMundo)
		if math.abs(denom) <= 1e-4 then
			return
		end
		local t = (g.planoOrigem - ray.Origin):Dot(g.normalMundo) / denom
		if t <= 0 then
			return
		end
		local hitP = ray.Origin + ray.Direction * t
		local delta = hitP - g.planoOrigem
		local u = delta:Dot(g.screenRight) / math.max(0.001, g.largura) + 0.5
		local canvasX = u * canvasW
		local trackX = trackBg.AbsolutePosition.X
		local trackW = math.max(1, trackBg.AbsoluteSize.X)
		local frac = math.clamp((canvasX - trackX) / trackW, 0, 1)
		local novoVol = math.floor(frac * 100 + 0.5)
		ultimoVolumeLocal = novoVol
		if novoVol > 0 then
			ultimoNaoZero = novoVol
		end
		mutadoLocal = (novoVol == 0)
		atualizarVolumeUI()
		if enviarAoServidor then
			remoteVolume:FireServer(modelo, novoVol, mutadoLocal)
		end
	end

	local function iniciarDrag(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			arrastandoVolume = true
			atualizarSliderPeloMouse(false)
		end
	end
	sliderHit.InputBegan:Connect(iniciarDrag)
	sliderKnob.InputBegan:Connect(iniciarDrag)

	table.insert(conexoes, UserInputService.InputChanged:Connect(function(input: InputObject)
		if not arrastandoVolume then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			atualizarSliderPeloMouse(false)
		end
	end))
	table.insert(conexoes, UserInputService.InputEnded:Connect(function(input: InputObject)
		if not arrastandoVolume then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			arrastandoVolume = false
			remoteVolume:FireServer(modelo, ultimoVolumeLocal, mutadoLocal)
		end
	end))

	table.insert(conexoes, modelo:GetAttributeChangedSignal("Volume"):Connect(function()
		if not arrastandoVolume then
			ultimoVolumeLocal = tonumber(modelo:GetAttribute("Volume")) or 70
			if ultimoVolumeLocal > 0 then
				ultimoNaoZero = ultimoVolumeLocal
			end
			atualizarVolumeUI()
		end
	end))
	table.insert(conexoes, modelo:GetAttributeChangedSignal("Mutado"):Connect(function()
		if not arrastandoVolume then
			mutadoLocal = modelo:GetAttribute("Mutado") == true
			atualizarVolumeUI()
		end
	end))
	table.insert(conexoes, modelo:GetAttributeChangedSignal("NaoLidoWhatsUp"):Connect(function()
		if badgeWhatsUp then
			badgeWhatsUp.Visible = (modelo:GetAttribute("NaoLidoWhatsUp") == true) and appAberto ~= "whatsup"
		end
		if atualizarChatGlobal then atualizarChatGlobal() end
	end))
	table.insert(conexoes, modelo:GetAttributeChangedSignal("BrilhoBaixo"):Connect(function()
		local ativo = modelo:GetAttribute("BrilhoBaixo") == true
		escurecerOverlay.BackgroundTransparency = ativo and 0.58 or 1
		btnBrilho.Text = ativo and "Brilho baixo: sim" or "Brilho baixo"
	end))
	table.insert(conexoes, modelo:GetAttributeChangedSignal("DownloadsJSON"):Connect(function()
		if atualizarDownloadsGlobal then atualizarDownloadsGlobal() end
	end))
	table.insert(conexoes, modelo:GetAttributeChangedSignal("EstadoTela"):Connect(function()
		local st = modelo:GetAttribute("EstadoTela")
		bootOverlay.Visible = (st == "boot")
		if st == "desligado" then
			sairFoco(false)
		end
	end))
	for _, attr in ipairs({ "AlarmeAtivo", "AlarmeTocando", "AlarmePausado", "AlarmeRestante", "AlarmeAlvo", "AlarmeFimToque", "AlarmeRotulo" }) do
		table.insert(conexoes, modelo:GetAttributeChangedSignal(attr):Connect(atualizarAlarmeUI))
	end

	-- Inicializa janela salva
	atualizarVolumeUI()
	atualizarAlarmeUI()
	if appAberto ~= "" and janelas[appAberto] then
		janelas[appAberto].Visible = true
	end

	local minhaSessao = sessaoId
	task.spawn(function()
		while emFoco and sessaoId == minhaSessao and osGui.Parent do
			lblRelogioTray.Text = os.date("%H:%M\n%d/%m/%Y")
			atualizarAlarmeUI()
			if pendrivePopup then
				pendrivePopup.Visible = possuiPendrive()
			end
			atualizarDownloadsVisuais()
			local lab = Workspace:FindFirstChild("LaboratorioSecreto")
			local monstro = lab and lab:FindFirstChild("Monstro")
			local rootMonstro = monstro and (monstro:FindFirstChild("HumanoidRootPart") or (monstro:IsA("Model") and monstro.PrimaryPart))
			local intensidade = 0
			if rootMonstro and rootMonstro:IsA("BasePart") then
				intensidade = math.clamp(1 - (rootMonstro.Position - tela.Position).Magnitude / 55, 0, 1)
			end
			interferenciaFoco.Visible = intensidade > 0.04
			interferenciaFoco.BackgroundTransparency = 1 - intensidade * 0.22
			avisoInterferencia.Visible = intensidade > 0.22 and math.random() < 0.65
			escurecerOverlay.BackgroundTransparency = modelo:GetAttribute("BrilhoBaixo") == true and 0.58 or 1
			if bootOverlay.Visible then
				local p = math.clamp((os.clock() - bootLocalInicio) / (Conteudo.TEMPO_BOOT or 4.0), 0.08, 1)
				bootFill.Size = UDim2.fromScale(p, 1)
				local idx = math.clamp(math.floor(p * #mensagensBoot) + 1, 1, #mensagensBoot)
				bootSub.Text = mensagensBoot[idx]
			end
			task.wait(0.15)
		end
	end)
end

sairFoco = function(instantaneo: boolean)
	if not emFoco then
		return
	end
	emFoco = false
	player:SetAttribute("EmFocoPC", false)
	sessaoId += 1
	local minhaSessao = sessaoId

	limparConexoes()
	cancelarTween()
	atualizarChatGlobal = nil
	atualizarDownloadsGlobal = nil
	atualizarPendriveGlobal = nil
	atualizarExploradorGlobal = nil

	hudFoco.Enabled = false
	if osGuiAtual then
		osGuiAtual:Destroy()
		osGuiAtual = nil
	end
	if modeloAtual then
		for part, orig in pairs(canQuerySalvo) do
			if part.Parent then
				part.CanQuery = orig
			end
		end
		table.clear(canQuerySalvo)
	end
	if guiPassivaOculta and guiPassivaOculta.Parent and modeloAtual then
		local st = modeloAtual:GetAttribute("EstadoTela")
		guiPassivaOculta.Enabled = (st ~= "desligado")
	end
	guiPassivaOculta = nil
	modeloAtual = nil

	-- Libera andar imediatamente (sem esperar fim do tween da câmera)
	if controls then
		controls:Enable()
	end
	UserInputService.MouseBehavior = mouseBehavAnt
	UserInputService.MouseIconEnabled = mouseIconAnt

	local camera = Workspace.CurrentCamera
	local function finalizar()
		if sessaoId ~= minhaSessao then
			return
		end
		ocultarPersonagemLocal(false)
		if camera then
			camera.FieldOfView = fovAnt
			camera.CameraType = camTipoAnt
			if camSubjectAnt then
				camera.CameraSubject = camSubjectAnt
			end
		end
	end

	if instantaneo or not camera or not camCFrameAnt then
		finalizar()
		return
	end

	local tween = TweenService:Create(
		camera,
		TweenInfo.new(TEMPO_SAIDA, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ CFrame = camCFrameAnt, FieldOfView = fovAnt }
	)
	tweenAtual = tween
	tween.Completed:Connect(function()
		if tweenAtual == tween then
			tweenAtual = nil
		end
		finalizar()
	end)
	tween:Play()
end

local function focarNoPC(modelo: Model, tela: BasePart)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	if emFoco then
		sairFoco(true)
	end

	emFoco = true
	player:SetAttribute("EmFocoPC", true)
	sessaoId += 1
	modeloAtual = modelo
	pcMirado = nil
	hudMira.Enabled = false

	camTipoAnt = camera.CameraType
	camSubjectAnt = camera.CameraSubject
	camCFrameAnt = camera.CFrame
	fovAnt = camera.FieldOfView
	mouseBehavAnt = UserInputService.MouseBehavior
	mouseIconAnt = UserInputService.MouseIconEnabled

	if controls then
		controls:Disable()
	end
	ocultarPersonagemLocal(true)
	ajustarCanQueryModelo(modelo, tela, true)
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	hudFoco.Enabled = false

	local passiva = tela:FindFirstChild("TelaUI")
	if passiva and passiva:IsA("SurfaceGui") then
		guiPassivaOculta = passiva
		passiva.Enabled = false
		table.insert(conexoes, passiva:GetPropertyChangedSignal("Enabled"):Connect(function()
			if emFoco and passiva.Enabled then
				passiva.Enabled = false
			end
		end))
	end

	construirWindowsOS(modelo, tela)

	camera.CameraType = Enum.CameraType.Scriptable
	local targetCF = calcularCFrameFoco(modelo, tela, camera)
	cancelarTween()
	local tween = TweenService:Create(
		camera,
		TweenInfo.new(TEMPO_ENTRADA, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ CFrame = targetCF, FieldOfView = FOV_FOCO }
	)
	tweenAtual = tween
	tween.Completed:Connect(function()
		if tweenAtual == tween then
			tweenAtual = nil
		end
	end)
	tween:Play()

	-- Sair com Q ou andando (WASD/setas), e desligar com X (tudo bloqueado se estiver digitando)
	table.insert(conexoes, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == TECLA_SAIR or TECLAS_ANDAR[input.KeyCode] then
			sairFoco(false)
		elseif input.KeyCode == TECLA_DESLIGAR and modeloAtual then
			remoteDesligar:FireServer(modeloAtual)
			sairFoco(false)
		elseif input.KeyCode == Enum.KeyCode.F and modeloAtual and possuiPendrive() then
			remoteConectarPendrive:FireServer(modeloAtual)
		end
	end))

	table.insert(conexoes, modelo.AncestryChanged:Connect(function(_, parent)
		if not parent then
			sairFoco(true)
		end
	end))

	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		local vidaAnt = hum.Health
		table.insert(conexoes, hum.Died:Connect(function()
			sairFoco(true)
		end))
		table.insert(conexoes, hum.HealthChanged:Connect(function(novaVida: number)
			if novaVida < vidaAnt then
				sairFoco(true)
			end
			vidaAnt = novaVida
		end))
	end
end

-- Detecção de mira para entrar no PC com botão esquerdo do mouse (substitui tecla E)
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local acumMira = 0
local acumInterferenciaPassiva = 0
local acumListaInterferencia = 3
local modelosInterferencia: { Model } = {}

RunService.Heartbeat:Connect(function(dt: number)
	acumListaInterferencia += dt
	if acumListaInterferencia >= 3 then
		acumListaInterferencia = 0
		table.clear(modelosInterferencia)
		local vistos: { [Model]: boolean } = {}
		for _, instance in ipairs(CollectionService:GetTagged(TAG_PC)) do
			if instance:IsA("Model") and not ehPastaTemplate(instance) then
				vistos[instance] = true
				table.insert(modelosInterferencia, instance)
			end
		end
		for _, instance in ipairs(Workspace:GetDescendants()) do
			if instance:IsA("Model") and NOMES_AUTO[instance.Name] and not vistos[instance] and not ehPastaTemplate(instance) then
				table.insert(modelosInterferencia, instance)
			end
		end
	end
	acumInterferenciaPassiva += dt
	if acumInterferenciaPassiva >= 0.25 then
		acumInterferenciaPassiva = 0
		local lab = Workspace:FindFirstChild("LaboratorioSecreto")
		local monstro = lab and lab:FindFirstChild("Monstro")
		local rootMonstro = monstro and (monstro:FindFirstChild("HumanoidRootPart") or (monstro:IsA("Model") and monstro.PrimaryPart))
		for _, model in ipairs(modelosInterferencia) do
			if model.Parent then
				local tela = model:FindFirstChild("Tela", true)
				local ui = tela and tela:FindFirstChild("TelaUI")
				local overlay = ui and ui:FindFirstChild("Interferencia", true)
				if overlay and overlay:IsA("Frame") then
					local intensidade = 0
					if rootMonstro and rootMonstro:IsA("BasePart") and tela and tela:IsA("BasePart") then
						intensidade = math.clamp(1 - (rootMonstro.Position - tela.Position).Magnitude / 55, 0, 1)
					end
					overlay.Visible = intensidade > 0.04
					overlay.BackgroundTransparency = 1 - intensidade * 0.22
					local aviso = overlay:FindFirstChildWhichIsA("TextLabel")
					if aviso then aviso.Visible = intensidade > 0.22 end
				end
			end
		end
	end
	if emFoco then
		hudMira.Enabled = false
		return
	end
	acumMira += dt
	if acumMira < 0.06 then
		return
	end
	acumMira = 0

	local camera = Workspace.CurrentCamera
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not camera or not (hrp and hrp:IsA("BasePart")) then
		pcMirado = nil
		mirandoGabinete = false
		hudMira.Enabled = false
		return
	end

	local vp = camera.ViewportSize
	local pontoTela: Vector2
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		pontoTela = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
	else
		pontoTela = UserInputService:GetMouseLocation()
	end

	rayParams.FilterDescendantsInstances = { char }
	local ray = camera:ViewportPointToRay(pontoTela.X, pontoTela.Y)
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 18, rayParams)
	local achado = hit and acharPCNoHit(hit.Instance) or nil

	if achado and hit and (hrp.Position - hit.Position).Magnitude <= DIST_INTERACAO then
		pcMirado = achado
		mirandoGabinete = ehParteGabinete(hit.Instance)
		local ligado = achado:GetAttribute("Ligado") == true
		if achado:GetAttribute("TemGabinete") == false or achado.Name == "Notebook" then
			miraLabel.Text = ligado and "Clique direito para acessar" or "Clique direito para ligar"
		elseif mirandoGabinete then
			miraLabel.Text = ligado and "Clique esquerdo para desligar o PC" or "Clique esquerdo para ligar o PC"
		else
			miraLabel.Text = ligado and "Clique esquerdo para acessar" or "Ligue o gabinete primeiro"
		end
		hudMira.Enabled = true
	else
		pcMirado = nil
		mirandoGabinete = false
		hudMira.Enabled = false
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or emFoco or UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	if not pcMirado then
		return
	end
	if pcMirado:GetAttribute("TemGabinete") == false or pcMirado.Name == "Notebook" then
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			remoteSolicitarFoco:FireServer(pcMirado)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
		if mirandoGabinete then
			remoteDesligarGabinete:FireServer(pcMirado)
		elseif pcMirado:GetAttribute("Ligado") == true then
			remoteSolicitarFoco:FireServer(pcMirado)
		end
	end
end)

remoteChatAtualizado.OnClientEvent:Connect(function(canalId: string, lista: { any })
	if typeof(canalId) == "string" and typeof(lista) == "table" then
		chatCache[canalId] = lista
		if atualizarChatGlobal then
			atualizarChatGlobal()
		end
	end
end)

remoteDownloadsAtualizados.OnClientEvent:Connect(function(modelo: Model, concluidos: { any }, ativos: { any })
	if modelo and typeof(concluidos) == "table" and typeof(ativos) == "table" and modelo == modeloAtual then
		if atualizarDownloadsGlobal then atualizarDownloadsGlobal() end
	end
end)

remotePendriveAtualizado.OnClientEvent:Connect(function(modelo: Model, conectado: boolean, arquivos: { any })
	if not modelo or typeof(conectado) ~= "boolean" or typeof(arquivos) ~= "table" then return end
	estadosPendrivePC[modelo] = { conectado = conectado, arquivos = arquivos }
	if modelo == modeloAtual and atualizarPendriveGlobal then
		atualizarPendriveGlobal(conectado, arquivos)
	end
end)

remoteFocar.OnClientEvent:Connect(function(modelo: Model, tela: BasePart)
	if modelo and tela and modelo.Parent and tela.Parent then
		focarNoPC(modelo, tela)
	end
end)