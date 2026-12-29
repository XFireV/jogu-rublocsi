--!nonstrict
-- Lab_Portas: abrir, fechar e trancar (Aberta, Trancada, LadoDentro)
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local cfg = require(RS:WaitForChild("Lab_ConfigIA") :: ModuleScript)
local P = cfg.PORTA
local pasta = workspace:WaitForChild("LaboratorioSecreto"):WaitForChild("Portas")
local pastaPortasRS = RS:WaitForChild("Portas")

local acaoEvent = pastaPortasRS:WaitForChild("Acao") :: RemoteEvent
local espiarEvent = pastaPortasRS:WaitForChild("Espiar") :: RemoteEvent

local movendo: { [Model]: boolean } = {}
local extras: { [Model]: { Instance } } = {} -- sombra, olho e respiração de cada porta

local function validarPorta(valor: unknown): Model?
	if typeof(valor) == "Instance" and valor:IsA("Model") then
		return valor
	end
	return nil
end

local function obterAtributos(porta: Model): (BasePart?, CFrame?, Vector3?)
	local folha = porta.PrimaryPart
	local fechada = porta:GetAttribute("Fechada")
	local dentro = porta:GetAttribute("LadoDentro")
	if not folha or typeof(fechada) ~= "CFrame" or typeof(dentro) ~= "Vector3" then
		return nil, nil, nil
	end
	return folha, fechada, dentro
end

local function somarGolpe(porta: Model)
	local atual = porta:GetAttribute("Golpe")
	local total = if typeof(atual) == "number" then atual else 0
	porta:SetAttribute("Golpe", total + 1)
end

local function dispararBindable(nome: string, ...: any)
	local ev = SSS:FindFirstChild(nome)
	if ev and ev:IsA("BindableEvent") then
		ev:Fire(...)
	end
end

-- Atualiza o atributo Fechada automaticamente se o mapa foi movido no Studio
local function sincronizarPortas()
	local corrigidas = 0
	local semLadoDentro = 0
	for _, desc in pasta:GetDescendants() do
		if
			desc:IsA("Model")
			and desc.PrimaryPart
			and (desc.Parent == pasta or desc:GetAttribute("Fechada") ~= nil or desc:GetAttribute("LadoDentro") ~= nil)
		then
			local folha = desc.PrimaryPart
			local fechada = desc:GetAttribute("Fechada")
			local aberta = desc:GetAttribute("Aberta") == true
			local quebrada = desc:GetAttribute("Quebrada") == true
			if not aberta and not quebrada then
				if typeof(fechada) ~= "CFrame" or (fechada.Position - folha.Position).Magnitude > 0.5 then
					desc:SetAttribute("Fechada", folha.CFrame)
					corrigidas += 1
				end
			end
			if typeof(desc:GetAttribute("LadoDentro")) ~= "Vector3" then
				semLadoDentro += 1
				warn("[Lab_Portas] Porta sem atributo LadoDentro:", desc:GetFullName())
			end
		end
	end
	if corrigidas > 0 then
		warn("[Lab_Portas] Atributo Fechada sincronizado em " .. corrigidas .. " porta(s).")
	end
	if semLadoDentro > 0 then
		warn("[Lab_Portas] Total de portas sem LadoDentro:", semLadoDentro)
	end
end

