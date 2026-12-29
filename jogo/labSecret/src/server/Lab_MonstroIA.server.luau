--!nonstrict
-- Lab_MonstroIA: FSM completa (visão + checagem baixa, audição, rotas alternativas, rastreio direcional,
-- frustração escalável, dedução de esconderijo, respiração sob pressão, anti-loop, falsa retirada, adaptação,
-- beco sem saída, travessia perpendicular de portas e espreita de quina)
local Estado = {}
local Funcoes = {}

local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local SSS = game:GetService("ServerScriptService")
local cfg = require(game:GetService("ReplicatedStorage"):WaitForChild("Lab_ConfigIA"))
local Arbitro = require(SSS:WaitForChild("StimulusArbiter"))
local SistemaAcustico = require(SSS:WaitForChild("Lab_SistemaAcustico"))
local BoostCorredor = require(SSS:WaitForChild("Lab_BoostCorredor"))
local ProgressaoMonstro = require(SSS:WaitForChild("Lab_ProgressaoMonstro"))
local Config = {
	BN = cfg.BUSCA_NIVEIS,
	AC = cfg.ACUSTICA,
	M = cfg.MONSTRO,
	F = cfg.FRENESI,
	S = cfg.AUDICAO,
	FSM = cfg.FSM,
	R = cfg.RASTREIO,
	BU = cfg.BUSCA,
	A = cfg.ARBITRO,
	D = cfg.DESAFIO,
	CORRIDA = cfg.BARULHO.LIMITE_CORRIDA,
	V = cfg.VISAO,
	P = cfg.PORTA,
	SALAS = cfg.SALAS,
}

---------------------------------------------------------------- AJUSTES DAS MECÂNICAS
local FRUSTRA = {
	DURACAO_BASE = 14,
	DURACAO_POR_FUGA = 7,
	DURACAO_MAX = 60,
	VEL_MULT_BASE = 0.88,
	VEL_MULT_POR_FUGA = 0.015,
	VEL_MULT_MAX = 0.96,
	CHANCE_SALA_BASE = 0.72,
	CHANCE_SALA_POR_FUGA = 0.06,
	CHANCE_SALA_MAX = 0.95,
	PONTOS_BASE = 2,
	PONTOS_POR_FUGA = 1,
	PONTOS_MAX = 8,
	CONSCIENCIA_PISO = 62,
	QUEDA_BUSCA_MULT = 0.45,
	TEMPO_MIN_CACA = 1.2,
	RASTREIO_GRACA_MULT = 1.6,
	RASTREIO_MAX_MULT = 2.0,
	BUSCA_TEMPO_MULT = 1.8,
	ALCANCE_SALAS_DIRECAO = 55,
	CONE_DIRECAO = 65,
	MAX_SALAS_FILA = 5,
	LIMITE_PORTA_DIRECAO = 30,
	JANELA_PORTA_RECENTE = 8,
	TRACO_CAMINHADA_JANELA = 2.6,
}

local DEDUCAO = {
	JANELA_VISAO = 20,      -- s máximos desde que viu o player na sala
	DURACAO_BASE = 20,      -- busca detalhada base
	DURACAO_BECO = 12,      -- bônus quando a sala tem apenas 1 porta
	MAX_ESCONDERIJOS = 8,
	PAUSA_PONTO = 1.55,     -- tempo parado inspecionando/olhando embaixo
	PAUSA_MESA = 1.85,
	CONSCIENCIA_PISO = 68,
}

local PRESSAO = {
	ALCANCE_NORMAL = 15,
	ALCANCE_TENSO = 20,     -- durante dedução, varredura silenciosa ou falsa retirada
	SUBIDA_BASE = 9.0,      -- por segundo colado ao monstro
	DECAI = 10.0,           -- por segundo fora do alcance
	LIMIAR_SUSPIRO = 55,    -- começa a soltar micro-barulho de respiração
	INTERVALO_MAX = 4.2,
	INTERVALO_MIN = 1.8,
}

local LOOP = {
	TEMPO_MIN = 4.2,        -- reduz conforme o jogador repete loops
	TEMPO_MIN_FLOOR = 2.6,
	DIST_MIN = 4.5,
	DIST_MAX = 28,
	ANGULO_MIN_GRAUS = 135, -- rotação acumulada em volta de um obstáculo
	DURACAO_CORTE = 3.2,
	RECARGA = 6.0,
}

local FALSA = {
	CHANCE_POS_DEDUCAO = 0.65,
	CHANCE_POS_BECO = 0.55,
	DIST_SAIDA = 13,
	PAUSA_FORA_MIN = 0.9,
	PAUSA_FORA_MAX = 1.5,
	VEL_VOLTA_MULT = 0.55,
	ESPREITA_BASE = 5.2,
	ESPREITA_MAX = 9.5,
}

local BECO = {
	VEL_MULT = 0.52,
	OUVIDO_MULT = 1.45,     -- amplificação de audição para respiração/micro-sons
	BONUS_TEMPO = 10,
	BONUS_PONTOS = 3,
}

local ROTA_ALT = {
	DIST_MAX = 36,           -- comprimento real máximo (studs, soma dos waypoints) para ir pela outra porta
	DIST_MAX_FRUSTRADO = 28, -- limite menor durante perseguição/frustração (arromba mais rápido)
	RAZAO_MAX = 1.65,        -- caminho real / distância direta até o destino
	RAZAO_PISO = 22,         -- folga mínima para contornos curtos entre duas portas próximas
}

local PORTA_NAV = {
	OFFSET_FORA = 2.8,        -- studs antes e depois do centro do vão, na normal da porta
	RAIO_DETECCAO_VAO = 11,   -- distância máxima da porta para ativar alinhamento perpendicular
	DIST_SEG_MAX = 5.5,       -- distância máxima do centro do vão até o segmento monstro->alvo
	DIST_CHEGADA_PONTO = 1.6, -- tolerância para avançar entre entrada, centro e saída
	TIMEOUT = 3.0,            -- tempo limite de uma travessia
	COOLDOWN_PORTA = 1.0,     -- evita re-disparar imediatamente na porta recém-cruzada
	TRAVA_TEMPO = 0.55,       -- s quase parado perto de porta antes de forçar alinhamento ao vão
	TRAVA_DIST = 0.55,        -- deslocamento mínimo esperado em TRAVA_TEMPO
	DIST_PROX_PORTA = 8.5,    -- raio para buscar porta no destravamento rápido
	COOLDOWN_UNSTICK = 1.8,   -- evita forçar destravamento repetido na mesma porta
}

local ESPREITA = {
	HABILITADA = true,
	CONSCIENCIA_MIN = 45,    -- consciência mínima para emboscar
	FRUSTRACAO_MIN = 2,      -- ou nível de frustração (fugas) mínimo
	CHANCE = 0.45,           -- chance ao ouvir barulho vindo de dentro de uma sala
	DURACAO_MIN = 4.0,       -- tempo mínimo espreitando atrás do batente
	DURACAO_MAX = 8.0,       -- tempo máximo espreitando
	COOLDOWN = 45,           -- recarga global entre espreitas
	OFFSET_LATERAL = 3.2,    -- studs para o lado do batente/quina (fora do vão)
	OFFSET_RECUO = 2.6,      -- studs recuado para fora da parede, no corredor
	DIST_SOM_MIN = 6,        -- evita espreitar se já está colado no som
	DIST_SOM_MAX = 55,       -- distância máxima até a sala/porta
	DIST_CANCEL_PERTO = 9,   -- barulho muito próximo (fora da sala ou correndo) quebra a espreita
}

---------------------------------------------------------------- REFERÊNCIAS
local lab = workspace:WaitForChild("LaboratorioSecreto")
local monstro = lab:WaitForChild("Monstro")
local hum = monstro:WaitForChild("Humanoid")
local root = monstro:WaitForChild("HumanoidRootPart")
local pontos = lab:WaitForChild("PontosPatrulha"):GetChildren()
local areas = lab:WaitForChild("AreasDeItens"):GetChildren()
local pastaDecor = lab:WaitForChild("Decoracao")
local pastaEsc = lab:FindFirstChild("Esconderijos") -- opcional
root:SetNetworkOwner(nil)
hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)

local portas = lab:WaitForChild("Portas")
local abrirEvento = SSS:WaitForChild("AbrirPorta")

local solido = RaycastParams.new()
solido.FilterType = Enum.RaycastFilterType.Include
solido.RespectCanCollide = true
solido.FilterDescendantsInstances = { lab:WaitForChild("Estrutura"), pastaDecor, portas }

local chaoFiltro = RaycastParams.new()
chaoFiltro.FilterType = Enum.RaycastFilterType.Include
chaoFiltro.RespectCanCollide = true
chaoFiltro.FilterDescendantsInstances = { lab.Estrutura }

local listaParedes = {}
for _, p in lab.Estrutura:GetDescendants() do
	if p:IsA("BasePart") and p.Name == "Parede" then table.insert(listaParedes, p) end
end
local paredes = RaycastParams.new()
paredes.FilterType = Enum.RaycastFilterType.Include
paredes.RespectCanCollide = true
paredes.FilterDescendantsInstances = listaParedes

local filtroPortas = RaycastParams.new()
filtroPortas.FilterType = Enum.RaycastFilterType.Include
filtroPortas.FilterDescendantsInstances = { portas }

Estado.horaMudancaPorta = {}

-- PathfindingModifier dinâmico para portas destrancadas/quebradas vs trancadas
Funcoes.garantirModificadorPorta = function(porta)
	local function portaLivre()
		return porta:GetAttribute("Quebrada") == true or not porta:GetAttribute("Trancada")
	end
	local function atualizarTodos()
		local livrePorta = portaLivre()
		local label = livrePorta and "PortaPassagem" or "PortaTrancada"
		for _, inst in porta:GetDescendants() do
			local mod = inst:FindFirstChild("ModPortaIA")
			if mod and mod:IsA("PathfindingModifier") then
				mod.Label = label
				mod.PassThrough = livrePorta
			end
		end
	end
	local function aplicar(inst)
		if not inst:IsA("BasePart") then return end
		local nome = string.lower(inst.Name)
		if nome:find("batente") or nome:find("moldura") or nome:find("guarnicao") or nome:find("parede") then
			return
		end
		local mod = inst:FindFirstChild("ModPortaIA")
		if not mod then
			mod = Instance.new("PathfindingModifier")
			mod.Name = "ModPortaIA"
			mod.Parent = inst
		end
		local livrePorta = portaLivre()
		mod.Label = livrePorta and "PortaPassagem" or "PortaTrancada"
		mod.PassThrough = livrePorta
	end
	for _, inst in porta:GetDescendants() do aplicar(inst) end
	porta.DescendantAdded:Connect(aplicar)

	local function registrarMudanca()
		if porta:GetAttribute("UltimaAcaoPor") ~= "Monstro" then
			Estado.horaMudancaPorta[porta] = os.clock()
		end
	end
	porta:GetAttributeChangedSignal("Trancada"):Connect(function()
		atualizarTodos()
		registrarMudanca()
	end)
	porta:GetAttributeChangedSignal("Quebrada"):Connect(atualizarTodos)
	porta:GetAttributeChangedSignal("Aberta"):Connect(registrarMudanca)
end
for _, porta in portas:GetChildren() do Funcoes.garantirModificadorPorta(porta) end
portas.ChildAdded:Connect(Funcoes.garantirModificadorPorta)

Estado.rng = Random.new()
local AGENTE = {
	AgentRadius = 2,
	AgentHeight = 7,
	AgentCanJump = false,
	WaypointSpacing = 2.5,
	Costs = { PortaPassagem = 1, PortaTrancada = math.huge },
}
local path = PathfindingService:CreatePath(AGENTE)
local _pathSom = PathfindingService:CreatePath(AGENTE)
local pathAlt = PathfindingService:CreatePath(AGENTE)
Estado.rota, Estado.indice, Estado.destinoRota, Estado.horaRota = nil, 1, Vector3.zero, 0

local paredeFisica = RaycastParams.new()
paredeFisica.FilterType = Enum.RaycastFilterType.Include
paredeFisica.FilterDescendantsInstances = solido.FilterDescendantsInstances
paredeFisica.RespectCanCollide = true

---------------------------------------------------------------- ESTADO INTERNO
local PERSEG_EXTRA = {
	GRACA_MULT = 1,
	RASTREIO_MULT = 1,
	BUSCA_MULT = 1,
	BUSCA_PONTOS_EXTRA = 0,
	QUEDA_BUSCA_MULT = 1,
}

local habitos = {
	armarios = 0,
	mesas = 0,
	cantos = 0,
	trancas = 0,
	corridas = 0,
	loops = 0,
	falsaRetiradaPego = 0,
}
local throttleHabito = {} -- [chave] = os.clock()

Estado.fugas = 0
Estado.frustradoAte = 0
Estado.tevePerseguicaoReal, Estado.fugaContada = false, false
Estado.historicoVisao = {}
Estado.ultimaHoraAmostra = 0
Estado.ultimaDirFuga = Vector3.zero
Estado.salaUltima, Estado.salaAnterior = nil, nil
Estado.horaSalaUltima = -999
Estado.idSalaUltima = nil

-- estados das mecânicas
Estado.deducao = nil          -- { sala, id, certeza, pontos, idx, fim, pausa, pausaAte, vazios, atual }
Estado.varreduraSilenciosa = false -- Beco sem saída
Estado.salaVarredura = nil
Estado.checandoBaixo = false       -- Checagem baixa debaixo de mesas/bancadas
Estado.silencioso = false          -- zera áudio de passos (varredura / falsa retirada / espreita)
Estado.passosPesados = false       -- marca saída barulhenta da falsa retirada
Estado.pressao = {}                -- [player] = { val = 0..100, proxSom = 0 }
Estado.loopState = {
	id = "",
	amostras = {},
	minDist = math.huge,
	inicio = 0,
	proxAmostra = 0,
	cooldownAte = 0,
	ativoAte = 0,
	destino = nil,
}

-- estado de travessia perpendicular de porta e destravamento rápido
Estado.travessiaPorta = nil     -- { porta, pontos, idx, sinalM, normal, centro, fim }
Estado.ultimaPortaCruzada = { porta = nil, ate = 0 }
Estado.ultimaUnstickPorta = {}       -- [porta] = os.clock()
Estado.travaPortaRef = { pos = root.Position, hora = os.clock() }

-- estado de Emboscada em Corredor / Espreita de Quina
Estado.espreita = nil           -- { sala, porta, pontoEspera, olharAlvo, no, fase, inicio, esperaInicio, ate }
Estado.espreitaCooldownAte = 0
Estado.espreitaTestadaFonte = {}     -- [chave] = os.clock()

Estado.arb = Arbitro.novo()
Estado.boostCorredor = BoostCorredor.novo()
Estado.progMonstro = ProgressaoMonstro.novo(monstro)
Estado.consciencia, Estado.estado = 0, "Patrulha"
Estado.presa, Estado.rastreio, Estado.busca, Estado.blefe = nil, nil, nil, nil
Estado.destinoPatrulha, Estado.pausaAte = nil, 0
Estado.carregaAte, Estado.frenesiAte, Estado.proximoFrenesi, Estado.brilho = 0, 0, nil, nil
Estado.caixa, Estado.cacheSom, Estado.calor = {}, {}, {}
Estado.refPos, Estado.refHora, Estado.travado, Estado.recalcTravado = root.Position, os.clock(), false, false
Estado.ultimaDecisao, Estado.horaDecisao = "", 0
Estado.geracao = 0
Estado.suspeito = nil
Estado.vig = nil
local Vigilia = require(SSS:WaitForChild("Lab_Vigilia"))
local Comportamento = require(SSS:WaitForChild("Lab_Comportamento"))
Estado.comp = nil
Estado.cacaInicio, Estado.vistaHora, Estado.vistaPos = nil, -math.huge, Vector3.zero

-- atributos iniciais para debug/SFX/animações no cliente
Funcoes.limparAtributosTemporarios = function()
	monstro:SetAttribute("ChecandoBaixo", false)
	monstro:SetAttribute("Silencioso", false)
	monstro:SetAttribute("PassosPesados", false)
	monstro:SetAttribute("AntiLoop", false)
	monstro:SetAttribute("DeducaoAtiva", false)
	monstro:SetAttribute("DeducaoSala", "")
	monstro:SetAttribute("VarreduraSilenciosa", false)
	monstro:SetAttribute("FalsaRetiradaFase", "")
	if monstro:GetAttribute("SubEstado") == "EspreitaQuina" then
		monstro:SetAttribute("SubEstado", "")
	end
end
monstro:SetAttribute("Frenesi", false)
monstro:SetAttribute("SubEstado", "")
monstro:SetAttribute("Fugas", 0)
monstro:SetAttribute("Frustrado", false)
monstro:SetAttribute("NivelFrustracao", 0)
monstro:SetAttribute("RotaAlternativa", "")
monstro:SetAttribute("HabitoDominante", "equilibrado")
Funcoes.limparAtributosTemporarios()

---------------------------------------------------------------- HELPERS BÁSICOS
Funcoes.plano = function(v) return Vector3.new(v.X, 0, v.Z) end
Funcoes.noChao = function(v) return Vector3.new(v.X, root.Position.Y, v.Z) end
Funcoes.chegou = function(p) return Funcoes.plano(p - root.Position).Magnitude < 4 end
Funcoes.servidor = function() return workspace:GetServerTimeNow() end

Funcoes.estaFrustrado = function() return os.clock() < Estado.frustradoAte end
Funcoes.nivelFrustracao = function() return Funcoes.estaFrustrado() and Estado.fugas or 0 end
Funcoes.duracaoFrustrada = function()
	local n = math.max(1, Estado.fugas)
	return math.min(FRUSTRA.DURACAO_BASE + FRUSTRA.DURACAO_POR_FUGA * (n - 1) + math.min(habitos.corridas, 5) * 2, FRUSTRA.DURACAO_MAX + 10)
end
Funcoes.velFrustrada = function()
	local n = math.max(1, Estado.fugas)
	return math.min(FRUSTRA.VEL_MULT_BASE + FRUSTRA.VEL_MULT_POR_FUGA * (n - 1), FRUSTRA.VEL_MULT_MAX)
end
Funcoes.chanceSalaFrustrada = function()
	local n = math.max(1, Estado.fugas)
	return math.min(FRUSTRA.CHANCE_SALA_BASE + FRUSTRA.CHANCE_SALA_POR_FUGA * (n - 1), FRUSTRA.CHANCE_SALA_MAX)
end
Funcoes.atualizarPersegExtra = function()
	if Funcoes.estaFrustrado() then
		local n = math.max(1, Estado.fugas)
		PERSEG_EXTRA.GRACA_MULT = FRUSTRA.RASTREIO_GRACA_MULT
		PERSEG_EXTRA.RASTREIO_MULT = FRUSTRA.RASTREIO_MAX_MULT * (1 + 0.12 * math.min(n - 1, 6))
		PERSEG_EXTRA.BUSCA_MULT = FRUSTRA.BUSCA_TEMPO_MULT * (1 + 0.25 * math.min(n - 1, 6))
		PERSEG_EXTRA.BUSCA_PONTOS_EXTRA = math.min(FRUSTRA.PONTOS_BASE + FRUSTRA.PONTOS_POR_FUGA * (n - 1), FRUSTRA.PONTOS_MAX)
		PERSEG_EXTRA.QUEDA_BUSCA_MULT = FRUSTRA.QUEDA_BUSCA_MULT
	else
		PERSEG_EXTRA.GRACA_MULT = 1
		PERSEG_EXTRA.RASTREIO_MULT = 1
		PERSEG_EXTRA.BUSCA_MULT = 1
		PERSEG_EXTRA.BUSCA_PONTOS_EXTRA = 0
		PERSEG_EXTRA.QUEDA_BUSCA_MULT = 1
	end
