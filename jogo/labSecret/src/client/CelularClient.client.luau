--!nonstrict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("CelularRemotes")
local rfEstado = remotes:WaitForChild("EstadoCelular") :: RemoteFunction
local rfAcao = remotes:WaitForChild("AcaoDisqueteCelular") :: RemoteFunction
local chatRemotes = ReplicatedStorage:WaitForChild("ComputadorRemotes")
local remoteChatAtualizado = chatRemotes:WaitForChild("ChatAtualizado") :: RemoteEvent
local rfEnviarChat = chatRemotes:WaitForChild("EnviarMensagemChat") :: RemoteFunction
local rfObterChat = chatRemotes:WaitForChild("ObterEstadoChat") :: RemoteFunction

local gui = Instance.new("ScreenGui")
gui.Name = "CelularHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 80
gui.IgnoreGuiInset = true
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local phone = Instance.new("Frame")
phone.Name = "Celular"
phone.AnchorPoint = Vector2.new(0.5, 0.5)
phone.Position = UDim2.new(0.78, 0, 0.5, 0)
phone.Size = UDim2.fromOffset(360, 610)
phone.BackgroundColor3 = Color3.fromRGB(17, 20, 26)
phone.BorderSizePixel = 0
phone.Parent = gui
local phoneCorner = Instance.new("UICorner")
phoneCorner.CornerRadius = UDim.new(0, 22)
phoneCorner.Parent = phone
local phoneStroke = Instance.new("UIStroke")
phoneStroke.Color = Color3.fromRGB(65, 73, 84)
phoneStroke.Thickness = 2
phoneStroke.Parent = phone

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 56)
header.BackgroundColor3 = Color3.fromRGB(25, 30, 38)
header.BorderSizePixel = 0
header.Parent = phone
local title = Instance.new("TextLabel")
title.Position = UDim2.fromOffset(18, 0)
title.Size = UDim2.new(1, -70, 1, 0)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.Text = "Celular"
title.TextColor3 = Color3.fromRGB(241, 245, 249)
title.TextSize = 17
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header
local closeButton = Instance.new("TextButton")
closeButton.AnchorPoint = Vector2.new(1, 0.5)
closeButton.Position = UDim2.new(1, -12, 0.5, 0)
closeButton.Size = UDim2.fromOffset(36, 36)
closeButton.BackgroundColor3 = Color3.fromRGB(55, 62, 73)
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.GothamBold
closeButton.Text = "X"
closeButton.TextColor3 = Color3.fromRGB(240, 244, 250)
closeButton.TextSize = 15
closeButton.Parent = header
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(1, 0)
closeCorner.Parent = closeButton

local content = Instance.new("ScrollingFrame")
content.Position = UDim2.fromOffset(12, 66)
content.Size = UDim2.new(1, -24, 1, -132)
content.BackgroundColor3 = Color3.fromRGB(21, 25, 32)
content.BorderSizePixel = 0
content.ScrollBarThickness = 5
content.CanvasSize = UDim2.new()
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.Parent = phone
local contentCorner = Instance.new("UICorner")
contentCorner.CornerRadius = UDim.new(0, 12)
contentCorner.Parent = content
local contentPadding = Instance.new("UIPadding")
contentPadding.PaddingTop = UDim.new(0, 12)
contentPadding.PaddingBottom = UDim.new(0, 12)
contentPadding.PaddingLeft = UDim.new(0, 12)
contentPadding.PaddingRight = UDim.new(0, 12)
contentPadding.Parent = content

local nav = Instance.new("Frame")
nav.AnchorPoint = Vector2.new(0, 1)
nav.Position = UDim2.new(0, 12, 1, -10)
nav.Size = UDim2.new(1, -24, 0, 48)
nav.BackgroundTransparency = 1
nav.Parent = phone

local status = Instance.new("TextLabel")
status.Position = UDim2.new(0, 12, 1, -78)
status.Size = UDim2.new(1, -24, 0, 18)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.Text = ""
status.TextColor3 = Color3.fromRGB(251, 191, 36)
status.TextSize = 11
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = phone