local function mover(porta: Model, abrirPorta: boolean, tempo: number, por: string?)
	local folha, fechada, dentro = obterAtributos(porta)
	if not folha or not fechada or not dentro then
		return
	end
	if movendo[porta] or porta:GetAttribute("Quebrada") or porta:GetAttribute("Aberta") == abrirPorta then
		return
	end

	movendo[porta] = true
	porta:SetAttribute("Movendo", true)
	if por then
		porta:SetAttribute("UltimaAcaoPor", por)
	end

	local largura = folha.Size.X
	local dobradica = fechada * CFrame.new(-largura / 2, 0, 0)
	-- abre para dentro da sala em qualquer orientação da porta
	local sentido = if dentro:Dot(fechada.LookVector) >= 0 then 1 else -1
	local alvo = if abrirPorta then 1 else 0

	porta:SetAttribute("Aberta", abrirPorta)
	folha.CanCollide = false -- não empurra ninguém enquanto gira

	local inicio = os.clock()
	task.spawn(function()
		local a = 0
		while a < 1 do
			if porta:GetAttribute("Quebrada") or not porta.Parent then
				break
			end
			a = math.min((os.clock() - inicio) / tempo, 1)
			local f = if alvo == 1 then a else 1 - a
			folha.CFrame = dobradica
				* CFrame.Angles(0, sentido * math.rad(P.GIRO) * f, 0)
				* CFrame.new(largura / 2, 0, 0)
			if a < 1 then
				task.wait()
			end
		end
		if not porta:GetAttribute("Quebrada") and folha.Parent then
			folha.CanCollide = not abrirPorta
		end
		if porta.Parent then
			porta:SetAttribute("Movendo", nil)
		end
		movendo[porta] = nil
	end)
end

-- Executa antes de conectar os eventos (replica o Fechada atualizado para o cliente)
sincronizarPortas()

-- Ações do jogador: registradas primeiro para não travar caso eventos do monstro atrasem
acaoEvent.OnServerEvent:Connect(function(player: Player, portaRaw: unknown, acao: unknown)
	local porta = validarPorta(portaRaw)
	if not porta or not porta:IsDescendantOf(pasta) or movendo[porta] then
		return
	end

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then
		return
	end

	local folha, fechada, ladoDentro = obterAtributos(porta)
	if not folha or not fechada or not ladoDentro then
		return
	end

	local centro = fechada.Position
	if (root.Position - centro).Magnitude > P.ALCANCE + 1 or porta:GetAttribute("Quebrada") then
		return
	end

	if acao == "trancar" then
		-- só pelo lado de dentro e com a porta fechada
		local dentro = (root.Position - centro):Dot(ladoDentro) > 0.3
		if not dentro or porta:GetAttribute("Aberta") then
			return
		end
		local trancar = not (porta:GetAttribute("Trancada") == true)
		porta:SetAttribute("Trancada", trancar)
		local mod = folha:FindFirstChildOfClass("PathfindingModifier")
		if mod then
			mod.PassThrough = not trancar
		end
		-- estalo seco do ferrolho (ao trancar e ao destrancar)
		dispararBindable("BarulhoAcao", player, cfg.FERROLHO.BARRAS, "TrancaPorta")
		local som = Instance.new("Sound")
		som.SoundId = "rbxassetid://9112997947"
		som.Volume = 0.8
		som.RollOffMaxDistance = cfg.FERROLHO.ALCANCE
		som.Parent = folha
		som:Play()
		Debris:AddItem(som, 2)
	elseif acao == "rapido" or acao == "lento" then
		if porta:GetAttribute("Trancada") then
			return
		end
		local abrir = not (porta:GetAttribute("Aberta") == true)
		local tempo = if acao == "rapido" then P.RAPIDA else P.LENTA
		mover(porta, abrir, tempo, "Jogador")
		if acao == "rapido" then
			dispararBindable("BarulhoAcao", player, P.BARULHO, "porta")
			dispararBindable("GastarEstamina", player, cfg.ESTAMINA.PORTA_RAPIDA)
		end
	end
end)

-- quem está olhando por qual fechadura
espiarEvent.OnServerEvent:Connect(function(player: Player, portaRaw: unknown)
	local char = player.Character
	if not char then
		return
	end
	if portaRaw == nil then
		char:SetAttribute("EspiandoPorta", nil)
		return
	end

	local porta = validarPorta(portaRaw)
	local root = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local nomePorta: string? = nil

	if
		porta
		and porta:IsDescendantOf(pasta)
		and root
		and root:IsA("BasePart")
		and hum
		and hum.Health > 0
		and not porta:GetAttribute("Aberta")
		and not porta:GetAttribute("Quebrada")
	then
		local fechada = porta:GetAttribute("Fechada")
		if typeof(fechada) == "CFrame" and (root.Position - fechada.Position).Magnitude <= P.ALCANCE + 1 then
			nomePorta = porta.Name
		end
	end

	char:SetAttribute("EspiandoPorta", nomePorta)
end)

