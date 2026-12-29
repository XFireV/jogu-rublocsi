-- src/shared/Lab_PCConteudo.luau
local Lab_PCConteudo = {}

-- Cole aqui os rbxassetid:// de áudio que você tiver permissão no Roblox.
-- Enquanto estiver vazio (""), toda a lógica visual e de evento para a IA funciona sem tocar som inválido.
Lab_PCConteudo.SOM_DESPERTADOR_ID = ""
Lab_PCConteudo.SOM_MENSAGEM_ID = ""

Lab_PCConteudo.TEMPO_BOOT = 4.0
Lab_PCConteudo.CHANCE_ARQUIVOS_EXTRAS = 0.30
Lab_PCConteudo.MIN_PCS_COM_PISTA = 2
Lab_PCConteudo.MAX_BUSCAS_RECENTES = 5
Lab_PCConteudo.MAX_DOWNLOADS_SIMULTANEOS = 6
Lab_PCConteudo.EXPOENTE_VELOCIDADE_DOWNLOAD = 1.15
Lab_PCConteudo.CHANCE_ARQUIVO_EXTRA_PENDRIVE = 0.45

function Lab_PCConteudo.criarArquivosPendrive(pendriveId: string): { any }
	local arquivos = {
		{
			id = pendriveId .. "_placeholder",
			tipo = "exe",
			nomeArquivo = "arquivo.exe",
			conteudoTexto = "",
			tamanhoLabel = "1 KB",
		},
	}
	if Random.new():NextNumber() < Lab_PCConteudo.CHANCE_ARQUIVO_EXTRA_PENDRIVE then
		if Random.new():NextInteger(1, 2) == 1 then
			table.insert(arquivos, {
				id = pendriveId .. "_lembrete",
				tipo = "txt",
				nomeArquivo = "lembrete.txt",
				conteudoTexto = "Arquivo de texto do pendrive.",
				tamanhoLabel = "1 KB",
			})
		else
			table.insert(arquivos, {
				id = pendriveId .. "_pasta",
				tipo = "pasta",
				nome = "Documentos",
				arquivos = {
					{
						id = pendriveId .. "_lembrete",
						tipo = "txt",
						nome = "lembrete.txt",
						conteudo = "Arquivo de texto do pendrive.",
					},
				},
			})
		end
	end
	return arquivos
end

Lab_PCConteudo.ALARME = {
	DURACAO_MIN = 5,
	DURACAO_MAX = 300,
	DURACAO_PADRAO = 15,
	TEMPO_TOCANDO = 12,
	INTERVALO_SOM_IA = 1.0,
	ROLLOFF_MIN = 8,
	ROLLOFF_MAX_BASE = 75,
}

Lab_PCConteudo.CHAT = {
	MAX_CHARS = 180,
	COOLDOWN_SEG = 1.0,
	MAX_MENSAGENS_POR_CANAL = 30,
	CANAIS = {
		{ id = "geral", nome = "Chat em grupo", descricao = "Conversa da equipe" },
	},
}

Lab_PCConteudo.MUSICAS = {
	{ id = "estacao_01", nome = "Rádio do laboratório", soundId = "", efeito = "Recupera lentamente a sanidade próxima ao PC." },
	{ id = "estacao_02", nome = "Sinal de manutenção", soundId = "", efeito = "A música gera ruído audível para a entidade." },
}

