--!nonstrict
-- Lab_ProgressaoPlayer: XP passivo por tempo para jogadores vivos + sorteio/validação de 3 opções
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local cfg = require(ReplicatedStorage:WaitForChild("Lab_ConfigIA"))
local Catalogo = require(ReplicatedStorage:WaitForChild("Lab_SkillsCatalogo"))

local PP = cfg.PROGRESSAO.PLAYER
local rng = Random.new()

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
		playerLevelUp = getEv("PlayerLevelUp"),
		escolherSkillPlayer = getEv("EscolherSkillPlayer"),
	}
end

local remotes = garantirRemotes()
local dados = {} -- [player] = { nivel, xp, skills, lista, filaPendentes }

local function xpNecessario(nivel)
	return PP.XP_BASE + nivel * PP.XP_POR_NIVEL
end

local function sincronizar(player, d)
	player:SetAttribute("NivelPlayer", d.nivel)
	player:SetAttribute("XPPlayer", math.floor(d.xp))
	player:SetAttribute("XPNecessarioPlayer", xpNecessario(d.nivel))
	player:SetAttribute("SkillsPlayer", table.concat(d.lista, ","))
end

local function enviarProximaEscolha(player, d)
	local pendente = d.filaPendentes[1]
	if not pendente then
		return
	end
	remotes.playerLevelUp:FireClient(player, {
		nivel = pendente.nivel,
		opcoes = pendente.opcoes,
	})
end

local function vivo(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function iniciarPlayer(player)
	if dados[player] then
		return
	end
	local d = {
		nivel = 0,
		xp = 0,
		skills = {},
		lista = {},
		filaPendentes = {},
	}
	dados[player] = d
	sincronizar(player, d)
end

Players.PlayerAdded:Connect(iniciarPlayer)
Players.PlayerRemoving:Connect(function(player)
	dados[player] = nil
end)
for _, p in Players:GetPlayers() do
	iniciarPlayer(p)
end

remotes.escolherSkillPlayer.OnServerEvent:Connect(function(player, skillId)
	local d = dados[player]
	if not d or typeof(skillId) ~= "string" then
		return
	end
	local pendente = d.filaPendentes[1]
	if not pendente then
		return
	end
	local valido = false
	for _, op in pendente.opcoes do
		if op.id == skillId then
			valido = true
			break
		end
	end
	if not valido then
		return
	end

	table.remove(d.filaPendentes, 1)
	local s = Catalogo.getPlayer(skillId)
	if s then
		d.skills[s.id] = true
		table.insert(d.lista, s.id)
		if s.aoEquipar then
			pcall(s.aoEquipar, { player = player })
		end
	end
	sincronizar(player, d)

	if #d.filaPendentes > 0 then
		enviarProximaEscolha(player, d)
	end
end)

-- XP passivo contínuo apenas enquanto o jogador estiver vivo
task.spawn(function()
	while true do
		local dt = task.wait(0.5)
		local ganho = (PP.XP_POR_MIN / 60) * dt
		for player, d in dados do
			if not player.Parent or not vivo(player) then
				continue
			end
			d.xp += ganho
			local nec = xpNecessario(d.nivel)
			if d.xp >= nec then
				d.xp -= nec
				d.nivel += 1
				local escolhidas = Catalogo.sortearOpcoesPlayer(PP.OPCOES_POR_NIVEL, d.skills, rng)
				local opcoesPayload = {}
				for _, s in escolhidas do
					table.insert(opcoesPayload, {
						id = s.id,
						nome = s.nome,
						descricao = s.descricao,
						raridade = s.raridade,
					})
				end
				table.insert(d.filaPendentes, {
					nivel = d.nivel,
					opcoes = opcoesPayload,
				})
				if #d.filaPendentes == 1 then
					enviarProximaEscolha(player, d)
				end
			end
			sincronizar(player, d)
		end
	end
end)