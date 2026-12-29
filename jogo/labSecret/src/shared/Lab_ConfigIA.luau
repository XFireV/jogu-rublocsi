-- Lab_ConfigIA: todos os números ajustáveis (studs, s, studs/s, blocos 0-10)
local C = {}

C.DEBUG_IA = false -- imprime estado e decisões no Output
C.DESAFIO = { RESPIRACAO = true, HEATMAP = true, BLEFE = true, AMEACA_MIC = true }

C.JOGADOR = {
	ANDAR = 19.2, CORRER = 30, AGACHADO = 9, -- studs/s
	ABAIXAR = 1.4,                           -- studs
	BONUS_ENERGETICO = 12,                   -- studs/s
}
C.ITENS = { ENERGETICO_QTD = 8, ENERGETICO_DURACAO = 8, SORO_QTD = 4, SORO_DURACAO = 6, REAPARECE = 25 } -- s

C.BARULHO = {
	ANDAR = 2, CORRER = 5, AGACHADO = 1, PULO = 3, PEGAR = 1, USAR = 3, -- blocos
	VOZ_MULT = 0.5,        -- fração da voz somada quando combinada com outra ação (arredonda p/ baixo)
	QUEDA = 10,            -- blocos/s que a barra desce
	LIMITE_CORRIDA = 24.6, -- studs/s: acima disso é corrida
	DURA_PICO = 0.4,       -- s de um barulho curto
}
C.MIC = {
	SILENCIO = 0.0015, GRITO = 0.08, -- volume RMS (noise gate / 10 blocos)
	ENVIO = 0.2,                     -- s entre envios ao servidor
	VALIDADE = 0.5,                  -- s que o último envio vale
	SUBIDA_MAX = 8,                  -- blocos que pode subir por envio
}
C.OFEGANTE = { CORRIDA_MIN = 4, DURA = 4, NIVEL = 2 } -- s, s, blocos

C.MONSTRO = {
	PATRULHA = 12, PERSEGUICAO = 20.4,     -- studs/s
	VISAO = 80, ANGULO = 70, FARO = 9,     -- studs, graus, studs
	CONTATO = 5, ALCANCE = 4.8,            -- studs: notar colado / matar
	PROTECAO = 5,                          -- s ao renascer
}
C.FRENESI = { APOS = 60, CARGA = 4, DURACAO = 12, RECARGA = 45, MULT = 1.5 } -- s

C.AUDICAO = {
	STUDS_POR_BLOCO = 20, -- alcance em studs por barra do medidor (antes: 14)
	PERDA_PAREDE = 0.2,   -- fração do alcance perdida por parede
	CONF_PAREDE = 0.35,   -- queda de confiança por parede
	ERRO_PAREDE = 5,      -- studs de erro por parede
	ERRO_MAX = 14,        -- studs
	SEM_ROTA = 1.2,       -- multiplica a linha reta se não houver rota
	PERTO = 28,           -- studs: corrida/item "perto" = Tier 1 (antes: 22)
	MIC_GRITO = 7,        -- blocos: grito = Tier 1
	CACHE = 0.5,          -- s reaproveitando o cálculo de rota
}
C.ARBITRO = {
	PESO = { [0] = 10, [1] = 3, [2] = 2, [3] = 1 },
	TTL = { [0] = 0.5, [1] = 6, [2] = 4, [3] = 5 }, -- s
	MARGEM = 1.2,          -- novo precisa valer 20% mais
	COMPROMISSO = 1,       -- s antes de trocar no mesmo tier
	JUNTAR_RAIO = 12,      -- studs: mesma fonte vira um alerta só
	BACKLOG = 4,           -- vagas
	BACKLOG_VIDA = 20,     -- s
	PISO_INTENSIDADE = 0.15,
	PISO_DECAIMENTO = 0.2,
	HABITUACAO = 0.5,      -- penalidade do Tier 3 investigado vazio
	AMBIENTE_TTL = 3,      -- s (Tier 4)
	MULT_ESTADO = { BuscaAtiva = 1.2, Perseguicao = 0.8 },
}
C.FSM = {
	INVESTIGAR = 25, PERSEGUIR = 70, -- consciência 0-100
	SUBIDA = 80, QUEDA = 10,         -- pontos/s
	QUEDA_BUSCA = 1.8,               -- pontos/s durante a busca (antes: 3)
	INVESTIGAR_MAX = 25,             -- s
}
C.RASTREIO = {
	PREDICAO = 0.5,     -- s projetados na última velocidade
	PREDICAO_MAX = 14,  -- studs
	GRACA = 2.0,        -- s (antes: 1.2)
	GRAVA_APOS = 3.5,   -- s gravando migalhas após perder a visão (antes: 2)
	INTERVALO = 0.4,    -- s entre migalhas
	TTL = 8,            -- s (antes: 5)
	MAX = 15,           -- s de rastreio no total (antes: 9)
}
C.BUSCA = {
	PONTOS = 5, RAIO = 14, PAUSA = 0.8, MAX = 22, -- qtd, studs, s, s (antes: 3 e 14)
	HEAT_ALCANCE = 45,   -- studs
	HEAT_MEIA_VIDA = 60, -- s
}
C.BLEFE = { CHANCE = 0.2, DISTANCIA = 22, SILENCIO = 2 }  -- -, studs, s
C.AMEACA = { CHANCE = 0.5, ENCARAR = 1.2, VEL = 7 }       -- -, s, studs/s
C.TRAVA = { TEMPO = 1.5, TELEPORTE = 6 }                  -- s
C.ROTA_TENTATIVAS = 10 -- máximo de rotas testadas ao procurar ponto alcançável