Lab_PCConteudo.DOWNLOADS = {
	{
		id = "protocolo_fusiveis",
		nomeArquivo = "protocolo_fusiveis.txt",
		tamanhoLabel = "18 KB",
		tempoSegundos = 6,
		conteudoTexto = "PROTOCOLO DE FUSÍVEIS\n\nDesligue o circuito antes de substituir o cartucho cerâmico. A linha B continua instável desde o incidente 04.",
	},
	{
		id = "relatorio_incidente_04",
		nomeArquivo = "incidente_04.txt",
		tamanhoLabel = "2.4 MB",
		tempoSegundos = 12,
		conteudoTexto = "RELATÓRIO 04 — ACESSO RESTRITO\n\nA equipe registrou resposta da entidade a sinais sonoros repetitivos. O arquivo original foi removido após a evacuação.",
	},
	{
		id = "mapa_rotas",
		nomeArquivo = "mapa_rotas.txt",
		tamanhoLabel = "640 KB",
		tempoSegundos = 9,
		conteudoTexto = "ROTAS DE SERVIÇO\n\nCorredor leste: saída próxima à sala elétrica.\nCorredor norte: manter a porta corta-fogo destrancada durante evacuação.",
	},
	{
		id = "backup_turno",
		nomeArquivo = "backup_turno.txt",
		tamanhoLabel = "4.1 MB",
		tempoSegundos = 18,
		conteudoTexto = "BACKUP DO TURNO\n\n02:14 — Interferência no switch da ala leste.\n02:17 — Terminais reiniciados.\n02:19 — Nenhuma equipe respondeu pelo rádio.",
	},
}

local function anexoPorId(id: string): any?
	for _, arquivo in ipairs(Lab_PCConteudo.DOWNLOADS) do
		if arquivo.id == id then return arquivo end
	end
	return nil
end

Lab_PCConteudo.EMAILS = {
	{
		id = "email_cafe",
		remetente = "Copa do escritório",
		assunto = "O café acabou (de novo)",
		data = "12/11 • 08:12",
		corpo = "O café acabou no armário da copa. A reposição chega amanhã; por favor, não use o pó reservado para a equipe da manhã.",
	},
	{
		id = "email_cracha",
		remetente = "Recepção",
		assunto = "Lembrete: crachá visível",
		data = "12/11 • 09:30",
		corpo = "Lembrete amigável: mantenha o crachá visível nas áreas técnicas. Visitantes devem ser acompanhados o tempo todo.",
	},
	{
		id = "email_turno_noturno",
		remetente = "Renata — Suporte de TI",
		assunto = "Reinicializações durante o turno",
		data = "12/11 • 23:48",
		corpo = "Se um terminal reiniciar sozinho, não permaneça no laboratório para verificar a causa. O gerador auxiliar está apresentando oscilações e o corredor leste deve ser evitado.",
		anexoId = "backup_turno",
		anexo = anexoPorId("backup_turno"),
	},
	{
		id = "email_ar_condicionado",
		remetente = "Facilities",
		assunto = "Ar-condicionado do corredor norte",
		data = "12/11 • 22:04",
		corpo = "O ar-condicionado do corredor norte foi ajustado. Se voltar a fazer aquele ruído de batida, abra um chamado pela manhã.",
	},
	{
		id = "email_sala_eletrica",
		remetente = "Marcos — Manutenção",
		assunto = "Fusíveis da ala B",
		data = "13/11 • 00:16",
		corpo = "Anexei o protocolo revisado. O circuito precisa ser desligado antes da troca. Não use o rádio da sala elétrica enquanto o painel estiver energizado.",
		anexoId = "protocolo_fusiveis",
		anexo = anexoPorId("protocolo_fusiveis"),
	},
	{
		id = "email_reuniao",
		remetente = "Coordenação",
		assunto = "Reunião de manutenção cancelada",
		data = "13/11 • 00:42",
		corpo = "A reunião de manutenção foi cancelada. A equipe da ala leste deve aguardar novas instruções e evitar reinicializações desnecessárias.",
	},
	{
		id = "email_incidente_04",
		remetente = "Arquivo interno",
		assunto = "Solicitação de cópia — incidente 04",
		data = "13/11 • 01:03",
		corpo = "A cópia do relatório foi liberada para análise. O acesso será encerrado quando o sistema detectar outra queda de energia.",
		anexoId = "relatorio_incidente_04",
		anexo = anexoPorId("relatorio_incidente_04"),
	},
}

Lab_PCConteudo.SUGESTOES_BUSCA = {
	"fusíveis",
	"despertador",
	"anomalia",
	"portas",
	"armários",
}