---------------- PISTAS E ARROMBAMENTO (comandado pelo monstro)
local SONS: { [string]: string } = {
	golpe = "rbxassetid://9114141265",
	quebra = "rbxassetid://9113431334",
	estalo = "rbxassetid://9112997947",
	respirar = "rbxassetid://9113586144",
}

local function tocar(
	porta: Model,
	nome: string,
	volume: number,
	velocidade: number,
	alcance: number,
	duracao: number?
): Sound?
	local folha = porta.PrimaryPart
	local soundId = SONS[nome]
	if not folha or not soundId then
		return nil
	end
	local som = Instance.new("Sound")
	som.SoundId = soundId
	som.Volume = volume
	som.PlaybackSpeed = velocidade
	som.RollOffMode = Enum.RollOffMode.InverseTapered
	som.RollOffMaxDistance = alcance
	som.RollOffMinDistance = 6
	som.Parent = folha
	som:Play()
	Debris:AddItem(som, duracao or 6)
	return som
end

local function balancar(porta: Model, graus: number, vezes: number)
	if porta:GetAttribute("Aberta") then
		return
	end
	local folha, fechada = obterAtributos(porta)
	if not folha or not fechada then
		return
	end
	task.spawn(function()
		for i = 1, vezes do
			if porta:GetAttribute("Aberta") or movendo[porta] or not folha.Parent then
				return
			end
			local angulo = if i % 2 == 0 then graus else -graus
			folha.CFrame = fechada * CFrame.Angles(0, math.rad(angulo), 0)
			task.wait(0.06)
		end
		if not porta:GetAttribute("Aberta") and not movendo[porta] and folha.Parent then
			folha.CFrame = fechada
		end
	end)
end

local function peca(
	porta: Model,
	nome: string,
	tam: Vector3,
	cf: CFrame,
	cor: Color3,
	material: Enum.Material,
	transparencia: number
): Part
	local p = Instance.new("Part")
	p.Name = nome
	p.Size = tam
	p.CFrame = cf
	p.Color = cor
	p.Material = material
	p.Transparency = transparencia
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = porta
	return p
end

local function limpar(porta: Model)
	local lista = extras[porta]
	if lista then
		for _, o in lista do
			if o.Parent then
				o:Destroy()
			end
		end
	end
	extras[porta] = {}
end

-- Conecta os BindableEvents do monstro sem bloquear o script
task.spawn(function()
	local abrirPortaEvent = SSS:WaitForChild("AbrirPorta") :: BindableEvent
	abrirPortaEvent.Event:Connect(function(portaRaw: unknown, forte: boolean?)
		local porta = validarPorta(portaRaw)
		if not porta or not porta.Parent or not porta.PrimaryPart then
			return
		end
		if porta:GetAttribute("Trancada") or porta:GetAttribute("Aberta") or movendo[porta] then
			return
		end

		local tempo = if forte then cfg.FRUSTRACAO.PORTA_FORTE else P.MONSTRO_TEMPO
		mover(porta, true, tempo, "Monstro")

		if forte then -- estrondo, sem quebrar
			local som = Instance.new("Sound")
			som.SoundId = "rbxassetid://9113431334"
			som.Volume = 2
			som.RollOffMaxDistance = 130
			som.Parent = porta.PrimaryPart
			som:Play()
			Debris:AddItem(som, 4)
			somarGolpe(porta)
		end
	end)
end)

task.spawn(function()
	local fecharPortaEvent = SSS:WaitForChild("FecharPorta") :: BindableEvent
	fecharPortaEvent.Event:Connect(function(portaRaw: unknown)
		local porta = validarPorta(portaRaw)
		if not porta or not porta.Parent or not porta.PrimaryPart then
			return
		end
		mover(porta, false, P.MONSTRO_TEMPO, "Monstro")
	end)
end)

