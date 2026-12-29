-- Lab_SistemaAcustico: acústica híbrida (parede direta + fluxo líquido por portas/corredores)
-- Auto-adaptativo a Workspace.LaboratorioSecreto (sem tags manuais obrigatórias)
local CollectionService = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local cfg = require(RS:WaitForChild("Lab_ConfigIA"))
local AC = cfg.ACUSTICA

local M = {}

local lab = nil
local pastasInclude = {}
local portaPorParte = {} -- [Instance] -> Model da porta
local nos = {}           -- lista de { id, pos, tipo, portaModel }
local adj = {}           -- [idx] = { { to, dist, viaPortas } }
local conexoesPortas = {}
local cache = {}
local cacheHora = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.IgnoreWater = true
rayParams.RespectCanCollide = false

local function dimsOrdenadas(s)
	local t = { s.X, s.Y, s.Z }
	table.sort(t)
	return t[1], t[2], t[3]
end

local function worldSizeY(part)
	local cf, s = part.CFrame, part.Size
	return math.abs(cf.RightVector.Y) * s.X
		+ math.abs(cf.UpVector.Y) * s.Y
		+ math.abs(cf.LookVector.Y) * s.Z
end

local function espessuraNaDirecao(part, hitPos, dir)
	if not part:IsA("Part") then
		return 0.25 -- WedgePart/outros: passo curto para não pular aresta diagonal
	end
	local lp = part.CFrame:PointToObjectSpace(hitPos)
	local ld = part.CFrame:VectorToObjectSpace(dir)
	local h = part.Size * 0.5
	local tMin = math.huge
	local axes = {
		{ lp.X, ld.X, h.X },
		{ lp.Y, ld.Y, h.Y },
		{ lp.Z, ld.Z, h.Z },
	}
	for _, a in ipairs(axes) do
		local p, d, half = a[1], a[2], a[3]
		if math.abs(d) > 1e-4 then
			local t = ((d > 0 and half or -half) - p) / d
			if t >= -0.02 and t < tMin then
				tMin = math.max(0, t)
			end
		end
	end
	return (tMin < math.huge) and (tMin + 0.05) or 0.25
end

local function portaAberta(model)
	return not model or model:GetAttribute("Aberta") == true or model:GetAttribute("Quebrada") == true
end

local function modeloPortaDe(inst)
	local m = portaPorParte[inst]
	if m then return m end
	local cur = inst
	while cur and cur ~= lab and cur ~= workspace do
		if cur:IsA("Model") and (CollectionService:HasTag(cur, "PortaAcustica") or (cur.Parent and cur.Parent.Name == "Portas")) then
			portaPorParte[inst] = cur
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local function classificarBarreira(inst, normal)
	-- Overrides opcionais por tag (futuro Andar 2)
	if CollectionService:HasTag(inst, "VidroAcustico") then
		if inst:GetAttribute("Quebrado") == true then return nil end
		local k = inst:GetAttribute("Retencao") or AC.RETENCAO.VIDRO
		return k, "vidro", inst
	end
	if CollectionService:HasTag(inst, "ParedeAcustica") then
		return inst:GetAttribute("Retencao") or AC.RETENCAO.PAREDE, "parede", inst
	end
	if CollectionService:HasTag(inst, "LajeAcustica") then
		return inst:GetAttribute("Retencao") or AC.RETENCAO.LAJE, "laje", inst
	end

	local porta = modeloPortaDe(inst)
	if porta then
		if portaAberta(porta) then return nil end
		if porta:GetAttribute("Trancada") == true then
			return porta:GetAttribute("RetencaoTrancada") or AC.RETENCAO.PORTA_TRANCADA, "porta_trancada", porta
		end
		return porta:GetAttribute("RetencaoFechada") or AC.RETENCAO.PORTA_FECHADA, "porta_fechada", porta
	end

	-- Ignora molduras/rodapés finos também chamados "Parede"
	local _, mid, mx = dimsOrdenadas(inst.Size)
	if mid < AC.DIM_MIN_ESTRUTURA or mx < AC.DIM_MIN_ESTRUTURA then
		return nil
	end

	local nomeLower = string.lower(inst.Name)
	local hY = worldSizeY(inst)
	local ehPlanoHorizontal = normal and math.abs(normal.Y) >= 0.7
	if string.find(nomeLower, "piso", 1, true)
		or string.find(nomeLower, "laje", 1, true)
		or string.find(nomeLower, "teto", 1, true)
		or (hY <= 2.5 and mid >= 4.0 and ehPlanoHorizontal) then
		return inst:GetAttribute("Retencao") or AC.RETENCAO.LAJE, "laje", inst
	end

	return inst:GetAttribute("Retencao") or AC.RETENCAO.PAREDE, "parede", inst