C.PORTA = {
	ALCANCE = 8,        -- studs para usar
	SEGURAR = 0.35,     -- s segurando F = abrir em silêncio
	RAPIDA = 0.2, LENTA = 2, -- s
	BARULHO = 4,        -- blocos do toque rápido
	GIRO = 95,          -- graus
	MONSTRO_ALCANCE = 7, -- studs
	MONSTRO_TEMPO = 0.4, -- s
	ESPIAR_FOV = 55,    -- graus na fechadura
}
C.SALAS = {
	CHANCE_PATRULHA = 0.35, -- 0-1: entrar numa sala ao patrulhar
	CHANCE_BUSCA = 0.5,     -- 0-1: checar uma sala na busca
	ALCANCE_BUSCA = 45,     -- studs
}
C.INCLINAR = {
	ANGULO_CORPO = 30, ANGULO_CAMERA = 25, -- graus
	DESLOCA = 2,      -- studs da câmera para o lado
	CORPO_LADO = 0.8, -- studs do tronco para o lado
	TEMPO = 0.12,     -- s de suavização
	FOLGA = 0.7,      -- studs longe da parede
}
C.VISAO = {
	SUBIDA_MIN = 25, SUBIDA_MAX = 180, -- consciência/s: quase escondido / corpo todo
	PERTO_MULT = 0.8,                  -- bônus de perto (0 = desliga)
}

-- VIGÍLIA na porta trancada (irritacaoVigilia 0-100)
C.VIGILIA = {
	CHANCE = 0.35,        -- 0-1 base de ficar vigiando
	DURACAO = 7,          -- s base
	DECAI = 5,            -- pontos/s
	INTERVALO = 0.8,      -- s: cada tipo de som conta 1x por intervalo
	GANHO = { 6, 14, 30, 40, 55, 65, 75 }, -- pontos por 1..7 barras (8+ = enche)
	PICO_FORTE = 8,       -- barras: arromba na hora
	MEDIA = 35, CHEIA = 100, -- pontos
	CHANCE_ESPIAR = 0.5,  -- 0-1, 1x por vigília
	ESPERA = 20,          -- s sem tentar a mesma porta
	ALCANCE_SOM = 30,     -- studs
}
C.ESPIAR = { DURACAO = 1.8, REACAO = 0.6, ALCANCE = 22, ANGULO = 40 } -- s, s, studs, graus
C.ARROMBAR = {
	GOLPES = 4, TEMPO = 4,                   -- s
	GOLPES_FRENESI = 2, TEMPO_FRENESI = 1.6, -- s
	TREMOR_RAIO = 35, TREMOR_FORCA = 0.4,    -- studs
}
C.APRENDIZADO = { -- cresce a cada porta trancada encontrada (+ por porta, teto)
	CHANCE_MAIS = 0.1, CHANCE_MAX = 0.85,
	DURACAO_MAIS = 1.2, DURACAO_MAX = 13,            -- s
	SENSIBILIDADE_MAIS = 0.12, SENSIBILIDADE_MAX = 1.8, -- x
	BLEFE_AR_MAIS = 0.1, BLEFE_AR_MAX = 0.5,         -- 0-1 prende a respiração
}
C.MEMORIA = { VE = 35, PERTO = 10, INTERVALO = 0.5, CONSCIENCIA = 55 } -- studs, studs, s, pontos

