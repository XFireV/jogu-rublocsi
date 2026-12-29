--!nonstrict
-- Lab_SkillsCatalogo: catálogo placeholder de habilidades do Monstro e do Player
local Catalogo = {}

Catalogo.CORES_RARIDADE = {
	comum = Color3.fromRGB(148, 163, 184),
	raro = Color3.fromRGB(34, 211, 238),
	mutacao = Color3.fromRGB(192, 38, 211),
	nada = Color3.fromRGB(71, 85, 105),
}

Catalogo.NOMES_RARIDADE = {
	comum = "COMUM",
	raro = "RARO",
	mutacao = "MUTAÇÃO",
	nada = "NENHUMA",
}

-- Placeholder do Monstro: preencha `aoAtivar` / `aoEquipar` quando as skills reais entrarem
Catalogo.MONSTRO = {
	-- COMUM
	{
		id = "monstro_comum_1",
		nome = "Ativa Comum I",
		descricao = "Slot reservado (Em breve).",
		raridade = "comum",
		tipo = "ativa",
		cooldown = 25,
		aoEquipar = nil,
		aoAtivar = nil,
	},
	{
		id = "monstro_comum_2",
		nome = "Ativa Comum II",
		descricao = "Slot reservado (Em breve).",
		raridade = "comum",
		tipo = "ativa",
		cooldown = 25,
		aoEquipar = nil,
		aoAtivar = nil,
	},
	{
		id = "monstro_comum_3",
		nome = "Ativa Comum III",
		descricao = "Slot reservado (Em breve).",
		raridade = "comum",
		tipo = "ativa",
		cooldown = 30,
		aoEquipar = nil,
		aoAtivar = nil,
	},
	-- RARO
	{
		id = "monstro_raro_1",
		nome = "Ativa Rara I",
		descricao = "Slot reservado (Em breve).",
		raridade = "raro",
		tipo = "ativa",
		cooldown = 35,
		aoEquipar = nil,
		aoAtivar = nil,
	},
	{
		id = "monstro_raro_2",
		nome = "Ativa Rara II",
		descricao = "Slot reservado (Em breve).",
		raridade = "raro",
		tipo = "ativa",
		cooldown = 35,
		aoEquipar = nil,
		aoAtivar = nil,
	},
	{
		id = "monstro_raro_3",
		nome = "Ativa Rara III",
		descricao = "Slot reservado (Em breve).",
		raridade = "raro",
		tipo = "ativa",
		cooldown = 40,
		aoEquipar = nil,
		aoAtivar = nil,
	},
	-- MUTAÇÃO
	{
		id = "monstro_mutacao_1",
		nome = "Mutação I",
		descricao = "Slot reservado (Em breve).",
		raridade = "mutacao",
		tipo = "ativa",
		cooldown = 45,
		aoEquipar = nil,
		aoAtivar = nil,
	},
	{
		id = "monstro_mutacao_2",
		nome = "Mutação II",
		descricao = "Slot reservado (Em breve).",
		raridade = "mutacao",
		tipo = "ativa",
		cooldown = 50,
		aoEquipar = nil,
		aoAtivar = nil,
	},
	{
		id = "monstro_mutacao_3",
		nome = "Mutação III",
		descricao = "Slot reservado (Em breve).",
		raridade = "mutacao",
		tipo = "ativa",
		cooldown = 55,
		aoEquipar = nil,
		aoAtivar = nil,
	},
}

-- Placeholder do Player: 3 opções únicas são sorteadas ao subir de nível
Catalogo.PLAYER = {
	{ id = "player_slot_1", nome = "Perks I (Em breve)", descricao = "Placeholder de melhoria do jogador.", raridade = "comum", tipo = "passiva", aoEquipar = nil },
	{ id = "player_slot_2", nome = "Perks II (Em breve)", descricao = "Placeholder de melhoria do jogador.", raridade = "comum", tipo = "passiva", aoEquipar = nil },
	{ id = "player_slot_3", nome = "Perks III (Em breve)", descricao = "Placeholder de melhoria do jogador.", raridade = "comum", tipo = "passiva", aoEquipar = nil },
	{ id = "player_slot_4", nome = "Perks IV (Em breve)", descricao = "Placeholder de melhoria do jogador.", raridade = "raro", tipo = "passiva", aoEquipar = nil },
	{ id = "player_slot_5", nome = "Perks V (Em breve)", descricao = "Placeholder de melhoria do jogador.", raridade = "raro", tipo = "passiva", aoEquipar = nil },
	{ id = "player_slot_6", nome = "Perks VI (Em breve)", descricao = "Placeholder de melhoria do jogador.", raridade = "raro", tipo = "passiva", aoEquipar = nil },
	{ id = "player_slot_7", nome = "Mutação P-I (Em breve)", descricao = "Placeholder de habilidade rara do jogador.", raridade = "mutacao", tipo = "ativa", aoEquipar = nil },
	{ id = "player_slot_8", nome = "Mutação P-II (Em breve)", descricao = "Placeholder de habilidade rara do jogador.", raridade = "mutacao", tipo = "ativa", aoEquipar = nil },
	{ id = "player_slot_9", nome = "Mutação P-III (Em breve)", descricao = "Placeholder de habilidade rara do jogador.", raridade = "mutacao", tipo = "ativa", aoEquipar = nil },
}

local mapaMonstro = {}
for _, s in Catalogo.MONSTRO do
	mapaMonstro[s.id] = s
end

local mapaPlayer = {}
for _, s in Catalogo.PLAYER do
	mapaPlayer[s.id] = s
end

function Catalogo.getMonstro(id)
	return mapaMonstro[id]
end

function Catalogo.getPlayer(id)
	return mapaPlayer[id]
end

function Catalogo.listarMonstroPorRaridade(raridade)
	local out = {}
	for _, s in Catalogo.MONSTRO do
		if s.raridade == raridade then
			table.insert(out, s)
		end
	end
	return out
end

function Catalogo.sortearMonstro(raridade, jaPossui, rng)
	local candidatas = {}
	for _, s in Catalogo.MONSTRO do
		if s.raridade == raridade and not jaPossui[s.id] then
			table.insert(candidatas, s)
		end
	end
	if #candidatas == 0 then
		for _, s in Catalogo.MONSTRO do
			if not jaPossui[s.id] then
				table.insert(candidatas, s)
			end
		end
	end
	if #candidatas == 0 then
		candidatas = Catalogo.listarMonstroPorRaridade(raridade)
	end
	if #candidatas == 0 then
		candidatas = Catalogo.MONSTRO
	end
	return candidatas[rng:NextInteger(1, #candidatas)]
end

function Catalogo.sortearOpcoesPlayer(qtd, jaPossui, rng)
	local pool = {}
	for _, s in Catalogo.PLAYER do
		if not jaPossui[s.id] then
			table.insert(pool, s)
		end
	end
	if #pool < qtd then
		pool = table.clone(Catalogo.PLAYER)
	end
	for i = #pool, 2, -1 do
		local j = rng:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local out = {}
	for i = 1, math.min(qtd, #pool) do
		table.insert(out, pool[i])
	end
	return out
end

return Catalogo