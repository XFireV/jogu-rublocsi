--!nonstrict
-- Lab_ProgressaoMonstro: XP, níveis, pity de skill, sorte/raridades, atributos dinâmicos e parada de 30s
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local cfg = require(ReplicatedStorage:WaitForChild("Lab_ConfigIA"))
local Catalogo = require(ReplicatedStorage:WaitForChild("Lab_SkillsCatalogo"))

local P = cfg.PROGRESSAO
local PM = P.MONSTRO
local B = PM.BUFFS

local function garantirRemotes()
	local pasta = ReplicatedStorage:FindFirstChild("ProgressaoRemotes")
	if not pasta then
		pasta = Instance.new("Folder")
		pasta.Name = "ProgressaoRemotes"
		pasta.Parent = ReplicatedStorage
	end
	local function getEv(nome)
		local ev = pasta:FindFirstChild(nome)
		if not ev then
			ev = Instance.new("RemoteEvent")
			ev.Name = nome
			ev.Parent = pasta
		end
		return ev
	end
	return {
		monstroLevelUp = getEv("MonstroLevelUp"),
		playerLevelUp = getEv("PlayerLevelUp"),
		escolherSkillPlayer = getEv("EscolherSkillPlayer"),
	}
end

local function calcularRaridades(sorte)
	local r = PM.RARIDADE
	local bc = math.max(0, r.COMUM - r.SORTE_COMUM_DELTA * sorte)
	local br = math.max(0, r.RARO + r.SORTE_RARO_DELTA * sorte)
	local bm = math.max(0, r.MUTACAO + r.SORTE_MUTACAO_DELTA * sorte)
	local soma = bc + br + bm
	if soma <= 0 then
		return 0, 0, 100
	end
	return (bc / soma) * 100, (br / soma) * 100, (bm / soma) * 100
end

local ProgressaoMonstro = {}
ProgressaoMonstro.__index = ProgressaoMonstro

function ProgressaoMonstro.novo(monstro)
	local self = setmetatable({
		monstro = monstro,
		remotes = garantirRemotes(),
		rng = Random.new(),

		nivel = 0,
		xp = 0,
		pontosBanco = 0,
		atributos = {
			visao = 0,
			audicao = 0,
			velocidade = 0,
			sorte = 0,
		},
		falhasDesdeAcerto = {}, -- lista de chances base dos níveis em que falhou
		skills = {},
		skillsLista = {},

		metricas = {
			fugas = 0,
			deteccoes = 0,
			sons = 0,
		},
		cooldownDetec = {},
		cooldownFuga = {},
		cooldownSom = {},

		evoluindoAte = 0,
		evoluindo = false,
	}, ProgressaoMonstro)

	self:sincronizarAtributos()

	-- BindableEvent server-only para testar level up / roleta / parada de 30s pela Command Bar
	local dbg = ServerScriptService:FindFirstChild("DebugMonstroXP")
	if not dbg then
		dbg = Instance.new("BindableEvent")
		dbg.Name = "DebugMonstroXP"
		dbg.Parent = ServerScriptService
	end
	dbg.Event:Connect(function(acao)
		if typeof(acao) == "number" then
			self:ganharXP(acao, "debug")
		elseif acao == "kill" then
			self:registrarKill()
		elseif acao == "fuga" then
			self:registrarFuga("debug")
		elseif acao == "porta" then
			self:registrarQuebraPorta(nil)
		elseif acao == "nivel" then
			self:ganharXP(self:xpNecessario(), "debug_nivel")
		end
	end)

	return self
end

function ProgressaoMonstro:xpNecessario()
	return PM.XP_BASE + self.nivel * PM.XP_POR_NIVEL
end

function ProgressaoMonstro:multVelocidade()
	return 1 + self.atributos.velocidade * B.VEL_PCT
end

function ProgressaoMonstro:multVisao()
	return 1 + self.atributos.visao * B.VISAO_DIST_PCT
end