Lab_PCConteudo.ARTIGOS = {
	{
		id = "fusiveis",
		titulo = "Manutenção da Sala Elétrica e Fusíveis",
		url = "bingle.lab/intranet/fusiveis",
		resumo = "Procedimento para troca de fusíveis cerâmicos nos painéis principais e alerta de queda de energia.",
		palavras = { "fusivel", "fusiveis", "energia", "eletrica", "painel", "luz", "disjuntor", "apagao" },
		tags = { "manutencao", "download", "circuito" },
		downloadId = "protocolo_fusiveis",
		conteudo = "Os quadros principais da ala elétrica utilizam fusíveis de cartucho cerâmico.\n\n• Indicador verde: linha energizada.\n• Indicador vermelho ou slot vazio: requer substituição imediata.\n• Atenção: quedas de energia desligam os terminais e reduzem a visibilidade do setor.",
	},
	{
		id = "despertador",
		titulo = "Alerta Sonoro e Uso de Despertadores nos Terminais",
		url = "bingle.lab/intranet/terminais-audio",
		resumo = "Temporizadores emitem alarme espacial e ruído periódico para atrair a entidade.",
		palavras = { "relogio", "despertador", "alarme", "som", "barulho", "distrair", "enganar", "audio", "3d" },
		conteudo = "Todos os terminais possuem um temporizador programável.\n\n• Ao zerar, o alarme toca na posição do computador com alcance espacial.\n• O pulso acústico periódico pode atrair a entidade; desligar o gabinete ou cancelar o alarme interrompe o som.",
	},
	{
		id = "anomalia",
		titulo = "Registro Interno: Anomalia Elétrica",
		url = "bingle.lab/arquivo/incidente-04",
		resumo = "Relatório parcial sobre entidade composta por cabos, bobinas de indução e captação acústica.",
		palavras = { "monstro", "anomalia", "criatura", "cabo", "bobina", "rj45", "frenesi", "som", "visao" },
		tags = { "incidente", "relatorio", "download" },
		downloadId = "relatorio_incidente_04",
		conteudo = "Observações preliminares indicam alta sensibilidade a estímulos visuais e acústicos:\n\n• Ruídos fortes e portas batidas rapidamente chamam a atenção pelos corredores.\n• Portas trancadas podem ser forçadas após impactos repetidos.\n• A entidade apresenta períodos de sobrecarga (aumento súbito de velocidade) e pausas de recalibração.",
	},
	{
		id = "portas",
		titulo = "Protocolo de Portas e Trancas do Laboratório",
		url = "bingle.lab/seguranca/portas",
		resumo = "Recomendações sobre abertura lenta, fechamento e bloqueio de setores.",
		palavras = { "porta", "portas", "trancar", "fechar", "abrir", "vigilia", "silencio" },
		tags = { "rotas", "download", "seguranca" },
		downloadId = "mapa_rotas",
		conteudo = "As portas internas do complexo contam com vedação acústica parcial.\n\n• Abrir devagar gera menos ruído do que empurrar rapidamente.\n• Mesmo trancada, uma porta não garante isolamento permanente — use rotas alternativas.",
	},
	{
		id = "armarios",
		titulo = "Diretrizes de Ocultação em Ambientes Fechados",
		url = "bingle.lab/seguranca/stealth",
		resumo = "Cuidados ao utilizar armários, mesas e áreas escuras durante evacuação.",
		palavras = { "armario", "armarios", "esconder", "mesa", "stealth", "agachar", "folego", "sanidade" },
		conteudo = "Em caso de encontro direto:\n\n• Rompa a linha de visão antes de entrar em armários ou sob mesas.\n• Controle a respiração em proximidade extrema.\n• Longos períodos no escuro ou sob perseguição afetam a estabilidade mental da equipe.",
	},
	{
		id = "itens",
		titulo = "Estoque de Campo: Energético e Soro",
		url = "bingle.lab/suprimentos/itens",
		resumo = "Notas rápidas sobre estimulantes disponíveis nas salas de apoio.",
		palavras = { "energetico", "soro", "item", "itens", "estamina", "correr", "velocidade" },
		conteudo = "Unidades de suporte disponíveis no laboratório:\n\n• Energético: aumento temporário de deslocamento em situações críticas.\n• Soro: recuperação assistida conforme protocolos internos.",
	},
}