local pagina = "inicio"
local celularEquipado: Tool? = nil
local mouseBehaviorAnterior: Enum.MouseBehavior? = nil
local mouseIconAnterior: boolean? = nil
local chatCache: { [string]: { any } } = {}
local estadoCelular: any = { slots = {}, disponiveis = {} }
local numeroDiscado = ""
local estadoLigacao = "Sem sinal / linha indisponível"
local atualizar: (() -> ())? = nil
local ferramentasConectadas: { [Tool]: boolean } = {}
local containersConectados: { [Instance]: boolean } = {}

local function adicionarLayout(container: Instance, padding: number?)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, padding or 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = container
	return layout
end

local function arredondar(inst: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = inst
end

local function label(parent: Instance, text: string, height: number, size: number?, color: Color3?)
	local result = Instance.new("TextLabel")
	result.Size = UDim2.new(1, 0, 0, height)
	result.BackgroundTransparency = 1
	result.Font = Enum.Font.Gotham
	result.Text = text
	result.TextColor3 = color or Color3.fromRGB(220, 226, 235)
	result.TextSize = size or 13
	result.TextWrapped = true
	result.TextXAlignment = Enum.TextXAlignment.Left
	result.Parent = parent
	return result
end

local function button(parent: Instance, text: string, callback: () -> (), height: number?)
	local result = Instance.new("TextButton")
	result.Size = UDim2.new(1, 0, 0, height or 40)
	result.BackgroundColor3 = Color3.fromRGB(41, 49, 61)
	result.BorderSizePixel = 0
	result.Font = Enum.Font.GothamMedium
	result.Text = text
	result.TextColor3 = Color3.fromRGB(241, 245, 249)
	result.TextSize = 13
	result.TextWrapped = true
	result.AutoButtonColor = true
	result.Parent = parent
	arredondar(result, 9)
	result.Activated:Connect(callback)
	return result
end

local function criarConteudo()
	for _, child in ipairs(content:GetChildren()) do
		if not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
	local layout = adicionarLayout(content, 9)
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		content.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 24)
	end)
	return layout
end

local function atualizarEstadoDoServidor(): boolean
	local ok, resultado = pcall(function()
		return rfEstado:InvokeServer()
	end)
	if not ok then
		status.Text = "Não foi possível consultar os disquetes."
		warn("[Celular] Falha ao consultar estado dos slots: " .. tostring(resultado))
		return false
	end
	if typeof(resultado) ~= "table" then
		status.Text = "Equipe o Celular para acessar os slots."
		return false
	end
	estadoCelular = resultado
	return true
end

