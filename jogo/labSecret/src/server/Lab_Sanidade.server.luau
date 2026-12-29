-- Lab_Sanidade: barra 0-100 (desce ao ver, perto, fugindo ou no escuro; recupera no claro/seguro)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local cfg = require(RS:WaitForChild("Lab_ConfigIA"))

local SAN = cfg.SANIDADE or {
	MAX = 100,
	ESCURO_LIMIAR = (cfg.ESTAMINA and cfg.ESTAMINA.ESCURO_LIMIAR) or 1.2, -- ajuste se sala acesa medir < 1.2
	VISAO_DIST = 65,          -- studs máximos para contar como "ver o monstro"
	PROX_DIST = 26,           -- studs para drenar só pela proximidade
	DRENO_VER = 6.5,          -- %/s olhando para o monstro (escala com proximidade)
	DRENO_PROX = 4.0,         -- %/s perto do monstro (mesmo atrás de parede)
	DRENO_FUGINDO = 3.5,      -- %/s enquanto o monstro estiver caçando/rastreando você
	DRENO_ESCURO = 1.8,       -- %/s no escuro
	DRENO_FRENESI_MULT = 1.35,-- multiplicador extra em frenesi
	DRENO_MAX = 14,           -- teto de perda somada (%/s)
	RECUPERA = 3.8,           -- %/s seguro e iluminado
	RECUPERA_ESPERA = 2.5,    -- segundos sem ameaça antes de voltar a subir
	LIMIAR_BAIXA = 50,
	LIMIAR_CRITICA = 25,
	PANICO_BARULHO = 4,       -- barras ao zerar (alerta o monstro próximo)
	PANICO_COOLDOWN = 8,
}

-- garante pasta e RemoteEvent sem precisar criar manualmente no Studio
local pastaRemotos = RS:FindFirstChild("Sanidade")
if not pastaRemotos then
	pastaRemotos = Instance.new("Folder")
	pastaRemotos.Name = "Sanidade"
	pastaRemotos.Parent = RS
end
local vendoRemoto = pastaRemotos:FindFirstChild("Vendo")
if not vendoRemoto then
	vendoRemoto = Instance.new("RemoteEvent")
	vendoRemoto.Name = "Vendo"
	vendoRemoto.Parent = pastaRemotos
end

local barulhoAcao = SSS:FindFirstChild("BarulhoAcao")
local lab = workspace:WaitForChild("LaboratorioSecreto")
local monstro = lab:WaitForChild("Monstro")

local solido = RaycastParams.new()
solido.FilterType = Enum.RaycastFilterType.Include
solido.RespectCanCollide = true
local function atualizarFiltro()
	local lista = {}
	for _, nome in { "Estrutura", "Decoracao", "Portas" } do
		local obj = lab:FindFirstChild(nome)
		if obj then table.insert(lista, obj) end
	end
	solido.FilterDescendantsInstances = lista
end
atualizarFiltro()

local dados = {} -- [player] = { valor, ultimaAmeaca, ultimoPanico, vendoCliente, vendoHora }
local recuperacaoPC = SSS:FindFirstChild("RecuperarSanidadePC")
if not (recuperacaoPC and recuperacaoPC:IsA("BindableEvent")) then
	recuperacaoPC = Instance.new("BindableEvent")
	recuperacaoPC.Name = "RecuperarSanidadePC"
	recuperacaoPC.Parent = SSS
end
recuperacaoPC.Event:Connect(function(posicao, raio, quantidade)
	if typeof(posicao) ~= "Vector3" or typeof(raio) ~= "number" or typeof(quantidade) ~= "number" then return end
	for _, player in Players:GetPlayers() do
		local d = dados[player]
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if d and root and root:IsA("BasePart") and (root.Position - posicao).Magnitude <= raio then
			d.valor = math.min(SAN.MAX, d.valor + math.clamp(quantidade, 0, 3))
		end
	end
end)

local function iniciarJogador(player)
	dados[player] = {
		valor = SAN.MAX,
		ultimaAmeaca = 0,
		ultimoPanico = 0,
		vendoCliente = false,
		vendoHora = 0,
	}
	player:SetAttribute("Sanidade", SAN.MAX)
	player:SetAttribute("SanidadeDescendo", false)
	player:SetAttribute("SanidadeBaixa", false)
	player:SetAttribute("SanidadeCritica", false)

	player.CharacterAdded:Connect(function()
		local d = dados[player]
		if not d then return end
		d.valor = SAN.MAX
		d.ultimaAmeaca = 0
		d.vendoCliente = false
		player:SetAttribute("Sanidade", SAN.MAX)
		player:SetAttribute("SanidadeDescendo", false)
		player:SetAttribute("SanidadeBaixa", false)
		player:SetAttribute("SanidadeCritica", false)
	end)