end

function M.fatorEsconderijo(char, esconderijoIgnorado)
	if not char or char:GetAttribute("Escondido") ~= true then
		return 1.0, nil
	end
	local zonaNome = tostring(char:GetAttribute("StealthZona") or "")
	if esconderijoIgnorado and zonaNome ~= "" and zonaNome == esconderijoIgnorado then
		return 1.0, nil
	end
	local nl = string.lower(zonaNome)
	if string.find(nl, "armario", 1, true) or string.find(nl, "armário", 1, true) then
		return AC.ESCONDERIJO.ARMARIO, "armario"
	end
	return AC.ESCONDERIJO.SOB_MESA, "mesa"
end

-- Raycast multi-impacto com distância equivalente acumulada
local function avaliarDireto(origem, destino, raioEff)
	local delta = destino - origem
	local distTotal = delta.Magnitude
	if distTotal <= 0.05 then
		return 1.0, 0, {}
	end
	if distTotal >= raioEff then
		return 0.0, distTotal, {}
	end

	local dir = delta / distTotal
	local cursor = origem
	local distPercorrida = 0
	local lastDistBarreira = 0
	local dEquiv = 0
	local retAcum = 1.0
	local lastKey = nil
	local lastPos = nil
	local barreiras = {}

	for _ = 1, 24 do
		local restante = distTotal - distPercorrida
		if restante <= 0.05 then break end
		local hit = workspace:Raycast(cursor, dir * restante, rayParams)
		if not hit then break end

		local hitPos = hit.Position
		local hitDist = (hitPos - origem).Magnitude
		local k, tipo, chave = classificarBarreira(hit.Instance, hit.Normal)

		if k then
			local duplicada = (chave == lastKey)
				or (lastPos and tipo ~= "laje" and (hitPos - lastPos).Magnitude <= AC.DIST_UNIR_PAREDE)
			if not duplicada then
				local seg = math.max(0, hitDist - lastDistBarreira)
				dEquiv += seg / retAcum
				retAcum *= k
				lastDistBarreira = hitDist
				lastKey = chave
				lastPos = hitPos
				barreiras[tipo] = (barreiras[tipo] or 0) + 1
				if dEquiv >= raioEff then
					return 0.0, dEquiv, barreiras
				end
			end
		end

		local salto = espessuraNaDirecao(hit.Instance, hitPos, dir)
		distPercorrida = math.min(distTotal, hitDist + salto)
		cursor = origem + dir * distPercorrida
	end

	dEquiv += math.max(0, distTotal - lastDistBarreira) / retAcum
	local intensidade = math.max(0, 1 - dEquiv / raioEff)
	return intensidade, dEquiv, barreiras
end

-- Checa se o segmento está livre de barreiras sólidas (opcionalmente coletando portas atravessadas)
local function linhaLivre(a, b, coletarPortas)
	local delta = b - a
	local distTotal = delta.Magnitude
	if distTotal <= 0.05 then return true, {} end
	local dir = delta / distTotal
	local cursor = a
	local percorrido = 0
	local portasVistas = {}
	local vistoMap = {}

	for _ = 1, 16 do
		local rest = distTotal - percorrido
		if rest <= 0.05 then break end
		local hit = workspace:Raycast(cursor, dir * rest, rayParams)
		if not hit then break end
		local inst = hit.Instance
		local porta = modeloPortaDe(inst)
		if porta then
			if coletarPortas then
				if not vistoMap[porta] then
					vistoMap[porta] = true
					table.insert(portasVistas, porta)
				end
			elseif not portaAberta(porta) then
				return false, nil
			end
		else
			local k = classificarBarreira(inst, hit.Normal)
			if k then return false, nil end
		end
		local hitDist = (hit.Position - a).Magnitude
		percorrido = math.min(distTotal, hitDist + espessuraNaDirecao(inst, hit.Position, dir))
		cursor = a + dir * percorrido
	end
	return true, portasVistas
