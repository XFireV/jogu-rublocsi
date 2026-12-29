--!nonstrict
-- Lab_Vigilia: porta trancada (vigília, espiar, arrombar, rotas alternativas limitadas por distância real),
-- adaptação a trancas, beco sem saída, alinhamento frontal seguro e memória de portas
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local cfg = require(game:GetService("ReplicatedStorage"):WaitForChild("Lab_ConfigIA"))
local V, E, AR, AP, MEM, M = cfg.VIGILIA, cfg.ESPIAR, cfg.ARROMBAR, cfg.APRENDIZADO, cfg.MEMORIA, cfg.MONSTRO

local ROTA_ALT = {
	DIST_MAX_PORTAS = 28,        -- distância em linha reta máxima entre a porta trancada e a 2ª porta
	DIST_MAX_CAMINHO = 34,       -- comprimento real máximo (soma dos waypoints) até a 2ª porta
	DIST_MAX_CAMINHO_FRUST = 24, -- limite menor quando perseguindo, frustrado ou viu trancar
	RAZAO_MAX_DESVIO = 1.6,      -- caminho real / distância direta até o alvo ou porta trancada
	RAZAO_PISO = 20,             -- folga mínima em studs para contornar uma parede curta
	DIF_PORTA_ABERTA = 10,       -- quanto a porta trancada precisa estar mais perto que a aberta para avaliar arrombar
	ARROMBAR_SE_LONGE = true,    -- se existir 2ª porta mas for longe demais, arromba direto em vez de vigiar
}

local function plano(v) return Vector3.new(v.X, 0, v.Z) end

