-- Lab_Estamina: estamina, pânico, escuridão, fôlego (V) e minigame de resistência
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local cfg = require(RS:WaitForChild("Lab_ConfigIA"))
local C, G, F = cfg.ESTAMINA, cfg.MINIGAME, cfg.FOLEGO
local barulho = SSS:WaitForChild("BarulhoAcao")
local remotos = RS:WaitForChild("Estamina")
local lab = workspace:WaitForChild("LaboratorioSecreto")
local monstro = lab:WaitForChild("Monstro")

local paredes = {}
for _, p in lab.Estrutura:GetDescendants() do
	if p:IsA("BasePart") and p.Name == "Parede" then table.insert(paredes, p) end
end
table.insert(paredes, lab:WaitForChild("Portas"))
local barreira = RaycastParams.new()
barreira.FilterType = Enum.RaycastFilterType.Include
barreira.FilterDescendantsInstances = paredes

local luzes = {}
for _, d in lab:GetDescendants() do
	if d:IsA("Light") and not d:IsDescendantOf(monstro) and not d:FindFirstAncestor("Consumiveis") then
		table.insert(luzes, d)
	end
end

local TETO_LUZ = math.max(cfg.VISAO.LUZ.CLARO, C.ESCURO_LIMIAR)
-- luz no ponto: soma das lâmpadas acesas, perto e sem parede no meio
local function iluminacao(pos)
	local soma = 0
	for _, l in luzes do
		if not l.Enabled or l.Brightness <= 0 then continue end
		local dono = l.Parent
		local origem = dono:IsA("Attachment") and dono.WorldPosition or dono.Position
		local d = (origem - pos).Magnitude
		local alcance = l:GetAttribute("AlcanceLogico") or l.Range -- o visual muda sem afetar o jogo
		if d >= alcance then continue end
		if not workspace:Raycast(pos, origem - pos, barreira) then
			soma += (l:GetAttribute("BrilhoLogico") or l.Brightness) * (1 - d / alcance)
			if soma >= TETO_LUZ then break end
		end
	end
	return soma
end

local dados = {}
local function novo()
	return { est = 100, folego = 100, parado = 0, exaustoAte = 0, imuneAte = 0, mini = nil, segurando = false,
		arEspera = 0, noAr = false, escuro = false, horaLuz = 0, boost = 0 }
end

local function soltarAr(player, d)
	d.segurando = false
	if player.Character then player.Character:SetAttribute("PrendendoAr", false) end
end

local function preparar(player)
	local function renascer()
		dados[player] = novo()
		player:SetAttribute("Minigame", false)
		player:SetAttribute("ExaustoAte", 0)
	end
	renascer()
	player.CharacterAdded:Connect(renascer)
end
Players.PlayerAdded:Connect(preparar)
for _, p in Players:GetPlayers() do preparar(p) end
Players.PlayerRemoving:Connect(function(p) dados[p] = nil end)

local function exaurir(player, d, duracao, lento, barras)
	d.mini = nil
	d.est = 0
	d.exaustoAte = os.clock() + duracao
	player:SetAttribute("Minigame", false)
	player:SetAttribute("ExaustoFator", 1 - lento)
	player:SetAttribute("ExaustoAte", workspace:GetServerTimeNow() + duracao)
	barulho:Fire(player, barras, "exaustao")
end

SSS:WaitForChild("GastarEstamina").Event:Connect(function(player, quanto)
	local d = dados[player]
	if d then d.est, d.parado = math.max(0, d.est - quanto), 0 end
end)

remotos:WaitForChild("Folego").OnServerEvent:Connect(function(player, segurar)
	local d = dados[player]
	if not d or not player.Character then return end
	if segurar == true and os.clock() >= d.arEspera and d.folego > 0 then
		d.segurando = true
		player.Character:SetAttribute("PrendendoAr", true)
	else
		soltarAr(player, d)
	end
end)

remotos:WaitForChild("Clique").OnServerEvent:Connect(function(player)
	local d = dados[player]
	local m = d and d.mini
	if m and m.fichas >= 1 then -- fichas limitam a CPS_MAX
		m.fichas -= 1
		m.barra = math.min(1, m.barra + G.GANHO)
	end
end)

