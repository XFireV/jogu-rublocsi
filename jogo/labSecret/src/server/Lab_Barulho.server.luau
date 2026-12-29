-- Lab_Barulho: calcula o barulho de cada jogador (0 a 10 blocos) e avisa o monstro
local Players = game:GetService("Players")
local SSS = game:GetService("ServerScriptService")
local RS = game:GetService("ReplicatedStorage")
local cfg = require(RS:WaitForChild("Lab_ConfigIA"))
local B, MIC, OF = cfg.BARULHO, cfg.MIC, cfg.OFEGANTE
local VOZ_MULT = B.VOZ_MULT or 0.5 -- fração da voz somada quando há outra ação junto
local MIC_GRITO = (cfg.AUDICAO and cfg.AUDICAO.MIC_GRITO) or 7
local audio = RS:WaitForChild("Audio")
local acao = SSS:WaitForChild("BarulhoAcao")
local noMapa = SSS:WaitForChild("BarulhoNoMapa")

local dados = {}
local function dadosDe(player)
	dados[player] = dados[player] or { mic = 0, micHora = 0, picos = {}, barra = 0, noAr = false, correndo = 0, ofegaAte = 0 }
	return dados[player]
end

-- barulho curto de uma ação (pular, pegar ou usar item)
local function pico(player, nivel, tipo)
	dadosDe(player).picos[tipo or "usar_item"] = { nivel = nivel, ate = os.clock() + B.DURA_PICO }
end
acao.Event:Connect(pico)

-- volume do microfone enviado pelo cliente (0 a 10), com limite de envio
audio.VolumeMic.OnServerEvent:Connect(function(player, nivel)
	if type(nivel) ~= "number" or nivel ~= nivel then return end
	local d = dadosDe(player)
	local passou = os.clock() - d.micHora
	if passou < MIC.ENVIO / 2 then return end
	local anterior = passou < MIC.VALIDADE and d.mic or 0
	d.mic, d.micHora = math.min(math.clamp(math.floor(nivel), 0, 10), anterior + MIC.SUBIDA_MAX), os.clock()
end)

audio.Agachar.OnServerEvent:Connect(function(player, sim)
	if player.Character then player.Character:SetAttribute("Agachado", sim == true) end
end)

-- inclinar o tronco (no servidor, para o monstro enxergar a parte exposta)
local I = cfg.INCLINAR
audio.Inclinar.OnServerEvent:Connect(function(player, lado)
	if type(lado) ~= "number" or lado ~= lado then return end
	lado = math.clamp(lado, -1, 1)
	local char = player.Character
	local tronco = char and char:FindFirstChild("UpperTorso")
	local cintura = tronco and tronco:FindFirstChild("Waist")
	if not cintura then return end
	-- avatar novo usa AnimationConstraint (gira o Attachment0); o antigo usa Motor6D (C0)
	local alvo, prop = cintura, "C0"
	if cintura:IsA("AnimationConstraint") then alvo, prop = cintura.Attachment0, "CFrame" end
	if not alvo then return end
	local base = alvo:GetAttribute("Base") or alvo[prop]
	alvo:SetAttribute("Base", base)
	game:GetService("TweenService"):Create(alvo, TweenInfo.new(I.TEMPO), {
		[prop] = CFrame.new(lado * I.CORPO_LADO, 0, 0) * base * CFrame.Angles(0, 0, math.rad(-I.ANGULO_CORPO * lado)),
	}):Play()
end)

Players.PlayerRemoving:Connect(function(player) dados[player] = nil end)

-- pulo: conferido a cada quadro porque a subida dura só uma fração de segundo
game:GetService("RunService").Heartbeat:Connect(function()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local subindo = root.AssemblyLinearVelocity.Y > 20 -- studs/s para cima
			local d = dadosDe(player)
			if subindo and not d.noAr then pico(player, B.PULO, "pulo") end
			d.noAr = subindo
		end
	end
end)

while true do
	local dt = task.wait(0.1)
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local d = dadosDe(player)
		local nivel = 0
		if hum and root and hum.Health > 0 then
			local id, agora = tostring(player.UserId), os.clock()
			local eventos = {}
			local maiorAcao, tipoAcao = 0, nil
			local micNivel = 0

			local function registrarAcao(tipo, n)
				if n <= 0 then return end
				table.insert(eventos, { tipo = tipo, nivel = n })
				if n > maiorAcao then
					maiorAcao, tipoAcao = n, tipo
				end
			end

			local vel = root.AssemblyLinearVelocity
			local rapidez = Vector3.new(vel.X, 0, vel.Z).Magnitude
			local corre = false
			if rapidez > 2 then
				local limite = B.LIMITE_CORRIDA
				if workspace:GetServerTimeNow() < (char:GetAttribute("BoostAte") or 0) then limite += cfg.JOGADOR.BONUS_ENERGETICO end
				if char:GetAttribute("Agachado") then
					registrarAcao("agachado", B.AGACHADO)
				elseif rapidez > limite then
					corre = true
					registrarAcao("correr", B.CORRER)
				else
					registrarAcao("andar", B.ANDAR)
				end
			end
			-- respiração ofegante depois de correr bastante
			if corre then
				d.correndo += dt
				d.ofegaAte = 0
			else
				if cfg.DESAFIO.RESPIRACAO and d.correndo >= OF.CORRIDA_MIN then d.ofegaAte = agora + OF.DURA end
				d.correndo = 0
				if agora < d.ofegaAte and not char:GetAttribute("PrendendoAr") then registrarAcao("ofegante", OF.NIVEL) end
			end
			for tipo, p in d.picos do
				if agora < p.ate then registrarAcao(tipo, p.nivel) else d.picos[tipo] = nil end
			end
			if agora - d.micHora < MIC.VALIDADE and d.mic > 0 then
				micNivel = d.mic
			end

			-- combina ação + voz: ex. correr (5) + mic (3) = floor(5 + 3 * 0.5) = 6
			local combinado = math.max(maiorAcao, micNivel)
			local tipoUpgrade = nil
			if maiorAcao > 0 and micNivel > 0 then
				combinado = math.min(10, math.max(micNivel, math.floor(maiorAcao + micNivel * VOZ_MULT)))
				if combinado > maiorAcao and combinado > micNivel then
					tipoUpgrade = (micNivel >= MIC_GRITO or micNivel > maiorAcao) and "mic" or tipoAcao
				end
			end

			local jaUpgradou = false
			for _, ev in eventos do
				local n = ev.nivel
				if not jaUpgradou and tipoUpgrade == ev.tipo and n == maiorAcao then
					n = combinado
					jaUpgradou = true
				end
				noMapa:Fire(root.Position, n, id, ev.tipo)
			end
			if micNivel > 0 then
				local nMic = (tipoUpgrade == "mic") and combinado or micNivel
				noMapa:Fire(root.Position, nMic, id, "mic")
			end
			nivel = combinado
		else
			d.correndo, d.ofegaAte, d.picos, d.mic = 0, 0, {}, 0
		end
		d.barra = nivel >= d.barra and nivel or math.max(nivel, d.barra - B.QUEDA * dt)
		player:SetAttribute("Barulho", math.ceil(d.barra - 0.05))
	end
end