-- FÔLEGO (segurar V)
C.FOLEGO = { GASTO = 20, VOLTA = 25, PUXADA_BARRAS = 3, ESPERA = 3 } -- %/s, %/s, barras, s

-- ESTAMINA (0-100)
C.ESTAMINA = {
	CORRER = 9, PULO = 8, PORTA_RAPIDA = 3,          -- %/s, %, %
	PANICO_RAIO = 45, PANICO_MAX = 7,                -- studs, %/s colado
	PANICO_FRENESI = 1.4, PANICO_PAREDE = 0.25,      -- x
	ESCURO_LIMIAR = 1.2, ESCURO_GASTO = 1, ESCURO_PISO = 20, -- luz (medir CELAS/corredor/apagada p/ recalibrar), %/s, %
	VOLTA = 12, ATRASO = 1.5,                        -- %/s, s
	EXAUSTO_TEMPO = 5, EXAUSTO_LENTO = 0.6, EXAUSTO_BARRAS = 4, -- s, fração perdida, barras
	RETORNO = 15, IMUNE = 3,                         -- % e s depois do cansaço
	ENERGETICO_RECARGA = 35, ENERGETICO_DRENO = 0.5, -- %, x
}

-- SANIDADE (0-100): desce ao ver o monstro, perto, fugindo ou no escuro
-- SANIDADE (0-100): desce ao ver o monstro, perto, fugindo ou no escuro
C.SANIDADE = {
	MAX = 100,
	ESCURO_LIMIAR = C.ESTAMINA.ESCURO_LIMIAR, -- acompanha a luz de escuro da estamina
	VISAO_DIST = 65,           -- studs máximos para contar como "ver o monstro"
	PROX_DIST = 26,            -- studs para drenar só pela proximidade
	DRENO_VER = 0.5,           -- %/s olhando para o monstro (era 6.5; ajustado p/ não estourar o teto)
	DRENO_PROX = 0.5,          -- %/s perto do monstro (mesmo atrás de parede)
	DRENO_FUGINDO = 0.35,      -- %/s enquanto o monstro estiver caçando/rastreando você
	DRENO_ESCURO = 0.2,        -- %/s no escuro
	DRENO_FRENESI_MULT = 1.35, -- multiplicador extra em frenesi
	DRENO_MAX = 1.05,          -- teto se o script somar os drenos (0.2 + 0.35 + 0.5)
	RECUPERA = 3.8,            -- %/s seguro e iluminado
	RECUPERA_ESPERA = 2.5,     -- s sem ameaça antes de voltar a subir
	LIMIAR_BAIXA = 50,
	LIMIAR_CRITICA = 25,
	PANICO_BARULHO = 4,        -- barras ao zerar (alerta o monstro próximo)
	PANICO_COOLDOWN = 8,       -- s entre surtos
}

C.MINIGAME = { -- cabo de guerra (botão direito)
	INICIO = 0.5,                       -- posição da barra 0-1
	FORCA = 0.28, FORCA_CRESCE = 0.07,  -- barra/s, barra/s a cada s
	GANHO = 0.07,                       -- barra por clique (exige 4 CPS no início, +1 CPS/s)
	CPS_MAX = 12,                       -- anti-autoclicker
	VEL_MIN = 12, VEL_MAX = 25,         -- studs/s conforme a barra
	FATOR_DURACAO = 0.5, DURACAO_MAX = 10, -- s extra por s resistido, s
	LENTO_MAIS = 0.025, LENTO_MAX = 0.8,   -- fração
	BARRAS_CADA = 2.5, BARRAS_MAX = 8,     -- s por barra extra, barras
}

-- VISÃO: multiplicadores do ganho de suspeita
C.VISAO.CENTRAL = 30        -- graus: meia-abertura da faixa central
C.VISAO.PERIF_ALCANCE = 45  -- studs na periferia
C.VISAO.PERIF_MOVENDO = 0.8 -- x na periferia, se mexendo
C.VISAO.PERIF_PARADO = 0.08 -- x na periferia, parado (quase nada)
C.VISAO.PARADO_VEL = 1      -- studs/s: abaixo disso conta como parado
C.VISAO.POSTURA = { AGACHADO_PARADO = 0.5, AGACHADO_ANDANDO = 0.8, PARADO = 1, ANDANDO = 1.25, CORRENDO = 1.6 } -- x
C.VISAO.LUZ = { CLARO = 3, SOMBRA = 1.6, MULT_CLARO = 1.2, MULT_SOMBRA = 0.65 } -- luz local, x

