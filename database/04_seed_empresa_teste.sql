-- =============================================================================
-- SALURIS - Massa de Dados Realista e Idempotente (V2)
-- Executado automaticamente na inicializacao da aplicacao (@Order(4)),
-- apos SchemaInitializer, AdminBootstrapRunner e LocalDemoSeedRunner.
--
-- Objetivo:
--   1) Vincular a empresa do usuario rh@saluris.com.br a empresa SST de
--      empresa@saluris.com.br, mantendo empresa_id/usuarios preservados.
--   2) Popular colaboradores, historico homologado, pendencias dentro e fora
--      da janela de 1 mes, agendamentos, exames aguardando assinatura e
--      devolvidos na empresa do rh@saluris.com.br.
--   3) Criar e vincular outras empresas clientes (Alfa Metalurgia e Beta
--      Logistica) a empresa SST de empresa@saluris.com.br, com seus respectivos
--      colaboradores, matrizes, filas completas, laudos, documentos e auditoria.
--   4) Vincular e popular filas completas para medico@saluris.com.br (exames e
--      laudos aguardando assinatura, homologados, revisados e sigilo medico) e
--      especialista@saluris.com.br (regras de matriz, fila tecnica, documentos
--      com alerta de 1 mes, laudos, notificacoes e conversas de IA).
-- =============================================================================

DO $$
DECLARE
    -- Usuarios base ja existentes
    v_sst_adm_id    BIGINT;
    v_sst_id        BIGINT;
    v_senha_padrao  VARCHAR(100);

    v_rh_id         BIGINT;
    v_rh_emp_id     BIGINT;

    v_esp_id        BIGINT;
    v_esp_emp_id    BIGINT;

    v_med_id        BIGINT;
    v_med_emp_id    BIGINT;
    v_med_crm       VARCHAR(20);
    v_med_uf        CHAR(2);

    -- Equipe SST complementar (para dashboard comparativo de volumetria)
    v_esp2_id       BIGINT;
    v_med2_id       BIGINT;
    v_med2_crm      VARCHAR(20) := '942180';
    v_med2_uf       CHAR(2) := 'SP';

    -- Outras empresas clientes vinculadas a empresa SST
    v_alfa_id       BIGINT;
    v_rh_alfa_id    BIGINT;
    v_beta_id       BIGINT;
    v_rh_beta_id    BIGINT;

    -- Catalogos globais
    t_clinico       BIGINT;
    t_audio         BIGINT;
    t_espiro        BIGINT;
    t_acuidade      BIGINT;
    t_hemo          BIGINT;
    t_ecg           BIGINT;
    t_glicemia      BIGINT;

    doc_pgr         BIGINT;
    doc_pcmso       BIGINT;
    doc_ltcat       BIGINT;

    laudo_ltcat     BIGINT;
    laudo_insal     BIGINT;
    laudo_peric     BIGINT;
    laudo_ergo      BIGINT;

    -- Estrutura empresa RH principal (rh@saluris.com.br)
    u_rh_matriz     BIGINT;
    u_rh_term       BIGINT;
    f_rh_oper       BIGINT;
    f_rh_aux        BIGINT;
    f_rh_manut      BIGINT;
    f_rh_adm        BIGINT;
    f_rh_mot        BIGINT;
    s_rh_porto      BIGINT;
    s_rh_armaz      BIGINT;
    s_rh_manut      BIGINT;
    s_rh_adm        BIGINT;
    s_rh_transp     BIGINT;

    -- Matriz empresa RH principal
    m_rh_clin_manut BIGINT;
    m_rh_espir_manut BIGINT;
    m_rh_audio_manut BIGINT;
    m_rh_acuid_manut BIGINT;
    m_rh_clin_armaz BIGINT;
    m_rh_glic_armaz BIGINT;
    m_rh_clin_porto BIGINT;
    m_rh_hemo_porto BIGINT;
    m_rh_audio_porto BIGINT;
    m_rh_acuid_porto BIGINT;
    m_rh_clin_transp BIGINT;
    m_rh_ecg_transp BIGINT;
    m_rh_glic_transp BIGINT;
    m_rh_clin_adm   BIGINT;
    m_rh_acuid_adm  BIGINT;

    -- Colaboradores novos na empresa RH principal
    c_camila        BIGINT;
    c_lucas         BIGINT;
    c_mariana       BIGINT;
    c_thiago        BIGINT;
    c_patricia      BIGINT;

    -- Estrutura Alfa Metalurgia
    u_alfa_planta   BIGINT;
    f_alfa_sold     BIGINT;
    f_alfa_torn     BIGINT;
    f_alfa_qual     BIGINT;
    s_alfa_cald     BIGINT;
    s_alfa_usin     BIGINT;
    s_alfa_qual     BIGINT;
    m_alfa_clin_c   BIGINT;
    m_alfa_espir_c  BIGINT;
    m_alfa_audio_u  BIGINT;
    m_alfa_clin_u   BIGINT;
    m_alfa_acuid_q  BIGINT;
    c_felipe        BIGINT;
    c_renata        BIGINT;
    c_bruno         BIGINT;

    -- Estrutura Beta Logistica
    u_beta_cd       BIGINT;
    f_beta_conf     BIGINT;
    f_beta_patio    BIGINT;
    f_beta_tec      BIGINT;
    s_beta_exp      BIGINT;
    s_beta_frota    BIGINT;
    s_beta_sst      BIGINT;
    m_beta_clin_e   BIGINT;
    m_beta_glic_e   BIGINT;
    m_beta_ecg_f    BIGINT;
    m_beta_clin_f   BIGINT;
    m_beta_audio_s  BIGINT;
    c_diego         BIGINT;
    c_vanessa       BIGINT;
    c_gustavo       BIGINT;

    -- Referencias de registros inseridos para notificacoes, laudos e IA
    v_doc_id        BIGINT;
    v_doc_pgr_id    BIGINT;
    v_exame_id      BIGINT;
    v_laudo_id      BIGINT;
    v_conv_id       BIGINT;
    v_sha_padrao    CHAR(64) := 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