local function atualizarInicio()
	title.Text = "Celular"
	local layout = criarConteudo()
	label(content, "Apps", 22, 16, Color3.fromRGB(248, 250, 252)).LayoutOrder = 1
	button(content, "What's Up  •  Chat em grupo", function()
		pagina = "whatsup"
		if atualizar then atualizar() end
	end, 46).LayoutOrder = 2
	button(content, "Telefone  •  Discador", function()
		pagina = "telefone"
		if atualizar then atualizar() end
	end, 46).LayoutOrder = 3
	label(content, "Disquetes", 22, 16, Color3.fromRGB(248, 250, 252)).LayoutOrder = 4

	if not atualizarEstadoDoServidor() then
		label(content, status.Text, 42, 12, Color3.fromRGB(248, 190, 130)).LayoutOrder = 5
		return
	end
	local ocupados: { [number]: any } = {}
	for _, item in ipairs(estadoCelular.slots or {}) do
		ocupados[item.slot] = item
	end
	for numero = 1, 2 do
		local item = ocupados[numero]
		if item then
			local cor = if item.Variante == "Verde" then Color3.fromRGB(120, 225, 150)
				elseif item.Variante == "Ambar" then Color3.fromRGB(245, 190, 100)
				else Color3.fromRGB(210, 216, 225)
			label(content, ("Slot %d  •  %s  •  %s"):format(numero, item.NomeItem, item.Variante), 36, 12, cor)
			local appRow = Instance.new("Frame")
			appRow.Size = UDim2.new(1, 0, 0, 48)
			appRow.BackgroundTransparency = 1
			appRow.Parent = content
			local appIcon = Instance.new("TextLabel")
			appIcon.Size = UDim2.fromOffset(44, 44)
			appIcon.BackgroundColor3 = Color3.fromRGB(42, 52, 65)
			appIcon.BorderSizePixel = 0
			appIcon.Font = Enum.Font.GothamBold
			appIcon.Text = "APP"
			appIcon.TextColor3 = cor
			appIcon.TextSize = 11
			appIcon.Parent = appRow
			arredondar(appIcon, 9)
			local appNome = Instance.new("TextLabel")
			appNome.Position = UDim2.fromOffset(54, 0)
			appNome.Size = UDim2.new(1, -54, 1, 0)
			appNome.BackgroundTransparency = 1
			appNome.Font = Enum.Font.GothamMedium
			appNome.Text = if item.AppId == "" then "App pendente" else ("App: " .. item.AppId)
			appNome.TextColor3 = Color3.fromRGB(175, 185, 198)
			appNome.TextSize = 12
			appNome.TextXAlignment = Enum.TextXAlignment.Left
			appNome.Parent = appRow
			button(content, ("Ejetar do Slot %d"):format(numero), function()
				local ok, sucesso, mensagem = pcall(function()
					return rfAcao:InvokeServer("ejetar", numero)
				end)
				status.Text = if ok then tostring(mensagem or "") else "Falha ao ejetar disquete."
				if not ok then warn("[Celular] Falha ao ejetar disquete: " .. tostring(sucesso)) end
				if ok and sucesso then
					atualizarEstadoDoServidor()
				end
				if atualizar then atualizar() end
			end, 36)
		else
			label(content, ("Slot %d  •  Vazio"):format(numero), 24, 13, Color3.fromRGB(178, 188, 201))
			local disponiveis = estadoCelular.disponiveis or {}
			if #disponiveis == 0 then
				button(content, "Inserir disquete  •  Nenhum disponível", function()
					status.Text = "Não há disquetes no Backpack ou Character."
				end, 38)
			else
				for _, disquete in ipairs(disponiveis) do
					button(content, ("Inserir %s no Slot %d"):format(disquete.NomeItem, numero), function()
						local ok, sucesso, mensagem = pcall(function()
							return rfAcao:InvokeServer("inserir", numero, disquete.DisqueteId)
						end)
						status.Text = if ok then tostring(mensagem or "") else "Falha ao inserir disquete."
						if not ok then warn("[Celular] Falha ao inserir disquete: " .. tostring(sucesso)) end
						if ok and sucesso then
							atualizarEstadoDoServidor()
						end
						if atualizar then atualizar() end
					end, 38)
				end
			end
		end
	end
	if #(estadoCelular.slots or {}) == 2 then
		label(content, "Limite de 2 disquetes atingido.", 24, 12, Color3.fromRGB(255, 190, 130))
	end
end

