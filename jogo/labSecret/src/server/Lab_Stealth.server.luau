--!nonstrict
-- Lab_Stealth: rebaixa o modelo do jogador ao se aproximar agachado de ZonaStealth (mesas/balcões/armários)
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local cfg = require(RS:WaitForChild("Lab_ConfigIA") :: ModuleScript)
local S = cfg.STEALTH

local GRUPO_JOGADOR = "StealthJogador"
local GRUPO_TETO = "StealthTeto"

pcall(function()
	PhysicsService:RegisterCollisionGroup(GRUPO_JOGADOR)
end)
pcall(function()
	PhysicsService:RegisterCollisionGroup(GRUPO_TETO)
end)
pcall(function()
	PhysicsService:CollisionGroupSetCollidable(GRUPO_JOGADOR, GRUPO_TETO, false)
end)

local pastaRS = RS:FindFirstChild("Stealth")
if not pastaRS then
	local nova = Instance.new("Folder")
	nova.Name = "Stealth"
	nova.Parent = RS
	pastaRS = nova
end

local estadoEvent = pastaRS:FindFirstChild("Estado") :: RemoteEvent?
if not estadoEvent then
	local ev = Instance.new("RemoteEvent")
	ev.Name = "Estado"
	ev.Parent = pastaRS
	estadoEvent = ev
end

type InfoZona = {
	part: BasePart,
	movel: Model?,
	entrada: Attachment | BasePart | nil,
	escondido: Attachment | BasePart | nil,
	portas: { Model },
	baixa: boolean,
	topoY: number,
	baseY: number,
}

type EstadoJogador = {
	agachado: boolean,
	char: Model?,
	joint: Motor6D?,
	origC0: CFrame?,
	alturaCabeca: number,
	rebaixoAtual: number,
	rebaixoAlvo: number,
	zonaAtiva: InfoZona?,
	escondido: boolean,
	grupoAplicado: boolean,
	gruposOriginais: { [BasePart]: string },
}

local zonas: { [BasePart]: InfoZona } = {}
local estados: { [Player]: EstadoJogador } = {}

local function meiaAlturaMundo(part: BasePart): number
	local cf, s = part.CFrame, part.Size
	return (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) * 0.5
end

local function posPonto(inst: Instance?): Vector3?
	if not inst then
		return nil
	end
	if inst:IsA("Attachment") then
		return inst.WorldPosition
	elseif inst:IsA("BasePart") then
		return inst.Position
	end
	return nil
end

local function ehNomeLateralOuBase(nome: string): boolean
	local n = nome:lower()
	return n:find("lateral") ~= nil
		or n:find("fundo") ~= nil
		or n:find("gaveteiro") ~= nil
		or n:find("rodape") ~= nil
		or n:find("perna") ~= nil
		or n:find("traseira") ~= nil
		or n:find("porta") ~= nil
		or n == "base"
		or n == "piso_interno"
		or n == "eixo"
end

local function configurarTetoMesa(movel: Model, zona: BasePart, baseY: number)
	local zonaCF, zonaSize = zona.CFrame, zona.Size
	for _, desc in movel:GetDescendants() do
		if not desc:IsA("BasePart") or desc == zona then
			continue
		end
		if desc:FindFirstAncestor("ZonaStealth") or desc:FindFirstAncestor("SlotsDeItens") then
			continue
		end
		if ehNomeLateralOuBase(desc.Name) then
			continue
		end

		local pai = desc.Parent
		local dentroDeMovel = false
		while pai and pai ~= movel do
			if pai:GetAttribute("TipoAbertura") ~= nil then
				dentroDeMovel = true
				break
			end
			pai = pai.Parent
		end
		if dentroDeMovel then
			continue
		end

		local baixoPart = desc.Position.Y - meiaAlturaMundo(desc)
		if baixoPart < baseY + 1.2 then
			continue
		end

		-- Só aplica em peças sobre a área da zona (tampo, bordas do tampo, travessas)
		local lp = zonaCF:PointToObjectSpace(desc.Position)
		local toleranciaX = zonaSize.X * 0.5 + math.max(desc.Size.X, desc.Size.Z) * 0.5 + 0.5
		local toleranciaZ = zonaSize.Z * 0.5 + math.max(desc.Size.X, desc.Size.Z) * 0.5 + 0.5
		if math.abs(lp.X) <= toleranciaX and math.abs(lp.Z) <= toleranciaZ then
			desc.CollisionGroup = GRUPO_TETO
		end
	end