function ProgressaoMonstro:bonusAnguloVisao()
	return self.atributos.visao * B.VISAO_ANGULO
end

function ProgressaoMonstro:bonusFaro()
	return self.atributos.visao * B.VISAO_FARO
end

function ProgressaoMonstro:multSubidaVisao()
	return 1 + self.atributos.visao * B.VISAO_SUBIDA_PCT
end

function ProgressaoMonstro:multAudicao()
	return 1 + self.atributos.audicao * B.AUDICAO_PCT
end

function ProgressaoMonstro:multLimiarAudicao()
	return math.max(0.35, 1 - self.atributos.audicao * B.AUDICAO_LIMIAR_PCT)
end

function ProgressaoMonstro:bonusPressaoAudicao()
	return self.atributos.audicao * B.AUDICAO_PRESSAO
end

function ProgressaoMonstro:calcularChanceSkill(nivelAlvo)
	local base = PM.CHANCE_SKILL[nivelAlvo]
	if base == nil then
		base = PM.CHANCE_SKILL_POS_10 or 100
	end
	local somaFalhas = 0
	for _, b in self.falhasDesdeAcerto do
		somaFalhas += b
	end
	local bonusPity = somaFalhas / (PM.PITY_DIVISOR or 5)
	local bonusSorte = self.atributos.sorte * (PM.SORTE_BONUS_SKILL or 10)
	local total = math.clamp(base + bonusPity + bonusSorte, 0, 100)
	return total, base, bonusPity, bonusSorte
end

function ProgressaoMonstro:sincronizarAtributos()
	local m = self.monstro
	if not m then
		return
	end
	local chance, _, bonusPity, _ = self:calcularChanceSkill(self.nivel + 1)
	local pComum, pRaro, pMut = calcularRaridades(self.atributos.sorte)

	m:SetAttribute("Nivel", self.nivel)
	m:SetAttribute("XP", math.floor(self.xp))
	m:SetAttribute("XPNecessario", self:xpNecessario())
	m:SetAttribute("PontosBanco", self.pontosBanco)
	m:SetAttribute("AtribVisao", self.atributos.visao)
	m:SetAttribute("AtribAudicao", self.atributos.audicao)
	m:SetAttribute("AtribVelocidade", self.atributos.velocidade)
	m:SetAttribute("AtribSorte", self.atributos.sorte)
	m:SetAttribute("VelocidadeMult", math.floor(self:multVelocidade() * 100) / 100)
	m:SetAttribute("VisaoEfetiva", math.floor(cfg.MONSTRO.VISAO * self:multVisao()))
	m:SetAttribute("AudicaoMult", math.floor(self:multAudicao() * 100) / 100)
	m:SetAttribute("ChanceSkillProx", math.floor(chance * 10) / 10)
	m:SetAttribute("BonusPity", math.floor(bonusPity * 10) / 10)
	m:SetAttribute("RaridadeComumPct", math.floor(pComum * 10) / 10)
	m:SetAttribute("RaridadeRaroPct", math.floor(pRaro * 10) / 10)
	m:SetAttribute("RaridadeMutacaoPct", math.floor(pMut * 10) / 10)
	m:SetAttribute("SkillsMonstro", table.concat(self.skillsLista, ","))
	m:SetAttribute("Evoluindo", self.evoluindo)
end

function ProgressaoMonstro:estaEvoluindo()
	return self.evoluindo and os.clock() < self.evoluindoAte
end

local function podeSubir(self, attr)
	return (self.atributos[attr] or 0) < (PM.MAX_ATRIBUTOS[attr] or 5)
end

local function fallbackAtributo(self, ordem)
	for _, attr in ordem do
		if podeSubir(self, attr) then
			return attr
		end
	end
	return nil
end