end

Players.PlayerAdded:Connect(iniciarJogador)
Players.PlayerRemoving:Connect(function(player) dados[player] = nil end)
for _, p in Players:GetPlayers() do iniciarJogador(p) end

vendoRemoto.OnServerEvent:Connect(function(player, estado)
	local d = dados[player]
	if not d or typeof(estado) ~= "boolean" then return end
	d.vendoCliente = estado
	d.vendoHora = os.clock()
end)

local function linhaLivre(olho, alvo)
	local delta = alvo - olho
	if delta.Magnitude < 0.05 then return true end
	return workspace:Raycast(olho, delta, solido) == nil
end

local function vendoMonstroServidor(char, rootPlayer, rootMonstro, d)
	if not d.vendoCliente or os.clock() - d.vendoHora > 1.5 then return false end
	local dist = (rootMonstro.Position - rootPlayer.Position).Magnitude
	if dist > SAN.VISAO_DIST then return false end
	local olho = (char:FindFirstChild("Head") or rootPlayer).Position
	local alvoCabeca = (monstro:FindFirstChild("Head") or rootMonstro).Position
	return linhaLivre(olho, alvoCabeca) or linhaLivre(olho, rootMonstro.Position)
end

while true do
	local dt = task.wait(0.15)
	local agora = os.clock()
	local rootMonstro = monstro:FindFirstChild("HumanoidRootPart")
	local cacando = monstro:GetAttribute("Cacando") or ""
	local estadoMonstro = monstro:GetAttribute("Estado") or ""
	local emFrenesi = estadoMonstro == "frenesi" or estadoMonstro == "carregando"

	for _, player in Players:GetPlayers() do
		local d = dados[player]
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local rootPlayer = char and char:FindFirstChild("HumanoidRootPart")
		if not d or not hum or hum.Health <= 0 or not rootPlayer then continue end

		local dreno = 0
		local perto = false
		local vendo = false
		if rootMonstro then
			local dist = (rootMonstro.Position - rootPlayer.Position).Magnitude
			if dist <= SAN.PROX_DIST then
				perto = true
				local fator = math.clamp(1 - dist / SAN.PROX_DIST, 0.25, 1)
				dreno += SAN.DRENO_PROX * fator
			end
			if vendoMonstroServidor(char, rootPlayer, rootMonstro, d) then
				vendo = true
				local fator = math.clamp(1.25 - dist / SAN.VISAO_DIST, 0.4, 1.25)
				dreno += SAN.DRENO_VER * fator
			end
		end

		local fugindo = cacando == tostring(player.UserId)
		if fugindo then dreno += SAN.DRENO_FUGINDO end

		local luz = player:GetAttribute("Luz")
		local escuro = luz ~= nil and luz < SAN.ESCURO_LIMIAR
		if escuro then dreno += SAN.DRENO_ESCURO end

		if emFrenesi and (vendo or perto or fugindo) then
			dreno *= SAN.DRENO_FRENESI_MULT
		end
		dreno = math.min(dreno, SAN.DRENO_MAX)

		local descendo = dreno > 0
		if descendo then
			d.ultimaAmeaca = agora
			d.valor = math.max(0, d.valor - dreno * dt)
			if d.valor <= 0 and agora - d.ultimoPanico >= SAN.PANICO_COOLDOWN then
				d.ultimoPanico = agora
				if barulhoAcao then
					barulhoAcao:Fire(player, SAN.PANICO_BARULHO, "panico")
				end
			end
		elseif agora - d.ultimaAmeaca >= SAN.RECUPERA_ESPERA then
			d.valor = math.min(SAN.MAX, d.valor + SAN.RECUPERA * dt)
		end

		player:SetAttribute("Sanidade", math.floor(d.valor + 0.5))
		player:SetAttribute("SanidadeDescendo", descendo)
		player:SetAttribute("SanidadeBaixa", d.valor <= SAN.LIMIAR_BAIXA)
		player:SetAttribute("SanidadeCritica", d.valor <= SAN.LIMIAR_CRITICA)
	end
end