end

-- Binary Min-Heap leve
local function heapPush(heap, entry)
	table.insert(heap, entry)
	local i = #heap
	while i > 1 do
		local p = math.floor(i * 0.5)
		if heap[p].c <= heap[i].c then break end
		heap[p], heap[i] = heap[i], heap[p]
		i = p
	end
end

local function heapPop(heap)
	local top = heap[1]
	local last = table.remove(heap)
	if #heap > 0 then
		heap[1] = last
		local i, n = 1, #heap
		while true do
			local l, r, m = i * 2, i * 2 + 1, i
			if l <= n and heap[l].c < heap[m].c then m = l end
			if r <= n and heap[r].c < heap[m].c then m = r end
			if m == i then break end
			heap[i], heap[m] = heap[m], heap[i]
			i = m
		end
	end
	return top
end

local function avaliarFluido(origem, destino, raioEff)
	if #nos == 0 then return 0.0, math.huge, nil end

	local inicios, fins = {}, {}
	for i, no in ipairs(nos) do
		local dS = (no.pos - origem).Magnitude
		if dS < raioEff and (not no.portaModel or portaAberta(no.portaModel)) then
			if linhaLivre(origem, no.pos, false) then
				table.insert(inicios, { i = i, d = dS })
			end
		end
		local dL = (no.pos - destino).Magnitude
		if dL < raioEff and (not no.portaModel or portaAberta(no.portaModel)) then
			if linhaLivre(no.pos, destino, false) then
				table.insert(fins, { i = i, d = dL })
			end
		end
	end
	if #inicios == 0 or #fins == 0 then return 0.0, math.huge, nil end

	local distFim = {}
	for _, f in ipairs(fins) do distFim[f.i] = f.d end

	local best = {}
	local heap = {}
	for _, s in ipairs(inicios) do
		best[s.i] = s.d
		heapPush(heap, { i = s.i, c = s.d, prev = nil, ret = 1.0 })
	end

	local melhorTotal = raioEff
	local melhorNo = nil
	local retCurva = AC.RETENCAO.CURVA_90

	while #heap > 0 do
		local cur = heapPop(heap)
		if cur.c >= melhorTotal then break end
		if cur.c > (best[cur.i] or math.huge) + 1e-4 then continue end

		local dAteFim = distFim[cur.i]
		if dAteFim then
			local tot = cur.c + dAteFim / cur.ret
			if tot < melhorTotal then
				melhorTotal = tot
				melhorNo = nos[cur.i]
			end
		end

		local posCur = nos[cur.i].pos
		local prevDir = cur.prev and (posCur - nos[cur.prev].pos) or nil
		if prevDir and prevDir.Magnitude > 0.01 then prevDir = prevDir.Unit else prevDir = nil end

		for _, edge in ipairs(adj[cur.i] or {}) do
			local fechado = false
			for _, pm in ipairs(edge.viaPortas) do
				if not portaAberta(pm) then fechado = true; break end
			end
			if fechado then continue end

			local nextNo = nos[edge.to]
			if nextNo.portaModel and not portaAberta(nextNo.portaModel) then continue end

			local newRet = cur.ret
			if prevDir then
				local edgeVec = nextNo.pos - posCur
				if edgeVec.Magnitude > 0.01 and prevDir:Dot(edgeVec.Unit) < 0.5 then
					newRet = cur.ret * retCurva
				end
			end

			local nc = cur.c + edge.dist / newRet
			if nc < melhorTotal and nc < (best[edge.to] or math.huge) then
				best[edge.to] = nc
				heapPush(heap, { i = edge.to, c = nc, prev = cur.i, ret = newRet })
			end
		end
	end

	if melhorTotal >= raioEff then
		return 0.0, melhorTotal, nil
	end
	return math.max(0, 1 - melhorTotal / raioEff), melhorTotal, melhorNo
end

local function atualizarInclude()
	pastasInclude = {}
	lab = workspace:FindFirstChild("LaboratorioSecreto")
	if not lab then return end
	local candidatos = {
		lab:FindFirstChild("Estrutura"),
		lab:FindFirstChild("Portas"),
	}
	local p2 = lab:FindFirstChild("Piso2")
	if p2 then
		table.insert(candidatos, p2:FindFirstChild("Estrutura"))
		table.insert(candidatos, p2:FindFirstChild("Portas"))
	end
	for _, p in ipairs(candidatos) do
		if p then table.insert(pastasInclude, p) end
	end
	for _, v in ipairs(CollectionService:GetTagged("VidroAcustico")) do
		table.insert(pastasInclude, v)
	end
	rayParams.FilterDescendantsInstances = pastasInclude