end

Funcoes.visaoEfetiva = function()
	return Config.M.VISAO * Estado.progMonstro:multVisao()
end
Funcoes.anguloEfetivo = function()
	return math.min(125, Config.M.ANGULO + Estado.progMonstro:bonusAnguloVisao())
end
Funcoes.faroEfetivo = function()
	return Config.M.FARO + Estado.progMonstro:bonusFaro()
end
Funcoes.perifAlcanceEfetivo = function()
	return Config.V.PERIF_ALCANCE * Estado.progMonstro:multVisao()
end
Funcoes.velPatrulha = function()
	return Config.M.PATRULHA * Estado.progMonstro:multVelocidade()
end
Funcoes.velPerseguicao = function()
	return Config.M.PERSEGUICAO * Estado.progMonstro:multVelocidade()
end

Funcoes.registrar = function(decisao, e)
	if not cfg.DEBUG_IA then return end
	monstro:SetAttribute("Decisao", decisao)
	local agora = os.clock()
	if decisao ~= Estado.ultimaDecisao or agora - Estado.horaDecisao > 1 then
		Estado.ultimaDecisao, Estado.horaDecisao = decisao, agora
		print(("[IA] %s %s | estado=%s consc=%d fugas=%d frust=%s backlog=%d"):format(decisao,
			e and (e.tipo .. " t" .. e.tier) or "", Estado.estado, Estado.consciencia, Estado.fugas, tostring(Funcoes.estaFrustrado()), #Estado.arb.fila))
	end
end

Funcoes.atualizarAtributosHabitos = function()
	local dom, maior = "equilibrado", 1
	for k, v in habitos do
		if v > maior then dom, maior = k, v end
	end
	monstro:SetAttribute("HabitoDominante", dom)
	monstro:SetAttribute("HabitoArmarios", habitos.armarios)
	monstro:SetAttribute("HabitoMesas", habitos.mesas)
	monstro:SetAttribute("HabitoCantos", habitos.cantos)
	monstro:SetAttribute("HabitoTrancas", habitos.trancas)
	monstro:SetAttribute("HabitoCorridas", habitos.corridas)
	monstro:SetAttribute("HabitoLoops", habitos.loops)
	monstro:SetAttribute("HabitoFalsaRetirada", habitos.falsaRetiradaPego)
end

Funcoes.registrarHabito = function(tipo, chaveUnica, cooldown)
	if not habitos[tipo] then return end
	if chaveUnica then
		local agora = os.clock()
		local key = tipo .. "|" .. tostring(chaveUnica)
		if agora - (throttleHabito[key] or -999) < (cooldown or 10) then return end
		throttleHabito[key] = agora
	end
	habitos[tipo] = math.min(habitos[tipo] + 1, 20)
	Funcoes.atualizarAtributosHabitos()
	Funcoes.registrar("HABITO_" .. string.upper(tipo))
end

Funcoes.alturaChao = function(pos)
	local hit = workspace:Raycast(Vector3.new(pos.X, pos.Y + 2, pos.Z), Vector3.new(0, -14, 0), chaoFiltro)
	return hit and hit.Position.Y or (root.Position.Y - 3)
end

---------------------------------------------------------------- MOVIMENTO & PORTAS (ALINHAMENTO PERPENDICULAR)
Funcoes.desviarQuina = function(alvo)
	local delta = Funcoes.plano(alvo - root.Position)
	if delta.Magnitude < 2 then return alvo end
	local dir = delta.Unit
	if workspace:Raycast(root.Position, dir * 3.0, paredeFisica) then return alvo end
	local direita = Vector3.new(-dir.Z, 0, dir.X)
	local esq = workspace:Raycast(root.Position - direita * 1.4, dir * 3.0, paredeFisica)
	local dirHit = workspace:Raycast(root.Position + direita * 1.4, dir * 3.0, paredeFisica)
	if esq and not dirHit then
		if not workspace:Raycast(root.Position, direita * 1.8, paredeFisica) then
			return Funcoes.noChao(root.Position + dir * 3.0 + direita * 1.1)
		end
	elseif dirHit and not esq then
		if not workspace:Raycast(root.Position, -direita * 1.8, paredeFisica) then
			return Funcoes.noChao(root.Position + dir * 3.0 - direita * 1.1)
		end
	end
	return alvo
end

Funcoes.portaEstaBloqueada = function(porta)
	return porta:GetAttribute("Trancada") == true and porta:GetAttribute("Quebrada") ~= true
end

Funcoes.normalPorta = function(porta)
	local n = Estado.vig and Estado.vig.dentro and Estado.vig.dentro(porta)
	if typeof(n) == "Vector3" and Funcoes.plano(n).Magnitude > 0.05 then
		return Funcoes.plano(n).Unit
	end
	local cf = porta:GetAttribute("Fechada")
	if cf then
		local l = Funcoes.plano(cf.LookVector)
		if l.Magnitude > 0.05 then return l.Unit end
	end
	return Vector3.new(0, 0, 1)
end

Funcoes.centroPorta = function(porta)
	if Estado.vig and Estado.vig.centro then
		return Estado.vig.centro(porta)
	end
	local cf = porta:GetAttribute("Fechada")
	return cf and cf.Position or root.Position
end

Funcoes.distPontoSegmento2D = function(p, a, b)
	local ab = Funcoes.plano(b - a)
	local lenSq = ab:Dot(ab)
	if lenSq < 0.001 then return Funcoes.plano(p - a).Magnitude end
	local t = math.clamp(Funcoes.plano(p - a):Dot(ab) / lenSq, 0, 1)
	local proj = a + ab * t
	return Funcoes.plano(p - proj).Magnitude
end

Funcoes.pontoAfastadoDaPorta = function(c, dir, dist)
	local h = workspace:Raycast(c, dir * dist, paredes)
	local d = h and math.max(1.1, h.Distance - 1.0) or dist
	return Funcoes.noChao(c + dir * d)
end

Funcoes.cancelarTravessiaPorta = function(aplicarCooldown)
	if not Estado.travessiaPorta then return end
	if aplicarCooldown then
		Estado.ultimaPortaCruzada = { porta = Estado.travessiaPorta.porta, ate = os.clock() + PORTA_NAV.COOLDOWN_PORTA }
	end
	Estado.travessiaPorta = nil
end

Funcoes.montarTravessia = function(porta, forcarCentro)
	local c = Funcoes.noChao(Funcoes.centroPorta(porta))
	local n = Funcoes.normalPorta(porta)
	local direita = Vector3.new(-n.Z, 0, n.X)
	local paraM = Funcoes.plano(root.Position - c)
	local dotM = paraM:Dot(n)
	local sinalM = (dotM >= 0) and 1 or -1
	local latM = math.abs(paraM:Dot(direita))

	local pEntrada = Funcoes.pontoAfastadoDaPorta(c, n * sinalM, PORTA_NAV.OFFSET_FORA)
	local pCentro = c
	local pSaida = Funcoes.pontoAfastadoDaPorta(c, -n * sinalM, PORTA_NAV.OFFSET_FORA)

	local idxInicial = 1
	if (forcarCentro and latM <= 1.2) or (math.abs(dotM) <= PORTA_NAV.OFFSET_FORA * 0.9 and latM <= 1.15) then
		idxInicial = 2
	end
	Estado.travessiaPorta = {
		porta = porta,
		pontos = { pEntrada, pCentro, pSaida },
		idx = idxInicial,
		sinalM = sinalM,
		normal = n,
		centro = c,
		fim = os.clock() + PORTA_NAV.TIMEOUT,
	}
	Estado.rota = nil
end

Funcoes.tentarIniciarTravessia = function(destino)
	if Estado.travessiaPorta or not destino or not Estado.vig then return false end
	if Estado.blefe and (Estado.blefe.fase == "voltar_silencio" or Estado.blefe.fase == "espreita") then return false end
	if Estado.espreita ~= nil then return false end
	local agora = os.clock()

	local melhorPorta, melhorDist = nil, math.huge
	for _, porta in portas:GetChildren() do
		if not Estado.vig.pronta(porta) or Funcoes.portaEstaBloqueada(porta) then continue end
		if Estado.ultimaPortaCruzada.porta == porta and agora < Estado.ultimaPortaCruzada.ate then continue end
		local c = Funcoes.centroPorta(porta)
		if math.abs(c.Y - root.Position.Y) > 6 then continue end
		local distM = Funcoes.plano(root.Position - c).Magnitude
		if distM > PORTA_NAV.RAIO_DETECCAO_VAO then continue end

		local n = Funcoes.normalPorta(porta)
		local dotM = Funcoes.plano(root.Position - c):Dot(n)
		local dotA = Funcoes.plano(destino - c):Dot(n)
		local cruzando = (dotM > 0.2 and dotA < -0.2) or (dotM < -0.2 and dotA > 0.2)
			or (math.abs(dotA) <= 1.2 and math.abs(dotM) > 1.0)
		if not cruzando then continue end

		local distSeg = Funcoes.distPontoSegmento2D(c, root.Position, destino)
		if distSeg <= PORTA_NAV.DIST_SEG_MAX and distM < melhorDist then
			melhorPorta, melhorDist = porta, distM
		end
	end

	if not melhorPorta then return false end
	Funcoes.montarTravessia(melhorPorta, false)
	Funcoes.registrar("PORTA_ALINHAR_" .. melhorPorta.Name)
	return true
end

Funcoes.passoTravessiaPorta = function(destinoAtual)
	local tr = Estado.travessiaPorta
	if not tr then return false end
	local agora = os.clock()
	local porta = tr.porta
	if not porta or not porta.Parent or Funcoes.portaEstaBloqueada(porta) or agora > tr.fim then
		Funcoes.cancelarTravessiaPorta(true)
		return false
	end

	if not porta:GetAttribute("Aberta") and not porta:GetAttribute("Movendo") then
		abrirEvento:Fire(porta, Estado.comp.modo() == "Frustrado" or Funcoes.estaFrustrado() or Estado.passosPesados)
	elseif porta:GetAttribute("Movendo") then
		tr.fim = math.max(tr.fim, agora + 1.0)
	end

	local dotM = Funcoes.plano(root.Position - tr.centro):Dot(tr.normal) * tr.sinalM
	if destinoAtual then
		local dotA = Funcoes.plano(destinoAtual - tr.centro):Dot(tr.normal) * tr.sinalM
		if dotM > 0.8 and dotA > 2.5 and tr.idx <= 2 then
			Funcoes.cancelarTravessiaPorta(false)
			return false
		end
	end
	if tr.idx == 3 and dotM < -(PORTA_NAV.OFFSET_FORA * 0.75) then
		Funcoes.cancelarTravessiaPorta(true)
		return false
	end

	local alvo = tr.pontos[tr.idx]
	while alvo and Funcoes.plano(alvo - root.Position).Magnitude <= PORTA_NAV.DIST_CHEGADA_PONTO do
		tr.idx += 1
		alvo = tr.pontos[tr.idx]
	end
	if not alvo then
		Funcoes.cancelarTravessiaPorta(true)
		return false
	end
	hum:MoveTo(alvo)
	return true
end

Funcoes.andarPara = function(destino, intervalo)
	if Estado.travessiaPorta then
		if Funcoes.passoTravessiaPorta(destino) then return true end
	end
	local agora = os.clock()
	if not Estado.rota or (((destino - Estado.destinoRota).Magnitude > 2.5 or not Estado.rota[Estado.indice]) and agora - Estado.horaRota > intervalo) then
		local gen = Estado.geracao
		local ok = pcall(path.ComputeAsync, path, root.Position, destino)
		if Estado.geracao ~= gen then return false end
		Estado.destinoRota, Estado.horaRota = destino, os.clock()
		if not ok or path.Status ~= Enum.PathStatus.Success then
			Estado.rota = nil
			return false
		end
		Estado.rota, Estado.indice = path:GetWaypoints(), 2
	end
	while Estado.rota[Estado.indice] and Funcoes.plano(Estado.rota[Estado.indice].Position - root.Position).Magnitude < 2.2 do
		Estado.indice += 1
	end
	local alvo = Estado.rota[Estado.indice] and Estado.rota[Estado.indice].Position or destino
	if Estado.vig and Estado.vig.portaTrancadaNoSegmento and not Estado.vig.flanqueando() then
		local pTr = Estado.vig.portaTrancadaNoSegmento(root.Position + Vector3.new(0, 1.5, 0), Funcoes.noChao(alvo) + Vector3.new(0, 1.5, 0))
		if pTr and (Estado.vig.centro(pTr) - root.Position).Magnitude < 7 then
			if Estado.vig.tentarRotaAlternativa(pTr, destino, Estado.estado == "Perseguicao" or Funcoes.estaFrustrado()) then
				return false
			end
		end
	end
	local alvoFrente = (Estado.rota[Estado.indice + 2] and Estado.rota[Estado.indice + 2].Position)
		or (Estado.rota[Estado.indice + 1] and Estado.rota[Estado.indice + 1].Position)
		or destino
	if Funcoes.tentarIniciarTravessia(alvoFrente) then
		if Funcoes.passoTravessiaPorta(destino) then return true end
	end
	hum:MoveTo(Funcoes.desviarQuina(alvo))
	return true
end

Funcoes.acharRotaAlternativa = function(destino, portasEvitar)
	if not destino then return nil end
	local gen = Estado.geracao
	local alvo = Funcoes.noChao(destino)
	local ok = pcall(pathAlt.ComputeAsync, pathAlt, root.Position, alvo)
	if Estado.geracao ~= gen or not ok or pathAlt.Status ~= Enum.PathStatus.Success then return nil end
	local wps = pathAlt:GetWaypoints()
	if #wps < 2 then return nil end

	local distReal = 0
	for i = 1, #wps - 1 do
		local wpA, wpB = wps[i].Position, wps[i + 1].Position
		distReal += (wpB - wpA).Magnitude

		local a = wpA + Vector3.new(0, 1.5, 0)
		local b = wpB + Vector3.new(0, 1.5, 0)
		local hit = Estado.vig and Estado.vig.portaTrancadaNoSegmento(a, b) or nil
		if hit then return nil end
		if portasEvitar then
			local delta = b - a
			if delta.Magnitude >= 0.05 then
				local h = workspace:Raycast(a, delta, filtroPortas)
				if h then
					local p = h.Instance
					while p and p.Parent ~= portas do p = p.Parent end
					if p and portasEvitar[p] and not p:GetAttribute("Quebrada") then
						return nil
					end
				end
			end
		end
	end

	local distDireta = Funcoes.plano(alvo - root.Position).Magnitude
	local maxTotal = (Estado.estado == "Perseguicao" or Funcoes.estaFrustrado()) and ROTA_ALT.DIST_MAX_FRUSTRADO or ROTA_ALT.DIST_MAX
	local maxPorRazao = math.max(ROTA_ALT.RAZAO_PISO, distDireta * ROTA_ALT.RAZAO_MAX)
	if distReal > maxTotal or distReal > maxPorRazao then
		Funcoes.registrar("ROTA_ALT_LONGA_" .. math.floor(distReal))
		return nil
	end
	return alvo
end

local volume = OverlapParams.new()
volume.FilterType = Enum.RaycastFilterType.Include
volume.RespectCanCollide = true
volume.FilterDescendantsInstances = { lab.Estrutura, pastaDecor }

Funcoes.pisavel = function(p)
	local chao = workspace:Raycast(p + Vector3.new(0, 1.5, 0), Vector3.new(0, -10, 0), chaoFiltro)
	if not chao then return false end
	if chao.Position.Y > root.Position.Y - 1.0 then return false end
	local centroCaixa = Vector3.new(p.X, chao.Position.Y + 2.5, p.Z)
	return #workspace:GetPartBoundsInBox(CFrame.new(centroCaixa), Vector3.new(1.2, 2.5, 1.2), volume) == 0
end

Funcoes.pontoAlcancavel = function(alvo)
	local tentativas = 0
	local function temRota(p)
		if tentativas >= cfg.ROTA_TENTATIVAS or not Funcoes.pisavel(p) then return false end
		tentativas += 1
		local ok = pcall(path.ComputeAsync, path, root.Position, p)
		return ok and path.Status == Enum.PathStatus.Success
	end
	alvo = Funcoes.noChao(alvo)
	if temRota(alvo) then return alvo end
	local volta = Funcoes.plano(root.Position - alvo)
	if volta.Magnitude < 1 then return nil end
	local base = math.atan2(volta.Z, volta.X)
	for _, giro in { 0, 60, -60 } do
		local a = base + math.rad(giro)
		local p = alvo + Vector3.new(math.cos(a), 0, math.sin(a)) * 4
		if temRota(p) then return p end
	end
	local longe, perto, melhor = 0, 1, nil
	for _ = 1, 6 do
		local meio = (longe + perto) / 2
		local p = alvo + volta * meio
		if temRota(p) then
			melhor, perto = p, meio
		else
			longe = meio
		end
	end
	return melhor
end

Funcoes.navegar = function(no, intervalo)
	if not no.pos then return "falhou" end
	if not no.nav or not no.navDe or Funcoes.plano(no.navDe - no.pos).Magnitude > 3 then
		no.nav, no.navDe = Funcoes.pontoAlcancavel(no.pos), no.pos
		Estado.rota = nil
		if not no.nav then return "falhou" end
	end
	if Funcoes.chegou(no.nav) then return "chegou" end
	if not Funcoes.andarPara(no.nav, intervalo) then
		no.nav = nil
		return "falhou"
	end
	return "indo"
end

Funcoes.pontoPerto = function(centro, minimo, maximo, dirPreferida)
	local c = Funcoes.noChao(centro)
	local dirP = dirPreferida and Funcoes.plano(dirPreferida) or Vector3.zero
	for _ = 1, 12 do
		local a
		if dirP.Magnitude > 0.1 and Estado.rng:NextNumber() < 0.7 then
			local base = math.atan2(dirP.Z, dirP.X)
			a = base + math.rad(Estado.rng:NextNumber(-55, 55))
		else
			a = Estado.rng:NextNumber(0, math.pi * 2)
		end
		local r = Estado.rng:NextNumber(minimo, maximo)
		local p = c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		if not workspace:Raycast(c, p - c, solido) then return p end
	end
	return c
end

Funcoes.pontoNaSala = function(a)
	local meiaX = math.max(0.5, a.Size.X * 0.5 - 2)
	local meiaZ = math.max(0.5, a.Size.Z * 0.5 - 2)
	for _ = 1, 12 do
		local lx = Estado.rng:NextNumber(-meiaX, meiaX)
		local lz = Estado.rng:NextNumber(-meiaZ, meiaZ)
		local p = Funcoes.noChao((a.CFrame * CFrame.new(lx, 0, lz)).Position)
		if Funcoes.pisavel(p) then return p end
	end
	local centro = Funcoes.noChao(a.Position)
	return Funcoes.pisavel(centro) and centro or nil
end

Funcoes.sortearSala = function(centro, alcance)
	local opcoes = {}
	for _, a in areas do
		if not centro or Funcoes.plano(a.Position - centro).Magnitude <= alcance then
			table.insert(opcoes, a)
		end
	end
	if #opcoes == 0 then return nil, nil end
	local a = opcoes[Estado.rng:NextInteger(1, #opcoes)]
	return Funcoes.pontoNaSala(a), a
end

Funcoes.proximaSalaDirecional = function(origem, dirRef, alcance, visitadas)
	local dRef = dirRef and Funcoes.plano(dirRef) or Vector3.zero
	if dRef.Magnitude > 0.01 then dRef = dRef.Unit end
	local candidatos = {}
	for _, a in areas do
		if visitadas and visitadas[a] then continue end
		if math.abs(a.Position.Y - origem.Y) > 6 then continue end
		local delta = Funcoes.plano(a.Position - origem)
		local dist = delta.Magnitude
		if dist > alcance then continue end
		local alinhamento = (dRef.Magnitude > 0.01 and dist > 0.5) and delta.Unit:Dot(dRef) or 0
		local score = (1 - dist / alcance) * 30 + alinhamento * 35 + (Estado.calor[a] or 0) * 1.5
		if a == Estado.salaUltima and not (visitadas and visitadas[a]) then score += 16 end
		if a == Estado.salaAnterior then score -= 20 end
		table.insert(candidatos, { area = a, score = score })
	end
	table.sort(candidatos, function(x, y) return x.score > y.score end)
	for i = 1, math.min(#candidatos, 4) do
		local p = Funcoes.pontoNaSala(candidatos[i].area)
		if p then return p, candidatos[i].area end
	end
	return nil, nil
end

---------------------------------------------------------------- ESCONDERIJOS & MÓVEIS (DEDUÇÃO + CHECAGEM BAIXA + HÁBITOS)
Funcoes.classificarNomeMovel = function(nome)
	local s = string.lower(nome)
	if s:find("armario") or s:find("locker") or s:find("closet") or s:find("cabine") or s:find("esconderijo") or s:find("guarda") then
		return "armario"
	end
	if s:find("mesa") or s:find("bancada") or s:find("escrivaninha") or s:find("balcao") or s:find("cama") or s:find("table") or s:find("desk") or s:find("bench") or s:find("bed") then
		return "mesa"
	end
	return nil
end

Funcoes.coletarMoveis = function(raiz, out)
	for _, child in raiz:GetChildren() do
		if child:IsA("Folder") then
			Funcoes.coletarMoveis(child, out)
		elseif child:IsA("Model") then
			local ok, cf, size = pcall(function() return child:GetBoundingBox() end)
			if ok and size.X <= 26 and size.Z <= 26 and (size.X >= 1.8 or size.Z >= 1.8 or child:GetAttribute("Esconderijo")) then
				table.insert(out, { inst = child, cf = cf, size = size })
			end
		elseif child:IsA("BasePart") then
			local size = child.Size
			if size.X <= 26 and size.Z <= 26 and (size.X >= 1.8 or size.Z >= 1.8 or child:GetAttribute("Esconderijo")) then
				table.insert(out, { inst = child, cf = child.CFrame, size = size })
			end
		end
	end
end

-- verifica se há vão inferior sob um móvel/mesa (para checagem baixa automática mesmo sem nome padrão)
Funcoes.temVaoInferior = function(item, chaoY)
	if item.inst:IsA("BasePart") then
		local distChao = (item.cf.Position.Y - item.size.Y * 0.5) - chaoY
		return distChao >= 1.2 and distChao <= 4.5
	end
	-- para Model, checa se existe uma superfície horizontal (tampo) com vão abaixo
	local partes = {}
	for _, d in item.inst:GetDescendants() do
		if d:IsA("BasePart") and d.CanCollide then table.insert(partes, d) end
	end
	for _, p in partes do
		local baseY = p.Position.Y - p.Size.Y * 0.5
		if baseY - chaoY >= 1.3 and baseY - chaoY <= 4.2 and math.max(p.Size.X, p.Size.Z) >= 2.6 and p.Size.Y <= 1.2 then
			return true
		end
	end
	return false
end

Funcoes.pontoInspecaoAoLado = function(cf, size)
	local melhor, menorDist = nil, math.huge
	local eixos = {
		cf.RightVector * (size.X * 0.5 + 2.5),
		-cf.RightVector * (size.X * 0.5 + 2.5),
		cf.LookVector * (size.Z * 0.5 + 2.5),
		-cf.LookVector * (size.Z * 0.5 + 2.5),
	}
	for _, offset in eixos do
		local p = Funcoes.noChao(cf.Position + Funcoes.plano(offset))
		if Funcoes.pisavel(p) then
			local d = Funcoes.plano(p - root.Position).Magnitude
			if d < menorDist then
				melhor, menorDist = p, d
			end
		end
	end
	return melhor
end

Funcoes.esconderijosDaSala = function(area)
	local lista = {}
	local chaoY = Funcoes.alturaChao(area.Position)
	local moveis = {}
	if pastaEsc then Funcoes.coletarMoveis(pastaEsc, moveis) end
	Funcoes.coletarMoveis(pastaDecor, moveis)

	local function adicionarUnico(item)
		for _, ja in lista do
			if Funcoes.plano(ja.pos - item.pos).Magnitude < 3.8 then
				return
			end
		end
		table.insert(lista, item)
	end

	for _, mv in moveis do
		if not Estado.vig.dentroDaArea(area, mv.cf.Position, 0.8) then continue end
		local explicito = mv.inst:GetAttribute("Esconderijo") == true or (pastaEsc ~= nil and mv.inst:IsDescendantOf(pastaEsc))
		local tipo = Funcoes.classificarNomeMovel(mv.inst.Name)
		local baixo = false
		if tipo == "mesa" or (not tipo and Funcoes.temVaoInferior(mv, chaoY)) then
			tipo = "mesa"
			baixo = true
		elseif not tipo and explicito then
			tipo = "armario"
		end
		if not tipo then continue end

		local navPos = Funcoes.pontoInspecaoAoLado(mv.cf, mv.size)
		if not navPos then continue end
		local bonusHab = (tipo == "armario" and habitos.armarios * 6) or (tipo == "mesa" and habitos.mesas * 6) or 0
		local baseScore = (explicito and 35 or 0) + (tipo == "armario" and 18 or 16) + bonusHab
		local distScore = math.max(0, 12 - Funcoes.plano(navPos - root.Position).Magnitude * 0.25)
		adicionarUnico({
			pos = navPos,
			olharPos = Funcoes.noChao(mv.cf.Position),
			tipo = tipo,
			baixo = baixo,
			score = baseScore + distScore,
		})
	end

	-- cantos da sala como cobertura para esconderijos sem mobília específica
	local meiaX = math.max(1, area.Size.X * 0.5 - 3.2)
	local meiaZ = math.max(1, area.Size.Z * 0.5 - 3.2)
	for _, sinal in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local pCanto = Funcoes.noChao((area.CFrame * CFrame.new(sinal[1] * meiaX, 0, sinal[2] * meiaZ)).Position)
		if Funcoes.pisavel(pCanto) then
			local baseScore = 8 + habitos.cantos * 5 + math.max(0, 8 - Funcoes.plano(pCanto - root.Position).Magnitude * 0.2)
			adicionarUnico({
				pos = pCanto,
				olharPos = pCanto + Funcoes.plano(pCanto - area.Position),
				tipo = "canto",
				baixo = false,
				score = baseScore,
			})
		end
	end

	table.sort(lista, function(a, b) return a.score > b.score end)
	while #lista > DEDUCAO.MAX_ESCONDERIJOS do table.remove(lista) end
	if #lista == 0 then
		local pC = Funcoes.pontoNaSala(area)
		if pC then table.insert(lista, { pos = pC, olharPos = Funcoes.noChao(area.Position), tipo = "canto", baixo = false, score = 1 }) end
	end
	return lista
end

-- usado para adaptação: classifica onde o jogador foi encontrado (armário / mesa / canto)
Funcoes.classificarEsconderijoPerto = function(pos)
	local moveis = {}
	if pastaEsc then Funcoes.coletarMoveis(pastaEsc, moveis) end
	Funcoes.coletarMoveis(pastaDecor, moveis)
	local chaoY = Funcoes.alturaChao(pos)
	local melhorTipo, menor = nil, 6.0
	for _, mv in moveis do
		local d = Funcoes.plano(mv.cf.Position - pos).Magnitude
		if d > menor + math.max(mv.size.X, mv.size.Z) * 0.5 then continue end
		local t = Funcoes.classificarNomeMovel(mv.inst.Name)
		if not t and Funcoes.temVaoInferior(mv, chaoY) then t = "mesa" end
		if not t and mv.inst:GetAttribute("Esconderijo") then t = "armario" end
		if t and d < menor then
			melhorTipo, menor = t, d
		end
	end
	if melhorTipo == "armario" then return "armarios" end
	if melhorTipo == "mesa" then return "mesas" end
	return "cantos"
end

---------------------------------------------------------------- PORTAS E UTILITÁRIOS
Funcoes.abrirPortas = function()
	-- durante volta silenciosa e espreita (Falsa Retirada ou Espreita de Quina), não escancara portas para não denunciar a emboscada
	if (Estado.blefe and (Estado.blefe.fase == "voltar_silencio" or Estado.blefe.fase == "espreita")) or Estado.espreita ~= nil then return end
	local ativo = hum.WalkSpeed > 0
		or Estado.estado == "Perseguicao"
		or Estado.estado == "Investigacao"
		or Estado.estado == "RastreioLKP"
		or Estado.estado == "IndoPorta"
		or Estado.estado == "RotaAlternativa"
		or Estado.estado == "Deducao"
	if not ativo then return end
	local dir = Funcoes.plano(hum.WalkToPoint - root.Position)
	if dir.Magnitude < 0.5 and Estado.presa then
		dir = Funcoes.plano(Estado.presa.ponto - root.Position)
	end
	if dir.Magnitude < 0.5 then
		dir = Funcoes.plano(root.CFrame.LookVector)
	end
	for _, porta in portas:GetChildren() do
		if porta:GetAttribute("Aberta") or porta:GetAttribute("Trancada") or porta:GetAttribute("Movendo") then continue end
		local cfFechada = porta:GetAttribute("Fechada")
		if not cfFechada then continue end
		local para = Funcoes.plano(cfFechada.Position - root.Position)
		if para.Magnitude < Config.P.MONSTRO_ALCANCE + 1.5
			and (para.Magnitude < 5.5 or (dir.Magnitude > 0.5 and para.Magnitude > 0.01 and dir.Unit:Dot(para.Unit) > 0.25)) then
			abrirEvento:Fire(porta, Estado.comp.modo() == "Frustrado" or Funcoes.estaFrustrado() or Estado.passosPesados)
		end
	end
end

Funcoes.portaMovendoPerto = function()
	for _, porta in portas:GetChildren() do
		if porta:GetAttribute("Movendo") then
			local cf = porta:GetAttribute("Fechada")
			if cf and Funcoes.plano(cf.Position - root.Position).Magnitude < 7 then
				return true
			end
		end
	end
	return false
end

Funcoes.pontoAleatorio = function()
	for _ = 1, 20 do
		local p = pontos[Estado.rng:NextInteger(1, #pontos)].Position
		if (p - root.Position).Magnitude >= 20 then return p end
	end
	return pontos[1].Position
end

Funcoes.pontoLongeDosJogadores = function()
	local melhor, maior = pontos[1].Position, -1
	for _, pt in pontos do
		local menor = math.huge
		for _, p in Players:GetPlayers() do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r then menor = math.min(menor, (r.Position - pt.Position).Magnitude) end
		end
		if menor > maior then melhor, maior = pt.Position, menor end
	end
	return melhor
end

Funcoes.livre = function(d)
	return workspace:Raycast(root.Position, d, solido) == nil
end

Funcoes.retaLivre = function(d)
	local v = Funcoes.plano(d)
	if v.Magnitude <= 2.5 then return true end
	return workspace:Spherecast(root.Position, 1.8, v.Unit * math.max(0.2, v.Magnitude - 1.1), paredeFisica) == nil
end

Funcoes.olharEmVolta = function(graus)
	hum.WalkSpeed = 0
	root.CFrame *= CFrame.Angles(0, math.rad(graus), 0)
end

---------------------------------------------------------------- VISÃO (COM CHECAGEM BAIXA)
Funcoes.vivo = function(char)
	local h = char and char.Parent and char:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 or not char:FindFirstChild("HumanoidRootPart") then return false end
	return Funcoes.servidor() - (char:GetAttribute("NascidoEm") or Funcoes.servidor()) >= Config.M.PROTECAO
end

Funcoes.camuflado = function(char)
	return Funcoes.servidor() < (char:GetAttribute("CamuflagemAte") or 0)
end

local PARTES = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
	"LeftLowerLeg", "RightLowerLeg", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local PARTES_BAIXAS = { "LowerTorso", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot", "Left Leg", "Right Leg", "Torso", "HumanoidRootPart", "Head" }

Funcoes.exposicao = function(char, semCone, forcarBaixo)
	local d = char.HumanoidRootPart.Position - root.Position
	if d.Magnitude > Funcoes.visaoEfetiva() then return 0, false end

	local escondido = char:GetAttribute("Escondido") == true
	local emBuscaSemCerteza = (Estado.deducao ~= nil and Estado.deducao.nivelBusca ~= "esconderijo")
		or (Estado.busca ~= nil and (Estado.busca.nivelBusca == "sala" or Estado.busca.nivelBusca == "frustrada"))
	local bloquearBypass = escondido and emBuscaSemCerteza and not Estado.checandoBaixo

	local pd = Funcoes.plano(d)
	if (bloquearBypass or d.Magnitude > Funcoes.faroEfetivo()) and not semCone and pd.Magnitude > 0.01 then
		if root.CFrame.LookVector:Dot(pd.Unit) < math.cos(math.rad(Funcoes.anguloEfetivo())) then return 0, false end
	end

	local olho = root.Position + Vector3.new(0, 3, 0)
	local total, visiveis = 0, 0
	for _, nome in PARTES do
		local p = char:FindFirstChild(nome)
		if p then
			total += 1
			if not workspace:Raycast(olho, p.Position - olho, solido) then visiveis += 1 end
		end
	end
	local fracAlta = total > 0 and visiveis / total or 0

	-- checagem baixa: só força automático se não estiver em busca sem certeza com o player escondido
	local fazerBaixo = forcarBaixo
		or Estado.checandoBaixo
		or (Estado.varreduraSilenciosa and not bloquearBypass)
		or (not bloquearBypass and Funcoes.estaFrustrado() and d.Magnitude <= 14)
		or (not bloquearBypass and char:GetAttribute("Agachado") == true and d.Magnitude <= 10)
	local fracBaixa = 0
	if fazerBaixo then
		local chaoY = Funcoes.alturaChao(root.Position)
		local olhoBaixo = Vector3.new(root.Position.X, chaoY + 1.05, root.Position.Z) + Funcoes.plano(root.CFrame.LookVector) * 0.6
		local tB, vB = 0, 0
		for _, nome in PARTES_BAIXAS do
			local p = char:FindFirstChild(nome)
			if p then
				tB += 1
				if not workspace:Raycast(olhoBaixo, p.Position - olhoBaixo, solido) then vB += 1 end
			end
		end
		fracBaixa = tB > 0 and vB / tB or 0
	end

	if fracBaixa > fracAlta and fracBaixa >= 0.25 then
		return math.max(fracAlta, math.min(1, fracBaixa * 1.1)), true
	end
	return fracAlta, false
end

Funcoes.ganhoVisual = function(player, char, d, viuBaixo)
	local vel = Funcoes.plano(char.HumanoidRootPart.AssemblyLinearVelocity).Magnitude
	local parado = vel < Config.V.PARADO_VEL
	local postura = char:GetAttribute("Agachado") and (parado and "AGACHADO_PARADO" or "AGACHADO_ANDANDO")
		or parado and "PARADO" or vel > Config.CORRIDA and "CORRENDO" or "ANDANDO"
	local mult, fraco = Config.V.POSTURA[postura], false
	if viuBaixo then
		-- se o monstro olhou de propósito debaixo da mesa, pega rápido mesmo agachado/escuro
		mult = math.max(mult, 1.35)
		fraco = false
	end
	local pd = Funcoes.plano(d)
	if d.Magnitude > Funcoes.faroEfetivo() and pd.Magnitude > 0.01 and root.CFrame.LookVector:Dot(pd.Unit) < math.cos(math.rad(Config.V.CENTRAL)) then
		if d.Magnitude > Funcoes.perifAlcanceEfetivo() then return 0, false end
		mult *= parado and Config.V.PERIF_PARADO or Config.V.PERIF_MOVENDO
		fraco = parado and not viuBaixo
	end
	local luz = player:GetAttribute("Luz")
	if luz then
		mult *= luz >= Config.V.LUZ.CLARO and Config.V.LUZ.MULT_CLARO or luz <= Config.V.LUZ.SOMBRA and (viuBaixo and 0.9 or Config.V.LUZ.MULT_SOMBRA) or 1
	end
	return mult, fraco
end

Funcoes.detectar = function()
	local visto, fracao, menor, encostado, ganho, fraco, viuBaixoFinal = nil, 0, math.huge, false, 1, false, false
	for _, p in Players:GetPlayers() do
		local char = p.Character
		if Funcoes.vivo(char) then
			local d = char.HumanoidRootPart.Position - root.Position
			local colado = d.Magnitude <= Config.M.CONTATO and Funcoes.livre(d)
			local semCone = (Estado.presa ~= nil and Estado.presa.char == char)
				or (Estado.rastreio ~= nil and Estado.rastreio.char == char and os.clock() - Estado.rastreio.perdidoEm <= Config.R.GRACA * PERSEG_EXTRA.GRACA_MULT)
			local f, viuBaixo = 0, false
			if colado then
				f = 1
			elseif not Funcoes.camuflado(char) then
				f, viuBaixo = Funcoes.exposicao(char, semCone, false)
			end
			if f > 0 and d.Magnitude < menor then
				local g, fr = 1, false
				if not (colado or (Estado.presa and Estado.presa.char == char) or (Estado.rastreio and Estado.rastreio.char == char)) then
					g, fr = Funcoes.ganhoVisual(p, char, d, viuBaixo)
				end
				if g > 0 then
					visto, fracao, menor, encostado, ganho, fraco, viuBaixoFinal = p, f, d.Magnitude, colado, g, fr, viuBaixo
				end
			end
		end
	end
	return visto, fracao, menor, encostado, ganho, fraco, viuBaixoFinal
end

Funcoes.publicarVulto = function(player, fracao, dist)
	local agora = os.clock()
	Estado.arb:receber({
		fonteId = tostring(player.UserId), tipo = "vulto", tier = 1, posicao = player.Character.HumanoidRootPart.Position,
		nivel = 5, dist = dist, raioBase = Funcoes.visaoEfetiva(), intensidadeEfetiva = 0.3 + 0.7 * fracao, confianca = 1, raioErro = 0,
		criadoEm = agora, atualizadoEm = agora, ttl = Config.A.TTL[1],
	}, agora)
end

Funcoes.observar = function()
	Estado.estado = "Investigacao"
	Estado.busca, Estado.blefe, Estado.rota = nil, nil, nil
	hum.WalkSpeed = 0
	hum:MoveTo(root.Position)
	local alvoOlhar = Funcoes.noChao(Estado.suspeito.Character.HumanoidRootPart.Position)
	if (alvoOlhar - root.Position).Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(root.Position, alvoOlhar)
	end
end

---------------------------------------------------------------- RESPIRAÇÃO / BATIMENTO SOB PRESSÃO
Funcoes.atualizarPressaoRespiracao = function(dt)
	local agora = os.clock()
	local tenso = Estado.varreduraSilenciosa or Estado.deducao ~= nil
		or (Estado.blefe ~= nil and Estado.blefe.fase == "espreita")
		or (Estado.espreita ~= nil and Estado.espreita.fase == "esperando")
	local alcance = (tenso and PRESSAO.ALCANCE_TENSO or (Funcoes.estaFrustrado() and (PRESSAO.ALCANCE_NORMAL + 2) or PRESSAO.ALCANCE_NORMAL))
		+ Estado.progMonstro:bonusPressaoAudicao()
	local modoFator = tenso and 1.45 or (Funcoes.estaFrustrado() and 1.2 or 1.0)

	for _, p in Players:GetPlayers() do
		local char = p.Character
		local pr = Estado.pressao[p]
		if not pr then
			pr = { val = 0, proxSom = 0 }
			Estado.pressao[p] = pr
		end
		if not Funcoes.vivo(char) or Funcoes.camuflado(char) or (Estado.presa ~= nil and Estado.presa.char == char) then
			pr.val = math.max(0, pr.val - PRESSAO.DECAI * 1.5 * dt)
			p:SetAttribute("PressaoBatimento", math.floor(pr.val))
			if char then
				char:SetAttribute("PressaoBatimento", math.floor(pr.val))
				char:SetAttribute("RespirandoForte", false)
			end
			continue
		end

		local r = char.HumanoidRootPart
		local dist = (r.Position - root.Position).Magnitude
		if dist <= alcance then
			local vel = Funcoes.plano(r.AssemblyLinearVelocity).Magnitude
			local paradoOuAgachado = (vel < 3.0) or (char:GetAttribute("Agachado") == true)
			local posturaFator = paradoOuAgachado and 1.0 or 0.55
			local prox = math.clamp(1 - dist / alcance, 0.15, 1.0)
			pr.val = math.min(100, pr.val + PRESSAO.SUBIDA_BASE * prox * modoFator * posturaFator * dt)

			if pr.val >= PRESSAO.LIMIAR_SUSPIRO and agora >= pr.proxSom then
				local intv = math.clamp(PRESSAO.INTERVALO_MAX - (pr.val - PRESSAO.LIMIAR_SUSPIRO) * 0.055, PRESSAO.INTERVALO_MIN, PRESSAO.INTERVALO_MAX)
				pr.proxSom = agora + intv
				local nivel = pr.val >= 92 and 5 or pr.val >= 75 and 4 or 3
				local id = tostring(p.UserId)
				Estado.caixa[id .. "|respiracao"] = { pos = r.Position, nivel = nivel, fonteId = id, tipo = "respiracao" }
				Funcoes.registrar("RESPIRACAO_PRESSAO")
			end
		else
			pr.val = math.max(0, pr.val - PRESSAO.DECAI * dt)
		end

		p:SetAttribute("PressaoBatimento", math.floor(pr.val))
		char:SetAttribute("PressaoBatimento", math.floor(pr.val))
		char:SetAttribute("RespirandoForte", pr.val >= PRESSAO.LIMIAR_SUSPIRO)
	end
end

Players.PlayerRemoving:Connect(function(p) Estado.pressao[p] = nil end)

---------------------------------------------------------------- AUDIÇÃO
SSS:WaitForChild("BarulhoNoMapa").Event:Connect(function(pos, nivel, fonteId, tipo)
	if typeof(pos) ~= "Vector3" or typeof(nivel) ~= "number" then return end
	fonteId, tipo = fonteId or "mundo", tipo or "objeto"
	local chave = tostring(fonteId) .. "|" .. tostring(tipo)
	local atual = Estado.caixa[chave]
	if not atual or nivel >= atual.nivel then
		Estado.caixa[chave] = { pos = pos, nivel = nivel, fonteId = tostring(fonteId), tipo = tostring(tipo) }
	end
end)

Funcoes.contarParedes = function(de, ate)
	local delta = ate - de
	if delta.Magnitude < 0.01 then return 0 end
	local n, origem, dir = 0, de, delta.Unit
	for _ = 1, 4 do
		local hit = workspace:Raycast(origem, ate - origem, paredes)
		if not hit then break end
		n += 1
		origem = hit.Position + dir * 0.2
	end
	return n
end

Funcoes.tierDe = function(b, dist)
	if b.tipo == "objeto" or b.tipo == "alarme" then return 3 end
	if b.tipo == "mic" and b.nivel >= Config.S.MIC_GRITO then return 1 end
	if (b.tipo == "correr" or b.tipo == "usar_item") and dist <= Config.S.PERTO then return 1 end
	return 2
end

Funcoes.charPorFonteId = function(fonteId)
	local uid = tonumber(fonteId)
	if not uid then return nil end
	local p = Players:GetPlayerByUserId(uid)
	return p and p.Character or nil
end

Funcoes.ouvir = function()
	local lote = Estado.caixa
	Estado.caixa = {}
	for chave, b in lote do
		if not b or not b.pos or not b.nivel then continue end
		local agora = os.clock()
		if Estado.vig then Estado.vig.ouvir(b) end
		if b.tipo == "ambiente" then
			Estado.arb:ambiente(b.pos, b.nivel, agora)
			continue
		end
		if b.tipo == "correr" then
			Funcoes.registrarHabito("corridas", b.fonteId, 12)
		end

		local emSilencioOuEspreita = Estado.varreduraSilenciosa
			or Estado.deducao ~= nil
			or (Estado.blefe ~= nil and (Estado.blefe.fase == "voltar_silencio" or Estado.blefe.fase == "espreita"))
			or (Estado.espreita ~= nil)
		local multModo = emSilencioOuEspreita and BECO.OUVIDO_MULT or 1
		local multCorrida = (b.tipo == "correr") and (1 + math.min(habitos.corridas * 0.04, 0.25)) or 1
		local raio = b.nivel * Config.S.STUDS_POR_BLOCO * Estado.comp.ouvido(b.nivel) * multModo * multCorrida * Estado.progMonstro:multAudicao()

		local ruido = Estado.arb:ruido(b.pos, agora)
		if b.tipo == "respiracao" and emSilencioOuEspreita then ruido *= 0.4 end
		if b.nivel <= ruido then Funcoes.registrar("MASCARADO"); continue end

		local res = SistemaAcustico.avaliarSom(b.pos, raio, root.Position, {
			charOrigem = Funcoes.charPorFonteId(b.fonteId),
		})
		if res.intensidade < Config.AC.LIMIAR_AUDICAO * Estado.progMonstro:multLimiarAudicao() then
			if next(res.barreiras) ~= nil then Funcoes.registrar("MASCARADO") end
			continue
		end

		local nBar = (res.barreiras.parede or 0)
			+ (res.barreiras.porta_fechada or 0)
			+ (res.barreiras.porta_trancada or 0)
			+ (res.barreiras.laje or 0)
			+ (res.barreiras.vidro or 0)
		local posAlvo = (res.caminho == "fluido" and res.melhorNo and res.intensidade < Config.AC.LIMIAR_FORTE)
			and res.melhorNo.pos
			or b.pos
		local dist = res.distEquiv
		local tier = Funcoes.tierDe(b, res.distReta)
		local e = {
			fonteId = b.fonteId, tipo = b.tipo, tier = tier, posicao = posAlvo, nivel = b.nivel, dist = dist,
			raioBase = b.nivel * Config.S.STUDS_POR_BLOCO,
			intensidadeEfetiva = math.sqrt(b.nivel / 10) * (Config.A.PISO_INTENSIDADE + (1 - Config.A.PISO_INTENSIDADE) * res.intensidade) * (1 - ruido / 10),
			confianca = 1 / (1 + Config.S.CONF_PAREDE * nBar),
			raioErro = math.min(Config.S.ERRO_MAX, nBar * Config.S.ERRO_PAREDE),
			criadoEm = agora, atualizadoEm = agora, ttl = Config.A.TTL[tier],
		}
		Funcoes.registrar(Estado.arb:receber(e, agora), e)
		Estado.progMonstro:registrarSom(b.fonteId)
	end
end

Funcoes.estimar = function(e)
	local c = Funcoes.noChao(e.posicao)
	if e.raioErro < 1 then return c end
	e.giro = e.giro or Estado.rng:NextNumber(0, math.pi * 2)
	e.fator = e.fator or Estado.rng:NextNumber(0.5, 1)
	local p = c + Vector3.new(math.cos(e.giro), 0, math.sin(e.giro)) * e.raioErro * e.fator
	return workspace:Raycast(c, p - c, solido) and c or p
end

---------------------------------------------------------------- FALSA RETIRADA, DEDUÇÃO & BECO SEM SAÍDA
Funcoes.pararSilencio = function()
	Estado.varreduraSilenciosa = false
	Estado.salaVarredura = nil
	Estado.checandoBaixo = false
	Estado.silencioso = false
	Estado.passosPesados = false
	if Estado.espreita then
		Estado.espreita = nil
		Estado.espreitaCooldownAte = os.clock() + ESPREITA.COOLDOWN
	end
	Funcoes.limparAtributosTemporarios()
end

Funcoes.iniciarFalsaRetirada = function(sala, centro)
	local c = Funcoes.noChao(centro or (sala and sala.Position) or root.Position)
	local pontoSaida, pontoFresta, olharAlvo = nil, nil, c

	-- tenta usar a porta real da sala para simular sair e ficar na fresta
	if sala then
		local portasSala = Estado.vig.portasDaArea(sala)
		local melhorP, menorD = nil, math.huge
		for _, porta in portasSala do
			if Estado.vig.pronta(porta) and not porta:GetAttribute("Quebrada") then
				local d = (Estado.vig.centro(porta) - root.Position).Magnitude
				if d < menorD then melhorP, menorD = porta, d end
			end
		end
		if melhorP then
			local foraDir = -Funcoes.plano(Estado.vig.dentro(melhorP))
			if foraDir.Magnitude > 0.01 then foraDir = foraDir.Unit end
			local pFora = Funcoes.noChao(Estado.vig.centro(melhorP) + foraDir * FALSA.DIST_SAIDA)
			local pFresta = Funcoes.noChao(Estado.vig.centro(melhorP) + foraDir * 3.8)
			if Funcoes.pisavel(pFora) then pontoSaida = pFora end
			if Funcoes.pisavel(pFresta) then pontoFresta = pFresta end
			olharAlvo = Funcoes.noChao(Estado.vig.centro(melhorP) - foraDir * 4)
		end
	end

	pontoSaida = pontoSaida or Funcoes.pontoPerto(c, cfg.BLEFE.DISTANCIA * 0.8, cfg.BLEFE.DISTANCIA * 1.2)
	pontoFresta = pontoFresta or c

	local duracaoEspreita = math.min(FALSA.ESPREITA_BASE + Estado.fugas * 0.5 + habitos.falsaRetiradaPego * 0.4, FALSA.ESPREITA_MAX)
	Estado.blefe = {
		fase = "sair",
		sala = sala,
		centro = c,
		olharAlvo = olharAlvo,
		no = { pos = pontoSaida },
		fresta = { pos = pontoFresta },
		duracaoEspreita = duracaoEspreita,
		espreitaInicio = 0,
		ate = 0,
	}
	Estado.deducao = nil
	Estado.varreduraSilenciosa = false
	Estado.checandoBaixo = false
	Estado.silencioso = false
	Estado.passosPesados = true
	monstro:SetAttribute("PassosPesados", true)
	monstro:SetAttribute("Silencioso", false)
	monstro:SetAttribute("FalsaRetiradaFase", "sair")
	Funcoes.registrar("FALSA_RETIRADA_SAIR")
end

Funcoes.embaralharPonderado = function(lista)
	local copia = table.clone(lista)
	for i = #copia, 2, -1 do
		local j = Estado.rng:NextInteger(1, i)
		copia[i], copia[j] = copia[j], copia[i]
	end
	return copia
end

Funcoes.confirmarEsconderijoVisao = function(sala, id)
	local uid = tonumber(id)
	local p = uid and Players:GetPlayerByUserId(uid)
	local char = p and p.Character
	if not char or char:GetAttribute("Escondido") ~= true then return false end
	local r = char:FindFirstChild("HumanoidRootPart")
	if not r or not Estado.vig.dentroDaArea(sala, r.Position, 0.8) then return false end
	local d = r.Position - root.Position
	if d.Magnitude > Config.BN.D_CONFIRMAR_ESCONDERIJO then return false end
	local olho = root.Position + Vector3.new(0, 3, 0)
	local hit = workspace:Raycast(olho, r.Position - olho, solido)
	if hit and not hit.Instance:IsDescendantOf(char) then return false end
	return true
end

Funcoes.iniciarDeducao = function(sala, id, nivelBusca)
	if not sala then return false end
	local agora = os.clock()
	local beco = Estado.vig.ehBecoSemSaida(sala)
	local pts = Funcoes.esconderijosDaSala(sala)
	if #pts == 0 then return false end

	-- Normaliza o nível (compatível com chamadas antigas passando boolean)
	if nivelBusca == true then
		nivelBusca = Funcoes.confirmarEsconderijoVisao(sala, id) and "esconderijo" or "sala"
	elseif nivelBusca ~= "esconderijo" and nivelBusca ~= "sala" and nivelBusca ~= "frustrada" then
		nivelBusca = Funcoes.estaFrustrado() and "frustrada" or "sala"
	end

	local durBase = DEDUCAO.DURACAO_BASE + (beco and DEDUCAO.DURACAO_BECO or 0) + math.min(Estado.fugas * 2, 10)
	if nivelBusca == "sala" then
		pts = Funcoes.embaralharPonderado(pts)
		local lim = Estado.rng:NextInteger(Config.BN.SALA_PONTOS_MIN, Config.BN.SALA_PONTOS_MAX)
		while #pts > lim do table.remove(pts) end
		durBase += Config.BN.SALA_BONUS_TEMPO
	elseif nivelBusca == "frustrada" then
		pts = Funcoes.embaralharPonderado(pts)
		while #pts > Config.BN.FRUSTRADA_PONTOS_MAX do table.remove(pts) end
		durBase *= Config.BN.FRUSTRADA_TEMPO_MULT
	else
		durBase += 6 -- certeza direta de esconderijo
	end

	Estado.deducao = {
		sala = sala,
		id = id,
		nivelBusca = nivelBusca,
		certeza = (nivelBusca == "esconderijo"),
		beco = beco,
		pontos = pts,
		idx = 1,
		vazios = 0,
		fim = agora + durBase,
		pausaAte = 0,
		atual = nil,
	}
	if beco then
		Estado.varreduraSilenciosa = true
		Estado.salaVarredura = sala
		Estado.silencioso = true
		monstro:SetAttribute("VarreduraSilenciosa", true)
		monstro:SetAttribute("Silencioso", true)
		Funcoes.registrar("BECO_VARREDURA_SILENCIOSA")
	else
		Estado.silencioso = false
	end
	Estado.rastreio, Estado.busca, Estado.blefe, Estado.rota = nil, nil, nil, nil
	Estado.consciencia = math.max(Estado.consciencia, DEDUCAO.CONSCIENCIA_PISO)
	monstro:SetAttribute("DeducaoAtiva", true)
	monstro:SetAttribute("DeducaoSala", sala.Name)
	monstro:SetAttribute("NivelBusca", nivelBusca)
	Funcoes.registrar("DEDUCAO_" .. string.upper(nivelBusca))
	return true
end

---------------------------------------------------------------- RASTREIO DIRECIONAL E BUSCA
Funcoes.calcularDirecaoFuga = function(velFinal)
	local soma, pesoTotal = Vector3.zero, 0
	local n = #Estado.historicoVisao
	if n >= 2 then
		for i = 2, n do
			local a, b = Estado.historicoVisao[i - 1], Estado.historicoVisao[i]
			local dt = math.max(0.05, b.hora - a.hora)
			local desloc = Funcoes.plano(b.pos - a.pos) / dt
			if desloc.Magnitude > 1 then
				local peso = i / n
				soma += desloc.Unit * peso
				pesoTotal += peso
			end
		end
	end
	local vF = Funcoes.plano(velFinal)
	if vF.Magnitude > 1 then
		soma += vF.Unit * 2.0
		pesoTotal += 2.0
	end
	if pesoTotal > 0 and soma.Magnitude > 0.05 then
		return soma.Unit
	end
	local look = Funcoes.plano(root.CFrame.LookVector)
	return look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
end

Funcoes.inserirUnico = function(fila, novoNo)
	if not novoNo or not novoNo.pos then return end
	for _, existente in fila do
		if Funcoes.plano(existente.pos - novoNo.pos).Magnitude < 5 then
			return
		end
	end
	table.insert(fila, novoNo)
end

Funcoes.construirPlanoDeFuga = function(lkpPos, dirFuga, velMag, sUltima, sAnterior)
	local fila = {}
	local origem = Funcoes.noChao(lkpPos)
	local dDir = Funcoes.plano(dirFuga)
	if dDir.Magnitude < 0.01 then dDir = Vector3.new(0, 0, -1) else dDir = dDir.Unit end
	local frustrado = Funcoes.estaFrustrado()

	local distProj = (velMag > Config.CORRIDA and 26) or (velMag > 4 and 16) or 10
	if frustrado then distProj = math.min(distProj * 1.2, 32) end
	local hit = workspace:Raycast(origem, dDir * distProj, solido)
	if hit then
		local portaHit = hit.Instance
		while portaHit and portaHit.Parent ~= portas do portaHit = portaHit.Parent end
		if portaHit and Estado.vig.pronta(portaHit) then
			local posP = portaHit:GetAttribute("Trancada")
				and Funcoes.noChao(Estado.vig.centro(portaHit) - Estado.vig.dentro(portaHit) * 2.5)
				or Estado.vig.interior(portaHit)
			Funcoes.inserirUnico(fila, { pos = posP, tipo = "porta", porta = portaHit })
		else
			if hit.Distance > 4 then
				Funcoes.inserirUnico(fila, { pos = Funcoes.noChao(hit.Position - dDir * 2.2), tipo = "projecao" })
			end
			local canto = Funcoes.noChao(hit.Position - dDir * 2.5)
			local direita = Vector3.new(-dDir.Z, 0, dDir.X)
			local hDir = workspace:Raycast(canto, direita * 20, paredes)
			local hEsq = workspace:Raycast(canto, -direita * 20, paredes)
			local dDirLivre = hDir and hDir.Distance or 20
			local dEsqLivre = hEsq and hEsq.Distance or 20
			local primeiroLado = dDirLivre >= dEsqLivre and direita or -direita
			local primeiraDist = math.max(dDirLivre, dEsqLivre)
			local segundoLado = -primeiroLado
			local segundaDist = math.min(dDirLivre, dEsqLivre)
			if primeiraDist >= 6 then
				Funcoes.inserirUnico(fila, { pos = Funcoes.noChao(canto + primeiroLado * math.min(primeiraDist - 2.5, 14)), tipo = "esquina" })
			end
			if segundaDist >= 7 then
				Funcoes.inserirUnico(fila, { pos = Funcoes.noChao(canto + segundoLado * math.min(segundaDist - 2.5, 12)), tipo = "esquina" })
			end
		end
	else
		Funcoes.inserirUnico(fila, { pos = Funcoes.noChao(origem + dDir * distProj), tipo = "projecao" })
		local meio = Funcoes.noChao(origem + dDir * (distProj * 0.5))
		local direita = Vector3.new(-dDir.Z, 0, dDir.X)
		local hDir = workspace:Raycast(meio, direita * 14, paredes)
		local hEsq = workspace:Raycast(meio, -direita * 14, paredes)
		if (hDir and hDir.Distance or 14) >= 9 then
			Funcoes.inserirUnico(fila, { pos = Funcoes.noChao(meio + direita * 9), tipo = "esquina" })
		end
		if (hEsq and hEsq.Distance or 14) >= 9 then
			Funcoes.inserirUnico(fila, { pos = Funcoes.noChao(meio - direita * 9), tipo = "esquina" })
		end
	end

	local agora = os.clock()
	local candPortas = {}
	for _, porta in portas:GetChildren() do
		if not Estado.vig.pronta(porta) or porta:GetAttribute("Quebrada") then continue end
		local c = Estado.vig.centro(porta)
		if math.abs(c.Y - lkpPos.Y) > 6 then continue end
		local d = Funcoes.plano(c - origem)
		if d.Magnitude > FRUSTRA.LIMITE_PORTA_DIRECAO then continue end
		local dot = d.Magnitude > 0.5 and d.Unit:Dot(dDir) or 1
		local recente = (agora - (Estado.horaMudancaPorta[porta] or -999)) <= FRUSTRA.JANELA_PORTA_RECENTE
		if dot < 0.15 and not recente then continue end
		local score = dot * 30 + (1 - d.Magnitude / FRUSTRA.LIMITE_PORTA_DIRECAO) * 20
		if recente then score += 45 end
		if porta:GetAttribute("Aberta") then score += 10 end
		table.insert(candPortas, { porta = porta, score = score })
	end
	table.sort(candPortas, function(a, b) return a.score > b.score end)
	local maxPortas = frustrado and 3 or 2
	for i = 1, math.min(#candPortas, maxPortas) do
		local p = candPortas[i].porta
		local destinoP = p:GetAttribute("Trancada")
			and Funcoes.noChao(Estado.vig.centro(p) - Estado.vig.dentro(p) * 2.5)
			or Estado.vig.interior(p)
		Funcoes.inserirUnico(fila, { pos = destinoP, tipo = "porta", porta = p })
	end

	local candSalas = {}
	local cosCone = math.cos(math.rad(FRUSTRA.CONE_DIRECAO))
	for _, a in areas do
		if math.abs(a.Position.Y - lkpPos.Y) > 6 then continue end
		local d = Funcoes.plano(a.Position - origem)
		if d.Magnitude > FRUSTRA.ALCANCE_SALAS_DIRECAO then continue end
		local dot = d.Magnitude > 0.5 and d.Unit:Dot(dDir) or 1
		if dot < cosCone and d.Magnitude > 16 then continue end
		local score = dot * 40 + (1 - d.Magnitude / FRUSTRA.ALCANCE_SALAS_DIRECAO) * 30 + (Estado.calor[a] or 0) * 1.5
		if a == sUltima then score += 20 end
		if a == sAnterior then score -= 25 end
		table.insert(candSalas, { area = a, score = score })
	end
	table.sort(candSalas, function(a, b) return a.score > b.score end)
	local maxSalas = frustrado and FRUSTRA.MAX_SALAS_FILA or 2
	local colocadas = 0
	for _, item in candSalas do
		if colocadas >= maxSalas then break end
		local pSala = Funcoes.pontoNaSala(item.area)
		if pSala then
			local antes = #fila
			Funcoes.inserirUnico(fila, { pos = pSala, tipo = "sala", sala = item.area })
			if #fila > antes then colocadas += 1 end
		end
	end

	return fila
end

Funcoes.iniciarRastreio = function()
	local agora = os.clock()
	Estado.arb:soltar()
	if Funcoes.vivo(Estado.presa.char) then
		local dirFuga = Funcoes.calcularDirecaoFuga(Estado.presa.vel)
		Estado.ultimaDirFuga = dirFuga
		local velMag = Estado.presa.vel.Magnitude

		if Estado.tevePerseguicaoReal and not Estado.fugaContada then
			Estado.fugas += 1
			Estado.progMonstro:registrarFuga(Estado.presa.id)
			Estado.fugaContada = true
			Estado.frustradoAte = agora + Funcoes.duracaoFrustrada()
			Funcoes.atualizarPersegExtra()
			monstro:SetAttribute("Fugas", Estado.fugas)
			monstro:SetAttribute("FrustradoAte", math.floor(Estado.frustradoAte))
			Funcoes.registrar("FUGA_FRUSTRADA_" .. Estado.fugas)
		end

		local planoFuga = Funcoes.construirPlanoDeFuga(Estado.presa.ponto, dirFuga, velMag, Estado.salaUltima, Estado.salaAnterior)
		Estado.rastreio = {
			char = Estado.presa.char,
			id = Estado.presa.id,
			perdidoEm = agora,
			ouvidoEm = agora,
			proxNo = agora,
			horaPortaDetectada = agora,
			semTrilha = Funcoes.camuflado(Estado.presa.char),
			trilha = {},
			dirFuga = dirFuga,
			vel = Estado.presa.vel,
			lkp = { pos = Estado.presa.ponto, tipo = "lkp" },
			lkpFeito = false,
			planoFuga = planoFuga,
			salasVisitadas = {},
			ultimoPontoUtil = Estado.presa.ponto,
		}
	end
	Estado.presa, Estado.rota = nil, nil
	Estado.loopState.ativoAte = 0
	monstro:SetAttribute("AntiLoop", false)
end

Funcoes.gravarTrilha = function()
	local t = Estado.rastreio.trilha
	local agora = os.clock()
	while t[1] and agora - t[1].hora > Config.R.TTL do table.remove(t, 1) end
	if Estado.rastreio.semTrilha or agora - Estado.rastreio.perdidoEm > Config.R.GRAVA_APOS * PERSEG_EXTRA.RASTREIO_MULT or agora < Estado.rastreio.proxNo then return end
	Estado.rastreio.proxNo = agora + Config.R.INTERVALO
	local char = Estado.rastreio.char
	local r = Funcoes.vivo(char) and char.HumanoidRootPart
	if not r or Funcoes.camuflado(char) or char:GetAttribute("Agachado") then
		Estado.rastreio.pendente = nil
		return
	end
	local velMag = Funcoes.plano(r.AssemblyLinearVelocity).Magnitude
	local deixouRastro = velMag > Config.CORRIDA
		or (agora - Estado.rastreio.perdidoEm <= FRUSTRA.TRACO_CAMINHADA_JANELA and velMag > 4)
	if deixouRastro then
		if Estado.rastreio.pendente then
			table.insert(t, Estado.rastreio.pendente)
			if cfg.DEBUG_IA then monstro:SetAttribute("Migalhas", (monstro:GetAttribute("Migalhas") or 0) + 1) end
		end
		Estado.rastreio.pendente = { pos = r.Position, hora = agora, tipo = "trilha" }
	else
		Estado.rastreio.pendente = nil
	end
end

Funcoes.zonaQuente = function(centro)
	local melhor, maior = nil, 2
	for _, a in areas do
		if (Estado.calor[a] or 0) > maior and Funcoes.plano(a.Position - centro).Magnitude <= Config.BU.HEAT_ALCANCE then
			melhor, maior = a, Estado.calor[a]
		end
	end
	return melhor
end

Funcoes.iniciarBusca = function(centro, fonteId, tier, dirPreferida, visitadas, cadeias, nivelBusca)
	local agora = os.clock()
	local posCaca = (tier == 0 and fonteId ~= "trava") or Funcoes.estaFrustrado()
	Funcoes.atualizarPersegExtra()
	local salaAqui = Estado.vig.areaDe(centro)
	local ehBeco = salaAqui ~= nil and Estado.vig.ehBecoSemSaida(salaAqui) and Estado.consciencia >= Config.FSM.INVESTIGAR

	-- se entrou num beco sem saída com suspeita/perseguição, aciona varredura silenciosa
	if ehBeco then
		Estado.varreduraSilenciosa = true
		Estado.salaVarredura = salaAqui
		Estado.silencioso = true
		monstro:SetAttribute("VarreduraSilenciosa", true)
		monstro:SetAttribute("Silencioso", true)
		Funcoes.registrar("BECO_VARREDURA_SILENCIOSA")
	elseif not Estado.deducao then
		Estado.varreduraSilenciosa = false
		Estado.salaVarredura = nil
		Estado.silencioso = false
		monstro:SetAttribute("VarreduraSilenciosa", false)
		monstro:SetAttribute("Silencioso", false)
	end

	local duracao = Config.BU.MAX * (posCaca and PERSEG_EXTRA.BUSCA_MULT or 1) + (ehBeco and BECO.BONUS_TEMPO or 0)
	local maxPontos = Config.BU.PONTOS + (posCaca and PERSEG_EXTRA.BUSCA_PONTOS_EXTRA or 0) + (ehBeco and BECO.BONUS_PONTOS or 0)
	local dRef = dirPreferida or Estado.ultimaDirFuga
	local vis = visitadas or {}
	local niv = nivelBusca or (Funcoes.estaFrustrado() and "frustrada" or "sala")

	Estado.busca = {
		centro = Funcoes.noChao(centro),
		sala = salaAqui,
		ehBeco = ehBeco,
		nivelBusca = niv,
		posCaca = posCaca,
		fonte = fonteId,
		tier = tier,
		feitos = 0,
		maxPontos = maxPontos,
		fim = agora + duracao,
		pausa = agora + (Funcoes.estaFrustrado() and math.min(Config.BU.PAUSA, 0.85) or Config.BU.PAUSA),
		dirFuga = dRef,
		salasVisitadas = vis,
		cadeias = cadeias or 0,
	}

	if ehBeco then
		local es = Funcoes.esconderijosDaSala(salaAqui)
		if #es > 0 then
			local pick = (niv == "esconderijo") and es[1] or es[Estado.rng:NextInteger(1, #es)]
			Estado.busca.no = { pos = pick.pos, olharPos = pick.olharPos, baixo = pick.baixo, sala = salaAqui }
		end
	else
		local chanceSala = Funcoes.estaFrustrado() and Funcoes.chanceSalaFrustrada() or Config.SALAS.CHANCE_BUSCA
		local salaPos, salaInst = nil, nil
		if Estado.rng:NextNumber() < chanceSala then
			salaPos, salaInst = Funcoes.proximaSalaDirecional(Estado.busca.centro, dRef, Config.SALAS.ALCANCE_BUSCA * (Funcoes.estaFrustrado() and 1.4 or 1), vis)
		end
		if not salaPos and Config.D.HEATMAP then
			local zona = Funcoes.zonaQuente(Estado.busca.centro)
			if zona and not vis[zona] then salaPos, salaInst = Funcoes.pontoNaSala(zona), zona end
		end
		if not salaPos and Estado.rng:NextNumber() < chanceSala then
			salaPos, salaInst = Funcoes.sortearSala(Estado.busca.centro, Config.SALAS.ALCANCE_BUSCA)
		end
		if salaPos then
			Estado.busca.no = { pos = salaPos, sala = salaInst }
			if salaInst then vis[salaInst] = true end
		end
	end

	Estado.rastreio, Estado.rota = nil, nil
	local piso = Funcoes.estaFrustrado() and FRUSTRA.CONSCIENCIA_PISO or (posCaca and 55 or 45)
	Estado.consciencia = math.max(math.min(Estado.consciencia, posCaca and 78 or 65), piso)
end

Funcoes.terminarBusca = function()
	local b = Estado.busca
	local centro = b.centro
	if b.tier == 3 then Estado.arb.habito[b.fonte] = (Estado.arb.habito[b.fonte] or 0) + 1 end
	Estado.busca, Estado.rota = nil, nil
	Estado.checandoBaixo = false
	monstro:SetAttribute("ChecandoBaixo", false)

	local e = Estado.arb:proximo(os.clock())
	if e then
		Estado.varreduraSilenciosa, Estado.silencioso = false, false
		monstro:SetAttribute("VarreduraSilenciosa", false)
		monstro:SetAttribute("Silencioso", false)
		Estado.consciencia = math.max(Estado.consciencia, 45)
		Funcoes.registrar("TROCADO", e)
		return
	end

	-- chance de Falsa Retirada após sair de beco sem saída ou busca pós-caça
	local chanceFalsa = (b.ehBeco and FALSA.CHANCE_POS_BECO or (b.posCaca and cfg.BLEFE.CHANCE + 0.15 or cfg.BLEFE.CHANCE))
		+ habitos.falsaRetiradaPego * 0.06
	if (b.ehBeco or b.posCaca) and Config.D.BLEFE and Estado.rng:NextNumber() < math.min(chanceFalsa, 0.9) then
		Funcoes.iniciarFalsaRetirada(b.sala, centro)
		return
	end

	Estado.varreduraSilenciosa, Estado.salaVarredura, Estado.silencioso = false, nil, false
	monstro:SetAttribute("VarreduraSilenciosa", false)
	monstro:SetAttribute("Silencioso", false)

	if Funcoes.estaFrustrado() and os.clock() < Estado.frustradoAte - 2 and (b.cadeias or 0) < 3 then
		local pProx, aProx = Funcoes.proximaSalaDirecional(root.Position, b.dirFuga or Estado.ultimaDirFuga, Config.SALAS.ALCANCE_BUSCA * 1.6, b.salasVisitadas)
		if pProx then
			Funcoes.iniciarBusca(pProx, b.fonte, 0, b.dirFuga or Estado.ultimaDirFuga, b.salasVisitadas, (b.cadeias or 0) + 1)
			Estado.busca.no = { pos = pProx, sala = aProx }
			if aProx then Estado.busca.salasVisitadas[aProx] = true end
			Funcoes.registrar("BUSCA_FRUSTRADA_SALA")
			return
		end
	end
	Estado.consciencia = Funcoes.estaFrustrado() and math.max(Estado.consciencia, FRUSTRA.CONSCIENCIA_PISO) or math.min(Estado.consciencia, Config.FSM.INVESTIGAR - 1)
	if not Funcoes.estaFrustrado() and Config.D.BLEFE and Estado.rng:NextNumber() < cfg.BLEFE.CHANCE then
		Funcoes.iniciarFalsaRetirada(b.sala, centro)
	end
end

Estado.vig = Vigilia({
	monstro = monstro, hum = hum, root = root, portas = portas, areas = areas, solido = solido,
	navegar = Funcoes.navegar, vivo = Funcoes.vivo, camuflado = Funcoes.camuflado, registrar = Funcoes.registrar,
	acharRotaAlternativa = Funcoes.acharRotaAlternativa,
	estaFrustrado = Funcoes.estaFrustrado,
	nivelFrustracao = Funcoes.nivelFrustracao,
	getHabitos = function() return habitos end,
	onEventoHabito = function(tipo) Funcoes.registrarHabito(tipo, nil, 0) end,
	desistir = function()
		Estado.arb:soltar()
		Estado.rastreio, Estado.busca, Estado.blefe, Estado.deducao, Estado.destinoPatrulha, Estado.rota = nil, nil, nil, nil, nil, nil
		Estado.travessiaPorta = nil
		Funcoes.pararSilencio()
	end,
	aoQuebrarPorta = function(porta)
		Estado.progMonstro:registrarQuebraPorta(porta)
	end,
	buscar = function(pos, porta, motivo)
		local salaEntrou = Estado.vig.areaDe(pos)
		local niv = (motivo == "frustrada" or motivo == "sala" or motivo == "esconderijo") and motivo or "sala"
		if salaEntrou and salaEntrou == Estado.salaUltima and os.clock() - Estado.horaSalaUltima <= DEDUCAO.JANELA_VISAO
			and not Estado.vig.portasAlteradasDesde(salaEntrou, Estado.horaSalaUltima) then
			if Funcoes.iniciarDeducao(salaEntrou, Estado.idSalaUltima, niv) then return end
		end
		Funcoes.iniciarBusca(pos, porta and porta.Name or "porta", 0, Estado.ultimaDirFuga, nil, nil, niv)
		Estado.busca.no = { pos = pos, sala = salaEntrou }
		Estado.consciencia = math.max(Estado.consciencia, Funcoes.estaFrustrado() and FRUSTRA.CONSCIENCIA_PISO or 60)
	end,
	alertar = function() Estado.consciencia = 100 end,
})

Estado.comp = Comportamento({
	monstro = monstro, hum = hum, root = root, areas = areas, pontos = pontos, portas = portas, solido = solido,
	pontoNaSala = Funcoes.pontoNaSala,
	calor = function(a) return Estado.calor[a] or 0 end,
	fechou = Estado.vig.monstroFechou,
	ultimaVista = function() return Estado.vistaHora, Estado.vistaPos end,
	viuTrancar = Estado.vig.viuTrancar,
})

---------------------------------------------------------------- MORTE E FRENESI
Funcoes.reiniciar = function(matou)
	Estado.arb:limpar()
	Estado.boostCorredor:resetar()
	Estado.geracao += 1
	Estado.presa, Estado.rastreio, Estado.busca, Estado.blefe, Estado.deducao, Estado.destinoPatrulha, Estado.rota = nil, nil, nil, nil, nil, nil, nil
	if Estado.vig then Estado.vig.cancelar() end
	Funcoes.pararSilencio()
	Estado.travessiaPorta = nil
	Estado.ultimaPortaCruzada = { porta = nil, ate = 0 }
	Estado.ultimaUnstickPorta = {}
	Estado.travaPortaRef = { pos = root.Position, hora = os.clock() }
	Estado.consciencia, Estado.caixa, Estado.cacheSom, Estado.suspeito = 0, {}, {}, nil
	Estado.carregaAte, Estado.frenesiAte = 0, 0
	Estado.cacaInicio, Estado.vistaHora = nil, -math.huge
	Estado.tevePerseguicaoReal, Estado.fugaContada = false, false
	Estado.historicoVisao = {}
	Estado.loopState = { id = "", amostras = {}, minDist = math.huge, inicio = 0, proxAmostra = 0, cooldownAte = 0, ativoAte = 0, destino = nil }
	if matou then
		Estado.fugas = 0
		Estado.progMonstro:registrarKill()
		Estado.frustradoAte = 0
		Estado.salaUltima, Estado.salaAnterior, Estado.idSalaUltima = nil, nil, nil
		Estado.horaSalaUltima = -999
		Estado.ultimaDirFuga = Vector3.zero
		Estado.espreitaCooldownAte = 0
		Estado.espreitaTestadaFonte = {}
		monstro:SetAttribute("Fugas", 0)
		monstro:SetAttribute("FrustradoAte", 0)
		Funcoes.atualizarPersegExtra()
	end
	Estado.comp.cancelarGesto()
	Estado.comp.acalmar()
	if Estado.brilho then
		Estado.brilho:Destroy()
		Estado.brilho = nil
	end
end

Funcoes.iniciarFrenesi = function()
	Estado.carregaAte = os.clock() + Config.F.CARGA
	Estado.brilho = Instance.new("Highlight")
	Estado.brilho.FillColor, Estado.brilho.OutlineColor = Color3.fromRGB(255, 0, 0), Color3.fromRGB(255, 80, 80)
	Estado.brilho.DepthMode = Enum.HighlightDepthMode.Occluded
	Estado.brilho.Parent = monstro
end

Funcoes.atualizarFrenesi = function(agora)
	if Estado.carregaAte > 0 then
		if agora < Estado.carregaAte then
			Estado.brilho.FillTransparency = math.floor(agora * 4) % 2 == 0 and 0.35 or 0.8
			return true
		end
		Estado.carregaAte, Estado.rota = 0, nil
		Estado.frenesiAte = agora + Config.F.DURACAO
		Estado.proximoFrenesi = Estado.frenesiAte + Config.F.RECARGA
		Estado.brilho.FillTransparency = 0.55
		if Estado.rastreio then Estado.rastreio.perdidoEm, Estado.rastreio.semTrilha = agora, true end
		Estado.refPos, Estado.refHora = root.Position, agora
	elseif Estado.brilho and agora >= Estado.frenesiAte then
		Estado.brilho:Destroy()
		Estado.brilho = nil
	end
	return false
end

---------------------------------------------------------------- ESTADOS
Funcoes.tentarAtivarAntiLoop = function(r, dist, agora)
	local tempoMin = math.max(LOOP.TEMPO_MIN_FLOOR, LOOP.TEMPO_MIN - habitos.loops * 0.35)
	if agora - Estado.loopState.inicio < tempoMin or #Estado.loopState.amostras < 10 then return false end
	if dist < LOOP.DIST_MIN or dist > LOOP.DIST_MAX then return false end

	local am = Estado.loopState.amostras
	local distAntiga = am[1].rel.Magnitude
	if dist < distAntiga - 2.0 then return false end

	local angTotal = 0
	local somaPos = Vector3.zero
	for i = 1, #am do
		somaPos += am[i].posP
		if i > 1 then
			local a, b = am[i - 1].rel, am[i].rel
			if a.Magnitude > 0.5 and b.Magnitude > 0.5 then
				local ua, ub = a.Unit, b.Unit
				local crossY = ua.X * ub.Z - ua.Z * ub.X
				local dot = math.clamp(ua:Dot(ub), -1, 1)
				angTotal += math.atan2(crossY, dot)
			end
		end
	end

	local obstaculoNoMeio = not Funcoes.retaLivre(r.Position - root.Position) and dist >= Estado.loopState.minDist - 1.5
	if math.abs(angTotal) < math.rad(LOOP.ANGULO_MIN_GRAUS) and not obstaculoNoMeio then return false end

	local centro = Funcoes.noChao(somaPos / #am)
	local vCM = Funcoes.plano(root.Position - centro)
	if vCM.Magnitude < 1.5 then vCM = Funcoes.plano(root.Position - r.Position) end
	if vCM.Magnitude < 0.5 then return false end
	local raioOrbita = math.clamp(vCM.Magnitude, 5, 11)
	local unitM = vCM.Unit
	local sentidoOposto = (angTotal >= 0) and -1 or 1

	local function rotacionarY(v, rad)
		local c, s = math.cos(rad), math.sin(rad)
		return Vector3.new(v.X * c - v.Z * s, 0, v.X * s + v.Z * c)
	end

	local velP = Funcoes.plano(r.AssemblyLinearVelocity)
	local candidatos = {
		Funcoes.noChao(centro + rotacionarY(unitM, sentidoOposto * math.rad(105)) * raioOrbita),
		Funcoes.noChao(centro + rotacionarY(unitM, sentidoOposto * math.rad(140)) * raioOrbita),
		Funcoes.noChao(centro + rotacionarY(unitM, -sentidoOposto * math.rad(105)) * raioOrbita),
	}
	if velP.Magnitude > 1 then
		table.insert(candidatos, Funcoes.noChao(r.Position + velP.Unit * 7))
	end

	for _, p in candidatos do
		if Funcoes.pisavel(p) and Funcoes.pontoAlcancavel(p) then
			Estado.loopState.ativoAte = agora + LOOP.DURACAO_CORTE
			Estado.loopState.cooldownAte = agora + LOOP.DURACAO_CORTE + LOOP.RECARGA
			Estado.loopState.destino = p
			Estado.loopState.amostras = {}
			Estado.loopState.minDist = math.huge
			Estado.rota = nil
			Funcoes.registrarHabito("loops", Estado.loopState.id, 14)
			monstro:SetAttribute("AntiLoop", true)
			Funcoes.registrar("ANTI_LOOP")
			return true
		end
	end
	Estado.loopState.cooldownAte = agora + 2.5
	return false
end

Funcoes.perseguir = function(player, mult, dt)
	local char = player.Character
	local r = char.HumanoidRootPart
	local id = tostring(player.UserId)
	local agora = os.clock()
	local mesma = Estado.presa and Estado.presa.id == id
	if not mesma then
		Estado.historicoVisao = {}
		Estado.tevePerseguicaoReal, Estado.fugaContada = false, false
		Estado.loopState = { id = id, amostras = {}, minDist = math.huge, inicio = agora, proxAmostra = 0, cooldownAte = 0, ativoAte = 0, destino = nil }
		monstro:SetAttribute("AntiLoop", false)
	end

	if agora - Estado.ultimaHoraAmostra >= 0.15 then
		Estado.ultimaHoraAmostra = agora
		local areaAtual = Estado.vig.areaDe(r.Position)
		if areaAtual then
			if areaAtual ~= Estado.salaUltima then
				Estado.salaAnterior, Estado.salaUltima = Estado.salaUltima, areaAtual
			end
			Estado.horaSalaUltima = agora
			Estado.idSalaUltima = id
		end
		table.insert(Estado.historicoVisao, { pos = r.Position, vel = Funcoes.plano(r.AssemblyLinearVelocity), hora = agora, sala = areaAtual })
		if #Estado.historicoVisao > 12 then table.remove(Estado.historicoVisao, 1) end
	end
	if Estado.cacaInicio and agora - Estado.cacaInicio >= FRUSTRA.TEMPO_MIN_CACA then
		Estado.tevePerseguicaoReal = true
	end

	Estado.presa = {
		char = char, id = id, ponto = r.Position, vel = Funcoes.plano(r.AssemblyLinearVelocity),
		no = mesma and Estado.presa.no or {},
		semRota = mesma and Estado.presa.semRota or nil,
		semRotaAte = mesma and Estado.presa.semRotaAte or 0,
		proxNav = mesma and Estado.presa.proxNav or 0,
	}
	Estado.rastreio, Estado.busca, Estado.blefe, Estado.deducao = nil, nil, nil, nil
	Funcoes.pararSilencio()
	Estado.consciencia, Estado.estado = 100, "Perseguicao"
	local d = r.Position - root.Position
	Funcoes.registrar(Estado.arb:receber({
		fonteId = id, tipo = "visao", tier = 0, posicao = r.Position, raioBase = Funcoes.visaoEfetiva(), intensidadeEfetiva = 1,
		confianca = 1, raioErro = 0, criadoEm = agora, atualizadoEm = agora, ttl = Config.A.TTL[0],
	}, agora), Estado.arb.alvo)

	local function encarar(pos)
		hum.WalkSpeed = 0
		hum:MoveTo(root.Position)
		local alvoOlhar = Funcoes.noChao(pos)
		if (alvoOlhar - root.Position).Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, alvoOlhar)
		end
	end

	local pr = Estado.presa
	local podeBoost = (Estado.estado == "Perseguicao") and (Estado.loopState.ativoAte <= agora)
	local boostMult, boostVal, boostEst = Estado.boostCorredor:atualizar(dt, root, hum.MoveDirection, podeBoost, Funcoes.velPerseguicao() * mult)
	hum.WalkSpeed = Funcoes.velPerseguicao() * mult * boostMult
	monstro:SetAttribute("BoostCorredor", math.floor(boostVal * 100))
	monstro:SetAttribute("BoostEstado", boostEst)
	local dist = Funcoes.plano(d).Magnitude

	if dist <= Config.M.ALCANCE and math.abs(d.Y) <= 6 and Funcoes.livre(d) then
		local h = char:FindFirstChildOfClass("Humanoid")
		if h then h.Health = 0 end
		monstro:PivotTo(CFrame.new(Funcoes.pontoLongeDosJogadores()))
		Funcoes.reiniciar(true)
		Estado.pausaAte = os.clock() + 2
		return
	end

	-- atualização do detector de Anti-Loop
	if Estado.loopState.ativoAte > agora then
		if (dist <= 6.5 and Funcoes.retaLivre(d)) or (Estado.loopState.destino and Funcoes.chegou(Estado.loopState.destino)) then
			Estado.loopState.ativoAte = 0
			monstro:SetAttribute("AntiLoop", false)
		else
			Funcoes.andarPara(Estado.loopState.destino, 0.25)
			return
		end
	elseif agora >= Estado.loopState.cooldownAte then
		if agora >= Estado.loopState.proxAmostra then
			Estado.loopState.proxAmostra = agora + 0.25
			Estado.loopState.minDist = math.min(Estado.loopState.minDist, dist)
			table.insert(Estado.loopState.amostras, { posP = r.Position, posM = root.Position, rel = Funcoes.plano(r.Position - root.Position) })
			if #Estado.loopState.amostras > 18 then table.remove(Estado.loopState.amostras, 1) end
			if Funcoes.tentarAtivarAntiLoop(r, dist, agora) then
				Funcoes.andarPara(Estado.loopState.destino, 0.25)
				return
			end
		end
	end

	-- alinhamento perpendicular ao atravessar portas durante perseguição
	if Estado.travessiaPorta then
		if Estado.vig.flanqueando() then Estado.vig.cancelar() end
		if Funcoes.passoTravessiaPorta(r.Position) then return end
	elseif Funcoes.tentarIniciarTravessia(r.Position) then
		if Estado.vig.flanqueando() then Estado.vig.cancelar() end
		if Funcoes.passoTravessiaPorta(r.Position) then return end
	end

	if dist < 30 and Funcoes.retaLivre(d) then
		if Estado.vig.flanqueando() then Estado.vig.cancelar() end
		pr.semRota = nil
		Estado.rota = nil
		hum:MoveTo(Funcoes.desviarQuina(r.Position))
	elseif Estado.vig.flanqueando() then
		Estado.vig.passo(0.1, mult * Estado.progMonstro:multVelocidade(), agora < Estado.frenesiAte)
	elseif pr.semRota and agora < pr.semRotaAte and (r.Position - pr.semRota).Magnitude < 4 then
		encarar(r.Position)
	elseif not Funcoes.andarPara(Funcoes.noChao(r.Position), 0.25) then
		if Estado.presa ~= pr or not r.Parent then return end
		local pTr = Estado.vig.portaTrancadaNoSegmento(root.Position + Vector3.new(0, 1.5, 0), r.Position)
		if pTr and Estado.vig.tentarRotaAlternativa(pTr, r.Position, true) then
			return
		end
		if os.clock() < pr.proxNav then
			if Funcoes.retaLivre(r.Position - root.Position) then
				hum:MoveTo(Funcoes.desviarQuina(r.Position))
			else
				encarar(r.Position)
			end
			return
		end
		pr.proxNav = os.clock() + 0.6
		pr.no.pos = Funcoes.noChao(r.Position)
		local res = Funcoes.navegar(pr.no, 0.25)
		if Estado.presa ~= pr or not r.Parent then return end
		if res == "chegou" then
			encarar(r.Position)
		elseif res == "falhou" then
			if Funcoes.retaLivre(r.Position - root.Position) then
				pr.semRota = nil
				hum:MoveTo(Funcoes.desviarQuina(r.Position))
			else
				encarar(r.Position)
			end
		end
	end
end

Funcoes.rastrear = function(mult)
	local agora = os.clock()
	Estado.estado = "RastreioLKP"
	Estado.consciencia = math.max(Estado.consciencia, Config.FSM.PERSEGUIR)
	local velBase = Funcoes.estaFrustrado() and math.max(Funcoes.velFrustrada(), 0.90) or 1
	local tetoFrenesi = agora < Estado.frenesiAte and Config.F.MULT or 1
	hum.WalkSpeed = math.min(Funcoes.velPerseguicao() * velBase * tetoFrenesi, Funcoes.velPerseguicao() * tetoFrenesi)
	Funcoes.gravarTrilha()

	local r = Estado.rastreio
	local e = Estado.arb.alvo
	local gracaEfetiva = Config.R.GRACA * PERSEG_EXTRA.GRACA_MULT
	if e and e.fonteId == r.id and e.atualizadoEm > r.ouvidoEm then
		local posSom = Funcoes.estimar(e)
		local deltaSom = Funcoes.plano(posSom - r.lkp.pos)
		if deltaSom.Magnitude > 1.5 then
			r.dirFuga = deltaSom.Unit
			Estado.ultimaDirFuga = r.dirFuga
		end
		r.ouvidoEm = agora
		r.lkp = { pos = posSom, tipo = "lkp" }
		r.lkpFeito, r.trilha = false, {}
		r.planoFuga = Funcoes.construirPlanoDeFuga(posSom, r.dirFuga, Funcoes.velPerseguicao(), Estado.vig.areaDe(posSom), Estado.salaAnterior)
		Funcoes.registrar("RASTRO_SOM_ATUALIZADO", e)
	elseif e and e.fonteId ~= r.id and e.tier == 1 and agora - r.perdidoEm > gracaEfetiva then
		Estado.rastreio = nil
		return
	end

	for _, porta in portas:GetChildren() do
		local h = Estado.horaMudancaPorta[porta]
		if h and h > r.horaPortaDetectada and Estado.vig.pronta(porta) then
			local c = Estado.vig.centro(porta)
			local perto = (c - root.Position).Magnitude <= 38 or (c - r.lkp.pos).Magnitude <= 34
			if perto then
				r.horaPortaDetectada = h
				local pAlvo = porta:GetAttribute("Trancada")
					and Funcoes.noChao(c - Estado.vig.dentro(porta) * 2.5)
					or Estado.vig.interior(porta)
				local novaDir = Funcoes.plano(c - root.Position)
				if novaDir.Magnitude > 1 then
					r.dirFuga = novaDir.Unit
					Estado.ultimaDirFuga = r.dirFuga
				end
				table.insert(r.planoFuga, 1, { pos = pAlvo, tipo = "porta", porta = porta })
				Funcoes.registrar("PISTA_PORTA_FUGA")
				break
			end
		end
	end

	local no = (not r.lkpFeito and r.lkp) or r.trilha[1] or r.planoFuga[1]
	monstro:SetAttribute("TracosRestantes", #r.trilha + #r.planoFuga)

	if no then
		if no.tipo == "porta" and no.porta and no.porta:GetAttribute("Trancada") and not no.porta:GetAttribute("Quebrada") then
			if Estado.vig.tentarRotaAlternativa(no.porta, Estado.vig.interior(no.porta), true) then
				return
			end
		end
		local res = Funcoes.navegar(no, 0.3)
		if Estado.rastreio ~= r then return end
		agora = os.clock()
		if res ~= "indo" then
			r.ultimoPontoUtil = no.nav or no.pos
			if no.sala then r.salasVisitadas[no.sala] = true end
			if no == r.lkp then
				r.lkpFeito = true
				-- Dedução de Esconderijo: chegou no LKP dentro da sala onde viu o player e NENHUMA porta abriu/fechou
				local salaLkp = Estado.vig.areaDe(r.lkp.pos)
				if salaLkp and salaLkp == Estado.salaUltima and not Estado.vig.portasAlteradasDesde(salaLkp, Estado.horaSalaUltima) then
					if Funcoes.iniciarDeducao(salaLkp, r.id, true) then return end
				end
			elseif no == r.trilha[1] then
				table.remove(r.trilha, 1)
			elseif no == r.planoFuga[1] then
				table.remove(r.planoFuga, 1)
			end
		end
	elseif agora - r.perdidoEm < gracaEfetiva and r.dirFuga.Magnitude > 0.1 then
		hum:MoveTo(root.Position + r.dirFuga * 6)
	end

	local acabou = not no and agora - r.perdidoEm >= gracaEfetiva
	if acabou or agora - r.perdidoEm > Config.R.MAX * PERSEG_EXTRA.RASTREIO_MULT then
		local centro = r.ultimoPontoUtil or r.lkp.nav or root.Position
		local salaFim = Estado.vig.areaDe(centro)
		if salaFim and salaFim == Estado.salaUltima and not Estado.vig.portasAlteradasDesde(salaFim, Estado.horaSalaUltima) then
			if Funcoes.iniciarDeducao(salaFim, r.id, true) then return end
		end
		local id, dirF, vis = r.id, r.dirFuga, r.salasVisitadas
		Estado.arb:soltar()
		Funcoes.iniciarBusca(centro, id, 0, dirF, vis)
	end
end

Funcoes.deduzir = function(multCalmo, dt)
	local d = Estado.deducao
	local agora = os.clock()
	Estado.estado = "Deducao"
	local frustrado = Funcoes.estaFrustrado()
	Estado.consciencia = math.max(DEDUCAO.CONSCIENCIA_PISO, Estado.consciencia - Config.FSM.QUEDA_BUSCA * 0.25 * dt)

	-- saiu da sala da dedução? encerra varredura silenciosa
	if d.beco and Estado.vig.areaDe(root.Position) ~= d.sala and (root.Position - d.sala.Position).Magnitude > math.max(d.sala.Size.X, d.sala.Size.Z) * 0.8 then
		Estado.varreduraSilenciosa, Estado.silencioso = false, false
		monstro:SetAttribute("VarreduraSilenciosa", false)
		monstro:SetAttribute("Silencioso", false)
	end

	if agora < d.pausaAte and d.atual then
		hum.WalkSpeed = 0
		hum:MoveTo(root.Position)
		local es = d.atual
		Estado.checandoBaixo = (es.baixo == true) or (es.tipo == "mesa") or (es.tipo == "canto")
		monstro:SetAttribute("ChecandoBaixo", Estado.checandoBaixo)
		local dirBase = Funcoes.plano(es.olharPos - root.Position)
		if dirBase.Magnitude > 0.1 then
			local angSweep = math.sin(agora * 2.8) * math.rad(Estado.checandoBaixo and 34 or 22)
			local c, s = math.cos(angSweep), math.sin(angSweep)
			local dir = Vector3.new(dirBase.Unit.X * c - dirBase.Unit.Z * s, 0, dirBase.Unit.X * s + dirBase.Unit.Z * c)
			root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
		end
		return
	end

	Estado.checandoBaixo = false
	monstro:SetAttribute("ChecandoBaixo", false)

	if agora > d.fim or d.idx > #d.pontos then
		local sala, centroSala, eraBeco = d.sala, d.sala.Position, d.beco
		Estado.deducao = nil
		monstro:SetAttribute("DeducaoAtiva", false)
		monstro:SetAttribute("DeducaoSala", "")
		-- após vasculhar tudo sem achar ninguém, chance alta de Falsa Retirada
		local chanceF = (eraBeco and FALSA.CHANCE_POS_BECO or FALSA.CHANCE_POS_DEDUCAO) + habitos.falsaRetiradaPego * 0.08
		if Estado.rng:NextNumber() < math.min(chanceF, 0.92) then
			Funcoes.iniciarFalsaRetirada(sala, centroSala)
		else
			Funcoes.iniciarBusca(centroSala, "deducao_fim", 0, Estado.ultimaDirFuga)
		end
		return
	end

	local es = d.pontos[d.idx]
	d.atual = es
	local velDeducao
	if d.beco then
		velDeducao = Funcoes.velPatrulha() * BECO.VEL_MULT
	else
		local bonusVazio = 1 + math.min(d.vazios * 0.08, 0.35)
		velDeducao = (frustrado and (Funcoes.velPerseguicao() * Funcoes.velFrustrada() * 0.85) or (Funcoes.velPatrulha() * multCalmo * 1.1)) * bonusVazio
	end
	hum.WalkSpeed = math.min(velDeducao, Funcoes.velPerseguicao())

	es.no = es.no or { pos = es.pos }
	local res = Funcoes.navegar(es.no, 0.45)
	if Estado.deducao ~= d then return end
	if res ~= "indo" then
		d.idx += 1
		d.vazios += 1
		if res == "chegou" then
			d.pausaAte = os.clock() + (es.baixo and DEDUCAO.PAUSA_MESA or DEDUCAO.PAUSA_PONTO)
		end
	end
end

Funcoes.investigar = function(e, mult, dt)
	local agora = os.clock()
	if Config.D.AMEACA_MIC and e.tipo == "mic" and not e.ameacaTestada then
		e.ameacaTestada = true
		if Estado.rng:NextNumber() < cfg.AMEACA.CHANCE then
			e.ameacaAte = agora + cfg.AMEACA.ENCARAR
			Funcoes.registrar("AMEACA", e)
		end
	end
	if Estado.busca then Estado.busca = nil end
	Estado.blefe = nil
	Estado.deducao = nil
	monstro:SetAttribute("DeducaoAtiva", false)
	monstro:SetAttribute("DeducaoSala", "")

	local meta = (e.tier == 1 and e.tipo ~= "vulto" and e.dist <= Config.S.PERTO) and 80 or math.clamp(30 + 40 * e.intensidadeEfetiva, Config.FSM.INVESTIGAR, Config.FSM.PERSEGUIR - 1)
	Estado.consciencia = math.max(Estado.consciencia, Funcoes.estaFrustrado() and FRUSTRA.CONSCIENCIA_PISO or Config.FSM.INVESTIGAR)
	if Estado.consciencia < meta then Estado.consciencia = math.min(meta, Estado.consciencia + Config.FSM.SUBIDA * dt) end
	Estado.estado = Estado.consciencia >= Config.FSM.PERSEGUIR and "Perseguicao" or "Investigacao"

	if e.ameacaAte and agora < e.ameacaAte then
		hum.WalkSpeed = 0
		local alvoOlhar = Funcoes.noChao(e.posicao)
		if (alvoOlhar - root.Position).Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, alvoOlhar)
		end
		return
	end
	local teto = Funcoes.velPerseguicao() * (agora < Estado.frenesiAte and Config.F.MULT or 1)
	local vel = Funcoes.velPatrulha() + (Funcoes.velPerseguicao() - Funcoes.velPatrulha()) * math.clamp(e.nivel / 10, 0, 1)
	if Funcoes.estaFrustrado() then vel = math.max(vel, Funcoes.velPerseguicao() * Funcoes.velFrustrada()) end
	if Estado.estado == "Perseguicao" then vel = Funcoes.velPerseguicao() end
	local velCalc = (e.ameacaAte and cfg.AMEACA.VEL or vel) * (Funcoes.estaFrustrado() and (agora < Estado.frenesiAte and Config.F.MULT or 1) or mult)
	hum.WalkSpeed = math.min(velCalc, teto)

	local gen = Estado.geracao
	e.no = e.no or {}
	e.no.pos = Funcoes.estimar(e)
	local res = Funcoes.navegar(e.no, 1)
	if Estado.geracao ~= gen or Estado.arb.alvo ~= e then return end
	agora = os.clock()
	if res ~= "indo" or agora - e.criadoEm > Config.FSM.INVESTIGAR_MAX then
		Estado.arb:soltar()
		Funcoes.iniciarBusca(e.no.nav or root.Position, e.fonteId, e.tier, Estado.ultimaDirFuga)
	end
end

Funcoes.buscar = function(multCalmo, dt)
	local b = Estado.busca
	local agora = os.clock()
	Estado.estado = "BuscaAtiva"
	local frustrado = Funcoes.estaFrustrado()
	Estado.consciencia = math.max(frustrado and FRUSTRA.CONSCIENCIA_PISO or 0, Estado.consciencia - Config.FSM.QUEDA_BUSCA * PERSEG_EXTRA.QUEDA_BUSCA_MULT * dt)

	if Estado.varreduraSilenciosa and Estado.salaVarredura and Estado.vig.areaDe(root.Position) ~= Estado.salaVarredura
		and (root.Position - Estado.salaVarredura.Position).Magnitude > math.max(Estado.salaVarredura.Size.X, Estado.salaVarredura.Size.Z) * 0.8 then
		Estado.varreduraSilenciosa, Estado.salaVarredura, Estado.silencioso = false, nil, false
		monstro:SetAttribute("VarreduraSilenciosa", false)
		monstro:SetAttribute("Silencioso", false)
	end

	if not frustrado and not Estado.varreduraSilenciosa and Estado.comp.gesto(Estado.estado, agora < Estado.frenesiAte) then return end
	if Estado.busca ~= b then return end
	if agora < b.pausa then
		if b.no and b.no.baixo then
			Estado.checandoBaixo = true
			monstro:SetAttribute("ChecandoBaixo", true)
		end
		Funcoes.olharEmVolta(Estado.varreduraSilenciosa and 7 or (frustrado and 18 or 12))
		return
	end
	Estado.checandoBaixo = false
	monstro:SetAttribute("ChecandoBaixo", false)

	if agora > b.fim or Estado.consciencia < Config.FSM.INVESTIGAR or (not b.no and b.feitos >= (b.maxPontos or Config.BU.PONTOS)) then
		Funcoes.terminarBusca()
		return
	end
	if not b.no then
		if b.ehBeco and b.sala then
			local es = Funcoes.esconderijosDaSala(b.sala)
			local pick = es[Estado.rng:NextInteger(1, #es)]
			b.no = pick and { pos = pick.pos, olharPos = pick.olharPos, baixo = pick.baixo, sala = b.sala } or { pos = Funcoes.pontoPerto(b.centro, 4, 10) }
		else
			local chanceSala = frustrado and Funcoes.chanceSalaFrustrada() or Config.SALAS.CHANCE_BUSCA
			local pSala, aSala = nil, nil
			if Estado.rng:NextNumber() < chanceSala then
				pSala, aSala = Funcoes.proximaSalaDirecional(b.centro, b.dirFuga or Estado.ultimaDirFuga, Config.SALAS.ALCANCE_BUSCA * (frustrado and 1.5 or 1), b.salasVisitadas)
			end
			if pSala then
				b.no = { pos = pSala, sala = aSala }
				if aSala then b.salasVisitadas[aSala] = true end
			else
				b.no = { pos = Funcoes.pontoPerto(b.centro, 5, Config.BU.RAIO, b.dirFuga) }
			end
		end
	end

	local tetoFrenesi = agora < Estado.frenesiAte and Config.F.MULT or 1
	local velBase = Estado.varreduraSilenciosa and (Funcoes.velPatrulha() * BECO.VEL_MULT)
		or (frustrado and (Funcoes.velPerseguicao() * Funcoes.velFrustrada() * tetoFrenesi) or (Funcoes.velPatrulha() * multCalmo))
	hum.WalkSpeed = math.min(velBase, Funcoes.velPerseguicao() * tetoFrenesi)
	local res = Funcoes.navegar(b.no, frustrado and 0.5 or 1)
	if Estado.busca ~= b then return end
	agora = os.clock()
	if res ~= "indo" then
		local eraBaixo = b.no and b.no.baixo
		b.no = nil
		b.feitos += 1
		if res == "chegou" then
			b.pausa = agora + (Estado.varreduraSilenciosa and 1.4 or (frustrado and math.min(Config.BU.PAUSA, 0.85) or Config.BU.PAUSA))
			if eraBaixo then Estado.checandoBaixo = true; monstro:SetAttribute("ChecandoBaixo", true) end
		end
	end
end

Funcoes.blefar = function(mult)
	local bl = Estado.blefe
	local agora = os.clock()
	Estado.estado = "FalsaRetirada"

	-- detecta se o jogador caiu na isca da Falsa Retirada (mexeu porta ou fez qualquer som/respiração perto!)
	if bl.fase == "voltar_silencio" or bl.fase == "espreita" then
		local alvoPista, posPista = nil, nil
		if Estado.arb.alvo and Estado.arb.alvo.criadoEm >= bl.espreitaInicio and Estado.arb.alvo.fonteId ~= "mundo" then
			alvoPista = Estado.arb.alvo
			posPista = Estado.arb.alvo.posicao
		else
			local listaP = bl.sala and Estado.vig.portasDaArea(bl.sala) or portas:GetChildren()
			for _, porta in listaP do
				if not Estado.vig.pronta(porta) then continue end
				if (Estado.horaMudancaPorta[porta] or -999) > bl.espreitaInicio then
					if (Estado.vig.centro(porta) - bl.centro).Magnitude <= 28 then
						posPista = Estado.vig.interior(porta)
						break
					end
				end
			end
		end
		if posPista then
			Funcoes.registrarHabito("falsaRetiradaPego", nil, 0)
			Estado.blefe = nil
			Funcoes.pararSilencio()
			Estado.consciencia = 100
			Funcoes.registrar("FALSA_RETIRADA_PEGO")
			if not alvoPista then
				Funcoes.iniciarBusca(posPista, "falsa_retirada", 0, Funcoes.plano(posPista - root.Position))
				Estado.busca.no = { pos = posPista }
			end
			return
		end
	end

	if bl.fase == "sair" then
		Estado.silencioso = false
		Estado.passosPesados = true
		monstro:SetAttribute("Silencioso", false)
		monstro:SetAttribute("PassosPesados", true)
		monstro:SetAttribute("FalsaRetiradaFase", "sair")
		hum.WalkSpeed = Funcoes.velPatrulha() * math.max(mult, 1.05)
		local res = Funcoes.navegar(bl.no, 0.7)
		if Estado.blefe ~= bl then return end
		if res ~= "indo" then
			bl.fase = "pausa_fora"
			bl.ate = os.clock() + Estado.rng:NextNumber(FALSA.PAUSA_FORA_MIN, FALSA.PAUSA_FORA_MAX)
			Estado.passosPesados = false
			monstro:SetAttribute("PassosPesados", false)
			monstro:SetAttribute("FalsaRetiradaFase", "pausa_fora")
		end
	elseif bl.fase == "pausa_fora" then
		hum.WalkSpeed = 0
		hum:MoveTo(root.Position)
		if agora >= bl.ate then
			bl.fase = "voltar_silencio"
			bl.espreitaInicio = agora
			Estado.silencioso = true
			monstro:SetAttribute("Silencioso", true)
			monstro:SetAttribute("FalsaRetiradaFase", "voltar_silencio")
			Estado.rota = nil
			Funcoes.registrar("FALSA_RETIRADA_VOLTA")
		end
	elseif bl.fase == "voltar_silencio" then
		Estado.silencioso = true
		hum.WalkSpeed = Funcoes.velPatrulha() * FALSA.VEL_VOLTA_MULT
		local res = Funcoes.navegar(bl.fresta, 0.6)
		if Estado.blefe ~= bl then return end
		if res ~= "indo" then
			bl.fase = "espreita"
			bl.ate = os.clock() + bl.duracaoEspreita
			monstro:SetAttribute("FalsaRetiradaFase", "espreita")
			Funcoes.registrar("FALSA_RETIRADA_ESPREITA")
		end
	else
		-- espreita em silêncio absoluto olhando para a porta/sala
		hum.WalkSpeed = 0
		hum:MoveTo(root.Position)
		local dir = Funcoes.plano(bl.olharAlvo - root.Position)
		if dir.Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
		end
		if agora >= bl.ate then
			Estado.blefe = nil
			Funcoes.pararSilencio()
			Estado.pausaAte = os.clock() + 1.0
		end
	end
end

Funcoes.acharPontoEspreita = function(sala)
	if not sala or not Estado.vig or not Estado.vig.portasDaArea then return nil, nil, nil end
	local portasSala = Estado.vig.portasDaArea(sala)
	if not portasSala or #portasSala == 0 then return nil, nil, nil end

	local candidatos = {}
	for _, porta in portasSala do
		if not Estado.vig.pronta(porta) then continue end
		local c = Funcoes.centroPorta(porta)
		if math.abs(c.Y - root.Position.Y) > 6 then continue end
		local d = Funcoes.plano(c - root.Position).Magnitude
		if d <= ESPREITA.DIST_SOM_MAX then
			table.insert(candidatos, { porta = porta, centro = Funcoes.noChao(c), dist = d })
		end
	end
	table.sort(candidatos, function(a, b) return a.dist < b.dist end)

	for _, item in candidatos do
		local porta, c = item.porta, item.centro
		local n = Funcoes.normalPorta(porta)
		local dirFora = -n
		if Funcoes.plano(sala.Position - c):Dot(dirFora) > 0 then
			dirFora = n
		end
		dirFora = Funcoes.plano(dirFora).Unit
		if workspace:Raycast(c, dirFora * ESPREITA.OFFSET_RECUO, paredes) then continue end
		local direita = Vector3.new(-dirFora.Z, 0, dirFora.X)

		local ladoM = Funcoes.plano(root.Position - c):Dot(direita)
		local lados = (ladoM >= 0) and { direita, -direita } or { -direita, direita }

		local frenteVao = c + dirFora * ESPREITA.OFFSET_RECUO
		for _, lado in lados do
			local pCand = Funcoes.noChao(frenteVao + lado * ESPREITA.OFFSET_LATERAL)
			if not Funcoes.pisavel(pCand) then continue end
			if workspace:Raycast(frenteVao, lado * ESPREITA.OFFSET_LATERAL, paredeFisica) then continue end
			if Estado.vig.dentroDaArea(sala, pCand, 0) then continue end
			local alc = Funcoes.pontoAlcancavel(pCand)
			if alc and Funcoes.plano(alc - pCand).Magnitude <= 1.8 then
				local olharAlvo = Funcoes.noChao(c + dirFora * 0.4)
				return porta, alc, olharAlvo
			end
		end
	end
	return nil, nil, nil
end

Funcoes.tentarIniciarEspreita = function(e, salaForcada)
	if not ESPREITA.HABILITADA or Estado.espreita or not Estado.vig then return false end
	local agora = os.clock()
	if agora < Estado.espreitaCooldownAte then return false end
	if Estado.consciencia < ESPREITA.CONSCIENCIA_MIN and Funcoes.nivelFrustracao() < ESPREITA.FRUSTRACAO_MIN then return false end
	if not e or e.tipo == "vulto" or e.tipo == "ambiente" then return false end

	local salaSom = salaForcada or Estado.vig.areaDe(e.posicao)
	if not salaSom or Estado.vig.areaDe(root.Position) == salaSom then return false end

	local distSom = Funcoes.plano(e.posicao - root.Position).Magnitude
	if distSom < ESPREITA.DIST_SOM_MIN or distSom > ESPREITA.DIST_SOM_MAX then return false end

	local chave = tostring(e.fonteId) .. "|" .. tostring(math.floor(e.criadoEm or agora)) .. "|" .. salaSom.Name
	if Estado.espreitaTestadaFonte[chave] and agora - Estado.espreitaTestadaFonte[chave] < 15 then return false end
	Estado.espreitaTestadaFonte[chave] = agora

	if Estado.rng:NextNumber() >= ESPREITA.CHANCE then return false end

	local porta, pontoEspera, olharAlvo = Funcoes.acharPontoEspreita(salaSom)
	if not porta or not pontoEspera then return false end

	Estado.espreita = {
		sala = salaSom,
		porta = porta,
		pontoEspera = pontoEspera,
		olharAlvo = olharAlvo,
		no = { pos = pontoEspera },
		fase = "indo",
		inicio = agora,
		esperaInicio = 0,
		ate = 0,
	}
	Estado.busca, Estado.blefe, Estado.deducao, Estado.rota = nil, nil, nil, nil
	Estado.travessiaPorta = nil
	Estado.silencioso = true
	Estado.passosPesados = false
	monstro:SetAttribute("Silencioso", true)
	monstro:SetAttribute("PassosPesados", false)
	monstro:SetAttribute("SubEstado", "EspreitaQuina")
	Funcoes.registrar("ESPREITA_INICIO_" .. salaSom.Name)
	return true
end

Funcoes.finalizarEspreita = function(irChecarSala, salaRef, portaRef)
	Estado.espreita = nil
	Estado.espreitaCooldownAte = os.clock() + ESPREITA.COOLDOWN
	if not Estado.varreduraSilenciosa and not Estado.blefe then
		Estado.silencioso = false
		monstro:SetAttribute("Silencioso", false)
	end
	Estado.passosPesados = false
	monstro:SetAttribute("PassosPesados", false)
	if monstro:GetAttribute("SubEstado") == "EspreitaQuina" then
		monstro:SetAttribute("SubEstado", "")
	end
	if irChecarSala and portaRef and Estado.vig then
		local destino = Estado.vig.interior(portaRef)
		Estado.consciencia = math.max(Estado.consciencia, Funcoes.estaFrustrado() and FRUSTRA.CONSCIENCIA_PISO or 85)
		Estado.arb:soltar()
		Funcoes.iniciarBusca(destino, "espreita_porta", 0, Funcoes.plano(destino - root.Position))
		if Estado.busca then Estado.busca.no = { pos = destino, sala = salaRef } end
	end
end

Funcoes.espreitar = function(multCalmo)
	local es = Estado.espreita
	if not es then return end
	local agora = os.clock()
	Estado.estado = "EspreitaQuina"
	Estado.silencioso = true
	Estado.passosPesados = false
	monstro:SetAttribute("Silencioso", true)
	monstro:SetAttribute("PassosPesados", false)
	monstro:SetAttribute("SubEstado", "EspreitaQuina")

	for _, porta in Estado.vig.portasDaArea(es.sala) do
		local h = Estado.horaMudancaPorta[porta]
		if h and h > es.inicio then
			Funcoes.registrar("ESPREITA_PORTA_ABRIU")
			Funcoes.finalizarEspreita(true, es.sala, porta)
			return
		end
	end

	local e = Estado.arb.alvo
	if e and e.tier > 0 and e.tipo ~= "vulto" and e.tipo ~= "ambiente" and (e.atualizadoEm or e.criadoEm) > es.inicio then
		local dSom = Funcoes.plano(e.posicao - root.Position).Magnitude
		local foraDaSala = Estado.vig.areaDe(e.posicao) ~= es.sala
		if (foraDaSala and dSom <= ESPREITA.DIST_CANCEL_PERTO) or dSom <= 5.5 or (e.tipo == "correr" and dSom <= ESPREITA.DIST_CANCEL_PERTO) then
			Funcoes.registrar("ESPREITA_SOM_PERTO")
			Estado.consciencia = math.max(Estado.consciencia, 90)
			Funcoes.finalizarEspreita(false)
			return
		end
	end

	if es.fase == "indo" then
		if agora - es.inicio > 9.0 then
			Funcoes.registrar("ESPREITA_TIMEOUT_INDO")
			Estado.arb:soltar()
			Funcoes.finalizarEspreita(false)
			return
		end
		hum.WalkSpeed = Funcoes.velPatrulha() * 0.72 * math.min(multCalmo, 1.1)
		local res = Funcoes.navegar(es.no, 0.5)
		if Estado.espreita ~= es then return end
		if res == "chegou" or Funcoes.plano(es.pontoEspera - root.Position).Magnitude <= 2.0 then
			es.fase = "esperando"
			es.esperaInicio = agora
			es.ate = agora + Estado.rng:NextNumber(ESPREITA.DURACAO_MIN, ESPREITA.DURACAO_MAX)
			hum.WalkSpeed = 0
			hum:MoveTo(root.Position)
			Funcoes.registrar("ESPREITA_AGUARDANDO")
		elseif res == "falhou" then
			Funcoes.registrar("ESPREITA_FALHOU")
			Funcoes.finalizarEspreita(false)
		end
	else
		hum.WalkSpeed = 0
		hum:MoveTo(root.Position)
		local dir = Funcoes.plano(es.olharAlvo - root.Position)
		if dir.Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
		end
		if agora >= es.ate then
			Funcoes.registrar("ESPREITA_FIM")
			Estado.arb:soltar()
			local checar = Funcoes.estaFrustrado()
			local salaR, portaR = es.sala, es.porta
			Funcoes.finalizarEspreita(checar, salaR, portaR)
			if not checar then Estado.pausaAte = os.clock() + 0.6 end
		end
	end
end

Funcoes.patrulhar = function(multCalmo, dt)
	Estado.estado = "Patrulha"
	local frustrado = Funcoes.estaFrustrado()
	local agora = os.clock()
	Estado.consciencia = math.max(frustrado and FRUSTRA.CONSCIENCIA_PISO or 0, Estado.consciencia - Config.FSM.QUEDA * dt)
	if not frustrado and Estado.comp.gesto(Estado.estado, agora < Estado.frenesiAte) then return end
	if not frustrado and agora < Estado.pausaAte and Estado.comp.modo() ~= "Frustrado" then
		Funcoes.olharEmVolta(9)
		return
	end
	local tetoFrenesi = agora < Estado.frenesiAte and Config.F.MULT or 1
	local velBase = frustrado and (Funcoes.velPerseguicao() * Funcoes.velFrustrada() * tetoFrenesi) or (Funcoes.velPatrulha() * multCalmo)
	hum.WalkSpeed = math.min(velBase, Funcoes.velPerseguicao() * tetoFrenesi)
	if not Estado.destinoPatrulha then
		if frustrado and Estado.rng:NextNumber() < Funcoes.chanceSalaFrustrada() then
			Estado.destinoPatrulha = Funcoes.proximaSalaDirecional(root.Position, Estado.ultimaDirFuga, Config.SALAS.ALCANCE_BUSCA * 1.8)
				or (Funcoes.sortearSala(root.Position, Config.SALAS.ALCANCE_BUSCA * 1.8))
		end
		Estado.destinoPatrulha = Estado.destinoPatrulha or Estado.comp.destino() or Funcoes.pontoAleatorio()
		Estado.rota = nil
	end
	local dest = Estado.destinoPatrulha
	if Funcoes.chegou(dest) then
		Estado.destinoPatrulha, Estado.rota = nil, nil
		Estado.pausaAte = os.clock() + (frustrado and 0.4 or Estado.rng:NextNumber(1, 2.5))
	elseif not Funcoes.andarPara(dest, frustrado and 1.2 or 4) then
		if Estado.destinoPatrulha == dest then Estado.destinoPatrulha = nil end
	end
end

Funcoes.esquentar = function(dt)
	local fator = 0.5 ^ (dt / Config.BU.HEAT_MEIA_VIDA)
	for _, a in areas do Estado.calor[a] = (Estado.calor[a] or 0) * fator end
	for _, p in Players:GetPlayers() do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if not r then continue end
		for _, a in areas do
			if math.abs(r.Position.X - a.Position.X) <= a.Size.X / 2 and math.abs(r.Position.Z - a.Position.Z) <= a.Size.Z / 2 then
				Estado.calor[a] += dt
			end
		end
	end
end

Funcoes.onPlayer = function(player)
	local function onCharacter(char) char:SetAttribute("NascidoEm", Funcoes.servidor()) end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then onCharacter(player.Character) end
end
Players.PlayerAdded:Connect(Funcoes.onPlayer)
for _, p in Players:GetPlayers() do Funcoes.onPlayer(p) end

---------------------------------------------------------------- LAÇO PRINCIPAL
local horaDebug = 0
task.spawn(function()
	while monstro.Parent do
		task.wait(0.1)
		local ok, err = pcall(Funcoes.ouvir)
		if not ok then
			warn("[IA] Erro em ouvir:", err)
		end
	end
end)

while monstro.Parent do
	local dt = task.wait(0.1)
	local agora = os.clock()
	Funcoes.atualizarPersegExtra()
	Estado.progMonstro:passo(dt)
	if Estado.progMonstro:estaEvoluindo() then
		Estado.arb:limpar()
		Estado.presa, Estado.rastreio, Estado.busca, Estado.blefe, Estado.deducao, Estado.destinoPatrulha, Estado.rota = nil, nil, nil, nil, nil, nil, nil
		Estado.suspeito = nil
		Estado.consciencia = 0
		if Estado.vig then Estado.vig.cancelar() end
		Estado.comp.cancelarGesto()
		Estado.comp.acalmar()
		Estado.travessiaPorta = nil
		Funcoes.pararSilencio()
		Estado.boostCorredor:resetar()
		Estado.carregaAte, Estado.frenesiAte, Estado.proximoFrenesi = 0, 0, nil
		if Estado.brilho then Estado.brilho:Destroy(); Estado.brilho = nil end
		hum.WalkSpeed = 0
		hum:MoveTo(root.Position)
		Estado.estado = "Evoluindo"
		monstro:SetAttribute("Estado", "Evoluindo")
		monstro:SetAttribute("EstadoIA", "Evoluindo")
		monstro:SetAttribute("Frenesi", false)
		monstro:SetAttribute("Cacando", "")
		Estado.refPos, Estado.refHora, Estado.travado, Estado.recalcTravado = root.Position, agora, false, false
		continue
	end

	if not Estado.proximoFrenesi then
		for _, p in Players:GetPlayers() do
			if p.Character then Estado.proximoFrenesi = agora + Config.F.APOS end
		end
		if not Estado.proximoFrenesi then continue end
	end
	if Config.D.HEATMAP then Funcoes.esquentar(dt) end
	if Estado.rastreio and not Funcoes.vivo(Estado.rastreio.char) then Estado.rastreio = nil end

	Funcoes.atualizarPressaoRespiracao(dt)

	Estado.arb.estado = Estado.estado
	local visto, fracao, distancia, colado, ganho, fraco, viuBaixo = Funcoes.detectar()
	Estado.suspeito = nil
	if visto then
		local char = visto.Character
		local conhecido = colado or (Estado.presa ~= nil and Estado.presa.char == char) or (Estado.rastreio ~= nil and Estado.rastreio.char == char)
		if not conhecido then
			local taxa = Config.V.SUBIDA_MIN + (Config.V.SUBIDA_MAX - Config.V.SUBIDA_MIN) * fracao
			taxa *= 1 + Config.V.PERTO_MULT * math.max(0, 1 - distancia / Funcoes.visaoEfetiva())
			taxa *= Estado.progMonstro:multSubidaVisao()
			if viuBaixo then taxa *= 1.6 end
			Estado.consciencia = math.min(100, Estado.consciencia + taxa * ganho * dt)
			if Estado.consciencia < Config.FSM.PERSEGUIR then
				if not fraco or Estado.consciencia >= Config.FSM.INVESTIGAR then
					Estado.suspeito = visto
					Funcoes.publicarVulto(visto, fracao, distancia)
				end
				visto = nil
			end
		end
	end
	if visto then
		Estado.progMonstro:registrarDeteccao(visto.UserId)
		-- adaptação: ao descobrir um jogador escondido ou reencontrá-lo após dedução/varredura/falsa retirada
		if Estado.deducao or Estado.varreduraSilenciosa or Estado.busca or (Estado.blefe and (Estado.blefe.fase == "voltar_silencio" or Estado.blefe.fase == "espreita")) then
			local cat = Funcoes.classificarEsconderijoPerto(visto.Character.HumanoidRootPart.Position)
			Funcoes.registrarHabito(cat, visto.UserId, 12)
			if Estado.blefe and (Estado.blefe.fase == "voltar_silencio" or Estado.blefe.fase == "espreita") then
				Funcoes.registrarHabito("falsaRetiradaPego", visto.UserId, 10)
			end
		end
		Estado.cacaInicio = Estado.cacaInicio or agora
		Estado.vistaHora, Estado.vistaPos = agora, visto.Character.HumanoidRootPart.Position
		Estado.comp.acalmar()
	end
	if not visto and Estado.presa then Funcoes.iniciarRastreio() end

	if visto and agora >= Estado.proximoFrenesi and Estado.carregaAte == 0 then Funcoes.iniciarFrenesi() end
	local carregando = Funcoes.atualizarFrenesi(agora)
	local mult = agora < Estado.frenesiAte and Config.F.MULT or 1
	local multCalmo = mult * Estado.comp.velocidade()

	if carregando or visto or Estado.vig.ativa() or Estado.rastreio or Estado.deducao or Estado.suspeito or Estado.espreita or (Estado.arb.alvo and Estado.arb.alvo.tier > 0) or Estado.blefe then
		Estado.comp.cancelarGesto()
	end

	if not visto then
		Estado.boostCorredor:atualizar(dt, root, hum.MoveDirection, false, Funcoes.velPerseguicao() * mult)
	end

	if Estado.espreita and (carregando or visto or Estado.suspeito or Estado.vig.ativa()) then
		Funcoes.finalizarEspreita(false)
	end

	if carregando then
		hum.WalkSpeed = 0
		hum:MoveTo(root.Position)
		if visto then
			local r = visto.Character.HumanoidRootPart
			Estado.presa = { char = visto.Character, id = tostring(visto.UserId), ponto = r.Position, vel = Funcoes.plano(r.AssemblyLinearVelocity), no = {}, semRotaAte = 0, proxNav = 0 }
		end
	elseif visto then
		if not Estado.vig.flanqueando() then Estado.vig.cancelar() end
		Funcoes.perseguir(visto, mult, dt)
	elseif Estado.vig.ativa() then
		Estado.vig.passo(dt, multCalmo * Estado.progMonstro:multVelocidade(), agora < Estado.frenesiAte)
		if Estado.vig.ativa() then Estado.estado = Estado.vig.estado end
	elseif Estado.rastreio then
		local alvoR = (not Estado.rastreio.lkpFeito and Estado.rastreio.lkp.pos)
			or (Estado.rastreio.trilha[1] and Estado.rastreio.trilha[1].pos)
			or (Estado.rastreio.planoFuga[1] and Estado.rastreio.planoFuga[1].pos)
			or Estado.rastreio.lkp.pos
		if not Estado.vig.interceptar(alvoR, true) then Funcoes.rastrear(mult) end
	elseif Estado.espreita then
		Funcoes.espreitar(multCalmo)
	elseif Estado.deducao then
		Funcoes.deduzir(multCalmo, dt)
	elseif Estado.suspeito then
		Funcoes.observar()
	elseif Estado.arb.alvo and Estado.arb.alvo.tier > 0 then
		if Funcoes.tentarIniciarEspreita(Estado.arb.alvo) then
			Funcoes.espreitar(multCalmo)
		elseif not Estado.vig.interceptar(Estado.arb.alvo.posicao, Funcoes.estaFrustrado()) then
			Funcoes.investigar(Estado.arb.alvo, multCalmo, dt)
		end
	elseif Estado.busca then
		if not Estado.vig.interceptar(Estado.busca.no and Estado.busca.no.pos or Estado.busca.centro, Funcoes.estaFrustrado()) then Funcoes.buscar(multCalmo, dt) end
	elseif Estado.blefe then
		Funcoes.blefar(multCalmo)
	else
		if not (Estado.destinoPatrulha and Estado.vig.interceptar(Estado.destinoPatrulha, Funcoes.estaFrustrado())) then Funcoes.patrulhar(multCalmo, dt) end
	end

	local mudou, pontoSala = Estado.vig.lembrar()
	if mudou and not visto and not Estado.presa and not Estado.rastreio and not Estado.vig.ativa() then
		Estado.consciencia = math.max(Estado.consciencia, cfg.MEMORIA.CONSCIENCIA)
		Estado.arb:soltar()
		Estado.deducao = nil
		Estado.blefe = nil
		Funcoes.pararSilencio()
		Funcoes.iniciarBusca(pontoSala, mudou.Name, 0, Funcoes.plano(pontoSala - root.Position))
		Estado.busca.no = { pos = pontoSala, sala = Estado.vig.areaDe(pontoSala) }
		Funcoes.registrar("PORTA_MUDOU")
	end

	if Estado.cacaInicio and not visto and not Estado.presa and not Estado.rastreio and not Estado.vig.ativa() and not Estado.deducao then
		Estado.comp.perdeu(Estado.vistaHora - Estado.cacaInicio)
		Estado.cacaInicio = nil
	end

	local caca = Estado.presa and Estado.presa.id or Estado.rastreio and Estado.rastreio.id
		or (Estado.estado == "Perseguicao" and Estado.arb.alvo and Estado.arb.alvo.fonteId) or ""
	monstro:SetAttribute("Cacando", caca)
	monstro:SetAttribute("Frustrado", Funcoes.estaFrustrado())
	monstro:SetAttribute("NivelFrustracao", Funcoes.nivelFrustracao())

	Funcoes.abrirPortas()
	Estado.comp.passo(Estado.estado, agora < Estado.frenesiAte)
	monstro:SetAttribute("Frenesi", agora < Estado.frenesiAte)

	monstro:SetAttribute("Estado", carregando and "carregando" or agora < Estado.frenesiAte and "frenesi" or Estado.estado)
	monstro:SetAttribute("EstadoIA", Estado.estado)
	monstro:SetAttribute("Consciencia", math.floor(Estado.consciencia))
	if cfg.DEBUG_IA and agora - horaDebug > 1 then
		horaDebug = agora
		local e = Estado.arb.alvo
		local alvoTxt = e and ("%s t%d score=%.2f"):format(e.tipo, e.tier, Estado.arb:score(e, agora)) or "-"
		monstro:SetAttribute("Alvo", alvoTxt)
		monstro:SetAttribute("Backlog", #Estado.arb.fila)
		print(("[IA] estado=%s consc=%d fugas=%d frust=%s hab=%s sil=%s alvo=%s"):format(
			Estado.estado, Estado.consciencia, Estado.fugas, tostring(Funcoes.estaFrustrado()), monstro:GetAttribute("HabitoDominante") or "-", tostring(Estado.silencioso), alvoTxt))
	end

	-- destravamento rápido na parede ao lado da porta (0.55s)
	if hum.WalkSpeed == 0 or Funcoes.portaMovendoPerto() or carregando or Estado.estado == "EspreitaQuina"
		or (Estado.blefe and (Estado.blefe.fase == "voltar_silencio" or Estado.blefe.fase == "espreita"))
		or (root.Position - Estado.travaPortaRef.pos).Magnitude >= PORTA_NAV.TRAVA_DIST then
		Estado.travaPortaRef.pos, Estado.travaPortaRef.hora = root.Position, os.clock()
	elseif os.clock() - Estado.travaPortaRef.hora >= PORTA_NAV.TRAVA_TEMPO then
		Estado.travaPortaRef.hora = os.clock()
		if not Estado.travessiaPorta and Estado.vig then
			local alvoRef = (Estado.presa and Estado.presa.ponto) or Estado.destinoRota or hum.WalkToPoint
			local melhorP, melhorD = nil, math.huge
			for _, porta in portas:GetChildren() do
				if not Estado.vig.pronta(porta) or Funcoes.portaEstaBloqueada(porta) then continue end
				if os.clock() - (Estado.ultimaUnstickPorta[porta] or -999) < PORTA_NAV.COOLDOWN_UNSTICK then continue end
				local c = Funcoes.centroPorta(porta)
				if math.abs(c.Y - root.Position.Y) > 6 then continue end
				local d = Funcoes.plano(c - root.Position).Magnitude
				if d <= PORTA_NAV.DIST_PROX_PORTA and d < melhorD then
					local n = Funcoes.normalPorta(porta)
					local dotM = Funcoes.plano(root.Position - c):Dot(n)
					local dotA = alvoRef and Funcoes.plano(alvoRef - c):Dot(n) or 0
					if (dotM * dotA < 0) or math.abs(dotA) <= 1.5 then
						melhorP, melhorD = porta, d
					end
				end
			end
			if melhorP then
				Estado.ultimaUnstickPorta[melhorP] = os.clock()
				if not melhorP:GetAttribute("Aberta") and not melhorP:GetAttribute("Movendo") then
					abrirEvento:Fire(melhorP, true)
				end
				Funcoes.montarTravessia(melhorP, true)
				Funcoes.registrar("DESTRAVOU_PORTA_" .. melhorP.Name)
			end
		end
	end

	-- anti-travamento
	if hum.WalkSpeed == 0 or Funcoes.portaMovendoPerto() or (root.Position - Estado.refPos).Magnitude > 2 then
		Estado.refPos, Estado.refHora, Estado.travado, Estado.recalcTravado = root.Position, os.clock(), false, false
	elseif os.clock() - Estado.refHora > cfg.TRAVA.TELEPORTE then
		monstro:PivotTo(CFrame.new(Funcoes.pontoLongeDosJogadores()))
		Funcoes.reiniciar(false)
		Estado.refHora, Estado.recalcTravado = os.clock(), false
	elseif os.clock() - Estado.refHora > cfg.TRAVA.TEMPO and not Estado.travado then
		Estado.travado, Estado.rota, Estado.destinoPatrulha = true, nil, nil
		if visto and Estado.presa then
			Estado.presa.semRota = Estado.presa.ponto
			Estado.presa.semRotaAte = os.clock() + 1.5
		end
		if Estado.estado == "IndoPorta" or Estado.estado == "RotaAlternativa" then Estado.vig.cancelar(true) end
		if Estado.estado == "EspreitaQuina" and Estado.espreita then
			Funcoes.finalizarEspreita(false)
		elseif Estado.estado == "Deducao" and Estado.deducao then
			Estado.deducao.idx += 1
			Estado.deducao.atual = nil
		elseif Estado.estado == "FalsaRetirada" and Estado.blefe then
			Estado.blefe = nil
			Funcoes.pararSilencio()
		elseif (Estado.estado == "Investigacao" or Estado.estado == "RastreioLKP") and not visto then
			Estado.arb:soltar()
			Funcoes.iniciarBusca(root.Position, "trava", 0, Estado.ultimaDirFuga)
		end
		Funcoes.registrar("TRAVADO")
	elseif os.clock() - Estado.refHora > 1.2 and not Estado.recalcTravado then
		Estado.recalcTravado, Estado.rota = true, nil
		local dir = Funcoes.plano(hum.WalkToPoint - root.Position)
		if dir.Magnitude > 0.1 then
			local direita = Vector3.new(-dir.Unit.Z, 0, dir.Unit.X)
			local hitEsq = workspace:Raycast(root.Position, -direita * 2.5, paredeFisica)
			local hitDir = workspace:Raycast(root.Position, direita * 2.5, paredeFisica)
			local lado = (hitEsq and not hitDir) and 1 or (hitDir and not hitEsq) and -1 or (Estado.rng:NextNumber() < 0.5 and 1 or -1)
			hum:MoveTo(root.Position + direita * lado * 2.5)
		end
	end
end