end

local function registrarZona(inst: Instance)
	if not inst:IsA("BasePart") or zonas[inst] then
		return
	end
	local pasta = inst.Parent
	if not pasta or pasta.Name ~= "ZonaStealth" then
		return
	end

	inst.CanCollide = false

	local movel: Model? = nil
	if pasta.Parent and pasta.Parent:IsA("Model") then
		movel = pasta.Parent
	end

	local extY = meiaAlturaMundo(inst)
	local baseY = inst.Position.Y - extY
	local topoY = inst.Position.Y + extY
	local nomeBaixo = inst.Name:lower()
	local ehMesa = nomeBaixo:find("mesa") ~= nil or nomeBaixo:find("sob") ~= nil or nomeBaixo:find("balcao") ~= nil
	local baixa = (topoY - baseY) < S.ALTURA_EM_PE or ehMesa

	local portas: { Model } = {}
	if movel and not baixa then
		for _, desc in movel:GetDescendants() do
			if desc:IsA("Model") then
				local tipo = desc:GetAttribute("TipoAbertura")
				if tipo == "Dobradica" or tipo == "Correr" then
					table.insert(portas, desc)
				end
			end
		end
	end

	if movel and baixa then
		configurarTetoMesa(movel, inst, baseY)
	end

	local info: InfoZona = {
		part = inst,
		movel = movel,
		entrada = inst:FindFirstChild("PontoEntrada") :: any,
		escondido = inst:FindFirstChild("PontoEscondido") :: any,
		portas = portas,
		baixa = baixa,
		topoY = topoY,
		baseY = baseY,
	}
	zonas[inst] = info

	inst.AncestryChanged:Connect(function(_, parent)
		if not parent or not inst:IsDescendantOf(workspace) then
			zonas[inst] = nil
		end
	end)
end

for _, desc in workspace:GetDescendants() do
	if desc:IsA("BasePart") and desc.Parent and desc.Parent.Name == "ZonaStealth" then
		registrarZona(desc)
	end
end

workspace.DescendantAdded:Connect(function(desc: Instance)
	if desc:IsA("BasePart") then
		task.defer(function()
			if desc.Parent and desc.Parent.Name == "ZonaStealth" then
				registrarZona(desc)
			end
		end)
	end
end)

local function encontrarJointRaiz(char: Model, root: BasePart): Motor6D?
	local lower = char:FindFirstChild("LowerTorso")
	if lower then
		local j = lower:FindFirstChild("Root")
		if j and j:IsA("Motor6D") and j.Part0 == root then
			return j
		end
	end
	local rj = root:FindFirstChild("RootJoint")
	if rj and rj:IsA("Motor6D") then
		return rj
	end
	for _, desc in char:GetDescendants() do
		if desc:IsA("Motor6D") and desc.Part0 == root then
			local p1 = desc.Part1
			if p1 and (p1.Name == "LowerTorso" or p1.Name == "Torso") then
				return desc
			end
		end
	end
	return nil
end

local function aplicarGrupo(char: Model, estado: EstadoJogador, ativar: boolean)
	if ativar and not estado.grupoAplicado then
		estado.grupoAplicado = true
		estado.gruposOriginais = {}
		for _, desc in char:GetDescendants() do
			if desc:IsA("BasePart") then
				estado.gruposOriginais[desc] = desc.CollisionGroup
				desc.CollisionGroup = GRUPO_JOGADOR
			end
		end
	elseif not ativar and estado.grupoAplicado then
		estado.grupoAplicado = false
		for part, grupo in estado.gruposOriginais do
			if part.Parent then
				part.CollisionGroup = grupo
			end
		end
		estado.gruposOriginais = {}
	end
end

local function portaAberta(info: InfoZona): boolean
	if not S.EXIGIR_PORTA_ABERTA or #info.portas == 0 then
		return true
	end
	for _, p in info.portas do
		if p.Parent and p:GetAttribute("Aberta") == true then
			return true
		end
	end
	return false
