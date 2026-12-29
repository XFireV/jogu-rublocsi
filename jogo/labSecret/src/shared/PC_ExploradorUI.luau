--!nonstrict
local UI = {}

function UI.criar(body: Frame, api: any): (any) -> ()
	local pastaAtual = nil
	local aba = "pc"
	local aviso
	local lista
	local back
	local botoesAba = {}

	local function botao(parent, texto, cor, pos, size, callback)
		local b = Instance.new("TextButton")
		b.Size = size
		b.Position = pos
		b.BackgroundColor3 = cor
		b.BorderSizePixel = 0
		b.Text = texto
		b.TextColor3 = Color3.fromRGB(235, 240, 248)
		b.TextSize = 12
		b.Font = Enum.Font.GothamMedium
		b.Parent = parent
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 7)
		c.Parent = b
		b.Activated:Connect(callback)
		return b
	end

	local function abrirTexto(file)
		api.abrirTxt({
			id = file.id,
			nome = file.nome or file.nomeArquivo,
			conteudo = file.conteudo or file.conteudoTexto or "",
		})
	end

	local function renderizar()
		if back then back.Visible = pastaAtual ~= nil end
		for _, child in ipairs(lista:GetChildren()) do
			if child:IsA("GuiObject") then child:Destroy() end
		end
		if aviso then aviso.Text = "" end
		local items = {}
		if pastaAtual then
			for _, file in ipairs(pastaAtual.arquivos or {}) do table.insert(items, file) end
		elseif aba == "pc" then
			for _, file in ipairs(api.extras) do table.insert(items, file) end
			for _, file in ipairs(api.downloads) do
				table.insert(items, {
					id = file.id,
					tipo = file.tipo or "txt",
					nome = file.nomeArquivo,
					conteudo = file.conteudoTexto,
					baixado = true,
				})
			end
		else
			for _, file in ipairs(api.usbFiles) do table.insert(items, file) end
		end

		if #items == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, -12, 0, 36)
			empty.BackgroundTransparency = 1
			empty.Text = aba == "usb" and "Conecte um pendrive para ver os arquivos." or "Esta pasta está vazia."
			empty.TextColor3 = Color3.fromRGB(165, 176, 190)
			empty.TextSize = 13
			empty.Font = Enum.Font.Gotham
			empty.Parent = lista
			return
		end

		for index, file in ipairs(items) do
			local kind = file.tipo or "txt"
			local isFolder = kind == "pasta"
			local isExe = kind == "exe" or string.lower(tostring(file.nome or file.nomeArquivo or "")):match("%.exe$")
			local name = tostring(file.nome or file.nomeArquivo or "arquivo.txt")
			local color = isFolder and Color3.fromRGB(217, 168, 61) or (isExe and Color3.fromRGB(155, 91, 48) or Color3.fromRGB(91, 105, 121))
			local label = isFolder and "📁  " .. name or (isExe and "EXE  " .. name or "TXT  " .. name)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 46)
			row.BackgroundColor3 = Color3.fromRGB(40, 45, 54)
			row.BorderSizePixel = 0
			row.LayoutOrder = index
			row.Parent = lista
			local text = Instance.new("TextButton")
			text.Size = UDim2.new(1, -112, 1, 0)
			text.BackgroundColor3 = color
			text.BackgroundTransparency = 0.72
			text.BorderSizePixel = 0
			text.Text = "  " .. label
			text.TextXAlignment = Enum.TextXAlignment.Left
			text.TextTruncate = Enum.TextTruncate.AtEnd
			text.TextColor3 = Color3.fromRGB(235, 240, 248)
			text.TextSize = 13
			text.Font = Enum.Font.GothamMedium
			text.Parent = row
			text.Activated:Connect(function()
				if isExe then
					aviso.Text = "Executável incompatível com este terminal."
				elseif isFolder then
					pastaAtual = file
					renderizar()
				else
					abrirTexto(file)
				end
			end)
			if not isFolder and not isExe then
				local direction = aba == "usb" and "paraPC" or "paraPendrive"
				local copyButton = botao(row, aba == "usb" and "Copiar p/ PC" or "Copiar p/ Pendrive",
					Color3.fromRGB(45, 93, 150), UDim2.new(1, -106, 0, 7), UDim2.fromOffset(100, 32), function()
						api.copiar(file.id, direction)
					end)
				copyButton.Visible = (aba == "usb" and api.usbConnected) or (aba == "pc" and api.usbConnected)
			end
		end
	end

	for index, entry in ipairs({ { "pc", "Área de Trabalho" }, { "usb", "Pendrive" } }) do
		local tab = botao(body, entry[2], Color3.fromRGB(49, 57, 68), UDim2.fromOffset(12 + (index - 1) * 148, 10), UDim2.fromOffset(140, 32), function()
			aba = entry[1]
			pastaAtual = nil
			renderizar()
		end)
		botoesAba[entry[1]] = tab
	end

	back = botao(body, "← Voltar", Color3.fromRGB(66, 73, 84), UDim2.new(1, -98, 0, 10), UDim2.fromOffset(86, 32), function()
		pastaAtual = nil
		renderizar()
	end)
	back.Visible = false
	aviso = Instance.new("TextLabel")
	aviso.Position = UDim2.new(0, 14, 1, -28)
	aviso.Size = UDim2.new(1, -28, 0, 20)
	aviso.BackgroundTransparency = 1
	aviso.TextColor3 = Color3.fromRGB(255, 190, 130)
	aviso.TextSize = 12
	aviso.Font = Enum.Font.GothamMedium
	aviso.TextXAlignment = Enum.TextXAlignment.Left
	aviso.Parent = body
	lista = Instance.new("ScrollingFrame")
	lista.Position = UDim2.fromOffset(12, 52)
	lista.Size = UDim2.new(1, -24, 1, -90)
	lista.BackgroundTransparency = 1
	lista.BorderSizePixel = 0
	lista.ScrollBarThickness = 5
	lista.AutomaticCanvasSize = Enum.AutomaticSize.Y
	lista.CanvasSize = UDim2.new()
	lista.Parent = body
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.Parent = lista

	local function refresh(extras, downloads, connected, usbFiles)
		if not connected and aba == "usb" then
			aba = "pc"
			pastaAtual = nil
		end
		api.extras = extras
		api.downloads = downloads
		api.usbConnected = connected
		api.usbFiles = usbFiles
		botoesAba.usb.Text = connected and "Pendrive" or "Pendrive (desconectado)"
		botoesAba.usb.Active = connected
		botoesAba.usb.AutoButtonColor = connected
		botoesAba.usb.BackgroundColor3 = connected and Color3.fromRGB(49, 57, 68) or Color3.fromRGB(38, 42, 50)
		back.Visible = pastaAtual ~= nil
		renderizar()
	end
	refresh(api.extras, api.downloads, api.usbConnected, api.usbFiles)
	return refresh
end

return UI