local function atualizarWhatsUp()
	title.Text = "What's Up"
	status.Text = "Chat em grupo"
	local layout = criarConteudo()
	local mensagens = Instance.new("ScrollingFrame")
	mensagens.Name = "Mensagens"
	mensagens.Size = UDim2.new(1, 0, 0, 370)
	mensagens.BackgroundColor3 = Color3.fromRGB(15, 19, 24)
	mensagens.BorderSizePixel = 0
	mensagens.ScrollBarThickness = 4
	mensagens.AutomaticCanvasSize = Enum.AutomaticSize.Y
	mensagens.CanvasSize = UDim2.new()
	mensagens.LayoutOrder = 1
	mensagens.Parent = content
	arredondar(mensagens, 8)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = mensagens
	local lista = Instance.new("UIListLayout")
	lista.Padding = UDim.new(0, 6)
	lista.SortOrder = Enum.SortOrder.LayoutOrder
	lista.Parent = mensagens

	local estado = chatCache.geral
	if not estado then
		local ok, resultado = pcall(function()
			return rfObterChat:InvokeServer()
		end)
		if ok and typeof(resultado) == "table" then
			chatCache = resultado
			estado = chatCache.geral
		elseif not ok then
			warn("[Celular] Falha ao carregar o histórico do chat: " .. tostring(resultado))
		end
	end
	if not estado or #estado == 0 then
		local vazio = label(mensagens, "Ainda não há mensagens.", 28, 12, Color3.fromRGB(145, 155, 168))
		vazio.LayoutOrder = 1
	end
	for indice, mensagem in ipairs(estado or {}) do
		local item = label(mensagens, ("%s  •  %s\n%s"):format(
			tostring(mensagem.autor or "Jogador"),
			tostring(mensagem.hora or ""),
			tostring(mensagem.texto or "")
		), 56, 12)
		item.LayoutOrder = indice
	end

	local entrada = Instance.new("TextBox")
	entrada.Name = "Mensagem"
	entrada.Size = UDim2.new(1, 0, 0, 40)
	entrada.BackgroundColor3 = Color3.fromRGB(35, 42, 52)
	entrada.BorderSizePixel = 0
	entrada.ClearTextOnFocus = false
	entrada.Font = Enum.Font.Gotham
	entrada.PlaceholderText = "Mensagem..."
	entrada.PlaceholderColor3 = Color3.fromRGB(155, 165, 178)
	entrada.Text = ""
	entrada.TextColor3 = Color3.fromRGB(245, 247, 250)
	entrada.TextSize = 13
	entrada.LayoutOrder = 2
	entrada.Parent = content
	arredondar(entrada, 8)
	local enviar = button(content, "Enviar", function()
		local texto = entrada.Text
		if string.gsub(texto, "%s", "") == "" then
			status.Text = "Digite uma mensagem."
			return
		end
		status.Text = "Enviando..."
		task.spawn(function()
			local ok, sucesso, erro = pcall(function()
				return rfEnviarChat:InvokeServer("Celular", "geral", texto)
			end)
			if not ok then
				status.Text = "Falha ao enviar mensagem."
				warn("[Celular] Falha no envio do chat: " .. tostring(sucesso))
			elseif sucesso then
				entrada.Text = ""
				status.Text = "Chat em grupo"
			else
				status.Text = tostring(erro or "Falha ao enviar.")
			end
		end)
	end, 40)
	enviar.LayoutOrder = 3
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		mensagens.CanvasPosition = Vector2.new(0, math.max(0, mensagens.AbsoluteCanvasSize.Y))
	end)
end