-- PÓS-DESPISTE: frustração e depois "Tenso"
C.FRUSTRACAO = { PERSEGUICAO_MIN = 3, DURA_MIN = 5, DURA_MAX = 8, VEL = 1.35, PORTA_FORTE = 0.15 } -- s, s, s, x, s
C.TENSO = { DURA_MIN = 15, DURA_MAX = 25, VEL = 1.12, OUVIDO = 1.4, BARRAS_ATE = 2 } -- s, s, x, x, barras

-- PATRULHA imprevisível
C.PATRULHA = {
	ESQUECE_MAX = 120, ESQUECE_PESO = 2,       -- s, expoente: área esquecida pesa mais
	VISITA_RAIO = 10,                          -- studs
	CRUZ_ESPERA = 30, CRUZ_TEMPO = 1.2, CRUZ_ANGULO = 60, -- s por cruzamento, s, graus
	OLHAR_ESPERA = 20, OLHAR_CHANCE = 0.12, OLHAR_PORTA_CHANCE = 0.3, -- s, a cada 3 s, após porta
	OLHAR_MIN = 0.8, OLHAR_MAX = 1.2,          -- s
	ESCUTA_MIN = 25, ESCUTA_MAX = 45, ESCUTA_CHANCE = 0.6, -- s, s, 0-1
	ESCUTA_DURA_MIN = 2, ESCUTA_DURA_MAX = 4, ESCUTA_OUVIDO = 1.35, -- s, s, x
}

-- PORTAS
C.PORTA.CHANCE_FECHAR = 0.35 -- 0-1: monstro fecha atrás de si
C.PORTA.FECHAR_DIST = 4.5    -- studs depois de passar
C.VIU = { -- "vi você entrar e trancar"
	JANELA = 6, DIST_PORTA = 10, ALCANCE = 45, VALE = 20, -- s, studs, studs, s
	MODO = "arrombar",                                  -- "arrombar" ou "vigilia"
	IRRITACAO = 85,                                     -- pontos, no modo "vigilia"
}
C.FERROLHO = { BARRAS = 2, ALCANCE = 22, BONUS = 25, COLADO = 7, ESPERA_ENTRAR = 1 } -- barras, studs, pontos, studs, s
C.ABAFA = { PORTA = 0.6, COLADO = 7 } -- x no alcance do som por porta fechada, studs

-- MÓVEIS (KitMoveis: Gaveta, Correr, Dobradica)
C.MOVEL = {
	ALCANCE = 8,                  -- studs para interagir
	SEGURAR = C.PORTA.SEGURAR,    -- s segurando F = abrir/fechar devagar (mesma UX das portas)
	LENTA_PADRAO = 2,             -- s (fallback se faltar VelocidadeFurtiva)
	RAPIDA_PADRAO = 0.2,          -- s (fallback se faltar VelocidadeRapida)
	RUIDO_FURTIVO_PADRAO = 1,     -- blocos (fallback se faltar NivelRuidoFurtivo)
	RUIDO_RAPIDO_PADRAO = 4,      -- blocos (fallback se faltar NivelRuidoRapido)
	EMITIR_RUIDO_FURTIVO = true,  -- mude para false para silêncio total ao abrir devagar
	ESTAMINA_RAPIDA = 2,          -- % gasto ao abrir/fechar rápido (0 desliga)
	DESLIGA_COLISAO_ABERTO = true,-- evita travar jogador/monstro em gavetas e portas abertas
	DESTACAR = true,              -- contorno sutil só na gaveta/porta mirada
	SONS = {                      -- opcional: preencha com IDs validados da sua biblioteca
		Gaveta = "",
		Correr = "",
		Dobradica = "",
		Trancado = "rbxassetid://9112997947",
	},
}