BEGIN
    -- =========================================================================
    -- 1. LOCALIZACAO E VINCULACAO DOS USUARIOS BASE JA EXISTENTES
    -- =========================================================================
    SELECT id, empresa_id, senha_hash
      INTO v_sst_adm_id, v_sst_id, v_senha_padrao
      FROM usuarios
     WHERE LOWER(email) = 'empresa@saluris.com.br'
     LIMIT 1;

    IF v_sst_adm_id IS NULL OR v_sst_id IS NULL THEN
        RAISE NOTICE 'Usuario empresa@saluris.com.br nao encontrado; massa complementar ignorada.';
        RETURN;
    END IF;

    -- Garante que a empresa de empresa@saluris.com.br esteja marcada como SST ativa
    UPDATE empresas
       SET tipo = 'SST',
           empresa_sst_id = NULL,
           ativa = TRUE
     WHERE id = v_sst_id;

    -- Localiza e vincula especialista@saluris.com.br a mesma empresa SST
    SELECT id, empresa_id
      INTO v_esp_id, v_esp_emp_id
      FROM usuarios
     WHERE LOWER(email) = 'especialista@saluris.com.br'
     LIMIT 1;

    IF v_esp_id IS NOT NULL THEN
        IF v_esp_emp_id <> v_sst_id THEN
            DELETE FROM ia_conversas WHERE usuario_id = v_esp_id AND empresa_id <> v_sst_id;
            UPDATE usuarios
               SET empresa_id = v_sst_id,
                   ativo = TRUE
             WHERE id = v_esp_id;
        ELSE
            UPDATE usuarios SET ativo = TRUE WHERE id = v_esp_id;
        END IF;
    END IF;

    -- Localiza e vincula medico@saluris.com.br a mesma empresa SST
    SELECT id, empresa_id, COALESCE(crm, '654321'), COALESCE(crm_uf, 'SP')
      INTO v_med_id, v_med_emp_id, v_med_crm, v_med_uf
      FROM usuarios
     WHERE LOWER(email) = 'medico@saluris.com.br'
     LIMIT 1;

    IF v_med_id IS NOT NULL THEN
        IF v_med_emp_id <> v_sst_id THEN
            DELETE FROM ia_conversas WHERE usuario_id = v_med_id AND empresa_id <> v_sst_id;
            UPDATE usuarios
               SET empresa_id = v_sst_id,
                   crm = v_med_crm,
                   crm_uf = v_med_uf,
                   ativo = TRUE
             WHERE id = v_med_id;
        ELSE
            UPDATE usuarios
               SET crm = v_med_crm,
                   crm_uf = v_med_uf,
                   ativo = TRUE
             WHERE id = v_med_id;
        END IF;
    END IF;

    -- Localiza rh@saluris.com.br e vincula sua empresa CLIENTE a empresa SST
    SELECT id, empresa_id
      INTO v_rh_id, v_rh_emp_id
      FROM usuarios
     WHERE LOWER(email) = 'rh@saluris.com.br'
     LIMIT 1;

    IF v_rh_id IS NOT NULL THEN
        IF v_rh_emp_id = v_sst_id THEN
            SELECT id INTO v_rh_emp_id FROM empresas WHERE cnpj = '11222333000181' LIMIT 1;
            IF v_rh_emp_id IS NULL THEN
                INSERT INTO empresas (tipo, empresa_sst_id, cnpj, razao_social, nome_fantasia,
                                      setor_atuacao, porte, contato_nome, email_contato, telefone, ativa)
                VALUES ('CLIENTE', v_sst_id, '11222333000181', 'PortoLog Operacoes Portuarias S.A.',
                        'PortoLog Santos', 'Logistica e Armazenagem', 'GRANDE',
                        'Marcos Almeida', 'rh@saluris.com.br', '(13) 3344-5566', TRUE)
                RETURNING id INTO v_rh_emp_id;
            ELSE
                UPDATE empresas
                   SET tipo = 'CLIENTE',
                       empresa_sst_id = v_sst_id,
                       ativa = TRUE
                 WHERE id = v_rh_emp_id;
            END IF;
            DELETE FROM ia_conversas WHERE usuario_id = v_rh_id AND empresa_id <> v_rh_emp_id;
            UPDATE usuarios
               SET empresa_id = v_rh_emp_id,
                   ativo = TRUE
             WHERE id = v_rh_id;
        ELSE
            UPDATE empresas
               SET tipo = 'CLIENTE',
                   empresa_sst_id = v_sst_id,
                   ativa = TRUE
             WHERE id = v_rh_emp_id;
            UPDATE usuarios SET ativo = TRUE WHERE id = v_rh_id;
        END IF;
    END IF;

    -- Equipe SST complementar para comparativo de volumetria do admin SST
    SELECT id INTO v_esp2_id FROM usuarios WHERE LOWER(email) = 'juliana.sst@saluris.com.br' LIMIT 1;
    IF v_esp2_id IS NULL THEN
        INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
        VALUES (v_sst_id, 'Juliana Ribeiro (SST)', 'juliana.sst@saluris.com.br', v_senha_padrao,
                FALSE, 'ESPECIALISTA_SST', TRUE)
        RETURNING id INTO v_esp2_id;
    END IF;

    SELECT id INTO v_med2_id FROM usuarios WHERE LOWER(email) = 'camila.medica@saluris.com.br' LIMIT 1;
    IF v_med2_id IS NULL THEN
        INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, crm, crm_uf, ativo)
        VALUES (v_sst_id, 'Dra. Camila Nogueira', 'camila.medica@saluris.com.br', v_senha_padrao,
                FALSE, 'MEDICO_TRABALHO', v_med2_crm, v_med2_uf, TRUE)
        RETURNING id INTO v_med2_id;
    END IF;

    IF v_esp_id IS NULL THEN v_esp_id := v_esp2_id; END IF;
    IF v_med_id IS NULL THEN v_med_id := v_med2_id; v_med_crm := v_med2_crm; v_med_uf := v_med2_uf; END IF;

    -- =========================================================================
    -- 2. CATALOGOS GLOBAIS
    -- =========================================================================
    SELECT id INTO t_clinico  FROM tipos_exame WHERE nome = 'Exame Clínico' LIMIT 1;
    SELECT id INTO t_audio    FROM tipos_exame WHERE nome = 'Audiometria' LIMIT 1;
    SELECT id INTO t_espiro   FROM tipos_exame WHERE nome = 'Espirometria' LIMIT 1;
    SELECT id INTO t_acuidade FROM tipos_exame WHERE nome = 'Acuidade Visual' LIMIT 1;
    SELECT id INTO t_hemo     FROM tipos_exame WHERE nome = 'Hemograma' LIMIT 1;
    SELECT id INTO t_ecg      FROM tipos_exame WHERE nome = 'Eletrocardiograma' LIMIT 1;
    SELECT id INTO t_glicemia FROM tipos_exame WHERE nome = 'Glicemia' LIMIT 1;

    SELECT id INTO doc_pgr    FROM tipos_documento WHERE sigla = 'PGR' LIMIT 1;
    SELECT id INTO doc_pcmso  FROM tipos_documento WHERE sigla = 'PCMSO' LIMIT 1;
    SELECT id INTO doc_ltcat  FROM tipos_documento WHERE sigla = 'LTCAT' LIMIT 1;

    SELECT id INTO laudo_ltcat FROM tipos_laudo WHERE nome = 'LTCAT' LIMIT 1;
    SELECT id INTO laudo_insal FROM tipos_laudo WHERE nome = 'Laudo de Insalubridade' LIMIT 1;
    SELECT id INTO laudo_peric FROM tipos_laudo WHERE nome = 'Laudo de Periculosidade' LIMIT 1;
    SELECT id INTO laudo_ergo  FROM tipos_laudo WHERE nome = 'Laudo Ergonômico (AET)' LIMIT 1;

    -- =========================================================================
    -- 3. MASSA COMPLETA PARA A EMPRESA DE rh@saluris.com.br
    -- =========================================================================
    IF v_rh_id IS NOT NULL AND v_rh_emp_id IS NOT NULL THEN
        -- Unidades
        INSERT INTO unidades (empresa_id, nome, cidade, uf, ativa)
        VALUES (v_rh_emp_id, 'Matriz Operacional', 'Santos', 'SP', TRUE),
               (v_rh_emp_id, 'Terminal Portuário 02', 'Santos', 'SP', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;

        SELECT id INTO u_rh_matriz FROM unidades WHERE empresa_id = v_rh_emp_id AND nome = 'Matriz Operacional' LIMIT 1;
        IF u_rh_matriz IS NULL THEN
            SELECT id INTO u_rh_matriz FROM unidades WHERE empresa_id = v_rh_emp_id ORDER BY id LIMIT 1;
        END IF;
        SELECT id INTO u_rh_term FROM unidades WHERE empresa_id = v_rh_emp_id AND nome = 'Terminal Portuário 02' LIMIT 1;
        IF u_rh_term IS NULL THEN u_rh_term := u_rh_matriz; END IF;

        -- Funcoes
        INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
        VALUES (v_rh_emp_id, 'Operador de Empilhadeira', 'Movimentação de cargas paletizadas no terminal', TRUE),
               (v_rh_emp_id, 'Auxiliar Logístico', 'Separação, conferência e expedição de volumes', TRUE),
               (v_rh_emp_id, 'Técnico de Manutenção', 'Manutenção preventiva e corretiva de equipamentos', TRUE),
               (v_rh_emp_id, 'Analista Administrativo', 'Rotinas administrativas e controle operacional', TRUE),
               (v_rh_emp_id, 'Motorista de Carreta', 'Transporte rodoviário entre terminal e centros', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;

        SELECT id INTO f_rh_oper  FROM funcoes WHERE empresa_id = v_rh_emp_id AND nome = 'Operador de Empilhadeira' LIMIT 1;
        SELECT id INTO f_rh_aux   FROM funcoes WHERE empresa_id = v_rh_emp_id AND nome = 'Auxiliar Logístico' LIMIT 1;
        SELECT id INTO f_rh_manut FROM funcoes WHERE empresa_id = v_rh_emp_id AND nome = 'Técnico de Manutenção' LIMIT 1;
        SELECT id INTO f_rh_adm   FROM funcoes WHERE empresa_id = v_rh_emp_id AND nome = 'Analista Administrativo' LIMIT 1;
        SELECT id INTO f_rh_mot   FROM funcoes WHERE empresa_id = v_rh_emp_id AND nome = 'Motorista de Carreta' LIMIT 1;

        -- Setores (coluna ativo)
        INSERT INTO setores (empresa_id, nome, descricao, ativo)
        VALUES (v_rh_emp_id, 'Operações Portuárias', 'Área operacional de carga e descarga', TRUE),
               (v_rh_emp_id, 'Armazenagem', 'Galpões e controle de estoque', TRUE),
               (v_rh_emp_id, 'Manutenção Industrial', 'Oficina elétrica e mecânica', TRUE),
               (v_rh_emp_id, 'Administrativo', 'Escritórios e suporte administrativo', TRUE),
               (v_rh_emp_id, 'Transporte Rodoviário', 'Pátio de veículos pesados e rotas', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;

        SELECT id INTO s_rh_porto  FROM setores WHERE empresa_id = v_rh_emp_id AND nome = 'Operações Portuárias' LIMIT 1;
        SELECT id INTO s_rh_armaz  FROM setores WHERE empresa_id = v_rh_emp_id AND nome = 'Armazenagem' LIMIT 1;
        SELECT id INTO s_rh_manut  FROM setores WHERE empresa_id = v_rh_emp_id AND nome = 'Manutenção Industrial' LIMIT 1;
        SELECT id INTO s_rh_adm    FROM setores WHERE empresa_id = v_rh_emp_id AND nome = 'Administrativo' LIMIT 1;
        SELECT id INTO s_rh_transp FROM setores WHERE empresa_id = v_rh_emp_id AND nome = 'Transporte Rodoviário' LIMIT 1;

        -- Matriz de periodicidade (distribuida entre v_esp_id e v_esp2_id)
        INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
        VALUES
            (v_rh_emp_id, f_rh_oper,  s_rh_porto,  t_clinico,  12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_oper,  s_rh_porto,  t_audio,    12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_oper,  s_rh_porto,  t_hemo,     12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_oper,  s_rh_porto,  t_acuidade, 12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_manut, s_rh_manut,  t_clinico,  12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_manut, s_rh_manut,  t_espiro,   12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_manut, s_rh_manut,  t_audio,    12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_manut, s_rh_manut,  t_acuidade, 12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_aux,   s_rh_armaz,  t_clinico,  12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_aux,   s_rh_armaz,  t_glicemia, 12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_mot,   s_rh_transp, t_clinico,  12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_mot,   s_rh_transp, t_ecg,      12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_mot,   s_rh_transp, t_glicemia, 12, TRUE, v_esp_id),
            (v_rh_emp_id, f_rh_adm,   s_rh_adm,    t_clinico,  24, TRUE, v_esp2_id),
            (v_rh_emp_id, f_rh_adm,   s_rh_adm,    t_acuidade, 24, TRUE, v_esp2_id)
        ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;

        SELECT id INTO m_rh_clin_manut  FROM matriz_exames WHERE funcao_id = f_rh_manut AND setor_id = s_rh_manut  AND tipo_exame_id = t_clinico  LIMIT 1;
        SELECT id INTO m_rh_espir_manut FROM matriz_exames WHERE funcao_id = f_rh_manut AND setor_id = s_rh_manut  AND tipo_exame_id = t_espiro   LIMIT 1;
        SELECT id INTO m_rh_audio_manut FROM matriz_exames WHERE funcao_id = f_rh_manut AND setor_id = s_rh_manut  AND tipo_exame_id = t_audio    LIMIT 1;
        SELECT id INTO m_rh_acuid_manut FROM matriz_exames WHERE funcao_id = f_rh_manut AND setor_id = s_rh_manut  AND tipo_exame_id = t_acuidade LIMIT 1;
        SELECT id INTO m_rh_clin_armaz  FROM matriz_exames WHERE funcao_id = f_rh_aux   AND setor_id = s_rh_armaz  AND tipo_exame_id = t_clinico  LIMIT 1;
        SELECT id INTO m_rh_glic_armaz  FROM matriz_exames WHERE funcao_id = f_rh_aux   AND setor_id = s_rh_armaz  AND tipo_exame_id = t_glicemia LIMIT 1;
        SELECT id INTO m_rh_clin_porto  FROM matriz_exames WHERE funcao_id = f_rh_oper  AND setor_id = s_rh_porto  AND tipo_exame_id = t_clinico  LIMIT 1;
        SELECT id INTO m_rh_hemo_porto  FROM matriz_exames WHERE funcao_id = f_rh_oper  AND setor_id = s_rh_porto  AND tipo_exame_id = t_hemo     LIMIT 1;
        SELECT id INTO m_rh_audio_porto FROM matriz_exames WHERE funcao_id = f_rh_oper  AND setor_id = s_rh_porto  AND tipo_exame_id = t_audio    LIMIT 1;
        SELECT id INTO m_rh_acuid_porto FROM matriz_exames WHERE funcao_id = f_rh_oper  AND setor_id = s_rh_porto  AND tipo_exame_id = t_acuidade LIMIT 1;
        SELECT id INTO m_rh_clin_transp FROM matriz_exames WHERE funcao_id = f_rh_mot   AND setor_id = s_rh_transp AND tipo_exame_id = t_clinico  LIMIT 1;
        SELECT id INTO m_rh_ecg_transp  FROM matriz_exames WHERE funcao_id = f_rh_mot   AND setor_id = s_rh_transp AND tipo_exame_id = t_ecg      LIMIT 1;
        SELECT id INTO m_rh_glic_transp FROM matriz_exames WHERE funcao_id = f_rh_mot   AND setor_id = s_rh_transp AND tipo_exame_id = t_glicemia LIMIT 1;
        SELECT id INTO m_rh_clin_adm    FROM matriz_exames WHERE funcao_id = f_rh_adm   AND setor_id = s_rh_adm    AND tipo_exame_id = t_clinico  LIMIT 1;
        SELECT id INTO m_rh_acuid_adm   FROM matriz_exames WHERE funcao_id = f_rh_adm   AND setor_id = s_rh_adm    AND tipo_exame_id = t_acuidade LIMIT 1;

        -- 5 novos colaboradores com CPFs validos (preserva Joao Marcos, Beatriz e Rafael do LocalDemoSeedRunner)
        INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
        VALUES
            (v_rh_emp_id, u_rh_matriz, f_rh_manut, s_rh_manut,  'Camila Ferreira Nogueira',  '12345678909', DATE '1991-04-12', CURRENT_DATE - 760, 'camila.nogueira@portolog.com.br',  TRUE, v_rh_id),
            (v_rh_emp_id, u_rh_matriz, f_rh_aux,   s_rh_armaz,  'Lucas Eduardo Azevedo',     '39053344705', DATE '1994-09-23', CURRENT_DATE - 540, 'lucas.azevedo@portolog.com.br',    TRUE, v_rh_id),
            (v_rh_emp_id, u_rh_term,   f_rh_oper,  s_rh_porto,  'Mariana Costa Ribeiro',     '71428793860', DATE '1989-11-05', CURRENT_DATE - 980, 'mariana.ribeiro@portolog.com.br',  TRUE, v_rh_id),
            (v_rh_emp_id, u_rh_term,   f_rh_mot,   s_rh_transp, 'Thiago Henrique Moreira',   '84215936098', DATE '1986-07-19', CURRENT_DATE - 610, 'thiago.moreira@portolog.com.br',   TRUE, v_rh_id),
            (v_rh_emp_id, u_rh_matriz, f_rh_adm,   s_rh_adm,    'Patrícia Alves Mendonça',   '24839106533', DATE '1993-02-28', CURRENT_DATE - 410, 'patricia.mendonca@portolog.com.br',TRUE, v_rh_id)
        ON CONFLICT (empresa_id, cpf) DO NOTHING;

        SELECT id INTO c_camila   FROM colaboradores WHERE empresa_id = v_rh_emp_id AND cpf = '12345678909' LIMIT 1;
        SELECT id INTO c_lucas    FROM colaboradores WHERE empresa_id = v_rh_emp_id AND cpf = '39053344705' LIMIT 1;
        SELECT id INTO c_mariana  FROM colaboradores WHERE empresa_id = v_rh_emp_id AND cpf = '71428793860' LIMIT 1;
        SELECT id INTO c_thiago   FROM colaboradores WHERE empresa_id = v_rh_emp_id AND cpf = '84215936098' LIMIT 1;
        SELECT id INTO c_patricia FROM colaboradores WHERE empresa_id = v_rh_emp_id AND cpf = '24839106533' LIMIT 1;

        -- Exames de Camila: historico homologado + 1 agendado + 1 vencido pendente (liberado para agendar)
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_camila AND tipo_exame_id = t_clinico AND status_fluxo = 'HOMOLOGADO') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            VALUES (v_rh_emp_id, c_camila, t_clinico, m_rh_clin_manut, v_esp_id, 12,
                    CURRENT_DATE - 185, 'Clinica Saude Portuaria', v_rh_id, CURRENT_DATE - 180, CURRENT_DATE + 185, 'EM_DIA', 'HOMOLOGADO',
                    'aso-camila-clinico.pdf', 'seed/exames/aso-camila-clinico.pdf', 'application/pdf', 94210, v_sha_padrao,
                    v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '179 days');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_camila AND tipo_exame_id = t_espiro AND status_fluxo = 'HOMOLOGADO') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            VALUES (v_rh_emp_id, c_camila, t_espiro, m_rh_espir_manut, v_esp_id, 12,
                    CURRENT_DATE - 375, 'Clinica Saude Portuaria', v_rh_id, CURRENT_DATE - 370, CURRENT_DATE - 5, 'VENCIDO', 'HOMOLOGADO',
                    'espiro-camila-hist.pdf', 'seed/exames/espiro-camila-hist.pdf', 'application/pdf', 88120, v_sha_padrao,
                    v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '369 days');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_camila AND tipo_exame_id = t_audio AND status_fluxo IN ('PENDENTE', 'AGENDADO')) THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, observacoes, agendado_por, data_vencimento, status_validade, status_fluxo)
            VALUES (v_rh_emp_id, c_camila, t_audio, m_rh_audio_manut, v_esp_id, 12,
                    CURRENT_DATE + 4, 'Centro Medico Baixada', 'Repouso auditivo de 14h antes do exame.', v_rh_id, CURRENT_DATE + 12, 'PROXIMO_VENCIMENTO', 'AGENDADO');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_camila AND tipo_exame_id = t_acuidade AND status_fluxo IN ('PENDENTE', 'AGENDADO')) THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                observacoes, data_vencimento, status_validade, status_fluxo)
            VALUES (v_rh_emp_id, c_camila, t_acuidade, m_rh_acuid_manut, v_esp_id, 12,
                    'Exame vencido ha 6 dias aguardando agendamento pelo RH.', CURRENT_DATE - 6, 'VENCIDO', 'PENDENTE');
        END IF;

        -- Exames de Lucas: historico homologado antigo + 1 pendente na janela de 1 mes + 1 pendente futuro (fora da janela)
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_lucas AND tipo_exame_id = t_clinico AND status_fluxo = 'HOMOLOGADO') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            VALUES (v_rh_emp_id, c_lucas, t_clinico, m_rh_clin_armaz, v_esp_id, 12,
                    CURRENT_DATE - 355, 'Clinica Saude Portuaria', v_rh_id, CURRENT_DATE - 348, CURRENT_DATE + 17, 'PROXIMO_VENCIMENTO', 'HOMOLOGADO',
                    'aso-lucas-hist.pdf', 'seed/exames/aso-lucas-hist.pdf', 'application/pdf', 91400, v_sha_padrao,
                    v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '347 days');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_lucas AND tipo_exame_id = t_clinico AND status_fluxo IN ('PENDENTE', 'AGENDADO')) THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                observacoes, data_vencimento, status_validade, status_fluxo)
            VALUES (v_rh_emp_id, c_lucas, t_clinico, m_rh_clin_armaz, v_esp_id, 12,
                    'Renovacao periodica liberada (vence em 18 dias).', CURRENT_DATE + 18, 'PROXIMO_VENCIMENTO', 'PENDENTE');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_lucas AND tipo_exame_id = t_glicemia AND status_fluxo IN ('PENDENTE', 'AGENDADO')) THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                observacoes, data_vencimento, status_validade, status_fluxo)
            VALUES (v_rh_emp_id, c_lucas, t_glicemia, m_rh_glic_armaz, v_esp_id, 12,
                    'Vence em 75 dias (agendamento libera com 1 mes de antecedencia).', CURRENT_DATE + 75, 'EM_DIA', 'PENDENTE');
        END IF;

        -- Exames de Mariana: historico homologado + 1 aguardando assinatura do medico + 1 realizado em analise tecnica
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_mariana AND tipo_exame_id = t_clinico AND status_fluxo = 'HOMOLOGADO') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            VALUES (v_rh_emp_id, c_mariana, t_clinico, m_rh_clin_porto, v_esp_id, 12,
                    CURRENT_DATE - 125, 'Centro Medico Baixada', v_rh_id, CURRENT_DATE - 120, CURRENT_DATE + 245, 'EM_DIA', 'HOMOLOGADO',
                    'aso-mariana-clinico.pdf', 'seed/exames/aso-mariana-clinico.pdf', 'application/pdf', 96300, v_sha_padrao,
                    v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '119 days');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_mariana AND tipo_exame_id = t_hemo AND status_fluxo = 'HOMOLOGADO') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            VALUES (v_rh_emp_id, c_mariana, t_hemo, m_rh_hemo_porto, v_esp_id, 12,
                    CURRENT_DATE - 95, 'Laboratorio Analises Santos', v_rh_id, CURRENT_DATE - 92, CURRENT_DATE + 273, 'EM_DIA', 'HOMOLOGADO',
                    'hemo-mariana.pdf', 'seed/exames/hemo-mariana.pdf', 'application/pdf', 72540, v_sha_padrao,
                    v_med2_id, v_med2_crm, v_med2_uf, NOW() - INTERVAL '91 days');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_mariana AND tipo_exame_id = t_audio AND status_fluxo = 'AGUARDANDO_ASSINATURA') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, medico_id)
            VALUES (v_rh_emp_id, c_mariana, t_audio, m_rh_audio_porto, v_esp_id, 12,
                    CURRENT_DATE - 4, 'Centro Medico Baixada', v_rh_id, CURRENT_DATE - 2, CURRENT_DATE + 363, 'EM_DIA', 'AGUARDANDO_ASSINATURA',
                    'audiometria-mariana.pdf', 'seed/exames/audiometria-mariana.pdf', 'application/pdf', 112400, v_sha_padrao, v_med_id)
            RETURNING id INTO v_exame_id;
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_mariana AND tipo_exame_id = t_acuidade AND status_fluxo = 'REALIZADO') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                observacoes)
            VALUES (v_rh_emp_id, c_mariana, t_acuidade, m_rh_acuid_porto, v_esp_id, 12,
                    CURRENT_DATE - 5, 'Clinica Saude Portuaria', v_rh_id, CURRENT_DATE - 3, CURRENT_DATE + 362, 'EM_DIA', 'REALIZADO',
                    'Aguardando anexacao de PDF pelo especialista SST para envio ao medico.');
        END IF;

        -- Exames de Thiago: historico homologado + 1 revisado_pendente + 1 agendado
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_thiago AND tipo_exame_id = t_clinico AND status_fluxo = 'HOMOLOGADO') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            VALUES (v_rh_emp_id, c_thiago, t_clinico, m_rh_clin_transp, v_esp_id, 12,
                    CURRENT_DATE - 215, 'Clinica Rodoviaria Litoral', v_rh_id, CURRENT_DATE - 210, CURRENT_DATE + 155, 'EM_DIA', 'HOMOLOGADO',
                    'aso-thiago-clinico.pdf', 'seed/exames/aso-thiago-clinico.pdf', 'application/pdf', 90120, v_sha_padrao,
                    v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '209 days');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_thiago AND tipo_exame_id = t_ecg AND status_fluxo = 'REVISADO_PENDENTE') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, justificativa_recusa)
            VALUES (v_rh_emp_id, c_thiago, t_ecg, m_rh_ecg_transp, v_esp_id, 12,
                    CURRENT_DATE - 9, 'Clinica Rodoviaria Litoral', v_rh_id, CURRENT_DATE - 7, CURRENT_DATE + 8, 'PROXIMO_VENCIMENTO', 'REVISADO_PENDENTE',
                    'ecg-thiago-v1.pdf', 'seed/exames/ecg-thiago-v1.pdf', 'application/pdf', 105800, v_sha_padrao,
                    v_med_id, 'Tracado ECG enviado sem identificacao completa e carimbo do cardiologista responsavel.');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_thiago AND tipo_exame_id = t_glicemia AND status_fluxo IN ('PENDENTE', 'AGENDADO')) THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, observacoes, agendado_por, data_vencimento, status_validade, status_fluxo)
            VALUES (v_rh_emp_id, c_thiago, t_glicemia, m_rh_glic_transp, v_esp_id, 12,
                    CURRENT_DATE + 2, 'Laboratorio Analises Santos', 'Jejum de 8 horas obrigatorio.', v_rh_id, CURRENT_DATE + 20, 'PROXIMO_VENCIMENTO', 'AGENDADO');
        END IF;

        -- Exames de Patricia: homologados em dia + pendente futura (administrativo, esp2)
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_patricia AND tipo_exame_id = t_clinico AND status_fluxo = 'HOMOLOGADO') THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            VALUES (v_rh_emp_id, c_patricia, t_clinico, m_rh_clin_adm, v_esp2_id, 24,
                    CURRENT_DATE - 65, 'Clinica Saude Portuaria', v_rh_id, CURRENT_DATE - 60, CURRENT_DATE + 670, 'EM_DIA', 'HOMOLOGADO',
                    'aso-patricia-adm.pdf', 'seed/exames/aso-patricia-adm.pdf', 'application/pdf', 89200, v_sha_padrao,
                    v_med2_id, v_med2_crm, v_med2_uf, NOW() - INTERVAL '59 days');
        END IF;
        IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_patricia AND tipo_exame_id = t_acuidade AND status_fluxo IN ('PENDENTE', 'AGENDADO')) THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                observacoes, data_vencimento, status_validade, status_fluxo)
            VALUES (v_rh_emp_id, c_patricia, t_acuidade, m_rh_acuid_adm, v_esp2_id, 24,
                    'Renovacao bienal programada.', CURRENT_DATE + 150, 'EM_DIA', 'PENDENTE');
        END IF;

        -- Documentos SST da empresa do RH (PGR vencendo em 20 dias -> alerta 1 mes para especialista; PCMSO vinculado; prontuario sigiloso medico)
        IF doc_pgr IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_rh_emp_id AND tipo_documento_id = doc_pgr AND versao = 1) THEN
            INSERT INTO documentos (empresa_id, tipo_documento_id, especialista_id, sigilo_medico, validado_sst, validado_por, validado_em,
                                    titulo, descricao, versao, data_emissao, data_validade, status_validade,
                                    arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, enviado_por)
            VALUES (v_rh_emp_id, doc_pgr, v_esp_id, FALSE, TRUE, v_esp_id, NOW() - INTERVAL '345 days',
                    'PGR - PortoLog Operacoes 2025/2026', 'Programa de Gerenciamento de Riscos (vence em 20 dias - alerta 1 mes)', 1,
                    CURRENT_DATE - 345, CURRENT_DATE + 20, 'PROXIMO_VENCIMENTO',
                    'pgr-portolog-2025.pdf', 'seed/docs/pgr-portolog-2025.pdf', 'application/pdf', 428500, v_sha_padrao, v_esp_id)
            RETURNING id INTO v_doc_pgr_id;
        ELSE
            SELECT id INTO v_doc_pgr_id FROM documentos WHERE empresa_id = v_rh_emp_id AND tipo_documento_id = doc_pgr ORDER BY versao LIMIT 1;
        END IF;

        IF doc_pcmso IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_rh_emp_id AND tipo_documento_id = doc_pcmso AND versao = 1) THEN
            INSERT INTO documentos (empresa_id, tipo_documento_id, documento_base_id, medico_id, especialista_id, sigilo_medico,
                                    validado_sst, validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade, status_validade,
                                    arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, enviado_por)
            VALUES (v_rh_emp_id, doc_pcmso, v_doc_pgr_id, v_med_id, v_esp_id, FALSE,
                    TRUE, v_esp_id, NOW() - INTERVAL '140 days', 'PCMSO - PortoLog Operacoes Vigente',
                    'Programa de Controle Medico de Saude Ocupacional elaborado com base no PGR vigente', 1,
                    CURRENT_DATE - 140, CURRENT_DATE + 225, 'EM_DIA',
                    'pcmso-portolog-vigente.pdf', 'seed/docs/pcmso-portolog-vigente.pdf', 'application/pdf', 392100, v_sha_padrao, v_esp_id);
        END IF;

        IF doc_ltcat IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_rh_emp_id AND tipo_documento_id = doc_ltcat AND versao = 1) THEN
            INSERT INTO documentos (empresa_id, tipo_documento_id, medico_id, colaborador_id, sigilo_medico,
                                    validado_sst, validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade, status_validade,
                                    arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, enviado_por)
            VALUES (v_rh_emp_id, doc_ltcat, v_med_id, c_thiago, TRUE,
                    TRUE, v_med_id, NOW() - INTERVAL '30 days', 'Anexo Clinico Confidencial - Thiago Henrique Moreira',
                    'Parecer medico restrito ao sigilo profissional (NR-07)', 1,
                    CURRENT_DATE - 30, CURRENT_DATE + 335, 'EM_DIA',
                    'parecer-sigiloso-thiago.pdf', 'seed/docs/parecer-sigiloso-thiago.pdf', 'application/pdf', 154320, v_sha_padrao, v_med_id);
        END IF;

        -- Laudos vinculados a empresa do RH (para especialista e medico)
        IF laudo_ltcat IS NOT NULL AND NOT EXISTS (SELECT 1 FROM laudos WHERE empresa_id = v_rh_emp_id AND titulo = 'LTCAT - Terminal Portuario e Patios') THEN
            INSERT INTO laudos (empresa_id, tipo_laudo_id, titulo, descricao, sigilo_medico, status, data_emissao, data_validade,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                criado_por, medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            VALUES (v_rh_emp_id, laudo_ltcat, 'LTCAT - Terminal Portuario e Patios',
                    'Avaliacao quantitativa de ruido e agentes quimicos em operacoes portuarias.', FALSE, 'HOMOLOGADO',
                    CURRENT_DATE - 60, CURRENT_DATE + 670,
                    'ltcat-portolog-2026.pdf', 'seed/laudos/ltcat-portolog-2026.pdf', 'application/pdf', 512000, v_sha_padrao,
                    v_esp_id, v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '58 days');
        END IF;

        IF laudo_ergo IS NOT NULL AND NOT EXISTS (SELECT 1 FROM laudos WHERE empresa_id = v_rh_emp_id AND titulo = 'AET - Operacao de Empilhadeiras e Armazem') THEN
            INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status, data_emissao, data_validade,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                criado_por, medico_id)
            VALUES (v_rh_emp_id, laudo_ergo, c_mariana, 'AET - Operacao de Empilhadeiras e Armazem',
                    'Analise Ergonomica do Trabalho enviada para assinatura do Medico do Trabalho.', FALSE, 'AGUARDANDO_ASSINATURA',
                    CURRENT_DATE - 3, CURRENT_DATE + 362,
                    'aet-portolog-empilhadeiras.pdf', 'seed/laudos/aet-portolog-empilhadeiras.pdf', 'application/pdf', 387400, v_sha_padrao,
                    v_esp_id, v_med_id);
        END IF;

        IF laudo_insal IS NOT NULL AND NOT EXISTS (SELECT 1 FROM laudos WHERE empresa_id = v_rh_emp_id AND titulo = 'Laudo de Insalubridade - Manutencao Industrial') THEN
            INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status, data_emissao, data_validade,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                criado_por, medico_id, justificativa_recusa)
            VALUES (v_rh_emp_id, laudo_insal, c_camila, 'Laudo de Insalubridade - Manutencao Industrial',
                    'Avaliacao de exposicao a oleos minerais e ruido na oficina.', FALSE, 'REVISADO_PENDENTE',
                    CURRENT_DATE - 8, CURRENT_DATE + 357,
                    'insalubridade-manutencao-v1.pdf', 'seed/laudos/insalubridade-manutencao-v1.pdf', 'application/pdf', 298100, v_sha_padrao,
                    v_esp_id, v_med_id, 'Incluir histograma de dosimetria de ruido (NR-15 Anexo 1) e certificado de calibracao do decibelimetro.');
        END IF;
    END IF;

    -- =========================================================================
    -- 4. OUTRA EMPRESA CLIENTE #1: ALFA METALURGIA (v_sst_id = empresa@saluris.com.br)
    -- =========================================================================
    SELECT id INTO v_alfa_id FROM empresas WHERE cnpj = '34028316000103' LIMIT 1;
    IF v_alfa_id IS NULL THEN
        INSERT INTO empresas (tipo, empresa_sst_id, cnpj, razao_social, nome_fantasia,
                              setor_atuacao, porte, contato_nome, email_contato, telefone, ativa)
        VALUES ('CLIENTE', v_sst_id, '34028316000103', 'Alfa Metalurgia e Usinagem Ltda',
                'Alfa Metalurgia', 'Metalurgia e Usinagem Industrial', 'MEDIO',
                'Fernando Vasconcelos', 'rh.alfa@saluris.com.br', '(11) 4122-8800', TRUE)
        RETURNING id INTO v_alfa_id;
    ELSE
        UPDATE empresas SET tipo = 'CLIENTE', empresa_sst_id = v_sst_id, ativa = TRUE WHERE id = v_alfa_id;
    END IF;

    SELECT id INTO v_rh_alfa_id FROM usuarios WHERE LOWER(email) = 'rh.alfa@saluris.com.br' LIMIT 1;
    IF v_rh_alfa_id IS NULL THEN
        INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
        VALUES (v_alfa_id, 'Fernanda Lima (RH Alfa)', 'rh.alfa@saluris.com.br', v_senha_padrao,
                FALSE, 'RH_EMPRESA', TRUE)
        RETURNING id INTO v_rh_alfa_id;
    END IF;

    INSERT INTO unidades (empresa_id, nome, cidade, uf, ativa)
    VALUES (v_alfa_id, 'Planta Industrial SBC', 'São Bernardo do Campo', 'SP', TRUE)
    ON CONFLICT (empresa_id, nome) DO NOTHING;
    SELECT id INTO u_alfa_planta FROM unidades WHERE empresa_id = v_alfa_id AND nome = 'Planta Industrial SBC' LIMIT 1;

    INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
    VALUES (v_alfa_id, 'Soldador Industrial', 'Soldagem MIG/MAG e oxiacetilenica', TRUE),
           (v_alfa_id, 'Torneiro Mecânico', 'Usinagem CNC e torno convencional', TRUE),
           (v_alfa_id, 'Analista de Qualidade', 'Inspecao dimensional e metrologia', TRUE)
    ON CONFLICT (empresa_id, nome) DO NOTHING;
    SELECT id INTO f_alfa_sold FROM funcoes WHERE empresa_id = v_alfa_id AND nome = 'Soldador Industrial' LIMIT 1;
    SELECT id INTO f_alfa_torn FROM funcoes WHERE empresa_id = v_alfa_id AND nome = 'Torneiro Mecânico' LIMIT 1;
    SELECT id INTO f_alfa_qual FROM funcoes WHERE empresa_id = v_alfa_id AND nome = 'Analista de Qualidade' LIMIT 1;

    INSERT INTO setores (empresa_id, nome, descricao, ativo)
    VALUES (v_alfa_id, 'Caldeiraria e Solda', 'Solda pesada com fumos metalicos', TRUE),
           (v_alfa_id, 'Usinagem Pesada', 'Tornos e fresas com exposicao a ruido', TRUE),
           (v_alfa_id, 'Controle de Qualidade', 'Laboratorio de metrologia', TRUE)
    ON CONFLICT (empresa_id, nome) DO NOTHING;
    SELECT id INTO s_alfa_cald FROM setores WHERE empresa_id = v_alfa_id AND nome = 'Caldeiraria e Solda' LIMIT 1;
    SELECT id INTO s_alfa_usin FROM setores WHERE empresa_id = v_alfa_id AND nome = 'Usinagem Pesada' LIMIT 1;
    SELECT id INTO s_alfa_qual FROM setores WHERE empresa_id = v_alfa_id AND nome = 'Controle de Qualidade' LIMIT 1;

    INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
    VALUES
        (v_alfa_id, f_alfa_sold, s_alfa_cald, t_clinico,  12, TRUE, v_esp_id),
        (v_alfa_id, f_alfa_sold, s_alfa_cald, t_espiro,   12, TRUE, v_esp_id),
        (v_alfa_id, f_alfa_torn, s_alfa_usin, t_audio,    12, TRUE, v_esp_id),
        (v_alfa_id, f_alfa_torn, s_alfa_usin, t_clinico,  12, TRUE, v_esp_id),
        (v_alfa_id, f_alfa_qual, s_alfa_qual, t_acuidade, 12, TRUE, v_esp2_id)
    ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;

    SELECT id INTO m_alfa_clin_c  FROM matriz_exames WHERE funcao_id = f_alfa_sold AND setor_id = s_alfa_cald AND tipo_exame_id = t_clinico LIMIT 1;
    SELECT id INTO m_alfa_espir_c FROM matriz_exames WHERE funcao_id = f_alfa_sold AND setor_id = s_alfa_cald AND tipo_exame_id = t_espiro LIMIT 1;
    SELECT id INTO m_alfa_audio_u FROM matriz_exames WHERE funcao_id = f_alfa_torn AND setor_id = s_alfa_usin AND tipo_exame_id = t_audio LIMIT 1;
    SELECT id INTO m_alfa_clin_u  FROM matriz_exames WHERE funcao_id = f_alfa_torn AND setor_id = s_alfa_usin AND tipo_exame_id = t_clinico LIMIT 1;
    SELECT id INTO m_alfa_acuid_q FROM matriz_exames WHERE funcao_id = f_alfa_qual AND setor_id = s_alfa_qual AND tipo_exame_id = t_acuidade LIMIT 1;

    INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
    VALUES
        (v_alfa_id, u_alfa_planta, f_alfa_sold, s_alfa_cald, 'Felipe Rocha Lima',     '61582493006', DATE '1987-03-14', CURRENT_DATE - 900, 'felipe.lima@alfametal.com.br', TRUE, v_rh_alfa_id),
        (v_alfa_id, u_alfa_planta, f_alfa_torn, s_alfa_usin, 'Renata Duarte Campos',  '90347128505', DATE '1990-08-22', CURRENT_DATE - 640, 'renata.campos@alfametal.com.br', TRUE, v_rh_alfa_id),
        (v_alfa_id, u_alfa_planta, f_alfa_qual, s_alfa_qual, 'Bruno Carvalho Teixeira','47218560911', DATE '1992-12-03', CURRENT_DATE - 420, 'bruno.teixeira@alfametal.com.br', TRUE, v_rh_alfa_id)
    ON CONFLICT (empresa_id, cpf) DO NOTHING;

    SELECT id INTO c_felipe FROM colaboradores WHERE empresa_id = v_alfa_id AND cpf = '61582493006' LIMIT 1;
    SELECT id INTO c_renata FROM colaboradores WHERE empresa_id = v_alfa_id AND cpf = '90347128505' LIMIT 1;
    SELECT id INTO c_bruno  FROM colaboradores WHERE empresa_id = v_alfa_id AND cpf = '47218560911' LIMIT 1;

    -- Fila completa da Alfa
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_felipe AND tipo_exame_id = t_clinico AND status_fluxo = 'AGUARDANDO_ASSINATURA') THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                            arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, medico_id)
        VALUES (v_alfa_id, c_felipe, t_clinico, m_alfa_clin_c, v_esp_id, 12,
                CURRENT_DATE - 3, 'Clinica ABCD Saude', v_rh_alfa_id, CURRENT_DATE - 1, CURRENT_DATE + 364, 'EM_DIA', 'AGUARDANDO_ASSINATURA',
                'aso-felipe-soldador.pdf', 'seed/exames/aso-felipe-soldador.pdf', 'application/pdf', 98400, v_sha_padrao, v_med_id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_felipe AND tipo_exame_id = t_espiro AND status_fluxo IN ('PENDENTE', 'AGENDADO')) THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_vencimento, status_validade, status_fluxo, observacoes)
        VALUES (v_alfa_id, c_felipe, t_espiro, m_alfa_espir_c, v_esp_id, 12,
                CURRENT_DATE + 1, 'Clinica ABCD Saude', v_rh_alfa_id, CURRENT_DATE + 10, 'PROXIMO_VENCIMENTO', 'AGENDADO',
                'Monitoramento de exposicao a fumos metalicos.');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_renata AND tipo_exame_id = t_audio AND status_fluxo = 'REALIZADO') THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo, observacoes)
        VALUES (v_alfa_id, c_renata, t_audio, m_alfa_audio_u, v_esp_id, 12,
                CURRENT_DATE - 4, 'Clinica ABCD Saude', v_rh_alfa_id, CURRENT_DATE - 2, CURRENT_DATE + 363, 'EM_DIA', 'REALIZADO',
                'Audiometria ocupacional realizada; pendente upload do laudo.');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_renata AND tipo_exame_id = t_clinico AND status_fluxo = 'HOMOLOGADO') THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                            arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                            medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
        VALUES (v_alfa_id, c_renata, t_clinico, m_alfa_clin_u, v_esp_id, 12,
                CURRENT_DATE - 90, 'Clinica ABCD Saude', v_rh_alfa_id, CURRENT_DATE - 88, CURRENT_DATE + 277, 'EM_DIA', 'HOMOLOGADO',
                'aso-renata-usinagem.pdf', 'seed/exames/aso-renata-usinagem.pdf', 'application/pdf', 91800, v_sha_padrao,
                v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '87 days');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_bruno AND tipo_exame_id = t_acuidade AND status_fluxo IN ('PENDENTE', 'AGENDADO')) THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_vencimento, status_validade, status_fluxo, observacoes)
        VALUES (v_alfa_id, c_bruno, t_acuidade, m_alfa_acuid_q, v_esp2_id, 12,
                CURRENT_DATE - 12, 'VENCIDO', 'PENDENTE', 'Exame vencido ha 12 dias na fila da unidade SBC.');
    END IF;

    -- Documentos e Laudos Alfa
    IF doc_pgr IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_alfa_id AND tipo_documento_id = doc_pgr AND versao = 1) THEN
        INSERT INTO documentos (empresa_id, tipo_documento_id, especialista_id, sigilo_medico, validado_sst, validado_por, validado_em,
                                titulo, descricao, versao, data_emissao, data_validade, status_validade,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, enviado_por)
        VALUES (v_alfa_id, doc_pgr, v_esp_id, FALSE, TRUE, v_esp_id, NOW() - INTERVAL '350 days',
                'PGR - Alfa Metalurgia SBC', 'Programa de Gerenciamento de Riscos (vence em 15 dias)', 1,
                CURRENT_DATE - 350, CURRENT_DATE + 15, 'PROXIMO_VENCIMENTO',
                'pgr-alfa-sbc.pdf', 'seed/docs/pgr-alfa-sbc.pdf', 'application/pdf', 476200, v_sha_padrao, v_esp_id);
    END IF;
    IF laudo_peric IS NOT NULL AND NOT EXISTS (SELECT 1 FROM laudos WHERE empresa_id = v_alfa_id AND titulo = 'Laudo de Periculosidade - Caldeiraria Alfa') THEN
        INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status, data_emissao, data_validade,
                            arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                            criado_por, medico_id)
        VALUES (v_alfa_id, laudo_peric, c_felipe, 'Laudo de Periculosidade - Caldeiraria Alfa',
                'Armazenamento e manuseio de gases inflamaveis na caldeiraria.', FALSE, 'AGUARDANDO_ASSINATURA',
                CURRENT_DATE - 2, CURRENT_DATE + 363,
                'laudo-peric-alfa.pdf', 'seed/laudos/laudo-peric-alfa.pdf', 'application/pdf', 341200, v_sha_padrao,
                v_esp_id, v_med_id);
    END IF;

    -- =========================================================================
    -- 5. OUTRA EMPRESA CLIENTE #2: BETA LOGISTICA (v_sst_id = empresa@saluris.com.br)
    -- =========================================================================
    SELECT id INTO v_beta_id FROM empresas WHERE cnpj = '60701190000104' LIMIT 1;
    IF v_beta_id IS NULL THEN
        INSERT INTO empresas (tipo, empresa_sst_id, cnpj, razao_social, nome_fantasia,
                              setor_atuacao, porte, contato_nome, email_contato, telefone, ativa)
        VALUES ('CLIENTE', v_sst_id, '60701190000104', 'Beta Logistica e Transportes S.A.',
                'Beta Logistica', 'Transporte e Distribuicao Nacional', 'GRANDE',
                'Eduardo Martins', 'rh.beta@saluris.com.br', '(41) 3380-4100', TRUE)
        RETURNING id INTO v_beta_id;
    ELSE
        UPDATE empresas SET tipo = 'CLIENTE', empresa_sst_id = v_sst_id, ativa = TRUE WHERE id = v_beta_id;
    END IF;

    SELECT id INTO v_rh_beta_id FROM usuarios WHERE LOWER(email) = 'rh.beta@saluris.com.br' LIMIT 1;
    IF v_rh_beta_id IS NULL THEN
        INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
        VALUES (v_beta_id, 'Eduardo Martins (RH Beta)', 'rh.beta@saluris.com.br', v_senha_padrao,
                FALSE, 'RH_EMPRESA', TRUE)
        RETURNING id INTO v_rh_beta_id;
    END IF;

    INSERT INTO unidades (empresa_id, nome, cidade, uf, ativa)
    VALUES (v_beta_id, 'Centro de Distribuicao Sul', 'Curitiba', 'PR', TRUE)
    ON CONFLICT (empresa_id, nome) DO NOTHING;
    SELECT id INTO u_beta_cd FROM unidades WHERE empresa_id = v_beta_id AND nome = 'Centro de Distribuicao Sul' LIMIT 1;

    INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
    VALUES (v_beta_id, 'Conferente de Carga', 'Conferencia e romaneio de mercadorias', TRUE),
           (v_beta_id, 'Operador de Patio', 'Manobra e sinalizacao no patio de cargas', TRUE),
           (v_beta_id, 'Tecnico em Seguranca', 'Inspecoes e liberacoes de trabalho em altura', TRUE)
    ON CONFLICT (empresa_id, nome) DO NOTHING;
    SELECT id INTO f_beta_conf  FROM funcoes WHERE empresa_id = v_beta_id AND nome = 'Conferente de Carga' LIMIT 1;
    SELECT id INTO f_beta_patio FROM funcoes WHERE empresa_id = v_beta_id AND nome = 'Operador de Patio' LIMIT 1;
    SELECT id INTO f_beta_tec   FROM funcoes WHERE empresa_id = v_beta_id AND nome = 'Tecnico em Seguranca' LIMIT 1;

    INSERT INTO setores (empresa_id, nome, descricao, ativo)
    VALUES (v_beta_id, 'Expedicao', 'Docas de carregamento', TRUE),
           (v_beta_id, 'Patio e Frota', 'Circulacao de caminhoes e empilhadeiras', TRUE),
           (v_beta_id, 'SST Interno', 'Brigada e prevencao de acidentes', TRUE)
    ON CONFLICT (empresa_id, nome) DO NOTHING;
    SELECT id INTO s_beta_exp   FROM setores WHERE empresa_id = v_beta_id AND nome = 'Expedicao' LIMIT 1;
    SELECT id INTO s_beta_frota FROM setores WHERE empresa_id = v_beta_id AND nome = 'Patio e Frota' LIMIT 1;
    SELECT id INTO s_beta_sst   FROM setores WHERE empresa_id = v_beta_id AND nome = 'SST Interno' LIMIT 1;

    INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
    VALUES
        (v_beta_id, f_beta_conf,  s_beta_exp,   t_clinico,  12, TRUE, v_esp2_id),
        (v_beta_id, f_beta_conf,  s_beta_exp,   t_glicemia, 12, TRUE, v_esp2_id),
        (v_beta_id, f_beta_patio, s_beta_frota, t_ecg,      12, TRUE, v_esp_id),
        (v_beta_id, f_beta_patio, s_beta_frota, t_clinico,  12, TRUE, v_esp_id),
        (v_beta_id, f_beta_tec,   s_beta_sst,   t_audio,    12, TRUE, v_esp_id)
    ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;

    SELECT id INTO m_beta_clin_e  FROM matriz_exames WHERE funcao_id = f_beta_conf  AND setor_id = s_beta_exp   AND tipo_exame_id = t_clinico LIMIT 1;
    SELECT id INTO m_beta_glic_e  FROM matriz_exames WHERE funcao_id = f_beta_conf  AND setor_id = s_beta_exp   AND tipo_exame_id = t_glicemia LIMIT 1;
    SELECT id INTO m_beta_ecg_f   FROM matriz_exames WHERE funcao_id = f_beta_patio AND setor_id = s_beta_frota AND tipo_exame_id = t_ecg LIMIT 1;
    SELECT id INTO m_beta_clin_f  FROM matriz_exames WHERE funcao_id = f_beta_patio AND setor_id = s_beta_frota AND tipo_exame_id = t_clinico LIMIT 1;
    SELECT id INTO m_beta_audio_s FROM matriz_exames WHERE funcao_id = f_beta_tec   AND setor_id = s_beta_sst   AND tipo_exame_id = t_audio LIMIT 1;

    INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
    VALUES
        (v_beta_id, u_beta_cd, f_beta_conf,  s_beta_exp,   'Diego Santana Araujo',  '55123498729', DATE '1991-06-11', CURRENT_DATE - 500, 'diego.araujo@betalog.com.br', TRUE, v_rh_beta_id),
        (v_beta_id, u_beta_cd, f_beta_patio, s_beta_frota, 'Vanessa Pires Monteiro', '81234965089', DATE '1988-10-29', CURRENT_DATE - 830, 'vanessa.monteiro@betalog.com.br', TRUE, v_rh_beta_id),
        (v_beta_id, u_beta_cd, f_beta_tec,   s_beta_sst,   'Gustavo Nunes Barbosa',  '27461935070', DATE '1995-01-17', CURRENT_DATE - 310, 'gustavo.barbosa@betalog.com.br', TRUE, v_rh_beta_id)
    ON CONFLICT (empresa_id, cpf) DO NOTHING;

    SELECT id INTO c_diego   FROM colaboradores WHERE empresa_id = v_beta_id AND cpf = '55123498729' LIMIT 1;
    SELECT id INTO c_vanessa FROM colaboradores WHERE empresa_id = v_beta_id AND cpf = '81234965089' LIMIT 1;
    SELECT id INTO c_gustavo FROM colaboradores WHERE empresa_id = v_beta_id AND cpf = '27461935070' LIMIT 1;

    -- Fila completa Beta Logistica
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_diego AND tipo_exame_id = t_clinico AND status_fluxo IN ('PENDENTE', 'AGENDADO')) THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_vencimento, status_validade, status_fluxo)
        VALUES (v_beta_id, c_diego, t_clinico, m_beta_clin_e, v_esp2_id, 12,
                CURRENT_DATE, 'Clinica Sul Ocupacional', v_rh_beta_id, CURRENT_DATE + 14, 'PROXIMO_VENCIMENTO', 'AGENDADO');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_diego AND tipo_exame_id = t_glicemia AND status_fluxo = 'HOMOLOGADO') THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                            arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                            medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
        VALUES (v_beta_id, c_diego, t_glicemia, m_beta_glic_e, v_esp2_id, 12,
                CURRENT_DATE - 45, 'Laboratorio Curitiba', v_rh_beta_id, CURRENT_DATE - 43, CURRENT_DATE + 322, 'EM_DIA', 'HOMOLOGADO',
                'glicemia-diego.pdf', 'seed/exames/glicemia-diego.pdf', 'application/pdf', 64100, v_sha_padrao,
                v_med2_id, v_med2_crm, v_med2_uf, NOW() - INTERVAL '42 days');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_vanessa AND tipo_exame_id = t_ecg AND status_fluxo = 'AGUARDANDO_ASSINATURA') THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                            arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, medico_id)
        VALUES (v_beta_id, c_vanessa, t_ecg, m_beta_ecg_f, v_esp_id, 12,
                CURRENT_DATE - 2, 'Clinica Sul Ocupacional', v_rh_beta_id, CURRENT_DATE - 1, CURRENT_DATE + 364, 'EM_DIA', 'AGUARDANDO_ASSINATURA',
                'ecg-vanessa-beta.pdf', 'seed/exames/ecg-vanessa-beta.pdf', 'application/pdf', 110200, v_sha_padrao, v_med_id);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_vanessa AND tipo_exame_id = t_clinico AND status_fluxo = 'REVISADO_PENDENTE') THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                            arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, medico_id, justificativa_recusa)
        VALUES (v_beta_id, c_vanessa, t_clinico, m_beta_clin_f, v_esp_id, 12,
                CURRENT_DATE - 12, 'Clinica Sul Ocupacional', v_rh_beta_id, CURRENT_DATE - 10, CURRENT_DATE + 5, 'PROXIMO_VENCIMENTO', 'REVISADO_PENDENTE',
                'aso-vanessa-v1.pdf', 'seed/exames/aso-vanessa-v1.pdf', 'application/pdf', 87400, v_sha_padrao, v_med_id,
                'Apto para trabalho em altura nao assinalado no campo de riscos especificos do ASO.');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM exames WHERE colaborador_id = c_gustavo AND tipo_exame_id = t_audio AND status_fluxo = 'HOMOLOGADO') THEN
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento, status_validade, status_fluxo,
                            arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                            medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
        VALUES (v_beta_id, c_gustavo, t_audio, m_beta_audio_s, v_esp_id, 12,
                CURRENT_DATE - 150, 'Clinica Sul Ocupacional', v_rh_beta_id, CURRENT_DATE - 148, CURRENT_DATE + 217, 'EM_DIA', 'HOMOLOGADO',
                'audio-gustavo-beta.pdf', 'seed/exames/audio-gustavo-beta.pdf', 'application/pdf', 95400, v_sha_padrao,
                v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '147 days');
    END IF;

    IF doc_pcmso IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_beta_id AND tipo_documento_id = doc_pcmso AND versao = 1) THEN
        INSERT INTO documentos (empresa_id, tipo_documento_id, medico_id, especialista_id, sigilo_medico, validado_sst, validado_por, validado_em,
                                titulo, descricao, versao, data_emissao, data_validade, status_validade,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, enviado_por)
        VALUES (v_beta_id, doc_pcmso, v_med_id, v_esp_id, FALSE, TRUE, v_esp_id, NOW() - INTERVAL '400 days',
                'PCMSO - Beta Logistica CD Sul', 'Documento expirado aguardando renovacao', 1,
                CURRENT_DATE - 400, CURRENT_DATE - 35, 'VENCIDO',
                'pcmso-beta-vencido.pdf', 'seed/docs/pcmso-beta-vencido.pdf', 'application/pdf', 368900, v_sha_padrao, v_esp_id);
    END IF;
    IF doc_pgr IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_beta_id AND tipo_documento_id = doc_pgr AND versao = 1) THEN
        INSERT INTO documentos (empresa_id, tipo_documento_id, especialista_id, sigilo_medico, validado_sst, validado_por, validado_em,
                                titulo, descricao, versao, data_emissao, data_validade, status_validade,
                                arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, enviado_por)
        VALUES (v_beta_id, doc_pgr, v_esp2_id, FALSE, TRUE, v_esp2_id, NOW() - INTERVAL '100 days',
                'PGR - Beta Logistica CD Sul', 'Inventario de riscos vigente na unidade Sul', 1,
                CURRENT_DATE - 100, CURRENT_DATE + 265, 'EM_DIA',
                'pgr-beta-sul.pdf', 'seed/docs/pgr-beta-sul.pdf', 'application/pdf', 491000, v_sha_padrao, v_esp2_id);
    END IF;
    IF laudo_ltcat IS NOT NULL AND NOT EXISTS (SELECT 1 FROM laudos WHERE empresa_id = v_beta_id AND titulo = 'LTCAT - Patio e Docas Beta Logistica') THEN
        INSERT INTO laudos (empresa_id, tipo_laudo_id, titulo, descricao, sigilo_medico, status, data_emissao, data_validade,
                            arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                            criado_por, medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
        VALUES (v_beta_id, laudo_ltcat, 'LTCAT - Patio e Docas Beta Logistica',
                'Laudo tecnico concluido e homologado pelo medico coordenador.', FALSE, 'HOMOLOGADO',
                CURRENT_DATE - 35, CURRENT_DATE + 695,
                'ltcat-beta-sul.pdf', 'seed/laudos/ltcat-beta-sul.pdf', 'application/pdf', 530400, v_sha_padrao,
                v_esp_id, v_med2_id, v_med2_crm, v_med2_uf, NOW() - INTERVAL '34 days');
    END IF;

    -- =========================================================================
    -- 6. NOTIFICACOES PARA ESPECIALISTA, MEDICO, RH E ADMIN SST
    -- =========================================================================
    IF v_rh_emp_id IS NOT NULL AND doc_pgr IS NOT NULL THEN
        SELECT id INTO v_doc_id FROM documentos WHERE empresa_id = v_rh_emp_id AND tipo_documento_id = doc_pgr AND versao = 1 LIMIT 1;
        IF v_doc_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_esp_id AND documento_id = v_doc_id AND tipo = 'PREVENTIVO' AND marco_dias = 30 AND data_referencia = CURRENT_DATE
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, documento_id, tipo, marco_dias, data_referencia, titulo, mensagem, lida)
            VALUES (v_rh_emp_id, v_esp_id, v_doc_id, 'PREVENTIVO', 30, CURRENT_DATE,
                    'Documento SST vence em 1 mes (PGR)',
                    'O PGR - PortoLog Operacoes 2025/2026 vence em 20 dias. Inicie a revisao tecnica.', FALSE);
        END IF;
    END IF;

    IF v_alfa_id IS NOT NULL AND doc_pgr IS NOT NULL THEN
        SELECT id INTO v_doc_id FROM documentos WHERE empresa_id = v_alfa_id AND tipo_documento_id = doc_pgr AND versao = 1 LIMIT 1;
        IF v_doc_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_esp_id AND documento_id = v_doc_id AND tipo = 'PREVENTIVO' AND marco_dias = 15 AND data_referencia = CURRENT_DATE
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, documento_id, tipo, marco_dias, data_referencia, titulo, mensagem, lida)
            VALUES (v_alfa_id, v_esp_id, v_doc_id, 'PREVENTIVO', 15, CURRENT_DATE,
                    'PGR Alfa Metalurgia vence em 15 dias',
                    'O PGR - Alfa Metalurgia SBC esta proximo do vencimento.', FALSE);
        END IF;
    END IF;

    IF v_beta_id IS NOT NULL AND doc_pcmso IS NOT NULL THEN
        SELECT id INTO v_doc_id FROM documentos WHERE empresa_id = v_beta_id AND tipo_documento_id = doc_pcmso AND versao = 1 LIMIT 1;
        IF v_doc_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_sst_adm_id AND documento_id = v_doc_id AND tipo = 'URGENCIA' AND marco_dias = 0 AND data_referencia = CURRENT_DATE
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, documento_id, tipo, marco_dias, data_referencia, titulo, mensagem, lida)
            VALUES (v_beta_id, v_sst_adm_id, v_doc_id, 'URGENCIA', 0, CURRENT_DATE,
                    'PCMSO Beta Logistica vencido',
                    'O PCMSO - Beta Logistica CD Sul esta vencido ha 35 dias e exige regularizacao.', FALSE);
        END IF;
    END IF;

    IF c_thiago IS NOT NULL THEN
        SELECT id INTO v_exame_id FROM exames WHERE colaborador_id = c_thiago AND status_fluxo = 'REVISADO_PENDENTE' LIMIT 1;
        IF v_exame_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_esp_id AND exame_id = v_exame_id AND tipo = 'EXAME_REVISADO_PENDENTE'
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, titulo, mensagem, lida)
            VALUES (v_rh_emp_id, v_esp_id, v_exame_id, 'EXAME_REVISADO_PENDENTE', NULL,
                    'Exame devolvido para ajuste tecnico',
                    'Eletrocardiograma de Thiago Henrique Moreira foi devolvido pelo medico do trabalho.', FALSE);
        END IF;
    END IF;

    IF c_mariana IS NOT NULL THEN
        SELECT id INTO v_exame_id FROM exames WHERE colaborador_id = c_mariana AND status_fluxo = 'AGUARDANDO_ASSINATURA' LIMIT 1;
        IF v_exame_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_med_id AND exame_id = v_exame_id AND tipo = 'EXAME_PENDENTE_ASSINATURA'
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, titulo, mensagem, lida)
            VALUES (v_rh_emp_id, v_med_id, v_exame_id, 'EXAME_PENDENTE_ASSINATURA', NULL,
                    'Exame aguardando assinatura medica',
                    'Audiometria de Mariana Costa Ribeiro foi concluida e aguarda homologacao CRM.', FALSE);
        END IF;
    END IF;

    IF v_rh_emp_id IS NOT NULL THEN
        SELECT id INTO v_laudo_id FROM laudos WHERE empresa_id = v_rh_emp_id AND status = 'AGUARDANDO_ASSINATURA' LIMIT 1;
        IF v_laudo_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_med_id AND laudo_id = v_laudo_id AND tipo = 'LAUDO_PENDENTE_ASSINATURA'
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, laudo_id, tipo, marco_dias, titulo, mensagem, lida)
            VALUES (v_rh_emp_id, v_med_id, v_laudo_id, 'LAUDO_PENDENTE_ASSINATURA', NULL,
                    'Laudo AET aguardando assinatura',
                    'AET - Operacao de Empilhadeiras e Armazem aguarda sua revisao e assinatura.', FALSE);
        END IF;

        SELECT id INTO v_laudo_id FROM laudos WHERE empresa_id = v_rh_emp_id AND status = 'REVISADO_PENDENTE' LIMIT 1;
        IF v_laudo_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_esp_id AND laudo_id = v_laudo_id AND tipo = 'LAUDO_REVISADO_PENDENTE'
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, laudo_id, tipo, marco_dias, titulo, mensagem, lida)
            VALUES (v_rh_emp_id, v_esp_id, v_laudo_id, 'LAUDO_REVISADO_PENDENTE', NULL,
                    'Laudo de Insalubridade devolvido',
                    'O medico solicitou inclusao do histograma de dosimetria e certificado de calibracao.', FALSE);
        END IF;
    END IF;

    IF v_rh_id IS NOT NULL AND c_camila IS NOT NULL THEN
        SELECT id INTO v_exame_id FROM exames WHERE colaborador_id = c_camila AND status_fluxo = 'PENDENTE' LIMIT 1;
        IF v_exame_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_rh_id AND exame_id = v_exame_id AND tipo = 'URGENCIA' AND marco_dias = 0 AND data_referencia = CURRENT_DATE
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem, lida)
            VALUES (v_rh_emp_id, v_rh_id, v_exame_id, 'URGENCIA', 0, CURRENT_DATE,
                    'Exame vencido para agendamento',
                    'Acuidade Visual de Camila Ferreira Nogueira esta vencida e liberada para agendamento.', FALSE);
        END IF;
    END IF;

    IF v_rh_id IS NOT NULL AND c_lucas IS NOT NULL THEN
        SELECT id INTO v_exame_id FROM exames WHERE colaborador_id = c_lucas AND tipo_exame_id = t_clinico AND status_fluxo = 'PENDENTE' LIMIT 1;
        IF v_exame_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_rh_id AND exame_id = v_exame_id AND tipo = 'PREVENTIVO' AND marco_dias = 30 AND data_referencia = CURRENT_DATE
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem, lida)
            VALUES (v_rh_emp_id, v_rh_id, v_exame_id, 'PREVENTIVO', 30, CURRENT_DATE,
                    'Janela de agendamento aberta (1 mes)',
                    'Exame Clinico de Lucas Eduardo Azevedo vence em 18 dias e ja pode ser agendado.', FALSE);
        END IF;
    END IF;

    -- =========================================================================
    -- 7. ASSISTENTE NORMATIVO (IA) E LOGS DE AUDITORIA
    -- =========================================================================
    SELECT id INTO v_conv_id
      FROM ia_conversas
     WHERE usuario_id = v_esp_id
       AND titulo = 'Periodicidade de exames e janela de 1 mes (NR-07)'
     LIMIT 1;
    IF v_conv_id IS NULL THEN
        INSERT INTO ia_conversas (empresa_id, usuario_id, titulo)
        VALUES (v_sst_id, v_esp_id, 'Periodicidade de exames e janela de 1 mes (NR-07)')
        RETURNING id INTO v_conv_id;

        INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao, fontes)
        VALUES
            (v_conv_id, 'USUARIO', 'Qual a periodicidade padrao para exames clinicos ocupacionais conforme NR-07?', NULL, NULL),
            (v_conv_id, 'ASSISTENTE',
             'Conforme a NR-07 (PCMSO), o exame medico periodico deve ser realizado a cada 12 meses para trabalhadores expostos a riscos ocupacionais ou portadores de doencas cronicas, e a cada 24 meses para os demais colaboradores entre 18 e 45 anos.',
             'RESPONDIDA',
             '[{"norma": "NR-07", "item": "7.5.8"}]'::jsonb);
    END IF;

    IF NOT EXISTS (SELECT 1 FROM logs_auditoria WHERE empresa_id = v_sst_id AND acao = 'GERAR_RELATORIO_SST') THEN
        INSERT INTO logs_auditoria (empresa_id, usuario_id, acao, entidade, entidade_id, detalhes, ip_origem)
        VALUES
            (v_sst_id, v_sst_adm_id, 'VINCULAR_EMPRESA_CLIENTE', 'empresas', v_alfa_id, '{"cliente": "Alfa Metalurgia"}'::jsonb, '127.0.0.1'),
            (v_sst_id, v_sst_adm_id, 'VINCULAR_EMPRESA_CLIENTE', 'empresas', v_beta_id, '{"cliente": "Beta Logistica"}'::jsonb, '127.0.0.1'),
            (v_sst_id, v_sst_adm_id, 'GERAR_RELATORIO_SST', 'empresas', v_sst_id, '{"escopo": "Consolidado SST"}'::jsonb, '127.0.0.1');
    END IF;

    RAISE NOTICE 'Massa de dados V2 aplicada com sucesso para SST id=% e clientes vinculados.', v_sst_id;
END $$;