while true do
	local dt = task.wait(0.1)
	for player, d in dados do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not hum or not root or hum.Health <= 0 then
			if d.mini then
				d.mini = nil
				player:SetAttribute("Minigame", false)
			end
			continue
		end
		local agora, servidor = os.clock(), workspace:GetServerTimeNow()
		local boostAte = char:GetAttribute("BoostAte") or 0
		local boost = servidor < boostAte
		if boost and boostAte ~= d.boost then -- tomou energético
			d.boost = boostAte
			d.est = math.min(100, d.est + C.ENERGETICO_RECARGA)
		end

		-- fôlego (V)
		if d.segurando then
			d.folego = math.max(0, d.folego - F.GASTO * dt)
			if d.folego <= 0 then
				soltarAr(player, d)
				d.arEspera = agora + F.ESPERA
				barulho:Fire(player, F.PUXADA_BARRAS, "puxada_de_ar")
				local som = Instance.new("Sound")
				som.SoundId, som.Volume, som.RollOffMaxDistance, som.Parent = "rbxassetid://9113585957", 1.2, 50, root
				som:Play()
				game:GetService("Debris"):AddItem(som, 4)
			end
		else
			d.folego = math.min(100, d.folego + F.VOLTA * dt)
		end

		if agora >= d.horaLuz then
			d.horaLuz = agora + 0.3
			local luz = iluminacao(root.Position + Vector3.new(0, 1, 0))
			d.escuro = luz < C.ESCURO_LIMIAR
			player:SetAttribute("Luz", math.floor(luz * 10) / 10)
		end

		local vel = root.AssemblyLinearVelocity
		local limite = cfg.BARULHO.LIMITE_CORRIDA + (boost and cfg.JOGADOR.BONUS_ENERGETICO or 0)
		local correndo = Vector3.new(vel.X, 0, vel.Z).Magnitude > limite
		local subindo = vel.Y > 20
		local pulou = subindo and not d.noAr
		d.noAr = subindo
		local perseguido = monstro:GetAttribute("Cacando") == tostring(player.UserId)

		if d.mini then
			local m = d.mini
			m.t += dt
			m.fichas = math.min(2.5, m.fichas + G.CPS_MAX * dt)
			m.barra -= (G.FORCA + G.FORCA_CRESCE * m.t) * dt
			m.semCaca = perseguido and 0 or m.semCaca + dt
			if m.semCaca > 1.2 then -- despistou: encerra sem castigo
				d.mini = nil
				d.est, d.imuneAte = C.RETORNO, agora + C.IMUNE
				player:SetAttribute("Minigame", false)
			elseif m.barra <= 0 then -- perdeu: castigo cresce com o tempo resistido
				local t = m.t
				exaurir(player, d,
					math.min(C.EXAUSTO_TEMPO + t * G.FATOR_DURACAO, G.DURACAO_MAX),
					math.min(C.EXAUSTO_LENTO + t * G.LENTO_MAIS, G.LENTO_MAX),
					math.min(C.EXAUSTO_BARRAS + math.floor(t / G.BARRAS_CADA), G.BARRAS_MAX))
			else
				player:SetAttribute("Luta", math.floor(m.barra * 100) / 100)
			end
		elseif d.exaustoAte > 0 then
			if agora >= d.exaustoAte then
				d.exaustoAte, d.est, d.imuneAte, d.parado = 0, C.RETORNO, agora + C.IMUNE, 0
			end
		else
			local mult = boost and C.ENERGETICO_DRENO or 1
			local gasto = correndo and C.CORRER * dt or 0
			if pulou then gasto += C.PULO end
			-- pânico: quanto mais perto do monstro, mais drena
			local mr = monstro.HumanoidRootPart
			local dist = (mr.Position - root.Position).Magnitude
			if dist < C.PANICO_RAIO then
				local taxa = C.PANICO_MAX * (1 - dist / C.PANICO_RAIO)
				if monstro:GetAttribute("Estado") == "frenesi" then taxa *= C.PANICO_FRENESI end
				local olho = mr.Position + Vector3.new(0, 2, 0)
				if workspace:Raycast(olho, root.Position - olho, barreira) then taxa *= C.PANICO_PAREDE end
				gasto += taxa * dt
			end
			gasto *= mult
			d.est = math.max(0, d.est - gasto)
			if d.escuro and d.est > C.ESCURO_PISO then
				d.est = math.max(C.ESCURO_PISO, d.est - C.ESCURO_GASTO * dt)
			end
			d.parado = gasto > 0 and 0 or d.parado + dt
			if not d.escuro and d.parado >= C.ATRASO then d.est = math.min(100, d.est + C.VOLTA * dt) end

			if d.est <= 0 and agora >= d.imuneAte then
				if perseguido then
					d.mini = { t = 0, barra = G.INICIO, fichas = 1, semCaca = 0 }
					player:SetAttribute("Luta", G.INICIO)
					player:SetAttribute("Minigame", true)
				else
					exaurir(player, d, C.EXAUSTO_TEMPO, C.EXAUSTO_LENTO, C.EXAUSTO_BARRAS)
				end
			end
		end

		player:SetAttribute("Estamina", math.floor(d.est + 0.5))
		player:SetAttribute("Folego", math.floor(d.folego + 0.5))
		player:SetAttribute("Escuro", d.escuro)
	end
end
