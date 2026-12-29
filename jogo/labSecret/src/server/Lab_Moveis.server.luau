--!nonstrict
-- Lab_Moveis: sistema unificado para KitMoveis (Gaveta, Correr, Dobradica)
local CS = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local cfg = require(RS:WaitForChild("Lab_ConfigIA") :: ModuleScript)
local M = cfg.MOVEL

local TAG = "MovelInterativo"
local TIPOS_VALIDOS: { [string]: boolean } = {
	Gaveta = true,
	Correr = true,
	Dobradica = true,
}

local pastaPortas: Instance? = nil
task.spawn(function()
	local lab = workspace:FindFirstChild("LaboratorioSecreto")
	if lab then
		pastaPortas = lab:FindFirstChild("Portas")
	end
end)

-- Garante ReplicatedStorage.Moveis.Acao sem depender de objeto manual no Studio
local pastaMoveisRS = RS:FindFirstChild("Moveis")
if not pastaMoveisRS then
	local nova = Instance.new("Folder")
	nova.Name = "Moveis"
	nova.Parent = RS
	pastaMoveisRS = nova
end

local acaoEvent = pastaMoveisRS:FindFirstChild("Acao") :: RemoteEvent?
if not acaoEvent then
	local ev = Instance.new("RemoteEvent")
	ev.Name = "Acao"
	ev.Parent = pastaMoveisRS
	acaoEvent = ev
end

local registrados: { [Model]: boolean } = {}
local fechadas: { [Model]: CFrame } = {}
local movendo: { [Model]: boolean } = {}
local colisoesOriginais: { [Model]: { [BasePart]: boolean } } = {}

local function lerNumero(inst: Instance, attr: string, padrao: number): number
	local v = inst:GetAttribute(attr)
	return if typeof(v) == "number" then v else padrao
end

local function lerSentido(inst: Instance): number
	local v = inst:GetAttribute("SentidoAbertura")
	if typeof(v) == "number" and v < 0 then
		return -1
	end
	return 1
end

local function nomeRuido(tipo: string): string
	if tipo == "Gaveta" then
		return "gaveta"
	elseif tipo == "Correr" then
		return "porta_correr"
	end
	return "porta_movel"
end

local function dispararBindable(nome: string, ...: any)
	local ev = SSS:FindFirstChild(nome)
	if ev and ev:IsA("BindableEvent") then
		ev:Fire(...)
	end
end

local function tocarSom(modelo: Model, chave: string, volume: number, velocidade: number?)
	local sons = M.SONS
	local id = if typeof(sons) == "table" then sons[chave] else nil
	local pp = modelo.PrimaryPart
	if typeof(id) ~= "string" or id == "" or not pp then
		return
	end
	local som = Instance.new("Sound")
	som.SoundId = id
	som.Volume = volume
	som.PlaybackSpeed = velocidade or 1
	som.RollOffMode = Enum.RollOffMode.InverseTapered
	som.RollOffMaxDistance = 35
	som.RollOffMinDistance = 4
	som.Parent = pp
	som:Play()
	Debris:AddItem(som, 3)
end

local function calcularAlvo(modelo: Model, base: CFrame, tipo: string, f: number): CFrame
	if tipo == "Gaveta" then
		local dist = lerNumero(modelo, "DistanciaAbertura", 1.5)
		return base * CFrame.new(0, 0, -dist * f)
	elseif tipo == "Correr" then
		local dist = lerNumero(modelo, "DistanciaAbertura", 2)
		local sent = lerSentido(modelo)
		return base * CFrame.new(dist * sent * f, 0, 0)
	elseif tipo == "Dobradica" then
		local ang = lerNumero(modelo, "AnguloAbertura", 95)
		local sent = lerSentido(modelo)
		return base * CFrame.Angles(0, math.rad(ang * sent) * f, 0)
	end
	return base
end

local function definirColisao(modelo: Model, restaurar: boolean)
	local mapa = colisoesOriginais[modelo]
	if not mapa then
		return
	end
	for part, orig in mapa do
		if part.Parent then
			part.CanCollide = if restaurar then orig else false
		end
	end
end

local function limpar(modelo: Model)
	registrados[modelo] = nil
	fechadas[modelo] = nil
	movendo[modelo] = nil
	colisoesOriginais[modelo] = nil
end

local function registrar(inst: Instance)
	if not inst:IsA("Model") or registrados[inst] then
		return
	end
	if pastaPortas and inst:IsDescendantOf(pastaPortas) then
		return
	end

	local tipo = inst:GetAttribute("TipoAbertura")
	if typeof(tipo) ~= "string" or not TIPOS_VALIDOS[tipo] then
		return
	end
	if not inst.PrimaryPart then
		warn("[Lab_Moveis] Model com TipoAbertura sem PrimaryPart (Eixo):", inst:GetFullName())
		return
	end

	registrados[inst] = true
	if not CS:HasTag(inst, TAG) then
		CS:AddTag(inst, TAG)
	end

	local pivotInicial = inst:GetPivot()
	fechadas[inst] = pivotInicial
	inst:SetAttribute("Fechada", pivotInicial)
	if inst:GetAttribute("Aberta") == nil then
		inst:SetAttribute("Aberta", false)
	end

	local mapa: { [BasePart]: boolean } = {}
	for _, desc in inst:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			mapa[desc] = desc.CanCollide
		end
	end
	colisoesOriginais[inst] = mapa

	inst.Destroying:Once(function()
		limpar(inst)
	end)
	inst.AncestryChanged:Connect(function(_, parent)
		if not parent or not inst:IsDescendantOf(workspace) then
			limpar(inst)
		end
	end)