-- STEALTH (ZonaStealth: mesas, balcões e armários)
C.STEALTH = {
	DIST_ENTRADA = 2.6,       -- studs até PontoEntrada para começar a abaixar agachado
	DIST_SEM_PONTO = 2.0,     -- studs até a borda da zona caso não tenha PontoEntrada
	DIST_SAIR_EXTRA = 1.2,    -- folga extra antes de levantar ao sair (evita piscar)
	ALTURA_EM_PE = 4.8,       -- studs: abaixo disso conta como esconderijo baixo (mesa/balcão)
	FOLGA_TETO = 0.25,        -- studs entre o topo da cabeça e o teto da mesa
	REBAIXO_MAX = 2.8,        -- studs máximos que o modelo pode descer
	VEL_SUAVIZAR = 14,        -- velocidade da transição ao abaixar/subir
	CAM_ALTURA_MIN = 0.85,    -- altura mínima da câmera acima do chão (studs)
	EXIGIR_PORTA_ABERTA = true,-- em armários com porta, exige porta aberta para entrar
	MOSTRAR_HUD = true,       -- exibe indicador discreto "Escondido"
}

-- ACÚSTICA HÍBRIDA (direto por parede + líquido por portas/corredores, auto-adaptativa ao mapa)
C.ACUSTICA = {
	DIM_MIN_ESTRUTURA = 2.0,     -- ignora molduras/rodapés finos também chamados "Parede"
	DIST_UNIR_PAREDE = 1.5,      -- evita contar a mesma parede/batente duas vezes
	MAX_LINK_GRAFO = 65,         -- distância máxima (studs) entre nós adjacentes no ar
	MAX_VIZINHOS_NO = 14,        -- limite de conexões por nó (mantém o grafo leve)
	CACHE_TTL = 0.35,            -- s de cache para pares estáveis (invalidado ao mover porta)
	RETENCAO = {
		PAREDE = 0.65,           -- 35% de queda máxima por parede (dentro de 30%-40%)
		PORTA_FECHADA = 0.80,    -- 20% de queda (destrancada)
		PORTA_TRANCADA = 0.65,   -- 35% de queda (trancada)
		LAJE = 0.50,             -- 50% entre andares
		VIDRO = 0.72,            -- reservado p/ futuras vitrines no Andar 2
		JANELA_ABERTA = 0.90,    -- reservado p/ futuras aberturas no Andar 2
		CURVA_90 = 0.94,         -- 6% de atenuação por curva >= 60° no fluxo líquido
	},
	ESCONDERIJO = {              -- atenuação bidirecional (emitir E receber)
		ARMARIO = 0.70,          -- 30% de redução dentro de armário
		SOB_MESA = 0.86,         -- 14% de redução debaixo da mesa
	},
	LIMIAR_AUDICAO = 0.08,       -- intensidade mínima (0-1) para o monstro registrar o som
	LIMIAR_FORTE = 0.45,         -- acima disso conta como som forte (ex.: mesma sala / porta aberta)
}

-- 3 NÍVEIS DE BUSCA EM QUARTO (0 = sem quarto, "esconderijo" = viu esconder, "sala" = viu entrar/porta trancada, "frustrada" = perdeu antes)
C.BUSCA_NIVEIS = {
	D_CONFIRMAR_ESCONDERIJO = 18, -- studs: distância máxima para cravar em qual móvel o player entrou
	SALA_PONTOS_MIN = 3,          -- nível 2 (só viu entrar / fechou ou trancou a porta)
	SALA_PONTOS_MAX = 5,
	SALA_BONUS_TEMPO = 6,         -- s extras na dedução nível 2
	FRUSTRADA_PONTOS_MAX = 2,     -- nível 3 (busca frustrada sem ver entrar no quarto)
	FRUSTRADA_TEMPO_MULT = 0.6,   -- 40% menos tempo checando
}

-- BOOST EM CORREDOR RETO E LARGO (0% -> +20% em 4s)
C.BOOST_CORREDOR = {
	ATIVO = true,
	BOOST_MAX = 0.20,            -- +20%
	TEMPO_SUBIDA = 4.0,          -- 0 -> 20% em 4 s (+0.05/s)
	TEMPO_DESCIDA = 0.40,        -- desaceleração ao perder condição
	COOLDOWN = 1.2,              -- s antes de carregar novamente
	INTERVALO_SONDA = 0.15,      -- s entre varreduras de raycast
	DOT_MIN = 0.92,              -- exige corrida praticamente reta
	L_MIN = 30,                  -- studs livres à frente (parede/porta fechada cancela)
	DIST_SONDAS = { 4, 12, 20, 28 }, -- estações laterais à frente
	LARGURA_MIN = 9,             -- studs parede-a-parede (mais estreito cancela)
	LARGURA_MAX = 24,            -- studs parede-a-parede (acima ou sem parede = cruzamento/vão)
	MAX_FALHAS_LATERAIS = 0,     -- 0 = estrito (qualquer cruzamento/abertura lateral cancela)
	TETO_VELOCIDADE = 0,         -- 0 = sem teto; ex.: 32 se quiser limitar frenesi/frustrado
	RAIO_PASSO_MULT = 1.0,       -- +20% no raio dos passos do monstro no pico do boost
	APENAS_PERSEGUICAO = true,   -- true = só acelera caçando/flanqueando
}