end

local function adicionarNo(pos, tipo, id, portaModel)
	for _, n in ipairs(nos) do
		if (n.pos - pos).Magnitude <= 2.5 then
			if portaModel and not n.portaModel then
				n.portaModel = portaModel
				n.tipo = tipo
			end
			return
		end
	end
	table.insert(nos, { id = id, pos = pos, tipo = tipo, portaModel = portaModel })
end

function M.invalidarCache()
	table.clear(cache)
end

function M.reconstruirGrafo()
	for _, conn in ipairs(conexoesPortas) do conn:Disconnect() end
	table.clear(conexoesPortas)
	table.clear(portaPorParte)
	table.clear(nos)
	table.clear(adj)
	M.invalidarCache()

	atualizarInclude()
	if not lab then return 0, 0 end

	local function registrarPastaPortas(pasta)
		if not pasta then return end
		for _, porta in ipairs(pasta:GetChildren()) do
			if porta:IsA("Model") then
				local cf, _sz = porta:GetBoundingBox()
				local pos = cf.Position
				local folha = porta:FindFirstChild("Folha")
				if folha and folha:IsA("BasePart") and not portaAberta(porta) then
					pos = folha.Position
				end
				adicionarNo(pos, "porta", porta.Name, porta)
				table.insert(conexoesPortas, porta:GetAttributeChangedSignal("Aberta"):Connect(M.invalidarCache))
				table.insert(conexoesPortas, porta:GetAttributeChangedSignal("Quebrada"):Connect(M.invalidarCache))
			end
		end
	end

	registrarPastaPortas(lab:FindFirstChild("Portas"))
	local p2 = lab:FindFirstChild("Piso2")
	if p2 then registrarPastaPortas(p2:FindFirstChild("Portas")) end

	for _, pastaVaos in ipairs({ lab:FindFirstChild("VaosPorta"), p2 and p2:FindFirstChild("VaosPorta") }) do
		if pastaVaos then
			for _, v in ipairs(pastaVaos:GetChildren()) do
				if v:IsA("BasePart") then
					adicionarNo(v.Position, "vao", v.Name, nil)
				end
			end
		end
	end

	-- Futuro: janelas abertas marcadas por tag
	for _, j in ipairs(CollectionService:GetTagged("AberturaJanela")) do
		if j:IsA("BasePart") then
			adicionarNo(j.Position, "janela", j.Name, nil)
		end
	end

	-- PontosPatrulha cobrem curvas e cruzamentos de corredores automaticamente
	local patrulha = lab:FindFirstChild("PontosPatrulha")
	if patrulha then
		for _, p in ipairs(patrulha:GetChildren()) do
			if p:IsA("BasePart") then
				local y = (p.Size.Y <= 1.5) and (p.Position.Y + 2.5) or p.Position.Y
				adicionarNo(Vector3.new(p.Position.X, y, p.Position.Z), "corredor", p.Name, nil)
			end
		end
	end

	-- Escadas (liga Andar 1 e Piso2 automaticamente)
	local p2Est = p2 and p2:FindFirstChild("Estrutura")
	local esc = p2Est and p2Est:FindFirstChild("Escada")
	if esc then
		for _, rampa in ipairs(esc:GetChildren()) do
			if rampa:IsA("BasePart") and string.find(string.lower(rampa.Name), "rampa", 1, true) then
				local halfZ = rampa.Size.Z * 0.45
				local a = (rampa.CFrame * CFrame.new(0, 3.0, -halfZ)).Position
				local b = (rampa.CFrame * CFrame.new(0, 3.0, halfZ)).Position
				adicionarNo(a, "escada", rampa.Name .. "_A", nil)
				adicionarNo(b, "escada", rampa.Name .. "_B", nil)
			end
		end
	end

	-- Conecta até MAX_VIZINHOS_NO vizinhos mais próximos com linha aérea livre
	local nNos = #nos
	for i = 1, nNos do adj[i] = {} end
	local arestas = 0
	for i = 1, nNos do
		local cands = {}
		for j = 1, nNos do
			if j ~= i then
				local d = (nos[j].pos - nos[i].pos).Magnitude
				if d <= AC.MAX_LINK_GRAFO then
					table.insert(cands, { j = j, d = d })
				end
			end
		end
		table.sort(cands, function(a, b) return a.d < b.d end)
		local ligados = 0
		for _, c in ipairs(cands) do
			if ligados >= AC.MAX_VIZINHOS_NO then break end
			local ok, portasVistas = linhaLivre(nos[i].pos, nos[c.j].pos, true)
			if ok then
				table.insert(adj[i], { to = c.j, dist = c.d, viaPortas = portasVistas or {} })
				ligados += 1
				arestas += 1
			end
		end
	end

	return nNos, arestas