local function escolherAtributo(self, m)
	-- Regra 1: deixou escapar muitas vezes -> Velocidade
	if m.fugas >= PM.GATILHO_FUGAS_VEL and podeSubir(self, "velocidade") then
		m.fugas = math.max(0, m.fugas - PM.GATILHO_FUGAS_VEL)
		return "velocidade"
	end
	-- Regra 2: não viu nem ouviu ninguém direito -> Visão ou Audição
	if m.deteccoes <= PM.GATILHO_DETEC_BAIXO and m.sons <= PM.GATILHO_SONS_BAIXO then
		local cV = podeSubir(self, "visao")
		local cA = podeSubir(self, "audicao")
		if cV and cA then
			if m.sons < m.deteccoes then
				return "audicao"
			elseif m.deteccoes < m.sons then
				return "visao"
			end
			if self.atributos.visao < self.atributos.audicao then
				return "visao"
			elseif self.atributos.audicao < self.atributos.visao then
				return "audicao"
			end
			return self.rng:NextNumber() < 0.5 and "visao" or "audicao"
		elseif cV then
			return "visao"
		elseif cA then
			return "audicao"
		end
	end
	-- Regra 3: nenhum dos casos acima -> Sorte
	return fallbackAtributo(self, { "sorte", "velocidade", "visao", "audicao" })
end

function ProgressaoMonstro:executarLevelUp()
	local custo = self:xpNecessario()
	self.xp = math.max(0, self.xp - custo)
	self.nivel += 1

	-- Gasta 1 ponto do nível + todos os pontos acumulados no banco (kills)
	local pontosParaGastar = 1 + self.pontosBanco
	local pontosDeKill = self.pontosBanco
	self.pontosBanco = 0

	local snap = {
		fugas = self.metricas.fugas,
		deteccoes = self.metricas.deteccoes,
		sons = self.metricas.sons,
	}
	local ganhosPorAttr = {}
	for _ = 1, pontosParaGastar do
		local attr = escolherAtributo(self, snap)
		if not attr then
			break
		end
		self.atributos[attr] += 1
		ganhosPorAttr[attr] = (ganhosPorAttr[attr] or 0) + 1
	end

	-- Reseta janela de métricas para avaliar a próxima fase da partida
	self.metricas.fugas = 0
	self.metricas.deteccoes = 0
	self.metricas.sons = 0

	local upgrades = {}
	for _, attr in { "velocidade", "visao", "audicao", "sorte" } do
		local delta = ganhosPorAttr[attr]
		if delta and delta > 0 then
			table.insert(upgrades, {
				atributo = attr,
				delta = delta,
				valor = self.atributos[attr],
			})
		end
	end

	-- Calcula chance final com base atual + pity acumulado + sorte (já atualizada)
	local chance, base, bonusPity, bonusSorte = self:calcularChanceSkill(self.nivel)
	local pComum, pRaro, pMut = calcularRaridades(self.atributos.sorte)

	local roll = self.rng:NextNumber(0, 100)
	local ganhouSkill = roll < chance
	local skillInfo = nil

	if ganhouSkill then
		-- Zera o pity ao ganhar uma skill
		self.falhasDesdeAcerto = {}

		local rRoll = self.rng:NextNumber(0, 100)
		local raridade
		if rRoll < pMut then
			raridade = "mutacao"
		elseif rRoll < pMut + pRaro then
			raridade = "raro"
		else
			raridade = "comum"
		end

		local s = Catalogo.sortearMonstro(raridade, self.skills, self.rng)
		self.skills[s.id] = true
		table.insert(self.skillsLista, s.id)
		if s.aoEquipar then
			pcall(s.aoEquipar, { monstro = self.monstro, progressao = self })
		end
		skillInfo = {
			id = s.id,
			nome = s.nome,
			descricao = s.descricao,
			raridade = s.raridade,
		}
	else
		local baseFalha = PM.CHANCE_SKILL[self.nivel] or PM.CHANCE_SKILL_POS_10 or 100
		table.insert(self.falhasDesdeAcerto, baseFalha)
	end

	-- Para o monstro por 30s
	local duracao = P.TEMPO_PAUSA_EVOLUCAO or 30
	self.evoluindo = true
	self.evoluindoAte = os.clock() + duracao
	self.monstro:SetAttribute("Evoluindo", true)
	self.monstro:SetAttribute("EvoluindoAte", workspace:GetServerTimeNow() + duracao)

	self:sincronizarAtributos()

	self.remotes.monstroLevelUp:FireAllClients({
		nivel = self.nivel,
		pontosKillGastos = pontosDeKill,
		upgrades = upgrades,
		ganhouSkill = ganhouSkill,
		skill = skillInfo,
		chance = math.floor(chance * 10) / 10,
		base = base,
		bonusPity = math.floor(bonusPity * 10) / 10,
		bonusSorte = math.floor(bonusSorte * 10) / 10,
		raridades = {
			comum = math.floor(pComum * 10) / 10,
			raro = math.floor(pRaro * 10) / 10,
			mutacao = math.floor(pMut * 10) / 10,
		},
		pausaDuracao = duracao,
	})

	if cfg.DEBUG_IA then
		print(("[PROG_MONSTRO] Nível %d | chance=%.1f%% (base=%.1f pity=%.1f sorte=%.1f) | skill=%s"):format(
			self.nivel,
			chance,
			base,
			bonusPity,
			bonusSorte,
			skillInfo and (skillInfo.nome .. " [" .. skillInfo.raridade .. "]") or "NENHUMA"
		))
	end
