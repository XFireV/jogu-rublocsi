-- Lab_Microfone: mede so o VOLUME da voz (nada e gravado) e envia ao servidor em blocos de 0 a 10
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local enviar = game:GetService("ReplicatedStorage"):WaitForChild("Audio"):WaitForChild("VolumeMic")

local cfg = require(game:GetService("ReplicatedStorage"):WaitForChild("Lab_ConfigIA"))
local SILENCIO, GRITO = cfg.MIC.SILENCIO, cfg.MIC.GRITO -- ajuste no Lab_ConfigIA

local player = Players.LocalPlayer
local medidor = Instance.new("AudioAnalyzer")
medidor.Parent = SoundService
local fio = Instance.new("Wire")
fio.TargetInstance = medidor
fio.Parent = medidor

local dbMin, dbMax = 20 * math.log10(SILENCIO), 20 * math.log10(GRITO)
local ultimo, pico, horaEnvio = 0, 0, 0
while true do
	task.wait(0.1)
	local mic = player:FindFirstChildWhichIsA("AudioDeviceInput")
	if fio.SourceInstance ~= mic then fio.SourceInstance = mic end
	local ligado = mic ~= nil and not mic.Muted
	local nivel = 0
	if ligado and medidor.RmsLevel > SILENCIO then
		local db = 20 * math.log10(medidor.RmsLevel)
		nivel = math.clamp(math.ceil((db - dbMin) / (dbMax - dbMin) * 10), 1, 10)
	end
	player:SetAttribute("MicLigado", ligado)
	-- envia o maior volume do intervalo (evita inundar o servidor)
	pico = math.max(pico, nivel)
	if os.clock() - horaEnvio >= cfg.MIC.ENVIO then
		if pico > 0 or ultimo > 0 then enviar:FireServer(pico) end
		ultimo, pico, horaEnvio = pico, 0, os.clock()
	end
end