end

-- API principal (simétrica para Monstro ouvindo Player e Player ouvindo Monstro)
function M.avaliarSom(origem, raioBase, destino, opts)
	opts = opts or {}
	local kOrig = M.fatorEsconderijo(opts.charOrigem, opts.ignorarEsconderijo)
	local kOuv = M.fatorEsconderijo(opts.charOuvinte, opts.ignorarEsconderijo)
	local raioEff = math.max(0.1, raioBase * kOrig * kOuv)

	local distReta = (destino - origem).Magnitude
	if distReta >= raioEff then
		return {
			intensidade = 0,
			caminho = "fora",
			distReta = distReta,
			distEquiv = distReta,
			raioEfetivo = raioEff,
			barreiras = {},
			kEsconderijo = kOrig * kOuv,
			abafamento = 1,
		}
	end

	local agora = os.clock()
	if agora - cacheHora > AC.CACHE_TTL then
		table.clear(cache)
		cacheHora = agora
	end

	local iDir, dDir, barreiras = avaliarDireto(origem, destino, raioEff)
	local caminho = "direto"
	local iFinal, dFinal, melhorNo = iDir, dDir, nil

	-- Se houver qualquer barreira no caminho direto, testa também o fluxo líquido por portas/corredores
	if next(barreiras) ~= nil then
		local chaveCache = string.format(
			"%d_%d_%d_%d_%d_%d_%d",
			math.floor(origem.X * 0.5), math.floor(origem.Y * 0.5), math.floor(origem.Z * 0.5),
			math.floor(destino.X * 0.5), math.floor(destino.Y * 0.5), math.floor(destino.Z * 0.5),
			math.floor(raioEff)
		)
		local iFlu, dFlu, noFlu
		local hitCache = cache[chaveCache]
		if hitCache then
			iFlu, dFlu, noFlu = hitCache[1], hitCache[2], hitCache[3]
		else
			iFlu, dFlu, noFlu = avaliarFluido(origem, destino, raioEff)
			cache[chaveCache] = { iFlu, dFlu, noFlu }
		end
		if iFlu > iDir then
			iFinal, dFinal, melhorNo, caminho = iFlu, dFlu, noFlu, "fluido"
		end
	end

	-- 0 = som limpo, 1 = totalmente abafado (útil para EqualizerSoundEffect futuro)
	local abafamento = 0
	if caminho == "direto" and next(barreiras) ~= nil then
		abafamento = math.clamp(
			(barreiras.parede or 0) * 0.38
			+ (barreiras.laje or 0) * 0.55
			+ (barreiras.porta_trancada or 0) * 0.35
			+ (barreiras.porta_fechada or 0) * 0.22
			+ (barreiras.vidro or 0) * 0.20,
			0, 0.9
		)
	end
	if kOrig * kOuv < 0.99 then
		abafamento = math.clamp(abafamento + (1 - kOrig * kOuv), 0, 0.95)
	end

	return {
		intensidade = iFinal,
		caminho = caminho,
		distReta = distReta,
		distEquiv = dFinal,
		raioEfetivo = raioEff,
		barreiras = barreiras,
		melhorNo = melhorNo,
		kEsconderijo = kOrig * kOuv,
		abafamento = abafamento,
	}
end

function M.obterPastasEstruturais()
	if #pastasInclude == 0 then atualizarInclude() end
	return pastasInclude
end

function M.ehPortaAberta(inst)
	local p = modeloPortaDe(inst)
	return p ~= nil and portaAberta(p)
end

M.reconstruirGrafo()
return M