function Lab_PCConteudo.obterSugestoesBuscaAleatorias(quantidade: number?): { string }
	local termos: { string } = {}
	local vistos: { [string]: boolean } = {}
	for _, artigo in ipairs(Lab_PCConteudo.ARTIGOS) do
		for _, termo in ipairs(artigo.palavras or {}) do
			local normalizado = Lab_PCConteudo.normalizar(termo)
			if normalizado ~= "" and not vistos[normalizado] and #Lab_PCConteudo.buscar(normalizado) > 0 then
				vistos[normalizado] = true
				table.insert(termos, termo)
			end
		end
		for _, termo in ipairs(artigo.tags or {}) do
			local normalizado = Lab_PCConteudo.normalizar(termo)
			if normalizado ~= "" and not vistos[normalizado] and #Lab_PCConteudo.buscar(normalizado) > 0 then
				vistos[normalizado] = true
				table.insert(termos, termo)
			end
		end
	end
	for i = #termos, 2, -1 do
		local j = math.random(1, i)
		termos[i], termos[j] = termos[j], termos[i]
	end
	local resultado = {}
	for i = 1, math.min(quantidade or 4, #termos) do
		table.insert(resultado, termos[i])
	end
	return resultado
end

-- Pool de arquivos extras (.txt e pastas) sorteados por PC (30% + garantia de pistas)
Lab_PCConteudo.EXTRAS_POOL = {
	{
		id = "pasta_eletrica",
		tipo = "pasta",
		nome = "Manutencao_Eletrica",
		pista = true,
		arquivos = {
			{
				id = "leia_primeiro",
				tipo = "txt",
				nome = "leia_primeiro.txt",
				conteudo = "Turno da noite:\nSe as luzes do corredor começarem a piscar, verifique a sala elétrica antes de reiniciar qualquer terminal.\nOs quadros ficam logo após o tapete isolante com faixa amarela.",
			},
			{
				id = "quadro_fusiveis",
				tipo = "txt",
				nome = "quadro_fusiveis.txt",
				conteudo = "Status dos barramentos:\n- Linha A: LED verde (estável)\n- Linha B: slot vazio após curto\n- Reserva: procurar fusíveis cerâmicos antes de subir o disjuntor geral.",
			},
		},
	},
	{
		id = "pasta_incidente",
		tipo = "pasta",
		nome = "Relatorio_Incidente",
		pista = true,
		arquivos = {
			{
				id = "anomalia_notas",
				tipo = "txt",
				nome = "anomalia_notas.txt",
				conteudo = "Registro #14:\nO corpo parece feito de cabos blindados com conectores RJ45 nas extremidades.\nNão tente correr por corredor reto se ele já estiver carregando a sobrecarga.",
			},
			{
				id = "teste_som",
				tipo = "txt",
				nome = "teste_som.txt",
				conteudo = "Teste acústico concluído.\nO alarme do terminal emite pulsos periódicos. Arme o temporizador e saia para um esconderijo antes de atravessar a ala norte.",
			},
		},
	},
	{
		id = "txt_lembrete_turno",
		tipo = "txt",
		nome = "lembrete_turno.txt",
		pista = false,
		conteudo = "Não deixar a porta do escritório encostada no fim do expediente.\nO fecho automático anda falhando desde terça-feira e o ruído da trava ecoa até o corredor principal.",
	},
	{
		id = "txt_checklist",
		tipo = "txt",
		nome = "checklist_fechamento.txt",
		pista = false,
		conteudo = "[x] Desligar impressora\n[x] Conferir estoque de soro\n[ ] Baixar volume dos terminais\n[ ] Checar tranca do setor elétrico",
	},
	{
		id = "pasta_rh",
		tipo = "pasta",
		nome = "Arquivos_RH",
		pista = false,
		arquivos = {
			{
				id = "aviso_horas",
				tipo = "txt",
				nome = "aviso_horas.txt",
				conteudo = "Comunicado interno:\nAs horas extras da madrugada permanecem suspensas até a liberação técnica do andar superior.",
			},
			{
				id = "escala_noite",
				tipo = "txt",
				nome = "escala_noite.txt",
				conteudo = "Escala provisória:\n- Segunda/Quarta: Marcos (Elétrica)\n- Terça/Quinta: Renata (TI)\n- Sexta: plantão reduzido.",
			},
		},
	},
	{
		id = "txt_log_rede",
		tipo = "txt",
		nome = "log_rede.txt",
		pista = false,
		conteudo = "02:14 - Interferência detectada no switch da ala leste.\n02:17 - Perda de pacote nas portas 1 a 8.\n02:19 - Recomenda-se usar o What's Up em volume baixo durante manutenção.",
	},
}

local MAPA_ACENTOS = {
	["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a",
	["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a",
	["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
	["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
	["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
	["Í"] = "i", ["Ì"] = "i", ["Î"] = "i", ["Ï"] = "i",
	["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
	["Ó"] = "o", ["Ò"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
	["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u",
	["Ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u",
	["ç"] = "c", ["Ç"] = "c",
}

function Lab_PCConteudo.normalizar(texto: string): string
	local s = string.lower(texto or "")
	for ac, sem in pairs(MAPA_ACENTOS) do
		s = string.gsub(s, ac, sem)
	end
	s = string.gsub(s, "^%s+", "")
	s = string.gsub(s, "%s+$", "")
	return s
end

function Lab_PCConteudo.buscarArtigoPorId(id: string): any?
	for _, art in ipairs(Lab_PCConteudo.ARTIGOS) do
		if art.id == id then
			return art
		end
	end
	return nil
end

function Lab_PCConteudo.obterCanal(id: string): any?
	for _, canal in ipairs(Lab_PCConteudo.CHAT.CANAIS) do
		if canal.id == id then
			return canal
		end
	end
	return nil
end

function Lab_PCConteudo.obterEmailPorId(id: string): any?
	for _, email in ipairs(Lab_PCConteudo.EMAILS) do
		if email.id == id then
			return email
		end
	end
	return nil
end

function Lab_PCConteudo.obterDownloadPorId(id: string): any?
	for _, arquivo in ipairs(Lab_PCConteudo.DOWNLOADS) do
		if arquivo.id == id then
			return arquivo
		end
	end
	return nil
end

function Lab_PCConteudo.buscarExtraPorId(extras: { any }, extraId: string, pastaId: string): any?
	if pastaId ~= "" then
		for _, item in ipairs(extras) do
			if item.tipo == "pasta" and item.id == pastaId and typeof(item.arquivos) == "table" then
				for _, arq in ipairs(item.arquivos) do
					if arq.id == extraId then
						return arq
					end
				end
			end
		end
	end
	for _, item in ipairs(extras) do
		if item.id == extraId then
			return item
		end
	end
	return nil
end

function Lab_PCConteudo.buscar(consulta: string): { any }
	local q = Lab_PCConteudo.normalizar(consulta)
	if q == "" then
		return {}
	end

	local termos = {}
	for t in string.gmatch(q, "%S+") do
		table.insert(termos, t)
	end

	local encontrados = {}
	for _, art in ipairs(Lab_PCConteudo.ARTIGOS) do
		local tags = table.concat(art.tags or {}, " ")
		local base = Lab_PCConteudo.normalizar(art.titulo .. " " .. art.resumo .. " " .. art.conteudo .. " " .. art.url .. " " .. tags)
		local score = 0
		for _, termo in ipairs(termos) do
			if string.find(Lab_PCConteudo.normalizar(art.titulo), termo, 1, true) then
				score += 4
			end
			if string.find(base, termo, 1, true) then
				score += 2
			end
			for _, kw in ipairs(art.palavras or {}) do
				if string.find(kw, termo, 1, true) or string.find(termo, kw, 1, true) then
					score += 3
					break
				end
			end
			for _, tag in ipairs(art.tags or {}) do
				if string.find(tag, termo, 1, true) or string.find(termo, tag, 1, true) then
					score += 3
					break
				end
			end
		end
		if score > 0 then
			table.insert(encontrados, { artigo = art, score = score })
		end
	end

	table.sort(encontrados, function(a, b)
		return a.score > b.score
	end)

	local saida = {}
	for _, item in ipairs(encontrados) do
		table.insert(saida, item.artigo)
	end
	return saida
end

return Lab_PCConteudo