end

local function dentroDoBox(info: InfoZona, pos: Vector3, margemHoriz: number): boolean
	local lp = info.part.CFrame:PointToObjectSpace(pos)
	local hs = info.part.Size * 0.5
	return math.abs(lp.X) <= hs.X + margemHoriz
		and math.abs(lp.Z) <= hs.Z + margemHoriz
		and lp.Y >= -hs.Y - 2.5
		and lp.Y <= hs.Y + 3.0
end

local function distHorizBox(info: InfoZona, pos: Vector3): number
	local lp = info.part.CFrame:PointToObjectSpace(pos)
	local hs = info.part.Size * 0.5
	local dx = math.max(0, math.abs(lp.X) - hs.X)
	local dz = math.max(0, math.abs(lp.Z) - hs.Z)
	return math.sqrt(dx * dx + dz * dz)
end

local function calcularChaoY(char: Model, info: InfoZona, rootPos: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, info.part }
	params.IgnoreWater = true
	local origem = Vector3.new(rootPos.X, math.min(rootPos.Y, info.baseY + 1.5), rootPos.Z)
	local hit = workspace:Raycast(origem, Vector3.new(0, -6, 0), params)
	if hit then
		return hit.Position.Y
	end
	return info.baseY
end

local function prepararEstado(player: Player): EstadoJogador
	local estado = estados[player]
	if not estado then
		estado = {
			agachado = false,
			char = nil,
			joint = nil,
			origC0 = nil,
			alturaCabeca = 5.0,
			rebaixoAtual = 0,
			rebaixoAlvo = 0,
			zonaAtiva = nil,
			escondido = false,
			grupoAplicado = false,
			gruposOriginais = {},
		}
		estados[player] = estado
	end
	return estado
end

local function resetarChar(estado: EstadoJogador)
	if estado.joint and estado.origC0 and estado.joint.Parent then
		estado.joint.C0 = estado.origC0
	end
	if estado.char and estado.char.Parent then
		aplicarGrupo(estado.char, estado, false)
		estado.char:SetAttribute("StealthRebaixoAlvo", 0)
		estado.char:SetAttribute("Escondido", false)
		estado.char:SetAttribute("StealthZona", nil)
	end
	estado.rebaixoAtual = 0
	estado.rebaixoAlvo = 0
	estado.zonaAtiva = nil
	estado.escondido = false
end

(estadoEvent :: RemoteEvent).OnServerEvent:Connect(function(player: Player, agachadoRaw: unknown)
	if typeof(agachadoRaw) ~= "boolean" then
		return
	end
	prepararEstado(player).agachado = agachadoRaw
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local estado = estados[player]
	if estado then
		resetarChar(estado)
		estados[player] = nil
	end
end)