end

-- Varredura inicial + suporte a móveis clonados/reciclados durante a partida
for _, desc in workspace:GetDescendants() do
	if desc:IsA("Model") and desc:GetAttribute("TipoAbertura") ~= nil then
		registrar(desc)
	end
end

workspace.DescendantAdded:Connect(function(desc: Instance)
	if desc:IsA("Model") then
		task.defer(function()
			if desc.Parent and desc:GetAttribute("TipoAbertura") ~= nil then
				registrar(desc)
			end
		end)
	end
end)

local function mover(modelo: Model, abrir: boolean, tempo: number, rapido: boolean)
	local base = fechadas[modelo]
	local tipo = modelo:GetAttribute("TipoAbertura")
	if not base or typeof(tipo) ~= "string" or not TIPOS_VALIDOS[tipo] then
		return
	end
	if movendo[modelo] or modelo:GetAttribute("Aberta") == abrir then
		return
	end

	movendo[modelo] = true
	modelo:SetAttribute("Movendo", true)
	modelo:SetAttribute("Aberta", abrir)
	definirColisao(modelo, false)

	local duracao = math.max(tempo, 0.05)
	local estilo = if rapido then Enum.EasingStyle.Quad else Enum.EasingStyle.Sine
	local direcao = if rapido then Enum.EasingDirection.Out else Enum.EasingDirection.InOut

	tocarSom(modelo, tipo, if rapido then 0.85 else 0.35, if rapido then 1.25 else 0.85)

	local inicio = os.clock()
	task.spawn(function()
		local a = 0
		while a < 1 do
			if not modelo.Parent or not registrados[modelo] then
				break
			end
			a = math.min((os.clock() - inicio) / duracao, 1)
			local s = TweenService:GetValue(a, estilo, direcao)
			local f = if abrir then s else 1 - s
			modelo:PivotTo(calcularAlvo(modelo, base, tipo, f))
			if a < 1 then
				task.wait()
			end
		end

		if modelo.Parent and registrados[modelo] then
			modelo:PivotTo(calcularAlvo(modelo, base, tipo, if abrir then 1 else 0))
			definirColisao(modelo, not (abrir and M.DESLIGA_COLISAO_ABERTO))
			modelo:SetAttribute("Movendo", nil)
		end
		movendo[modelo] = nil
	end)
end

(acaoEvent :: RemoteEvent).OnServerEvent:Connect(function(player: Player, movelRaw: unknown, modo: unknown)
	if typeof(movelRaw) ~= "Instance" or not movelRaw:IsA("Model") then
		return
	end
	if modo ~= "rapido" and modo ~= "lento" then
		return
	end

	local modelo = movelRaw :: Model
	if not registrados[modelo] or not modelo:IsDescendantOf(workspace) or movendo[modelo] then
		return
	end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then
		return
	end

	local base = fechadas[modelo]
	if not base then
		return
	end

	local dFechada = (root.Position - base.Position).Magnitude
	local dAtual = (root.Position - modelo:GetPivot().Position).Magnitude
	if math.min(dFechada, dAtual) > M.ALCANCE + 2.5 then
		return
	end

	if modelo:GetAttribute("Trancado") == true then
		tocarSom(modelo, "Trancado", 0.6, 1)
		return
	end

	local tipo = modelo:GetAttribute("TipoAbertura") :: string
	local abrir = not (modelo:GetAttribute("Aberta") == true)
	local rapido = modo == "rapido"
	local tempo = if rapido
		then lerNumero(modelo, "VelocidadeRapida", M.RAPIDA_PADRAO)
		else lerNumero(modelo, "VelocidadeFurtiva", M.LENTA_PADRAO)

	mover(modelo, abrir, tempo, rapido)

	if rapido then
		local ruido = lerNumero(modelo, "NivelRuidoRapido", M.RUIDO_RAPIDO_PADRAO)
		if ruido > 0 then
			dispararBindable("BarulhoAcao", player, ruido, nomeRuido(tipo))
		end
		if M.ESTAMINA_RAPIDA > 0 then
			dispararBindable("GastarEstamina", player, M.ESTAMINA_RAPIDA)
		end
	elseif M.EMITIR_RUIDO_FURTIVO then
		local ruido = lerNumero(modelo, "NivelRuidoFurtivo", M.RUIDO_FURTIVO_PADRAO)
		if ruido > 0 then
			dispararBindable("BarulhoAcao", player, ruido, nomeRuido(tipo))
		end
	end
end)