-- PROGRESSÃO (XP, níveis, roleta de skills, pity, raridades e buffs reais)
C.PROGRESSAO = {
	TEMPO_PAUSA_EVOLUCAO = 30, -- s: monstro fica imóvel ao evoluir de nível

	MONSTRO = {
		XP_POR_MIN = 45,        -- XP passivo a cada minuto (creditado continuamente)
		XP_QUEBRAR_PORTA = 35,
		XP_DETECTAR = 20,
		COOLDOWN_DETECTAR = 25, -- s por jogador (evita farm em quina)
		XP_PERDER_PLAYER = 30,
		COOLDOWN_FUGA = 8,      -- s por jogador
		XP_MATAR = 100,         -- +1 ponto no banco de atributos
		COOLDOWN_SOM_METRICA = 2.5, -- s por fonte para contar na métrica de audição

		XP_BASE = 100,          -- nível 0 -> 1
		XP_POR_NIVEL = 45,      -- incremento linear por nível

		-- chance base (%) de ganhar skill ativa ao subir para o nível indicado
		CHANCE_SKILL = {
			[1] = 5,
			[2] = 9,
			[3] = 14,
			[4] = 25,
			[5] = 32.5,
			[6] = 40,
			[7] = 47.5,
			[8] = 60,
			[9] = 80,
			[10] = 100,
		},
		CHANCE_SKILL_POS_10 = 100,
		PITY_DIVISOR = 5,       -- soma das falhas desde o último acerto / 5
		SORTE_BONUS_SKILL = 10, -- +10% por ponto de Sorte na chance de skill vir

		RARIDADE = {
			COMUM = 55,
			RARO = 30,
			MUTACAO = 15,
			SORTE_COMUM_DELTA = 5,   -- -5% por ponto de Sorte (piso 0)
			SORTE_RARO_DELTA = 5,    -- +5% por ponto de Sorte
			SORTE_MUTACAO_DELTA = 5, -- +5% por ponto de Sorte
		},

		-- regras para escolha automática do atributo ao subir de nível
		GATILHO_FUGAS_VEL = 2,    -- >= 2 fugas na janela -> Velocidade
		GATILHO_DETEC_BAIXO = 1,  -- <= 1 detecção e <= 2 sons -> Visão ou Audição
		GATILHO_SONS_BAIXO = 2,

		-- tetos por atributo (mantém o jogo desafiador sem quebrar de vez)
		MAX_ATRIBUTOS = {
			visao = 5,
			audicao = 5,
			velocidade = 5,
			sorte = 5,
		},

		-- buffs reais por ponto (impacto direto e perceptível na gameplay)
		BUFFS = {
			VEL_PCT = 0.10,        -- +10%/pt em patrulha e perseguição (5 pts = 30.6 studs/s base!)
			VISAO_DIST_PCT = 0.18, -- +18%/pt no alcance visual (80 -> 152 studs em 5 pts)
			VISAO_ANGULO = 8,      -- +8°/pt no cone de visão (teto 125°)
			VISAO_FARO = 2.5,      -- +2.5 studs/pt no faro (9 -> 21.5 studs)
			VISAO_SUBIDA_PCT = 0.20, -- +20%/pt na velocidade de detecção
			AUDICAO_PCT = 0.20,    -- +20%/pt no alcance de audição (20 -> 40 studs/bloco)
			AUDICAO_LIMIAR_PCT = 0.12, -- -12%/pt no limiar mínimo (ouve sons bem mais baixos)
			AUDICAO_PRESSAO = 2.5, -- +2.5 studs/pt no alcance da respiração sob pressão
		},
	},

	PLAYER = {
		XP_POR_MIN = 40,       -- apenas passivo enquanto vivo
		XP_BASE = 80,          -- nível 0 -> 1
		XP_POR_NIVEL = 40,
		OPCOES_POR_NIVEL = 3,
	},
}

return C