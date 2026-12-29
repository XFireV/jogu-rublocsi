-- Lab_BoostCorredor: boost linear 0% -> +20% em 4s apenas em corredores retos e largos
local RS = game:GetService("ReplicatedStorage")
local cfg = require(RS:WaitForChild("Lab_ConfigIA"))
local BC = cfg.BOOST_CORREDOR

local Acustica = require(script.Parent:WaitForChild("Lab_SistemaAcustico"))

local Boost = {}
Boost.__index = Boost

local function criarParams()
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = Acustica.obterPastasEstruturais()
	rp.IgnoreWater = true
	rp.RespectCanCollide = false
	return rp
end

function Boost.novo()
	return setmetatable({
		estado = "Inativo", -- Inativo | Carregando | Maximo | Desacelerando | Cooldown
		valor = 0,          -- 0 .. BOOST_MAX
		proxSonda = 0,
		valido = false,
		cooldownAte = 0,
		rp = criarParams(),
	}, Boost)
end

local function raySolido(self, origem, vec)
	local rest = vec.Magnitude
	if rest <= 0.05 then return nil end
	local dir = vec / rest
	local cursor = origem
	local percorrido = 0

	for _ = 1, 6 do
		local hit = workspace:Raycast(cursor, dir * (rest - percorrido), self.rp)
		if not hit then return nil end
		local inst = hit.Instance
		if Acustica.ehPortaAberta(inst) then
			percorrido = (hit.Position - origem).Magnitude + 0.35
			if percorrido >= rest then return nil end
			cursor = origem + dir * percorrido
			continue
		end
		return hit
	end
	return nil
end

local function corredorValido(self, root, moveDir)
	local forward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local mv = Vector3.new(moveDir.X, 0, moveDir.Z)
	if forward.Magnitude < 0.01 or mv.Magnitude < 0.01 then return false end
	forward, mv = forward.Unit, mv.Unit
	if mv:Dot(forward) < BC.DOT_MIN then return false end

	local right = Vector3.new(-forward.Z, 0, forward.X)
	local orig = root.Position

	-- Sonda frontal: parede/porta fechada antes de L_MIN cancela o boost
	if raySolido(self, orig, forward * BC.L_MIN) then
		return false
	end

	-- Sondas laterais em trilho: evita corredor estreito e cancela em cruzamentos/aberturas
	local halfMin = BC.LARGURA_MIN * 0.5
	local halfMax = BC.LARGURA_MAX * 0.5
	local falhas = 0

	for _, d in ipairs(BC.DIST_SONDAS) do
		local p = orig + forward * d
		local hitEsq = raySolido(self, p, -right * halfMax)
		local hitDir = raySolido(self, p, right * halfMax)
		if not hitEsq or not hitDir then
			falhas += 1
		else
			local distEsq = (hitEsq.Position - p).Magnitude
			local distDir = (hitDir.Position - p).Magnitude
			if distEsq < halfMin or distDir < halfMin or (distEsq + distDir) < BC.LARGURA_MIN then
				return false
			end
		end
		if falhas > BC.MAX_FALHAS_LATERAIS then
			return false
		end
	end

	return true
end

function Boost:atualizar(dt, root, moveDir, permitido, velBase)
	local agora = os.clock()
	if not BC.ATIVO or not permitido or not root then
		self.valido = false
	elseif agora >= self.proxSonda then
		self.proxSonda = agora + BC.INTERVALO_SONDA
		self.valido = corredorValido(self, root, moveDir)
	end

	local taxaSubida = BC.BOOST_MAX / math.max(0.1, BC.TEMPO_SUBIDA)
	local taxaDescida = BC.BOOST_MAX / math.max(0.1, BC.TEMPO_DESCIDA)

	if self.valido and agora >= self.cooldownAte then
		self.valor = math.min(BC.BOOST_MAX, self.valor + taxaSubida * dt)
		self.estado = (self.valor >= BC.BOOST_MAX - 1e-4) and "Maximo" or "Carregando"
	else
		if self.valor > 0 then
			self.valor = math.max(0, self.valor - taxaDescida * dt)
			self.estado = (self.valor > 0) and "Desacelerando" or "Cooldown"
			if self.valor == 0 then
				self.cooldownAte = agora + BC.COOLDOWN
			end
		else
			self.estado = (agora < self.cooldownAte) and "Cooldown" or "Inativo"
		end
	end

	local mult = 1 + self.valor
	if BC.TETO_VELOCIDADE > 0 and velBase and velBase * mult > BC.TETO_VELOCIDADE then
		mult = math.max(1, BC.TETO_VELOCIDADE / velBase)
	end
	return mult, self.valor, self.estado
end

function Boost:resetar()
	self.valor = 0
	self.valido = false
	self.estado = "Inativo"
end

function Boost:raioPassoMult()
	return 1 + self.valor * BC.RAIO_PASSO_MULT
end

return Boost