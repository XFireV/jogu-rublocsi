-- StimulusArbiter: decide qual alerta o monstro segue
-- alerta = { id, fonteId, tipo, tier, posicao, raioBase, intensidadeEfetiva, confianca, raioErro, criadoEm, atualizadoEm, ttl }
local cfg = require(game:GetService("ReplicatedStorage"):WaitForChild("Lab_ConfigIA"))
local A = cfg.ARBITRO

local Arbitro = {}
Arbitro.__index = Arbitro

function Arbitro.novo()
	return setmetatable({ alvo = nil, fila = {}, habito = {}, ruidos = {}, estado = "Patrulha", proximoId = 0 }, Arbitro)
end

function Arbitro:score(e, agora)
	local decai = math.max(A.PISO_DECAIMENTO, 1 - (agora - e.atualizadoEm) / math.max(0.01, e.ttl))
	local habito = e.tier == 3 and 1 / (1 + A.HABITUACAO * (self.habito[e.fonteId] or 0)) or 1
	return (A.PESO[e.tier] or 0) * e.intensidadeEfetiva * decai * e.confianca * (A.MULT_ESTADO[self.estado] or 1) * habito
end

local function mesmaFonte(a, b)
	return a.fonteId == b.fonteId and (a.posicao - b.posicao).Magnitude <= A.JUNTAR_RAIO
end

local CAMPOS = { "posicao", "tier", "raioBase", "intensidadeEfetiva", "confianca", "raioErro", "atualizadoEm", "ttl", "dist", "nivel" }
local function juntar(velho, novo, agora)
	local decai = math.max(A.PISO_DECAIMENTO, 1 - (agora - velho.atualizadoEm) / math.max(0.01, velho.ttl))
	local forcaVelho = (A.PESO[velho.tier] or 0) * velho.intensidadeEfetiva * velho.confianca * decai
	local forcaNovo = (A.PESO[novo.tier] or 0) * novo.intensidadeEfetiva * novo.confianca
	if forcaNovo >= forcaVelho then
		for _, k in CAMPOS do velho[k] = novo[k] end
	elseif novo.confianca >= velho.confianca then
		velho.posicao, velho.dist, velho.raioBase = novo.posicao, novo.dist, novo.raioBase
	end
end

-- guarda um alerta interrompido ou adiado (sem duplicar fonte/tipo)
function Arbitro:guardar(e, agora)
	if e.tier == 0 or agora - e.atualizadoEm > A.BACKLOG_VIDA then return end
	for _, f in self.fila do
		if f.tipo == e.tipo and mesmaFonte(f, e) then
			juntar(f, e, agora)
			return
		end
	end
	table.insert(self.fila, e)
	if #self.fila > A.BACKLOG then
		local pior = 1
		for i, f in self.fila do
			if self:score(f, agora) < self:score(self.fila[pior], agora) then pior = i end
		end
		table.remove(self.fila, pior)
	end
end

-- devolve "TROCADO", "HISTERESE" ou "COALESCING"
function Arbitro:receber(e, agora)
	local atual = self.alvo
	if atual and atual.tipo == e.tipo and mesmaFonte(atual, e) then
		juntar(atual, e, agora)
		return "COALESCING"
	end
	local daFila = false
	for i, f in self.fila do
		if f.tipo == e.tipo and mesmaFonte(f, e) then
			juntar(f, e, agora)
			e, daFila = table.remove(self.fila, i), true
			break
		end
	end
	local pode = atual == nil or e.tier == 0
	if not pode and atual.tier ~= 0 then
		local comprometido = e.tier == atual.tier and agora - atual.adotadoEm < A.COMPROMISSO
		pode = not comprometido and self:score(e, agora) >= self:score(atual, agora) * A.MARGEM
	end
	if not pode then
		self:guardar(e, agora)
		return daFila and "COALESCING" or "HISTERESE"
	end
	if not e.id then
		self.proximoId += 1
		e.id = self.proximoId
	end
	e.adotadoEm = agora
	self.alvo = e
	if atual and not mesmaFonte(atual, e) then self:guardar(atual, agora) end
	return "TROCADO"
end

-- próximo alerta ainda vivo do backlog (respeita idade e habituação)
function Arbitro:proximo(agora)
	for i = #self.fila, 1, -1 do
		if agora - self.fila[i].atualizadoEm > A.BACKLOG_VIDA then table.remove(self.fila, i) end
	end
	local melhor, valor = nil, -1
	for i, f in self.fila do
		local frescor = math.max(A.PISO_DECAIMENTO, 1 - (agora - f.atualizadoEm) / A.BACKLOG_VIDA)
		local habito = f.tier == 3 and 1 / (1 + A.HABITUACAO * (self.habito[f.fonteId] or 0)) or 1
		local v = (A.PESO[f.tier] or 0) * f.intensidadeEfetiva * f.confianca * frescor * habito
		if v > valor then melhor, valor = i, v end
	end
	if not melhor then return nil end
	local e = table.remove(self.fila, melhor)
	e.adotadoEm, e.atualizadoEm, e.criadoEm = agora, agora, agora
	self.alvo = e
	return e
end

function Arbitro:soltar() self.alvo = nil end

function Arbitro:limpar()
	self.alvo, self.fila, self.ruidos = nil, {}, {}
end

-- Tier 4: ruído de fundo que mascara os sons próximos (coalescido)
function Arbitro:ambiente(posicao, nivel, agora)
	for i = #self.ruidos, 1, -1 do
		local r = self.ruidos[i]
		if agora > r.ate then
			table.remove(self.ruidos, i)
		elseif (r.posicao - posicao).Magnitude <= A.JUNTAR_RAIO and nivel >= r.nivel then
			r.posicao, r.nivel, r.ate = posicao, nivel, agora + A.AMBIENTE_TTL
			return
		end
	end
	table.insert(self.ruidos, { posicao = posicao, nivel = nivel, ate = agora + A.AMBIENTE_TTL })
end

function Arbitro:ruido(posicao, agora)
	local maior = 0
	for i = #self.ruidos, 1, -1 do
		local r = self.ruidos[i]
		if agora > r.ate then
			table.remove(self.ruidos, i)
		elseif (r.posicao - posicao).Magnitude <= r.nivel * cfg.AUDICAO.STUDS_POR_BLOCO then
			maior = math.max(maior, r.nivel)
		end
	end
	return maior
end

return Arbitro