local function atualizarTelefone()
	title.Text = "Telefone"
	status.Text = estadoLigacao
	local layout = criarConteudo()
	local display = label(content, numeroDiscado ~= "" and numeroDiscado or "Digite um número", 48, 20, Color3.fromRGB(245, 247, 250))
	display.TextXAlignment = Enum.TextXAlignment.Center
	display.LayoutOrder = 1
	local grade = Instance.new("Frame")
	grade.Size = UDim2.new(1, 0, 0, 200)
	grade.BackgroundTransparency = 1
	grade.LayoutOrder = 2
	grade.Parent = content
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(1 / 3, -8, 0, 44)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = grade
	for _, key in ipairs({ "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" }) do
		local keyButton = Instance.new("TextButton")
		keyButton.BackgroundColor3 = Color3.fromRGB(40, 48, 59)
		keyButton.BorderSizePixel = 0
		keyButton.Font = Enum.Font.GothamMedium
		keyButton.Text = key
		keyButton.TextColor3 = Color3.fromRGB(245, 247, 250)
		keyButton.TextSize = 17
		keyButton.Parent = grade
		arredondar(keyButton, 8)
		keyButton.Activated:Connect(function()
			if #numeroDiscado < 24 then
				numeroDiscado ..= key
				if atualizar then atualizar() end
			end
		end)
	end
	button(content, "Apagar", function()
		numeroDiscado = string.sub(numeroDiscado, 1, math.max(0, #numeroDiscado - 1))
		estadoLigacao = "Sem sinal / linha indisponível"
		if atualizar then atualizar() end
	end, 38).LayoutOrder = 3
	button(content, "Ligar", function()
		estadoLigacao = "Sem sinal / linha indisponível"
		status.Text = estadoLigacao
	end, 42).LayoutOrder = 4
end

local function atualizarNavegacao()
	for _, child in ipairs(nav:GetChildren()) do
		child:Destroy()
	end
	for indice, item in ipairs({
		{ id = "inicio", text = "Início" },
		{ id = "whatsup", text = "What's Up" },
		{ id = "telefone", text = "Telefone" },
	}) do
		local tab = Instance.new("TextButton")
		tab.Position = UDim2.new((indice - 1) / 3, 0, 0, 0)
		tab.Size = UDim2.new(1 / 3, -5, 1, 0)
		tab.BackgroundColor3 = pagina == item.id and Color3.fromRGB(25, 128, 83) or Color3.fromRGB(41, 49, 61)
		tab.BorderSizePixel = 0
		tab.Font = Enum.Font.GothamMedium
		tab.Text = item.text
		tab.TextColor3 = Color3.fromRGB(244, 247, 250)
		tab.TextSize = 11
		tab.Parent = nav
		arredondar(tab, 8)
		tab.Activated:Connect(function()
			pagina = item.id
			if atualizar then atualizar() end
		end)
	end
end

atualizar = function()
	if pagina == "whatsup" then
		atualizarWhatsUp()
	elseif pagina == "telefone" then
		atualizarTelefone()
	else
		atualizarInicio()
	end
	atualizarNavegacao()
end

local function fechar()
	if not gui.Enabled then
		return
	end
	gui.Enabled = false
	if mouseBehaviorAnterior then
		UserInputService.MouseBehavior = mouseBehaviorAnterior
	end
	if mouseIconAnterior ~= nil then
		UserInputService.MouseIconEnabled = mouseIconAnterior
	end
	mouseBehaviorAnterior = nil
	mouseIconAnterior = nil
end

local function abrir()
	local char = player.Character
	if player:GetAttribute("EmFocoPC") == true or not celularEquipado or celularEquipado.Parent ~= char then
		return
	end
	if gui.Enabled then
		return
	end
	mouseBehaviorAnterior = UserInputService.MouseBehavior
	mouseIconAnterior = UserInputService.MouseIconEnabled
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	pagina = "inicio"
	status.Text = ""
	gui.Enabled = true
	local camera = workspace.CurrentCamera
	if camera then
		local viewport = camera.ViewportSize
		phone.Size = UDim2.fromOffset(math.min(360, math.max(280, viewport.X - 24)), math.min(610, math.max(400, viewport.Y - 24)))
		phone.Position = UDim2.new(0.78, 0, 0.5, 0)
	end
	if atualizar then atualizar() end
end

closeButton.Activated:Connect(fechar)

local function conectarFerramenta(tool: Instance)
	if not tool:IsA("Tool") or (tool.Name ~= "Celular" and tool:GetAttribute("ItemId") ~= "celular") or ferramentasConectadas[tool] then
		return
	end
	ferramentasConectadas[tool] = true
	tool.Equipped:Connect(function()
		celularEquipado = tool
	end)
	tool.Unequipped:Connect(function()
		if celularEquipado == tool then
			celularEquipado = nil
		end
		fechar()
	end)
	tool.Activated:Connect(abrir)
	if tool.Parent == player.Character then
		celularEquipado = tool
	end
end

local function observarContainer(container: Instance?)
	if not container or containersConectados[container] then return end
	containersConectados[container] = true
	for _, child in ipairs(container:GetChildren()) do
		conectarFerramenta(child)
	end
	container.ChildAdded:Connect(conectarFerramenta)
end

local backpack = player:WaitForChild("Backpack")
observarContainer(backpack)
observarContainer(player.Character)
player.CharacterAdded:Connect(function(character)
	fechar()
	celularEquipado = nil
	observarContainer(character)
	local novoBackpack = player:WaitForChild("Backpack")
	observarContainer(novoBackpack)
end)

UserInputService.InputBegan:Connect(function(input: InputObject, processado: boolean)
	if input.KeyCode == Enum.KeyCode.Q and gui.Enabled then
		fechar()
		return
	end
	if not processado and input.KeyCode == Enum.KeyCode.B and not gui.Enabled then
		abrir()
	end
end)

player:GetAttributeChangedSignal("EmFocoPC"):Connect(function()
	if player:GetAttribute("EmFocoPC") == true then
		fechar()
	end
end)

remoteChatAtualizado.OnClientEvent:Connect(function(canalId: string, lista: { any })
	if typeof(canalId) == "string" and typeof(lista) == "table" then
		chatCache[canalId] = lista
		if gui.Enabled and pagina == "whatsup" and atualizar then
			atualizar()
		end
	end
end)