-- ctx: monstro, hum, root, portas, areas, solido, navegar, vivo, camuflado, desistir, buscar, alertar, registrar,
--      acharRotaAlternativa, estaFrustrado, nivelFrustracao, getHabitos, onEventoHabito, aoQuebrarPorta
return function(ctx)
	local root, hum, portas = ctx.root, ctx.hum, ctx.portas
	local efeito = game:GetService("ServerScriptService"):WaitForChild("ArrombarPorta")
	local rng = Random.new()
	local vig = { estado = "", vistas = 0 }
	local atual: any = nil
	local espera, sabeTrancada, ultimaSituacao, horaMemoria = {}, {}, {}, 0
	local viuTrancar = {} -- [porta] = hora em que viu o jogador trancar
	local horaMudancaNaoMonstro = {} -- [porta] = última abertura/fechamento/tranca feita por jogador
	local horaAcaoMonstro = {} -- evita atribuir ao jogador a porta que o próprio monstro mexeu
	local ultimoHabitoTranca = {} -- evita somar dezenas de vezes na mesma porta
	local cacheAlt = {}
	local FE, VIU = cfg.FERROLHO, cfg.VIU

	local filtroPortas = RaycastParams.new()
	filtroPortas.FilterType = Enum.RaycastFilterType.Include
	filtroPortas.FilterDescendantsInstances = { portas }

	local pathVig = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 7,
		AgentCanJump = false,
		WaypointSpacing = 2.5,
		Costs = { PortaPassagem = 1, PortaTrancada = math.huge },
	})

	local function frustradoAgora()
		return (ctx.estaFrustrado and ctx.estaFrustrado()) or false
	end
	local function nivelFrust()
		return (ctx.nivelFrustracao and ctx.nivelFrustracao()) or 0
	end
	local function trancasHabito()
		local h = ctx.getHabitos and ctx.getHabitos() or nil
		return (h and h.trancas) or 0
	end
	local function contarHabitoTranca(porta)
		if not ctx.onEventoHabito or not porta then return end
		local agora = os.clock()
		if agora - (ultimoHabitoTranca[porta] or -999) < 8 then return end
		ultimoHabitoTranca[porta] = agora
		ctx.onEventoHabito("trancas")
	end

	local function registrarMexidaPorta(porta)
		if porta:GetAttribute("UltimaAcaoPor") == "Monstro" then
			horaAcaoMonstro[porta] = os.clock()
			return
		end
		if os.clock() - (horaAcaoMonstro[porta] or -999) < 0.45 then return end
		horaMudancaNaoMonstro[porta] = os.clock()
	end

	local function conectarPorta(porta)
		if ultimaSituacao[porta] == nil then
			ultimaSituacao[porta] = porta:GetAttribute("Aberta") and "Aberta" or "Fechada"
		end
		porta:GetAttributeChangedSignal("Aberta"):Connect(function()
			registrarMexidaPorta(porta)
		end)
		porta:GetAttributeChangedSignal("Trancada"):Connect(function()
			registrarMexidaPorta(porta)
			if not porta:GetAttribute("Trancada") then
				sabeTrancada[porta] = nil
				espera[porta] = nil
			end
		end)
		porta:GetAttributeChangedSignal("Quebrada"):Connect(function()
			registrarMexidaPorta(porta)
			if porta:GetAttribute("Quebrada") then
				sabeTrancada[porta] = nil
				espera[porta] = nil
			end
		end)
	end
	for _, porta in portas:GetChildren() do conectarPorta(porta) end
	portas.ChildAdded:Connect(conectarPorta)

	local function pronta(porta)
		return porta ~= nil and porta.Parent ~= nil and porta:GetAttribute("Fechada") ~= nil and porta:GetAttribute("LadoDentro") ~= nil
	end
	local function centro(porta) return porta:GetAttribute("Fechada").Position end
	local function dentro(porta) return porta:GetAttribute("LadoDentro") end
	local function noChao(p) return Vector3.new(p.X, root.Position.Y, p.Z) end

	local function pontoFrentePorta(porta, refPos)
		local c = centro(porta)
		local n = plano(dentro(porta))
		if n.Magnitude < 0.01 then return noChao(c) end
		n = n.Unit
		local ref = refPos or root.Position
		local sinal = (plano(ref - c):Dot(n) >= 0) and 1 or -1
		local dir = n * sinal
		local origem = noChao(c + dir * 0.6)
		local hit = workspace:Raycast(origem, dir * 3.0, ctx.solido)
		if hit and not hit.Instance:IsDescendantOf(porta) then
			local distLivre = math.clamp(0.6 + hit.Distance - 1.4, 1.2, 3.0)
			return noChao(c + dir * distLivre)
		end
		return noChao(c + dir * 3.0)
	end

	local function marcarTrancada(porta)
		if porta then sabeTrancada[porta] = os.clock() + 25 end
	end
	local function sabeQueEstaTrancada(porta)
		if not porta or porta:GetAttribute("Quebrada") or not porta:GetAttribute("Trancada") then
			if porta then sabeTrancada[porta] = nil end
			return false
		end
		return os.clock() < (sabeTrancada[porta] or 0)
	end

	local function interior(porta)
		local c, pDir = centro(porta), plano(dentro(porta))
		if pDir.Magnitude < 0.01 then return noChao(c) end
		pDir = pDir.Unit
		local inicio = noChao(c + pDir * 1.8)
		local hit = workspace:Raycast(inicio, pDir * 4.2, ctx.solido)
		if hit and not hit.Instance:IsDescendantOf(porta) then
			return inicio + pDir * math.max(0, hit.Distance - 1.5)
		end
		return noChao(c + pDir * 6)
	end

	local function dentroDaArea(a, pos, folga)
		local lp = a.CFrame:PointToObjectSpace(pos)
		local s = a.Size / 2
		return math.abs(lp.X) <= s.X + folga
			and math.abs(lp.Z) <= s.Z + folga
			and math.abs(lp.Y) <= s.Y + 4
	end

	local function portasDaArea(a)
		local lista = {}
		local nome = a:GetAttribute("Sala") or a.Name
		for _, porta in portas:GetChildren() do
			if not pronta(porta) then continue end
			local salaPorta = porta:GetAttribute("Sala")
			if salaPorta ~= nil and salaPorta == nome then
				table.insert(lista, porta)
			else
				local c, d = centro(porta), dentro(porta)
				local pPos, pNeg = c + d * 3.2, c - d * 3.2
				local cruzaPos = dentroDaArea(a, pPos, 2.5) and not dentroDaArea(a, pNeg, 0.5)
				local cruzaNeg = dentroDaArea(a, pNeg, 2.5) and not dentroDaArea(a, pPos, 0.5)
				if cruzaPos or cruzaNeg then
					table.insert(lista, porta)
				end
			end
		end
		return lista
	end

	local function ehBecoSemSaida(a)
		if not a then return false end
		return #portasDaArea(a) == 1
	end

	-- true se alguma porta da sala abriu/fechou/trancou (por não-monstro) depois de "desdeHora"
	local function portasAlteradasDesde(a, desdeHora)
		if not a then return true end
		local lista = portasDaArea(a)
		if #lista == 0 then return true end
		for _, porta in lista do
			if (horaMudancaNaoMonstro[porta] or -999) > desdeHora then
				return true
			end
			if porta:GetAttribute("Movendo") and porta:GetAttribute("UltimaAcaoPor") ~= "Monstro" then
				return true
			end
		end
		return false
	end

	local function areaDe(pos)
		local melhor, menorArea = nil, math.huge
		for _, a in ctx.areas do
			if a:GetAttribute("IgnorarBloqueio") or not dentroDaArea(a, pos, 1) then continue end
			if #portasDaArea(a) == 0 then continue end
			local tam = a.Size.X * a.Size.Z
			if tam < menorArea then melhor, menorArea = a, tam end
		end
		return melhor
	end

	local function analisarPortasDaArea(area)
		local pTrancada, dTrancada = nil, math.huge
		local pLivre, dLivre = nil, math.huge
		for _, porta in portasDaArea(area) do
			local d = plano(centro(porta) - root.Position).Magnitude
			if porta:GetAttribute("Quebrada") or not porta:GetAttribute("Trancada") then
				if d < dLivre then pLivre, dLivre = porta, d end
			else
				if d < dTrancada then pTrancada, dTrancada = porta, d end
			end
		end
		return pTrancada, dTrancada, pLivre, dLivre
	end

	local function portaTrancadaNoSegmento(de, ate)
		local delta = ate - de
		if delta.Magnitude < 0.05 then return nil end
		local origem, dir = de, delta.Unit
		for _ = 1, 6 do
			if (ate - origem):Dot(dir) <= 0.05 then return nil end
			local hit = workspace:Raycast(origem, ate - origem, filtroPortas)
			if not hit then return nil end
			local porta = hit.Instance
			while porta and porta.Parent ~= portas do porta = porta.Parent end
			if porta and pronta(porta) and porta:GetAttribute("Trancada") and not porta:GetAttribute("Quebrada") then
				return porta
			end
			origem = hit.Position + dir * 0.25
		end
		return nil
	end

	local function medirCaminhoReal(destino, evitar)
		if not destino then return nil end
		local alvo = noChao(destino)
		local ok = pcall(pathVig.ComputeAsync, pathVig, root.Position, alvo)
		if not ok or pathVig.Status ~= Enum.PathStatus.Success then return nil end
		local wps = pathVig:GetWaypoints()
		if #wps < 2 then return nil end

		local distReal = 0
		for i = 1, #wps - 1 do
			local wpA, wpB = wps[i].Position, wps[i + 1].Position
			distReal += (wpB - wpA).Magnitude

			local a = wpA + Vector3.new(0, 1.5, 0)
			local b = wpB + Vector3.new(0, 1.5, 0)
			if portaTrancadaNoSegmento(a, b) then return nil end
			if evitar then
				local delta = b - a
				if delta.Magnitude >= 0.05 then
					local h = workspace:Raycast(a, delta, filtroPortas)
					if h then
						local p = h.Instance
						while p and p.Parent ~= portas do p = p.Parent end
						if p and evitar[p] and not p:GetAttribute("Quebrada") then
							return nil
						end
					end
				end
			end
		end
		return distReal
	end

	local function encontrarAlternativa(portaEvitada, destinoAlvo, urgente)
		local evitar = {}
		if portaEvitada then evitar[portaEvitada] = true end
		for p, ate in sabeTrancada do
			if os.clock() < ate and p.Parent and p:GetAttribute("Trancada") and not p:GetAttribute("Quebrada") then
				evitar[p] = true
			end
		end

		local salasAlvo = {}
		if destinoAlvo then
			local aDest = areaDe(destinoAlvo)
			if aDest then table.insert(salasAlvo, aDest) end
		end
		if portaEvitada and pronta(portaEvitada) then
			local aPos = areaDe(centro(portaEvitada) + dentro(portaEvitada) * 3)
			if aPos and not table.find(salasAlvo, aPos) then table.insert(salasAlvo, aPos) end
			local aNeg = areaDe(centro(portaEvitada) - dentro(portaEvitada) * 3)
			if aNeg and not table.find(salasAlvo, aNeg) and #salasAlvo == 0 then table.insert(salasAlvo, aNeg) end
		end

		local maxCaminho = (urgente or frustradoAgora()) and ROTA_ALT.DIST_MAX_CAMINHO_FRUST or ROTA_ALT.DIST_MAX_CAMINHO
		local areaMonstro = areaDe(root.Position)
		local melhorPorta, melhorPos, melhorCusto = nil, nil, math.huge
		local portasTestadas = {}
		local descartadaPorDistancia = false

		for _, a in salasAlvo do
			if a == areaMonstro then continue end
			for _, outra in portasDaArea(a) do
				if evitar[outra] or portasTestadas[outra] or not pronta(outra) then continue end
				portasTestadas[outra] = true
				if outra:GetAttribute("Trancada") and not outra:GetAttribute("Quebrada") then continue end

				local dEntre = portaEvitada and plano(centro(outra) - centro(portaEvitada)).Magnitude or 0
				if dEntre > ROTA_ALT.DIST_MAX_PORTAS then
					descartadaPorDistancia = true
					continue
				end

				local pEntrada = interior(outra)
				local dReta = plano(pEntrada - root.Position).Magnitude
				if dReta > maxCaminho then
					descartadaPorDistancia = true
					continue
				end

				local distReal = medirCaminhoReal(pEntrada, evitar)
				if not distReal then continue end

				local distRef = portaEvitada and plano(centro(portaEvitada) - root.Position).Magnitude or dReta
				local maxPorRazao = math.max(ROTA_ALT.RAZAO_PISO, distRef * ROTA_ALT.RAZAO_MAX_DESVIO)
				if distReal > maxCaminho or distReal > maxPorRazao then
					descartadaPorDistancia = true
					continue
				end

				if ctx.acharRotaAlternativa and ctx.acharRotaAlternativa(pEntrada, evitar) == nil then
					descartadaPorDistancia = true
					continue
				end

				local dAlvo = destinoAlvo and (destinoAlvo - pEntrada).Magnitude * 0.55 or 0
				local custo = distReal + dAlvo
				if custo < melhorCusto then
					melhorCusto, melhorPorta, melhorPos = custo, outra, pEntrada
				end
			end
		end

		if melhorPorta then
			return { porta = melhorPorta, pos = melhorPos, destinoFinal = destinoAlvo or melhorPos }, false
		end

		if destinoAlvo then
			local distRealDest = medirCaminhoReal(destinoAlvo, evitar)
			if distRealDest then
				local distRef = portaEvitada and plano(centro(portaEvitada) - root.Position).Magnitude or plano(destinoAlvo - root.Position).Magnitude
				local maxPorRazao = math.max(ROTA_ALT.RAZAO_PISO, distRef * ROTA_ALT.RAZAO_MAX_DESVIO)
				if distRealDest <= maxCaminho and distRealDest <= maxPorRazao
					and (not ctx.acharRotaAlternativa or ctx.acharRotaAlternativa(destinoAlvo, evitar) ~= nil) then
					return { porta = nil, pos = noChao(destinoAlvo), destinoFinal = noChao(destinoAlvo) }, false
				end
				descartadaPorDistancia = true
			end
		end
		return nil, descartadaPorDistancia
	end

	-- utilitários compartilhados com Lab_MonstroIA
	vig.portasDaArea = portasDaArea
	vig.ehBecoSemSaida = ehBecoSemSaida
	vig.portasAlteradasDesde = portasAlteradasDesde
	vig.dentroDaArea = dentroDaArea
	vig.areaDe = areaDe
	vig.interior = interior
	vig.pronta = pronta
	vig.centro = centro
	vig.dentro = dentro
	vig.portaTrancadaNoSegmento = portaTrancadaNoSegmento
	vig.sabeQueEstaTrancada = sabeQueEstaTrancada

	function vig.cancelar(comEspera)
		if atual then
			if comEspera and atual.porta then espera[atual.porta] = os.clock() + V.ESPERA end
			if atual.porta then efeito:Fire(atual.porta, "limpar") end
			atual = nil
		end
		vig.estado = ""
		ctx.monstro:SetAttribute("Irritacao", 0)
		ctx.monstro:SetAttribute("RotaAlternativa", "")
	end

	function vig.ativa() return atual ~= nil end
	function vig.flanqueando() return atual ~= nil and atual.fase == "flanquear" end

	local function iniciarFlanco(portaEvitada, alt, correndo)
		if atual and atual.porta then efeito:Fire(atual.porta, "limpar") end
		atual = {
			porta = portaEvitada,
			portaAlt = alt.porta,
			destinoFinal = alt.destinoFinal,
			fase = "flanquear",
			correndo = correndo,
			ate = os.clock() + 18,
			tentativas = 0,
			no = { pos = alt.pos },
		}
		vig.estado = "RotaAlternativa"
		ctx.monstro:SetAttribute("Irritacao", 0)
		ctx.monstro:SetAttribute("RotaAlternativa", alt.porta and alt.porta.Name or "caminho_livre")
		ctx.registrar("ROTA_ALTERNATIVA")
	end

	function vig.tentarRotaAlternativa(porta, destino, correndo)
		if not pronta(porta) or porta:GetAttribute("Quebrada") or not porta:GetAttribute("Trancada") then return false end
		if atual and atual.fase == "flanquear" then return true end
		local agora = os.clock()
		local chave = porta:GetFullName()
		local c = cacheAlt[chave]
		if c and agora - c.hora < 0.7 and (not destino or (c.dest - destino).Magnitude < 4) then
			return false
		end
		cacheAlt[chave] = { hora = agora, dest = destino or Vector3.zero }

		marcarTrancada(porta)
		contarHabitoTranca(porta)
		local urgente = correndo or frustradoAgora()
		local alt = encontrarAlternativa(porta, destino, urgente)
		if alt then
			ctx.desistir()
			iniciarFlanco(porta, alt, urgente)
			return true
		end
		return false
	end

	function vig.interceptar(destino, correndo)
		if atual and atual.fase == "flanquear" then return true end
		local urgente = correndo or frustradoAgora()
		local maxCaminho = urgente and ROTA_ALT.DIST_MAX_CAMINHO_FRUST or ROTA_ALT.DIST_MAX_CAMINHO
		local areaAlvo = areaDe(destino)

		if not areaAlvo or areaAlvo == areaDe(root.Position) then
			local pMeio = portaTrancadaNoSegmento(root.Position + Vector3.new(0, 1.5, 0), noChao(destino))
			if pMeio and (centro(pMeio) - root.Position).Magnitude <= 14 and os.clock() >= (espera[pMeio] or 0) then
				if vig.tentarRotaAlternativa(pMeio, destino, correndo) then return true end
				ctx.desistir()
				atual = {
					porta = pMeio, fase = "indo", correndo = correndo,
					arrombarDireto = ROTA_ALT.ARROMBAR_SE_LONGE,
					destinoFinal = noChao(destino),
					ate = os.clock() + 18,
					no = { pos = pontoFrentePorta(pMeio) },
				}
				vig.estado = "IndoPorta"
				ctx.registrar("ROTA_LONGA_ARROMBAR")
				return true
			end
			return false
		end

		local pTrancada, dTrancada, pLivre, dLivre = analisarPortasDaArea(areaAlvo)
		if not pTrancada then return false end
		if os.clock() < (espera[pTrancada] or 0) then return false end

		local todasTrancadas = (pLivre == nil)
		local arrombarPorDistancia = false
		local agora = os.clock()

		if not todasTrancadas then
			-- Salão com 2+ portas (uma trancada e outra aberta): só desiste da aberta se ela for longe demais
			if dLivre <= dTrancada + ROTA_ALT.DIF_PORTA_ABERTA then
				return false
			end
			local chave = areaAlvo:GetFullName() .. "|" .. pTrancada:GetFullName()
			local c = cacheAlt[chave]
			if not c or agora - c.hora >= 0.7 or (c.dest - destino).Magnitude > 4 then
				local distReal = medirCaminhoReal(destino, { [pTrancada] = true })
				local dEntre = plano(centro(pLivre) - centro(pTrancada)).Magnitude
				local maxPorRazao = math.max(ROTA_ALT.RAZAO_PISO, dTrancada * ROTA_ALT.RAZAO_MAX_DESVIO)
				local longe = (distReal == nil)
					or (distReal > maxCaminho)
					or (distReal > maxPorRazao)
					or (dEntre > ROTA_ALT.DIST_MAX_PORTAS and distReal > math.min(maxCaminho, 22))
				c = { hora = agora, dest = destino, altLonge = longe }
				cacheAlt[chave] = c
			end
			if not c.altLonge then
				return false
			end
			arrombarPorDistancia = ROTA_ALT.ARROMBAR_SE_LONGE
		else
			local chave = areaAlvo:GetFullName()
			local c = cacheAlt[chave]
			if not c or agora - c.hora >= 0.7 or (c.dest - destino).Magnitude > 4 then
				local distReal = medirCaminhoReal(destino, { [pTrancada] = true })
				local maxPorRazao = math.max(ROTA_ALT.RAZAO_PISO, dTrancada * ROTA_ALT.RAZAO_MAX_DESVIO)
				local podeUsarOutra = distReal ~= nil and distReal <= maxCaminho and distReal <= maxPorRazao
					and (not ctx.acharRotaAlternativa or ctx.acharRotaAlternativa(destino, { [pTrancada] = true }) ~= nil)
				c = { hora = agora, dest = destino, altLonge = not podeUsarOutra }
				cacheAlt[chave] = c
			end
			if not c.altLonge then
				return false
			end
		end

		ctx.desistir()
		local beco = ehBecoSemSaida(areaAlvo)
		atual = {
			porta = pTrancada, fase = "indo", correndo = correndo,
			arrombarDireto = arrombarPorDistancia,
			destinoFinal = noChao(destino),
			ate = os.clock() + (beco and 26 or 20),
			no = { pos = pontoFrentePorta(pTrancada) },
		}
		vig.estado = "IndoPorta"
		if arrombarPorDistancia then
			ctx.registrar("ROTA_LONGA_ARROMBAR")
		end
		return true
	end

	local function terminar()
		if atual and atual.porta then espera[atual.porta] = os.clock() + V.ESPERA end
		ctx.desistir()
		vig.cancelar()
	end

	local function arrombar(frenesi)
		local golpes = frenesi and AR.GOLPES_FRENESI or AR.GOLPES
		local tempo = frenesi and AR.TEMPO_FRENESI or AR.TEMPO
		-- adaptação: se o jogador tranca portas repetidamente, arromba um pouco mais rápido
		local bonusHab = math.min(trancasHabito() * 0.04, 0.22)
		tempo *= (1 - bonusHab)
		efeito:Fire(atual.porta, "limpar")
		atual.fase, atual.faltam, atual.passo = "arrombar", golpes, tempo / golpes
		atual.prox = os.clock() + atual.passo * 0.5
		vig.estado = "Arrombando"
		ctx.registrar("ARROMBAR")
	end

	local function iniciarVigilia(irritacaoInicial)
		local n = vig.vistas - 1
		local tr = trancasHabito()
		atual.fase, atual.irritacao, atual.ultimo, atual.decidiu = "vigilia", irritacaoInicial or 0, {}, irritacaoInicial ~= nil
		atual.fim = os.clock() + math.min(V.DURACAO + AP.DURACAO_MAIS * n + tr * 0.8, AP.DURACAO_MAX + 5)
		atual.sensivel = math.min(1 + AP.SENSIBILIDADE_MAIS * n + tr * 0.08, AP.SENSIBILIDADE_MAX + 0.4)
		atual.semAr = rng:NextNumber() < math.min(AP.BLEFE_AR_MAIS * n, AP.BLEFE_AR_MAX)
		atual.proxEstalo = os.clock() + rng:NextNumber(1.6, 2.9)
		vig.estado = "Vigilia"
		efeito:Fire(atual.porta, "estalo")
		efeito:Fire(atual.porta, "sombra")
		if not atual.semAr then efeito:Fire(atual.porta, "respirar") end
		ctx.registrar(atual.semAr and "VIGILIA_SEM_AR" or "VIGILIA")
	end

	local function chegar(frenesi)
		marcarTrancada(atual.porta)
		contarHabitoTranca(atual.porta)
		local furioso = os.clock() < (viuTrancar[atual.porta] or 0)
		local frustrado = frustradoAgora()
		local tr = trancasHabito()
		local urgente = atual.correndo or frenesi or furioso or frustrado

		local alt, altLonge = encontrarAlternativa(atual.porta, atual.destinoFinal or interior(atual.porta), urgente)
		if alt and not atual.arrombarDireto then
			efeito:Fire(atual.porta, "estalo")
			viuTrancar[atual.porta] = nil
			iniciarFlanco(atual.porta, alt, urgente)
			return
		end

		vig.vistas += 1
		ctx.monstro:SetAttribute("PortasTrancadasVistas", vig.vistas)
		local chance = math.min(V.CHANCE + AP.CHANCE_MAIS * (vig.vistas - 1) + tr * 0.06, 0.98)
		if frustrado then chance = math.min(chance + 0.30, 0.99) end
		viuTrancar[atual.porta] = nil

		-- se a 2ª porta for longe demais, já arromba direto sem cruzar o mapa ou ficar parado em vigília
		if frenesi or atual.arrombarDireto or (altLonge and ROTA_ALT.ARROMBAR_SE_LONGE)
			or (frustrado and tr >= 4 and rng:NextNumber() < math.min(0.18 + tr * 0.06, 0.55)) then
			arrombar(frenesi)
		elseif furioso then
			if VIU.MODO == "vigilia" and tr < 5 then
				iniciarVigilia(math.min(V.CHEIA - 10, VIU.IRRITACAO + tr * 4))
			else
				arrombar(false)
			end
		elseif rng:NextNumber() < chance then
			local initIrr = math.min(V.CHEIA * 0.85, (frustrado and math.floor(V.MEDIA * 0.45 * math.min(math.max(nivelFrust(), 1), 2)) or 0) + tr * 5)
			iniciarVigilia(initIrr > 0 and initIrr or nil)
		else
			ctx.registrar("DESISTIU_PORTA")
			terminar()
		end
	end

	function vig.ouvir(b)
		if not atual or (atual.fase ~= "vigilia" and atual.fase ~= "espiar") or b.tipo == "ambiente" then return end
		if b.tipo == "respiracao" and b.nivel < 5 then return end -- só irrita porta se o ofego estiver extremo
		if not pronta(atual.porta) then return end
		local c, d = centro(atual.porta), dentro(atual.porta)
		local rel = b.pos - c
		local dist = rel.Magnitude
		if rel:Dot(d) < -0.5 then
			if b.tipo ~= "TrancaPorta" and b.nivel >= 7 and dist <= 16 then
				vig.cancelar()
				ctx.registrar("DISTRAIDO_ATRAS")
			end
			return
		end
		if dist > math.min(V.ALCANCE_SOM, b.nivel * cfg.AUDICAO.STUDS_POR_BLOCO) then return end
		local agora, chave = os.clock(), b.fonteId .. "|" .. b.tipo
		local ferrolho = b.tipo == "TrancaPorta"
		if agora - (atual.ultimo[chave] or 0) < (ferrolho and 0.45 or V.INTERVALO) then return end
		atual.ultimo[chave] = agora
		local nivel = math.clamp(math.floor(b.nivel), 1, 10)
		local ganho = nivel >= V.PICO_FORTE and V.CHEIA or (V.GANHO[nivel] or V.GANHO[#V.GANHO]) * atual.sensivel
		if ferrolho and dist <= FE.COLADO and (root.Position - c).Magnitude <= FE.COLADO then ganho = FE.BONUS end
		atual.irritacao = math.min(V.CHEIA, atual.irritacao + ganho)
	end

	local function espiouAlguem(porta)
		local lado = dentro(porta)
		local olho = centro(porta) + lado * 0.6 + Vector3.new(0, -0.9, 0)
		for _, p in Players:GetPlayers() do
			local char = p.Character
			if not ctx.vivo(char) or ctx.camuflado(char) then continue end
			local pos = char.HumanoidRootPart.Position
			local d = pos - olho
			if (pos - centro(porta)):Dot(lado) < 0.3 then continue end
			if char:GetAttribute("EspiandoPorta") == porta.Name then return true end
			local pd = plano(d)
			if pd.Magnitude > E.ALCANCE or (pd.Magnitude > 0.01 and pd.Unit:Dot(lado) < math.cos(math.rad(E.ANGULO))) then continue end
			for _, nome in { "Head", "UpperTorso", "Torso" } do
				local parte = char:FindFirstChild(nome)
				if parte and not workspace:Raycast(olho, parte.Position - olho, ctx.solido) then return true end
			end
		end
		return false
	end

	function vig.passo(dt, mult, frenesi)
		local a = atual
		if not a then return end
		local agora = os.clock()

		if a.fase == "flanquear" then
			if a.portaAlt and pronta(a.portaAlt) and a.portaAlt:GetAttribute("Trancada") and not a.portaAlt:GetAttribute("Quebrada") then
				marcarTrancada(a.portaAlt)
				contarHabitoTranca(a.portaAlt)
				local novaAlt, altLonge = encontrarAlternativa(a.portaAlt, a.destinoFinal, a.correndo or frustradoAgora())
				if novaAlt and (a.tentativas or 0) < 2 then
					a.porta = a.portaAlt
					a.portaAlt = novaAlt.porta
					a.no = { pos = novaAlt.pos }
					a.ate = agora + 16
					a.tentativas = (a.tentativas or 0) + 1
					ctx.monstro:SetAttribute("RotaAlternativa", novaAlt.porta and novaAlt.porta.Name or "caminho_livre")
					ctx.registrar("ROTA_ALTERNATIVA_2")
					return
				else
					a.porta = a.portaAlt
					a.portaAlt = nil
					a.fase = "indo"
					a.arrombarDireto = (altLonge and ROTA_ALT.ARROMBAR_SE_LONGE) or true
					a.alinharInicio = nil
					a.no = { pos = pontoFrentePorta(a.porta) }
					a.ate = agora + 15
					vig.estado = "IndoPorta"
					ctx.monstro:SetAttribute("RotaAlternativa", "")
					return
				end
			end

			hum.WalkSpeed = (a.correndo or frustradoAgora()) and (M.PERSEGUICAO * math.max(mult, 0.9)) or (M.PATRULHA * mult)
			local r = ctx.navegar(a.no, 0.3)
			if atual ~= a then return end
			if r == "chegou" then
				local alvo = a.destinoFinal or a.no.pos
				local pOrigem = a.portaAlt or a.porta
				local motivo = (a.correndo and "sala") or (frustradoAgora() and "frustrada") or "sala"
				vig.cancelar()
				ctx.buscar(alvo, pOrigem, motivo)
			elseif r == "falhou" or os.clock() > a.ate then
				local novaAlt, altLonge = encontrarAlternativa(a.portaAlt or a.porta, a.destinoFinal, a.correndo or frustradoAgora())
				if novaAlt and (a.tentativas or 0) < 2 then
					a.portaAlt = novaAlt.porta
					a.no = { pos = novaAlt.pos }
					a.ate = os.clock() + 15
					a.tentativas = (a.tentativas or 0) + 1
					ctx.monstro:SetAttribute("RotaAlternativa", novaAlt.porta and novaAlt.porta.Name or "caminho_livre")
				elseif altLonge and ROTA_ALT.ARROMBAR_SE_LONGE and a.porta and pronta(a.porta) and a.porta:GetAttribute("Trancada") and not a.porta:GetAttribute("Quebrada") then
					a.portaAlt = nil
					a.fase = "indo"
					a.arrombarDireto = true
					a.alinharInicio = nil
					a.no = { pos = pontoFrentePorta(a.porta) }
					a.ate = os.clock() + 15
					vig.estado = "IndoPorta"
					ctx.monstro:SetAttribute("RotaAlternativa", "")
				else
					terminar()
				end
			end
			return
		end

		local porta = a.porta
		if not porta or not porta.Parent or not pronta(porta) or porta:GetAttribute("Quebrada") then vig.cancelar(); return end
		if porta:GetAttribute("Trancada") then a.destrancada = nil
		elseif not a.destrancada then a.destrancada = agora end
		if a.destrancada and (porta:GetAttribute("Aberta") or a.fase == "arrombar" or a.fase == "indo" or agora - a.destrancada >= FE.ESPERA_ENTRAR) then
			local alvo = interior(porta)
			local interrompeu = a.fase == "arrombar"
			local motivo = (a.correndo or interrompeu) and "sala" or (frustradoAgora() and "frustrada" or "sala")
			vig.cancelar()
			if interrompeu then ctx.registrar("ARROMBAR_INTERROMPIDO") end
			ctx.buscar(alvo, porta, motivo)
			return
		end

		if a.fase == "indo" then
			hum.WalkSpeed = (a.correndo and M.PERSEGUICAO or M.PATRULHA) * mult
			local distCentro = plano(centro(porta) - root.Position).Magnitude
			local distNo = plano(a.no.pos - root.Position).Magnitude
			if distCentro <= 6.2 and distNo <= 3.6 then
				a.alinharInicio = a.alinharInicio or agora
				hum:MoveTo(a.no.pos)
				if distNo <= 1.8 or agora - a.alinharInicio > 0.9 then
					chegar(frenesi)
				end
				return
			end
			a.alinharInicio = nil
			local r = ctx.navegar(a.no, 0.5)
			if atual ~= a then return end
			if r == "chegou" then
				chegar(frenesi)
			elseif r == "falhou" then
				if distCentro <= 6.5 then
					chegar(frenesi)
				else
					terminar()
				end
			elseif os.clock() > a.ate then
				terminar()
			end
			return
		end

		hum.WalkSpeed = 0
		hum:MoveTo(root.Position)
		local alvoOlhar = noChao(centro(porta))
		if (alvoOlhar - root.Position).Magnitude > 0.1 then
			root.CFrame = CFrame.lookAt(root.Position, alvoOlhar)
		end

		if a.fase == "arrombar" then
			if agora < a.prox then return end
			a.faltam -= 1
			a.prox = agora + a.passo
			if a.faltam > 0 then
				efeito:Fire(porta, "golpe")
			else
				horaAcaoMonstro[porta] = os.clock()
				efeito:Fire(porta, "quebrar")
				if ctx.aoQuebrarPorta then
					ctx.aoQuebrarPorta(porta)
				end
				local alvo = interior(porta)
				vig.cancelar()
				ctx.buscar(alvo, porta, "sala")
			end
			return
		end

		if frenesi then arrombar(true); return end

		if a.fase == "espiar" then
			if agora >= a.fimEspiar - E.DURACAO + E.REACAO and espiouAlguem(porta) then
				ctx.alertar()
				efeito:Fire(porta, "viu")
				arrombar(false)
			elseif agora >= a.fimEspiar then
				efeito:Fire(porta, "olho_fora")
				a.fase, vig.estado = "vigilia", "Vigilia"
				a.fim = math.max(a.fim, agora + 2)
			end
			return
		end

		a.irritacao = math.max(0, a.irritacao - V.DECAI * dt)
		ctx.monstro:SetAttribute("Irritacao", math.floor(a.irritacao))
		if a.irritacao >= V.CHEIA - V.DECAI * 0.2 then
			arrombar(false)
		elseif a.irritacao >= V.MEDIA and not a.decidiu then
			a.decidiu = true
			if rng:NextNumber() < V.CHANCE_ESPIAR then
				a.fase, vig.estado = "espiar", "EspiarDeVolta"
				a.fimEspiar = agora + E.DURACAO
				efeito:Fire(porta, "olho")
				ctx.registrar("ESPIAR")
			end
		elseif agora > a.fim then
			terminar()
		elseif agora > a.proxEstalo then
			a.proxEstalo = agora + rng:NextNumber(1.8, 3.2)
			efeito:Fire(porta, "estalo")
		end
	end

	---------------- MEMÓRIA DE AMBIENTE
	function vig.monstroAbriu(porta)
		ultimaSituacao[porta] = "Aberta"
		horaAcaoMonstro[porta] = os.clock()
	end
	function vig.monstroFechou(porta)
		ultimaSituacao[porta] = "Fechada"
		horaAcaoMonstro[porta] = os.clock()
	end

	function vig.portaVigiada()
		return atual and (atual.fase == "vigilia" or atual.fase == "espiar") and atual.porta or nil
	end

	function vig.viuTrancar(porta)
		if not pronta(porta) or porta:GetAttribute("Quebrada") then return end
		viuTrancar[porta] = os.clock() + VIU.VALE
		marcarTrancada(porta)
		contarHabitoTranca(porta)
		espera[porta] = nil
		if atual and atual.porta == porta then
			if atual.fase == "indo" then
				atual.correndo = true
				atual.ate = os.clock() + VIU.VALE
			elseif atual.fase == "vigilia" or atual.fase == "espiar" then
				viuTrancar[porta] = nil
				local alt, altLonge = encontrarAlternativa(porta, interior(porta), true)
				if alt then
					efeito:Fire(porta, "estalo")
					iniciarFlanco(porta, alt, true)
					return
				end
				if (altLonge and ROTA_ALT.ARROMBAR_SE_LONGE) or VIU.MODO ~= "vigilia" or trancasHabito() >= 5 then
					arrombar(false)
				else
					atual.irritacao = math.max(atual.irritacao, VIU.IRRITACAO)
					atual.decidiu = true
				end
			end
			return
		end
		vig.cancelar()
		ctx.desistir()
		local alt, altLonge = encontrarAlternativa(porta, interior(porta), true)
		if alt and (centro(porta) - root.Position).Magnitude <= 8 then
			efeito:Fire(porta, "estalo")
			iniciarFlanco(porta, alt, true)
			ctx.registrar("VIU_TRANCAR_FLANCO")
			return
		end
		atual = {
			porta = porta, fase = "indo", correndo = true,
			arrombarDireto = altLonge and ROTA_ALT.ARROMBAR_SE_LONGE or false,
			destinoFinal = interior(porta),
			ate = os.clock() + VIU.VALE,
			no = { pos = pontoFrentePorta(porta) },
		}
		vig.estado = "IndoPorta"
		ctx.registrar("VIU_TRANCAR")
	end

	function vig.lembrar()
		local agora = os.clock()
		if agora - horaMemoria < MEM.INTERVALO then return nil end
		horaMemoria = agora
		local mudou, pontoSala = nil, nil
		for _, porta in portas:GetChildren() do
			if not pronta(porta) or porta:GetAttribute("Quebrada") then continue end
			local estado = porta:GetAttribute("Aberta") and "Aberta" or "Fechada"
			if ultimaSituacao[porta] == nil then
				ultimaSituacao[porta] = estado
				continue
			end
			if estado == ultimaSituacao[porta] then continue end
			if porta:GetAttribute("UltimaAcaoPor") == "Monstro" or agora - (horaAcaoMonstro[porta] or -999) < 0.6 then
				ultimaSituacao[porta] = estado
				continue
			end
			if mudou then continue end
			local d = centro(porta) - root.Position
			if d.Magnitude > MEM.VE then continue end
			if d.Magnitude > MEM.PERTO then
				local pd = plano(d)
				if pd.Magnitude > 0.01 and root.CFrame.LookVector:Dot(pd.Unit) < math.cos(math.rad(M.ANGULO)) then continue end
				local olho = root.Position + Vector3.new(0, 3, 0)
				local hit = workspace:Raycast(olho, centro(porta) - olho, ctx.solido)
				if hit and not hit.Instance:IsDescendantOf(porta) then continue end
			end
			ultimaSituacao[porta] = estado
			mudou, pontoSala = porta, interior(porta)
		end
		return mudou, pontoSala
	end

	return vig
end