RunService.Heartbeat:Connect(function(dt: number)
	local passo = 1 - math.exp(-dt * S.VEL_SUAVIZAR)

	for _, player in Players:GetPlayers() do
		local estado = prepararEstado(player)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local head = char and char:FindFirstChild("Head")

		if not char or not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then
			if estado.char then
				resetarChar(estado)
				estado.char = nil
				estado.joint = nil
				estado.origC0 = nil
			end
			continue
		end

		if estado.char ~= char then
			resetarChar(estado)
			estado.char = char
			estado.joint = encontrarJointRaiz(char, root)
			estado.origC0 = if estado.joint then estado.joint.C0 else nil
			estado.alturaCabeca = 5.0
		end

		-- Mede a altura real em pé quando não está rebaixado
		if estado.rebaixoAtual < 0.05 and head and head:IsA("BasePart") then
			local peY = root.Position.Y - (if hum.RigType == Enum.HumanoidRigType.R6 then 3.0 else (hum.HipHeight + root.Size.Y * 0.5))
			local h = (head.Position.Y + head.Size.Y * 0.5) - peY
			if h > 3.0 and h < 8.0 then
				estado.alturaCabeca = h
			end
		end

		local pos = root.Position
		local zonaEscolhida: InfoZona? = nil
		local dentroEscolhida = false
		local manterSobTeto = false

		-- Mantém rebaixado se o jogador estiver fisicamente sob uma mesa baixa
		local ativa = estado.zonaAtiva
		if ativa and not zonas[ativa.part] then
			ativa = nil
			estado.zonaAtiva = nil
		end

		if ativa then
			local dentro = dentroDoBox(ativa, pos, 0.35)
			if ativa.baixa and dentro and estado.rebaixoAtual > 0.25 then
				zonaEscolhida = ativa
				dentroEscolhida = true
				manterSobTeto = not estado.agachado
			elseif estado.agachado then
				local pEnt = posPonto(ativa.entrada)
				local pertoSaida = if pEnt
					then (Vector3.new(pos.X - pEnt.X, 0, pos.Z - pEnt.Z)).Magnitude <= (S.DIST_ENTRADA + S.DIST_SAIR_EXTRA)
						and math.abs(pos.Y - pEnt.Y) <= 4.5
					else distHorizBox(ativa, pos) <= (S.DIST_SEM_PONTO + S.DIST_SAIR_EXTRA)
						and math.abs(pos.Y - ativa.part.Position.Y) <= 4.5
				if dentro or pertoSaida then
					zonaEscolhida = ativa
					dentroEscolhida = dentro
				end
			end
		end

		-- Busca nova zona próxima quando agachado
		if not zonaEscolhida and estado.agachado then
			local melhorDist = math.huge
			for _, info in zonas do
				if not info.part.Parent then
					continue
				end
				local dentro = dentroDoBox(info, pos, 0.35)
				if not dentro and not portaAberta(info) then
					continue
				end

				local pEnt = posPonto(info.entrada)
				local qualifica = false
				local dist = math.huge

				if dentro then
					qualifica = true
					dist = 0
				elseif pEnt then
					local dEnt = (Vector3.new(pos.X - pEnt.X, 0, pos.Z - pEnt.Z)).Magnitude
					if dEnt <= S.DIST_ENTRADA and math.abs(pos.Y - pEnt.Y) <= 4.0 then
						qualifica = true
						dist = dEnt
					end
				else
					local dBox = distHorizBox(info, pos)
					if dBox <= S.DIST_SEM_PONTO and math.abs(pos.Y - info.part.Position.Y) <= 4.0 then
						qualifica = true
						dist = dBox
					end
				end

				if qualifica and dist < melhorDist then
					melhorDist = dist
					zonaEscolhida = info
					dentroEscolhida = dentro
				end
			end
		end

		estado.zonaAtiva = zonaEscolhida

		local alvo = 0
		if zonaEscolhida and zonaEscolhida.baixa then
			local chaoY = calcularChaoY(char, zonaEscolhida, pos)
			local folga = (zonaEscolhida.topoY - chaoY) - S.FOLGA_TETO
			alvo = math.clamp(estado.alturaCabeca - folga, 0, S.REBAIXO_MAX)
		end

		if math.abs(alvo - estado.rebaixoAlvo) > 0.02 then
			estado.rebaixoAlvo = alvo
			char:SetAttribute("StealthRebaixoAlvo", alvo)
		end

		if char:GetAttribute("StealthSobTeto") ~= manterSobTeto then
			char:SetAttribute("StealthSobTeto", manterSobTeto)
		end

		local escondido = zonaEscolhida ~= nil and dentroEscolhida and (estado.agachado or manterSobTeto)
		if escondido ~= estado.escondido then
			estado.escondido = escondido
			char:SetAttribute("Escondido", escondido)
			char:SetAttribute("StealthZona", if escondido and zonaEscolhida then zonaEscolhida.part.Name else nil)
		end

		-- CollisionGroup entra imediatamente para não travar na borda da mesa
		aplicarGrupo(char, estado, alvo > 0.05 or estado.rebaixoAtual > 0.05)

		if math.abs(estado.rebaixoAtual - alvo) > 0.004 then
			estado.rebaixoAtual += (alvo - estado.rebaixoAtual) * passo
			if math.abs(estado.rebaixoAtual - alvo) <= 0.004 then
				estado.rebaixoAtual = alvo
			end
			if estado.joint and estado.origC0 and estado.joint.Parent then
				estado.joint.C0 = CFrame.new(0, -estado.rebaixoAtual, 0) * estado.origC0
			end
		end
	end
end)