end

function ProgressaoMonstro:ganharXP(qtd, _motivo)
	if qtd <= 0 then
		return
	end
	self.xp += qtd
	if not self.evoluindo and self.xp >= self:xpNecessario() then
		self:executarLevelUp()
	else
		self:sincronizarAtributos()
	end
end

function ProgressaoMonstro:passo(dt)
	if self.evoluindo then
		if os.clock() >= self.evoluindoAte then
			self.evoluindo = false
			self.monstro:SetAttribute("Evoluindo", false)
			self.monstro:SetAttribute("EvoluindoAte", 0)
			if self.xp >= self:xpNecessario() then
				self:executarLevelUp()
			end
		end
		return
	end
	local ganho = (PM.XP_POR_MIN / 60) * dt
	self.xp += ganho
	if self.xp >= self:xpNecessario() then
		self:executarLevelUp()
	else
		self.monstro:SetAttribute("XP", math.floor(self.xp))
	end
end

function ProgressaoMonstro:registrarQuebraPorta(_porta)
	self:ganharXP(PM.XP_QUEBRAR_PORTA, "porta")
end

function ProgressaoMonstro:registrarKill()
	self.pontosBanco += 1
	self:ganharXP(PM.XP_MATAR, "kill")
end

function ProgressaoMonstro:registrarFuga(playerId)
	local agora = os.clock()
	local chave = tostring(playerId or "geral")
	if agora - (self.cooldownFuga[chave] or -999) < PM.COOLDOWN_FUGA then
		return
	end
	self.cooldownFuga[chave] = agora
	self.metricas.fugas += 1
	self:ganharXP(PM.XP_PERDER_PLAYER, "fuga")
end

function ProgressaoMonstro:registrarDeteccao(playerId)
	local agora = os.clock()
	local chave = tostring(playerId or "geral")
	if agora - (self.cooldownDetec[chave] or -999) < PM.COOLDOWN_DETECTAR then
		return
	end
	self.cooldownDetec[chave] = agora
	self.metricas.deteccoes += 1
	self:ganharXP(PM.XP_DETECTAR, "detectar")
end

function ProgressaoMonstro:registrarSom(fonteId)
	if not fonteId or fonteId == "mundo" then
		return
	end
	local agora = os.clock()
	local chave = tostring(fonteId)
	if agora - (self.cooldownSom[chave] or -999) < PM.COOLDOWN_SOM_METRICA then
		return
	end
	self.cooldownSom[chave] = agora
	self.metricas.sons += 1
end

return ProgressaoMonstro