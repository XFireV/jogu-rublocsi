-- Lab_Comportamento: frustração/Tenso, patrulha imprevisível e portas
-- Não usa ossos nem animações: só gira o HumanoidRootPart. Para animar o modelo final,
-- ouça o atributo "SubEstado" do monstro: Frustrado, Tenso, Varrendo, OlhandoAtras, Escutando.
local Players = game:GetService("Players")
local SSS = game:GetService("ServerScriptService")
local cfg = require(game:GetService("ReplicatedStorage"):WaitForChild("Lab_ConfigIA"))
local FR, TE, PA, PO, VIU = cfg.FRUSTRACAO, cfg.TENSO, cfg.PATRULHA, cfg.PORTA, cfg.VIU

local function plano(v) return Vector3.new(v.X, 0, v.Z) end

-- respeita rotação e altura (múltiplos andares)
local function dentroDaArea(a, pos)
	local lp = a.CFrame:PointToObjectSpace(pos)
	local s = a.Size / 2
	return math.abs(lp.X) <= s.X and math.abs(lp.Z) <= s.Z and math.abs(lp.Y) <= s.Y + 4
end

-- ctx: monstro, hum, root, areas, pontos, portas, solido, pontoNaSala, calor, fechou, ultimaVista, viuTrancar
return function(ctx)
	local root, hum, rng = ctx.root, ctx.hum, Random.new()
	local fecharEvento = SSS:WaitForChild("FecharPorta")
	local comp = {}
	local frustraAte, tensoAte = 0, 0
	local gesto: any = nil
	local lados, fechar = {}, {}
	local olharDepois: number? = nil
	local agora0 = os.clock()
	local proxEscuta = agora0 + rng:NextNumber(PA.ESCUTA_MIN, PA.ESCUTA_MAX)
	local proxChecagem, olharLiberado = agora0 + 3, agora0 + 8

	---------------- ZONAS (salas e pontos) e há quanto tempo foram visitadas
	local zonas = {}
	for _, a in ctx.areas do
		table.insert(zonas, { area = a, pos = a.Position, visita = agora0 - PA.ESQUECE_MAX })
	end
	for _, p in ctx.pontos do
		local abertos = 0
		for _, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			if not workspace:Raycast(p.Position, dir * 14, ctx.solido) then abertos += 1 end
		end
		table.insert(zonas, { pos = p.Position, visita = agora0 - PA.ESQUECE_MAX, cruzamento = abertos >= 3, proxVarredura = 0 })
	end

	local function naSala(pos)
		for _, a in ctx.areas do
			if dentroDaArea(a, pos) then return true end
		end
		return false
	end

	---------------- FRUSTRAÇÃO -> TENSO
	function comp.modo()
		local agora = os.clock()
		return agora < frustraAte and "Frustrado" or agora < tensoAte and "Tenso" or ""
	end

	function comp.perdeu(duracaoCaca)
		if duracaoCaca < FR.PERSEGUICAO_MIN then return end
		frustraAte = os.clock() + rng:NextNumber(FR.DURA_MIN, FR.DURA_MAX)
		tensoAte = frustraAte + rng:NextNumber(TE.DURA_MIN, TE.DURA_MAX)
		gesto = nil
	end

	function comp.acalmar() frustraAte, tensoAte = 0, 0 end

	function comp.velocidade()
		local m = comp.modo()
		return m == "Frustrado" and FR.VEL or m == "Tenso" and TE.VEL or 1
	end

	function comp.ouvido(nivel) -- sensibilidade extra da audição
		local m = 1
		if gesto and gesto.tipo == "Escutando" then m *= PA.ESCUTA_OUVIDO end
		if comp.modo() == "Tenso" and nivel <= TE.BARRAS_ATE then m *= TE.OUVIDO end
		return m
	end

	---------------- DESTINO DE PATRULHA: área esquecida pesa mais
	function comp.destino()
		local agora = os.clock()
		local querSala = rng:NextNumber() < cfg.SALAS.CHANCE_PATRULHA
		local opcoes, total = {}, 0
		for _, z in zonas do
			if (z.area ~= nil) ~= querSala or (z.pos - root.Position).Magnitude < 20 then continue end
			local peso = (math.min(agora - z.visita, PA.ESQUECE_MAX) / PA.ESQUECE_MAX + 0.05) ^ PA.ESQUECE_PESO
			if z.area then peso *= 1 + math.min(ctx.calor(z.area), 30) / 60 end -- onde o jogador fica
			total += peso
			table.insert(opcoes, { z = z, ate = total })
		end
		if total == 0 then return nil end
		local sorteio = rng:NextNumber(0, total)
		for _, o in opcoes do
			if sorteio <= o.ate then
				if o.z.area then
					o.z.visita = agora - PA.ESQUECE_MAX * 0.5 -- não insiste se não conseguir entrar
					return ctx.pontoNaSala(o.z.area)
				end
				return o.z.pos
			end
		end
		return nil
	end

	---------------- GESTOS (param, giram o olhar e retomam a mesma rota)
	local function comecar(tipo, duracao, angulo)
		gesto = { tipo = tipo, ini = os.clock(), dur = duracao, angulo = angulo or 0, base = root.CFrame - root.CFrame.Position }
		ctx.monstro:SetAttribute("SubEstado", tipo)
	end

	function comp.cancelarGesto() gesto, olharDepois = nil, nil end

	-- true = o monstro está parado fazendo um gesto
	function comp.gesto(estado, frenesi)
		local agora = os.clock()
		if frenesi or comp.modo() == "Frustrado" then
			gesto = nil
			return false
		end
		if gesto then
			local t = (agora - gesto.ini) / gesto.dur
			if t >= 1 then
				root.CFrame = CFrame.new(root.Position) * gesto.base
				gesto = nil
				return false
			end
			local graus = 0
			if gesto.tipo == "Varrendo" then -- esquerda, centro, direita
				graus = t < 0.33 and gesto.angulo or t < 0.66 and 0 or -gesto.angulo
			elseif gesto.tipo == "OlhandoAtras" then
				graus = math.min(t * 4, 1) * 180
			end
			hum.WalkSpeed = 0
			hum:MoveTo(root.Position)
			root.CFrame = CFrame.new(root.Position) * gesto.base * CFrame.Angles(0, math.rad(graus), 0)
			return true
		end

		local tenso = comp.modo() == "Tenso"
		for _, z in zonas do
			if z.cruzamento and agora >= z.proxVarredura and plano(z.pos - root.Position).Magnitude < 6 then
				z.proxVarredura = agora + PA.CRUZ_ESPERA * (tenso and 0.5 or 1)
				comecar("Varrendo", PA.CRUZ_TEMPO, PA.CRUZ_ANGULO * (tenso and 1.3 or 1))
				return true
			end
		end
		if estado ~= "Patrulha" then return false end
		if olharDepois and agora >= olharDepois then
			olharDepois = nil
			comecar("OlhandoAtras", rng:NextNumber(PA.OLHAR_MIN, PA.OLHAR_MAX))
			return true
		end
		if agora >= proxEscuta then
			proxEscuta = agora + rng:NextNumber(PA.ESCUTA_MIN, PA.ESCUTA_MAX)
			if rng:NextNumber() < PA.ESCUTA_CHANCE then
				comecar("Escutando", rng:NextNumber(PA.ESCUTA_DURA_MIN, PA.ESCUTA_DURA_MAX))
				return true
			end
		end
		if agora >= proxChecagem then
			proxChecagem = agora + 3
			if agora >= olharLiberado and not naSala(root.Position) and rng:NextNumber() < PA.OLHAR_CHANCE then
				olharLiberado = agora + PA.OLHAR_ESPERA
				comecar("OlhandoAtras", rng:NextNumber(PA.OLHAR_MIN, PA.OLHAR_MAX))
				return true
			end
		end
		return false
	end

	---------------- A CADA QUADRO: visitas e fechar porta atrás de si
	local function jogadorNaPorta(centro)
		for _, p in Players:GetPlayers() do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - centro).Magnitude < 5 then return true end
		end
		return false
	end

	function comp.passo(estado, frenesi)
		local agora = os.clock()
		for _, z in zonas do
			local dentro = z.area and dentroDaArea(z.area, root.Position)
			if dentro or (not z.area and plano(z.pos - root.Position).Magnitude < PA.VISITA_RAIO) then z.visita = agora end
		end

		local calmo = (estado == "Patrulha" or estado == "BuscaAtiva") and not frenesi and comp.modo() ~= "Frustrado"
		for _, porta in ctx.portas:GetChildren() do
			if porta:GetAttribute("Quebrada") then continue end
			local cf, ladoDentro, folha = porta:GetAttribute("Fechada"), porta:GetAttribute("LadoDentro"), porta.PrimaryPart
			if not cf or not ladoDentro or not folha then continue end
			local rel = root.Position - cf.Position
			local prof = rel:Dot(ladoDentro)
			if math.abs(rel:Dot(cf.RightVector)) < folha.Size.X / 2 + 1.5 and math.abs(prof) < 7 then
				local lado = prof > 0 and 1 or -1
				if lados[porta] and lados[porta] ~= lado and porta:GetAttribute("Aberta") and calmo then -- atravessou
					if rng:NextNumber() < PO.CHANCE_FECHAR then fechar[porta] = agora + 6 end
					if agora >= olharLiberado and rng:NextNumber() < PA.OLHAR_PORTA_CHANCE then
						olharLiberado = agora + PA.OLHAR_ESPERA
						olharDepois = agora + 0.8
					end
				end
				lados[porta] = lado
			elseif not fechar[porta] then
				lados[porta] = nil
			end
			if fechar[porta] then
				if agora > fechar[porta] or not calmo then
					fechar[porta] = nil
				elseif math.abs(prof) >= PO.FECHAR_DIST and porta:GetAttribute("Aberta") and not porta:GetAttribute("Movendo") and not jogadorNaPorta(cf.Position) then
					fechar[porta] = nil
					fecharEvento:Fire(porta)
				end
			end
		end
		ctx.monstro:SetAttribute("SubEstado", gesto and gesto.tipo or comp.modo())
	end

	---------------- "VI VOCÊ ENTRAR E TRANCAR" (inclui portas carregadas depois)
	local conectadas = {}
	local function conectarPorta(porta)
		if conectadas[porta] or not porta:IsA("Model") then return end
		conectadas[porta] = true
		porta:GetAttributeChangedSignal("Trancada"):Connect(function()
			if not porta:GetAttribute("Trancada") then return end
			local cf = porta:GetAttribute("Fechada")
			if not cf then return end
			local hora, pos = ctx.ultimaVista()
			local centro = cf.Position
			if os.clock() - hora > VIU.JANELA or (pos - centro).Magnitude > VIU.DIST_PORTA then return end
			local d = centro - root.Position
			if d.Magnitude > VIU.ALCANCE then return end
			local pd = plano(d)
			if d.Magnitude > 10 and pd.Magnitude > 0.01 and root.CFrame.LookVector:Dot(pd.Unit) < math.cos(math.rad(cfg.MONSTRO.ANGULO)) then return end
			local olho = root.Position + Vector3.new(0, 3, 0)
			local hit = workspace:Raycast(olho, centro - olho, ctx.solido)
			if hit and not hit.Instance:IsDescendantOf(porta) then return end
			ctx.viuTrancar(porta)
		end)
	end
	for _, porta in ctx.portas:GetChildren() do conectarPorta(porta) end
	ctx.portas.ChildAdded:Connect(conectarPorta)

	return comp
end