task.spawn(function()
	local arrombarPortaEvent = SSS:WaitForChild("ArrombarPorta") :: BindableEvent
	arrombarPortaEvent.Event:Connect(function(portaRaw: unknown, acao: unknown)
		local porta = validarPorta(portaRaw)
		if not porta or not porta.Parent then
			return
		end
		extras[porta] = extras[porta] or {}

		if acao == "limpar" then
			limpar(porta)
			return
		end

		local folha, fechada, dentro = obterAtributos(porta)
		if not folha or not fechada or not dentro then
			return
		end

		if acao == "estalo" then
			tocar(porta, "estalo", 1, 0.8, 30)
			balancar(porta, 0.7, 6)
		elseif acao == "respirar" then
			local som = tocar(porta, "respirar", 0.7, 0.55, 22, 60)
			if som then
				som.Looped = true
				local eq = Instance.new("EqualizerSoundEffect")
				eq.HighGain = -18
				eq.MidGain = -4
				eq.LowGain = 4
				eq.Parent = som
				table.insert(extras[porta], som)
			end
		elseif acao == "sombra" then
			-- sombra na fresta, do lado de dentro (altura relativa à folha para qualquer andar)
			local chaoY = fechada.Position.Y - folha.Size.Y / 2 + 0.03
			local base = CFrame.new(fechada.Position.X, chaoY, fechada.Position.Z) + dentro * 0.8
			local sombra = peca(
				porta,
				"Sombra",
				Vector3.new(2.6, 0.04, 0.9),
				base * CFrame.new(-1.2, 0, 0),
				Color3.new(0, 0, 0),
				Enum.Material.SmoothPlastic,
				0.3
			)
			TweenService:Create(
				sombra,
				TweenInfo.new(2.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ CFrame = base * CFrame.new(1.2, 0, 0) }
			):Play()
			table.insert(extras[porta], sombra)
		elseif acao == "olho" then
			tocar(porta, "estalo", 0.5, 0.6, 20)
			local pos = fechada * CFrame.new(folha.Size.X / 2 - 0.7, -1, 0)
			local olho = peca(
				porta,
				"Olho",
				Vector3.new(0.16, 0.12, 0.08),
				pos + dentro * 0.34,
				Color3.fromRGB(190, 40, 30),
				Enum.Material.Neon,
				0.15
			)
			table.insert(extras[porta], olho)
		elseif acao == "olho_fora" then
			local olho = porta:FindFirstChild("Olho")
			if olho then
				olho:Destroy()
			end
		elseif acao == "viu" then
			porta:SetAttribute("Viu", workspace:GetServerTimeNow())
		elseif acao == "golpe" then
			tocar(porta, "golpe", 2, 0.9, 110)
			balancar(porta, 4, 4)
			somarGolpe(porta)
		elseif acao == "quebrar" then
			limpar(porta)
			tocar(porta, "quebra", 2.5, 0.8, 160)
			porta:SetAttribute("Quebrada", true) -- até o fim da partida
			porta:SetAttribute("Trancada", false)
			porta:SetAttribute("Aberta", true)
			somarGolpe(porta)
			local mod = folha:FindFirstChildOfClass("PathfindingModifier")
			if mod then
				mod.PassThrough = true
			end
			folha.CanCollide = false
			local largura = folha.Size.X
			local dobradica = fechada * CFrame.new(-largura / 2, 0, 0)
			local sentido = if dentro:Dot(fechada.LookVector) >= 0 then 1 else -1
			-- escancarada e torta
			folha.CFrame = dobradica
				* CFrame.Angles(0, sentido * math.rad(108), 0)
				* CFrame.Angles(0, 0, math.rad(-5))
				* CFrame.new(largura / 2, -0.15, 0)
		end
	end)
end)