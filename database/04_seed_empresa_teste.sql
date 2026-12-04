-- =============================================================================
-- SALURIS IA - Carga de dados fictícios completa e autossuficiente
-- Executado automaticamente pelo SchemaInitializer na inicialização do sistema.
-- Script 100% idempotente: não duplica registros em reinicializações futuras.
--
-- Contas fictícias criadas (senha padrão: Saluris@2026!):
--   * Admin Empresa SST : admin.medsst@saluris.com.br
--   * Especialista SST 1: roberto.sst@saluris.com.br
--   * Especialista SST 2: juliana.sst@saluris.com.br
--   * Médico Trabalho 1 : eduardo.medico@saluris.com.br (CRM 215400/SP)
--   * Médico Trabalho 2 : camila.medica@saluris.com.br  (CRM 198312/SP)
--   * RH Alfa Metalurgia: rh.alfa@saluris.com.br
--   * RH Beta Logística : rh.beta@saluris.com.br
-- =============================================================================
BEGIN;

DO $$
DECLARE
    v_senha_padrao      VARCHAR(100);

    -- Empresa SST e equipe
    v_sst_id            BIGINT;
    v_adm_sst_id        BIGINT;
    v_esp1_id           BIGINT;
    v_esp2_id           BIGINT;
    v_med1_id           BIGINT;
    v_med2_id           BIGINT;

    -- Catálogos globais
    v_te_clinico_id     BIGINT;
    v_te_audio_id       BIGINT;
    v_te_espiro_id      BIGINT;
    v_te_ecg_id         BIGINT;
    v_td_pgr_id         BIGINT;
    v_td_pcmso_id       BIGINT;
    v_td_ltcat_id       BIGINT;
    v_td_sigilo_id      BIGINT;
    v_tl_ltcat_id       BIGINT;
    v_tl_insal_id       BIGINT;
    v_tl_peric_id       BIGINT;
    v_tl_ergo_id        BIGINT;

    -- Alfa Metalurgia (Cliente 1)
    v_alfa_id           BIGINT;
    v_alfa_rh_id        BIGINT;
    v_a_u1_id           BIGINT;
    v_a_u2_id           BIGINT;
    v_a_f1_id           BIGINT;
    v_a_f2_id           BIGINT;
    v_a_f3_id           BIGINT;
    v_a_s1_id           BIGINT;
    v_a_s2_id           BIGINT;
    v_a_s3_id           BIGINT;
    v_a_m1_id           BIGINT;
    v_a_m2_id           BIGINT;
    v_a_m3_id           BIGINT;
    v_a_m4_id           BIGINT;
    v_a_m5_id           BIGINT;
    v_a_m6_id           BIGINT;
    v_a_c1_id           BIGINT;
    v_a_c2_id           BIGINT;
    v_a_c3_id           BIGINT;
    v_a_c4_id           BIGINT;
    v_a_c5_id           BIGINT;
    v_a_c6_id           BIGINT;
    v_a_ex_urg_id       BIGINT;
    v_a_ex_ag_id        BIGINT;
    v_a_doc_pgr_id      BIGINT;
    v_a_doc_pcmso_id    BIGINT;
    v_a_laudo_pend_id   BIGINT;
    v_a_laudo_rev_id    BIGINT;

    -- Beta Logística (Cliente 2)
    v_beta_id           BIGINT;
    v_beta_rh_id        BIGINT;
    v_b_u1_id           BIGINT;
    v_b_u2_id           BIGINT;
    v_b_f1_id           BIGINT;
    v_b_f2_id           BIGINT;
    v_b_f3_id           BIGINT;
    v_b_s1_id           BIGINT;
    v_b_s2_id           BIGINT;
    v_b_s3_id           BIGINT;
    v_b_m1_id           BIGINT;
    v_b_m2_id           BIGINT;
    v_b_m3_id           BIGINT;
    v_b_m4_id           BIGINT;
    v_b_m5_id           BIGINT;
    v_b_c1_id           BIGINT;
    v_b_c2_id           BIGINT;
    v_b_c3_id           BIGINT;
    v_b_c4_id           BIGINT;
    v_b_ex_urg_id       BIGINT;
    v_b_ex_ag_id        BIGINT;
    v_b_doc_pgr_id      BIGINT;
    v_b_doc_pcmso_id    BIGINT;
    v_b_laudo_pend_id   BIGINT;

    v_conv_id           BIGINT;
    v_sha_ficticio      CHAR(64) := REPEAT('a', 64);
BEGIN
    -- 1. Resolve hash BCrypt válido para senha padrão (Saluris@2026!)
    SELECT senha_hash
      INTO v_senha_padrao
      FROM usuarios
     WHERE LOWER(email) = 'admin@saluris.com.br'
       AND senha_hash LIKE '$2%'
     LIMIT 1;

    IF v_senha_padrao IS NULL THEN
        SELECT senha_hash
          INTO v_senha_padrao
          FROM usuarios
         WHERE senha_hash LIKE '$2%'
         ORDER BY id
         LIMIT 1;
    END IF;

    IF v_senha_padrao IS NULL THEN
        BEGIN
            CREATE EXTENSION IF NOT EXISTS pgcrypto;
            SELECT crypt('Saluris@2026!', gen_salt('bf', 10)) INTO v_senha_padrao;
        EXCEPTION WHEN OTHERS THEN
            v_senha_padrao := '$2a$10$N9qo8uLOickgx2ZMRZoMyeIjZAgcfl7p92ldGxad68LJZdL17lhWy';
        END;
    END IF;

    -- 2. Resolve catálogos globais
    SELECT id INTO v_te_clinico_id FROM tipos_exame WHERE ativo = TRUE AND LOWER(nome) LIKE '%clínico%' ORDER BY id LIMIT 1;
    IF v_te_clinico_id IS NULL THEN
        SELECT id INTO v_te_clinico_id FROM tipos_exame WHERE ativo = TRUE ORDER BY id LIMIT 1;
    END IF;
    SELECT id INTO v_te_audio_id FROM tipos_exame WHERE ativo = TRUE AND LOWER(nome) LIKE '%audiometria%' ORDER BY id LIMIT 1;
    v_te_audio_id := COALESCE(v_te_audio_id, v_te_clinico_id);
    SELECT id INTO v_te_espiro_id FROM tipos_exame WHERE ativo = TRUE AND LOWER(nome) LIKE '%espirometria%' ORDER BY id LIMIT 1;
    v_te_espiro_id := COALESCE(v_te_espiro_id, v_te_clinico_id);
    SELECT id INTO v_te_ecg_id FROM tipos_exame WHERE ativo = TRUE AND LOWER(nome) LIKE '%eletrocardiograma%' ORDER BY id LIMIT 1;
    v_te_ecg_id := COALESCE(v_te_ecg_id, v_te_clinico_id);

    SELECT id INTO v_td_pgr_id FROM tipos_documento WHERE UPPER(sigla) = 'PGR' LIMIT 1;
    IF v_td_pgr_id IS NULL THEN
        SELECT id INTO v_td_pgr_id FROM tipos_documento WHERE ativo = TRUE ORDER BY id LIMIT 1;
    END IF;
    SELECT id INTO v_td_pcmso_id FROM tipos_documento WHERE UPPER(sigla) = 'PCMSO' LIMIT 1;
    SELECT id INTO v_td_ltcat_id FROM tipos_documento WHERE UPPER(sigla) = 'LTCAT' LIMIT 1;
    v_td_pcmso_id := COALESCE(v_td_pcmso_id, v_td_pgr_id);
    v_td_ltcat_id := COALESCE(v_td_ltcat_id, v_td_pgr_id);

    SELECT id INTO v_td_sigilo_id FROM tipos_documento WHERE sigilo_medico = TRUE ORDER BY id LIMIT 1;
    IF v_td_sigilo_id IS NULL THEN
        INSERT INTO tipos_documento (sigla, nome, descricao, periodicidade_padrao_meses, perfil_responsavel, sigilo_medico, ativo)
        VALUES ('PRONT', 'Prontuário Clínico Ocupacional',
                'Registro médico individual protegido por sigilo médico (NR-07).',
                12, 'MEDICO_TRABALHO', TRUE, TRUE)
        ON CONFLICT DO NOTHING;
        SELECT id INTO v_td_sigilo_id
          FROM tipos_documento
         WHERE sigilo_medico = TRUE OR UPPER(sigla) = 'PRONT'
         ORDER BY id LIMIT 1;
    END IF;

    SELECT id INTO v_tl_ltcat_id FROM tipos_laudo WHERE ativo = TRUE ORDER BY id LIMIT 1;
    SELECT id INTO v_tl_insal_id FROM tipos_laudo WHERE ativo = TRUE AND LOWER(nome) LIKE '%insalubridade%' ORDER BY id LIMIT 1;
    v_tl_insal_id := COALESCE(v_tl_insal_id, v_tl_ltcat_id);
    SELECT id INTO v_tl_peric_id FROM tipos_laudo WHERE ativo = TRUE AND LOWER(nome) LIKE '%periculosidade%' ORDER BY id LIMIT 1;
    v_tl_peric_id := COALESCE(v_tl_peric_id, v_tl_ltcat_id);
    SELECT id INTO v_tl_ergo_id FROM tipos_laudo WHERE ativo = TRUE AND LOWER(nome) LIKE '%ergon%' ORDER BY id LIMIT 1;
    v_tl_ergo_id := COALESCE(v_tl_ergo_id, v_tl_ltcat_id);

    IF v_te_clinico_id IS NULL OR v_td_pgr_id IS NULL OR v_tl_ltcat_id IS NULL THEN
        RAISE NOTICE 'Catálogos base ausentes (tipos_exame=%, tipos_documento=%, tipos_laudo=%) — carga 04_seed_empresa_teste.sql ignorada.',
            v_te_clinico_id, v_td_pgr_id, v_tl_ltcat_id;
        RETURN;
    END IF;

    -- 3. Empresa SST prestadora + Equipe SST (Admin SST, 2 Especialistas, 2 Médicos)
    INSERT INTO empresas (tipo, empresa_sst_id, cnpj, razao_social, nome_fantasia, setor_atuacao, porte, contato_nome, email_contato, telefone, ativa)
    VALUES ('SST', NULL, '19131243000197', 'Saluris MedSST Consultoria Ltda.', 'MedSST Consultoria',
            'Medicina e Engenharia de Segurança do Trabalho', 'MEDIO', 'Ricardo Vasconcelos',
            'contato@medsst.com.br', '(11) 3150-9000', TRUE)
    ON CONFLICT (cnpj) DO NOTHING;
    SELECT id INTO v_sst_id FROM empresas WHERE cnpj = '19131243000197';

    INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
    VALUES (v_sst_id, 'Ricardo Vasconcelos (Admin MedSST)', 'admin.medsst@saluris.com.br',
            v_senha_padrao, FALSE, 'ADMIN_EMPRESA', TRUE)
    ON CONFLICT DO NOTHING;
    SELECT id INTO v_adm_sst_id FROM usuarios WHERE LOWER(email) = 'admin.medsst@saluris.com.br';

    INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
    VALUES (v_sst_id, 'Roberto Mendes (Especialista SST)', 'roberto.sst@saluris.com.br',
            v_senha_padrao, FALSE, 'ESPECIALISTA_SST', TRUE)
    ON CONFLICT DO NOTHING;
    SELECT id INTO v_esp1_id FROM usuarios WHERE LOWER(email) = 'roberto.sst@saluris.com.br';

    INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
    VALUES (v_sst_id, 'Juliana Nogueira (Especialista SST)', 'juliana.sst@saluris.com.br',
            v_senha_padrao, FALSE, 'ESPECIALISTA_SST', TRUE)
    ON CONFLICT DO NOTHING;
    SELECT id INTO v_esp2_id FROM usuarios WHERE LOWER(email) = 'juliana.sst@saluris.com.br';

    INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, crm, crm_uf, ativo)
    VALUES (v_sst_id, 'Dr. Eduardo Vasconcelos', 'eduardo.medico@saluris.com.br',
            v_senha_padrao, FALSE, 'MEDICO_TRABALHO', '215400', 'SP', TRUE)
    ON CONFLICT DO NOTHING;
    SELECT id INTO v_med1_id FROM usuarios WHERE LOWER(email) = 'eduardo.medico@saluris.com.br';

    INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, crm, crm_uf, ativo)
    VALUES (v_sst_id, 'Dra. Camila Ferreira', 'camila.medica@saluris.com.br',
            v_senha_padrao, FALSE, 'MEDICO_TRABALHO', '198312', 'SP', TRUE)
    ON CONFLICT DO NOTHING;
    SELECT id INTO v_med2_id FROM usuarios WHERE LOWER(email) = 'camila.medica@saluris.com.br';

    IF v_esp1_id IS NULL THEN
        SELECT id INTO v_esp1_id FROM usuarios WHERE empresa_id = v_sst_id AND perfil = 'ESPECIALISTA_SST' AND ativo = TRUE ORDER BY id LIMIT 1;
    END IF;
    v_esp2_id := COALESCE(v_esp2_id, v_esp1_id);
    IF v_med1_id IS NULL THEN
        SELECT id INTO v_med1_id FROM usuarios WHERE empresa_id = v_sst_id AND perfil = 'MEDICO_TRABALHO' AND ativo = TRUE ORDER BY id LIMIT 1;
    END IF;
    v_med2_id := COALESCE(v_med2_id, v_med1_id);

    -- =========================================================================
    -- 4. EMPRESA CLIENTE 1: Indústria Alfa Metalurgia Ltda.
    -- =========================================================================
    INSERT INTO empresas (tipo, empresa_sst_id, cnpj, razao_social, nome_fantasia, setor_atuacao, porte, contato_nome, email_contato, telefone, ativa)
    VALUES ('CLIENTE', v_sst_id, '34028316000103', 'Indústria Alfa Metalurgia Ltda.', 'Alfa Metalurgia',
            'Metalurgia e Usinagem Industrial', 'MEDIO', 'Patrícia Ferreira',
            'contato@alfametalurgia.com.br', '(11) 3344-5500', TRUE)
    ON CONFLICT (cnpj) DO NOTHING;
    SELECT id INTO v_alfa_id FROM empresas WHERE cnpj = '34028316000103';

    IF v_alfa_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM logs_auditoria WHERE empresa_id = v_alfa_id AND acao = 'CARGA_DADOS_FICTICIOS'
    ) THEN
        INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
        VALUES (v_alfa_id, 'Patrícia Ferreira (RH Alfa)', 'rh.alfa@saluris.com.br',
                v_senha_padrao, FALSE, 'RH_EMPRESA', TRUE)
        ON CONFLICT DO NOTHING;
        SELECT id INTO v_alfa_rh_id
          FROM usuarios
         WHERE empresa_id = v_alfa_id AND perfil = 'RH_EMPRESA' AND ativo = TRUE
         ORDER BY id LIMIT 1;

        IF v_alfa_rh_id IS NOT NULL THEN
            -- Unidades
            INSERT INTO unidades (empresa_id, nome, cidade, uf, ativa)
            VALUES (v_alfa_id, 'Unidade Matriz — São Paulo', 'São Paulo', 'SP', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_a_u1_id FROM unidades WHERE empresa_id = v_alfa_id AND nome = 'Unidade Matriz — São Paulo';

            INSERT INTO unidades (empresa_id, nome, cidade, uf, ativa)
            VALUES (v_alfa_id, 'Planta Industrial — Guarulhos', 'Guarulhos', 'SP', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_a_u2_id FROM unidades WHERE empresa_id = v_alfa_id AND nome = 'Planta Industrial — Guarulhos';

            -- Funções
            INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
            VALUES (v_alfa_id, 'Soldador Industrial', 'Operações de solda MIG/MAG com exposição a ruído e fumos metálicos.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_a_f1_id FROM funcoes WHERE empresa_id = v_alfa_id AND nome = 'Soldador Industrial';

            INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
            VALUES (v_alfa_id, 'Operador de Ponte Rolante', 'Movimentação de cargas pesadas e logística interna.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_a_f2_id FROM funcoes WHERE empresa_id = v_alfa_id AND nome = 'Operador de Ponte Rolante';

            INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
            VALUES (v_alfa_id, 'Analista Administrativo', 'Rotinas administrativas de escritório.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_a_f3_id FROM funcoes WHERE empresa_id = v_alfa_id AND nome = 'Analista Administrativo';

            -- Setores
            INSERT INTO setores (empresa_id, nome, descricao, ativa)
            VALUES (v_alfa_id, 'Caldeiraria e Solda', 'Galpão industrial com ruído contínuo e partículas em suspensão.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_a_s1_id FROM setores WHERE empresa_id = v_alfa_id AND nome = 'Caldeiraria e Solda';

            INSERT INTO setores (empresa_id, nome, descricao, ativa)
            VALUES (v_alfa_id, 'Logística Interna', 'Área de movimentação, docas e expedição.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_a_s2_id FROM setores WHERE empresa_id = v_alfa_id AND nome = 'Logística Interna';

            INSERT INTO setores (empresa_id, nome, descricao, ativa)
            VALUES (v_alfa_id, 'Administrativo', 'Escritórios e controle operacional.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_a_s3_id FROM setores WHERE empresa_id = v_alfa_id AND nome = 'Administrativo';

            -- Matriz de Periodicidade (Roberto = 4 regras, Juliana = 2 regras)
            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_alfa_id, v_a_f1_id, v_a_s1_id, v_te_clinico_id, 12, TRUE, v_esp1_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_a_m1_id FROM matriz_exames WHERE funcao_id = v_a_f1_id AND setor_id = v_a_s1_id AND tipo_exame_id = v_te_clinico_id;

            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_alfa_id, v_a_f1_id, v_a_s1_id, v_te_audio_id, 6, TRUE, v_esp1_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_a_m2_id FROM matriz_exames WHERE funcao_id = v_a_f1_id AND setor_id = v_a_s1_id AND tipo_exame_id = v_te_audio_id;

            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_alfa_id, v_a_f1_id, v_a_s1_id, v_te_espiro_id, 12, TRUE, v_esp2_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_a_m3_id FROM matriz_exames WHERE funcao_id = v_a_f1_id AND setor_id = v_a_s1_id AND tipo_exame_id = v_te_espiro_id;

            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_alfa_id, v_a_f2_id, v_a_s2_id, v_te_clinico_id, 12, TRUE, v_esp1_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_a_m4_id FROM matriz_exames WHERE funcao_id = v_a_f2_id AND setor_id = v_a_s2_id AND tipo_exame_id = v_te_clinico_id;

            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_alfa_id, v_a_f2_id, v_a_s2_id, v_te_ecg_id, 12, TRUE, v_esp2_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_a_m5_id FROM matriz_exames WHERE funcao_id = v_a_f2_id AND setor_id = v_a_s2_id AND tipo_exame_id = v_te_ecg_id;

            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_alfa_id, v_a_f3_id, v_a_s3_id, v_te_clinico_id, 24, TRUE, v_esp1_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_a_m6_id FROM matriz_exames WHERE funcao_id = v_a_f3_id AND setor_id = v_a_s3_id AND tipo_exame_id = v_te_clinico_id;

            -- Colaboradores (6)
            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_alfa_id, v_a_u1_id, v_a_f1_id, v_a_s1_id, 'Carlos Henrique Souza', '52998224725',
                    DATE '1988-03-12', CURRENT_DATE - INTERVAL '18 months', 'carlos.souza@alfametalurgia.com.br', TRUE, v_alfa_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_a_c1_id FROM colaboradores WHERE empresa_id = v_alfa_id AND cpf = '52998224725';

            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_alfa_id, v_a_u1_id, v_a_f1_id, v_a_s1_id, 'Mariana Lima Santos', '11144477735',
                    DATE '1992-07-25', CURRENT_DATE - INTERVAL '24 months', 'mariana.santos@alfametalurgia.com.br', TRUE, v_alfa_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_a_c2_id FROM colaboradores WHERE empresa_id = v_alfa_id AND cpf = '11144477735';

            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_alfa_id, v_a_u2_id, v_a_f2_id, v_a_s2_id, 'Felipe Augusto Pereira', '12345678909',
                    DATE '1990-11-04', CURRENT_DATE - INTERVAL '10 months', 'felipe.pereira@alfametalurgia.com.br', TRUE, v_alfa_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_a_c3_id FROM colaboradores WHERE empresa_id = v_alfa_id AND cpf = '12345678909';

            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_alfa_id, v_a_u1_id, v_a_f1_id, v_a_s1_id, 'Aline Cristina Rocha', '39053344705',
                    DATE '1995-01-19', CURRENT_DATE - INTERVAL '15 months', 'aline.rocha@alfametalurgia.com.br', TRUE, v_alfa_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_a_c4_id FROM colaboradores WHERE empresa_id = v_alfa_id AND cpf = '39053344705';

            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_alfa_id, v_a_u2_id, v_a_f2_id, v_a_s2_id, 'Gabriel Martins Costa', '71428793860',
                    DATE '1985-09-30', CURRENT_DATE - INTERVAL '30 months', 'gabriel.costa@alfametalurgia.com.br', TRUE, v_alfa_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_a_c5_id FROM colaboradores WHERE empresa_id = v_alfa_id AND cpf = '71428793860';

            -- Colaboradora sem agendamento/atendimento (visível ao RH, oculta à SST até ser agendada)
            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_alfa_id, v_a_u1_id, v_a_f3_id, v_a_s3_id, 'Beatriz Oliveira Dias', '84215936098',
                    DATE '1998-06-08', CURRENT_DATE - INTERVAL '2 months', 'beatriz.dias@alfametalurgia.com.br', TRUE, v_alfa_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_a_c6_id FROM colaboradores WHERE empresa_id = v_alfa_id AND cpf = '84215936098';

            -- Exames Alfa Metalurgia
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_vencimento, status_validade, status_fluxo)
            VALUES (v_alfa_id, v_a_c1_id, v_te_clinico_id, v_a_m1_id, v_esp1_id, 12,
                    CURRENT_DATE - 12, 'VENCIDO', 'PENDENTE')
            ON CONFLICT DO NOTHING;
            SELECT id INTO v_a_ex_urg_id
              FROM exames
             WHERE colaborador_id = v_a_c1_id AND tipo_exame_id = v_te_clinico_id AND status_fluxo IN ('PENDENTE', 'AGENDADO')
             ORDER BY id LIMIT 1;

            IF v_te_audio_id <> v_te_clinico_id THEN
                INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                    data_agendada, local_clinica, observacoes, agendado_por, data_vencimento, status_validade, status_fluxo)
                VALUES (v_alfa_id, v_a_c1_id, v_te_audio_id, v_a_m2_id, v_esp1_id, 6,
                        CURRENT_DATE + 4, 'Clínica MedSST Paulista — Av. Paulista, 900', 'Audiometria periódica agendada pelo RH.',
                        v_alfa_rh_id, CURRENT_DATE + 14, 'PROXIMO_VENCIMENTO', 'AGENDADO')
                ON CONFLICT DO NOTHING;
                SELECT id INTO v_a_ex_ag_id
                  FROM exames
                 WHERE colaborador_id = v_a_c1_id AND tipo_exame_id = v_te_audio_id AND status_fluxo = 'AGENDADO'
                 ORDER BY id LIMIT 1;
            END IF;

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                                status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256)
            SELECT v_alfa_id, v_a_c1_id, v_te_espiro_id, v_a_m3_id, v_esp2_id, 12,
                   CURRENT_DATE - 2, 'Clínica MedSST Paulista', v_alfa_rh_id, CURRENT_DATE - 1, CURRENT_DATE + 330,
                   'EM_DIA', 'AGUARDANDO_ASSINATURA', 'aso-espiro-carlos-alfa.pdf',
                   'empresa/' || v_alfa_id || '/aso-espiro-carlos-alfa.pdf', 'application/pdf', 2048, v_sha_ficticio
             WHERE NOT EXISTS (
                 SELECT 1 FROM exames WHERE colaborador_id = v_a_c1_id AND tipo_exame_id = v_te_espiro_id AND status_fluxo = 'AGUARDANDO_ASSINATURA'
             );

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                                status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            SELECT v_alfa_id, v_a_c2_id, v_te_clinico_id, v_a_m1_id, v_esp1_id, 12,
                   CURRENT_DATE - 30, 'Clínica MedSST Paulista', v_alfa_rh_id, CURRENT_DATE - 25, CURRENT_DATE + 340,
                   'EM_DIA', 'HOMOLOGADO', 'aso-clinico-mariana-alfa.pdf',
                   'empresa/' || v_alfa_id || '/aso-clinico-mariana-alfa.pdf', 'application/pdf', 2048, v_sha_ficticio,
                   v_med1_id, '215400', 'SP', NOW() - INTERVAL '20 days'
             WHERE NOT EXISTS (
                 SELECT 1 FROM exames WHERE colaborador_id = v_a_c2_id AND tipo_exame_id = v_te_clinico_id AND status_fluxo = 'HOMOLOGADO'
             );

            -- Próximo ciclo em dia (> 1 mês): testa bloqueio de agendamento antecipado
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_vencimento, status_validade, status_fluxo)
            VALUES (v_alfa_id, v_a_c2_id, v_te_clinico_id, v_a_m1_id, v_esp1_id, 12,
                    CURRENT_DATE + 330, 'EM_DIA', 'PENDENTE')
            ON CONFLICT DO NOTHING;

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                                status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, justificativa_recusa)
            SELECT v_alfa_id, v_a_c2_id, v_te_audio_id, v_a_m2_id, v_esp1_id, 6,
                   CURRENT_DATE - 5, 'Clínica MedSST Paulista', v_alfa_rh_id, CURRENT_DATE - 3, CURRENT_DATE + 12,
                   'PROXIMO_VENCIMENTO', 'REVISADO_PENDENTE', 'audiometria-revisao-mariana.pdf',
                   'empresa/' || v_alfa_id || '/audiometria-revisao-mariana.pdf', 'application/pdf', 2048, v_sha_ficticio,
                   v_med1_id, 'Traçado audiométrico sem assinatura do fonoaudiólogo responsável.'
             WHERE NOT EXISTS (
                 SELECT 1 FROM exames WHERE colaborador_id = v_a_c2_id AND tipo_exame_id = v_te_audio_id AND status_fluxo = 'REVISADO_PENDENTE'
             );

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_vencimento, status_validade, status_fluxo)
            VALUES (v_alfa_id, v_a_c3_id, v_te_clinico_id, v_a_m4_id, v_esp1_id, 12,
                    CURRENT_DATE + 8, 'Unidade Diagnóstica Guarulhos — Av. Tiradentes, 410', v_alfa_rh_id,
                    CURRENT_DATE + 20, 'PROXIMO_VENCIMENTO', 'AGENDADO')
            ON CONFLICT DO NOTHING;

            IF v_te_ecg_id <> v_te_clinico_id THEN
                -- Pendente dentro da janela de 1 mês: liberado para o RH agendar
                INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                    data_vencimento, status_validade, status_fluxo)
                VALUES (v_alfa_id, v_a_c3_id, v_te_ecg_id, v_a_m5_id, v_esp2_id, 12,
                        CURRENT_DATE + 22, 'PROXIMO_VENCIMENTO', 'PENDENTE')
                ON CONFLICT DO NOTHING;
            END IF;

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                                status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256)
            SELECT v_alfa_id, v_a_c4_id, v_te_espiro_id, v_a_m3_id, v_esp2_id, 12,
                   CURRENT_DATE - 2, 'Clínica MedSST Paulista', v_alfa_rh_id, CURRENT_DATE - 1, CURRENT_DATE + 360,
                   'EM_DIA', 'AGUARDANDO_ASSINATURA', 'espiro-aline-alfa.pdf',
                   'empresa/' || v_alfa_id || '/espiro-aline-alfa.pdf', 'application/pdf', 2048, v_sha_ficticio
             WHERE NOT EXISTS (
                 SELECT 1 FROM exames WHERE colaborador_id = v_a_c4_id AND tipo_exame_id = v_te_espiro_id AND status_fluxo = 'AGUARDANDO_ASSINATURA'
             );

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                                status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            SELECT v_alfa_id, v_a_c4_id, v_te_ecg_id, v_a_m5_id, v_esp2_id, 12,
                   CURRENT_DATE - 20, 'Clínica MedSST Paulista', v_alfa_rh_id, CURRENT_DATE - 18, CURRENT_DATE + 345,
                   'EM_DIA', 'HOMOLOGADO', 'ecg-aline-homolog-alfa.pdf',
                   'empresa/' || v_alfa_id || '/ecg-aline-homolog-alfa.pdf', 'application/pdf', 2048, v_sha_ficticio,
                   v_med2_id, '198312', 'SP', NOW() - INTERVAL '15 days'
             WHERE NOT EXISTS (
                 SELECT 1 FROM exames WHERE colaborador_id = v_a_c4_id AND tipo_exame_id = v_te_ecg_id AND status_fluxo = 'HOMOLOGADO'
             );

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_vencimento, status_validade, status_fluxo)
            VALUES (v_alfa_id, v_a_c5_id, v_te_ecg_id, v_a_m5_id, v_esp2_id, 12,
                    CURRENT_DATE + 3, 'CardioTrabalho Guarulhos', v_alfa_rh_id,
                    CURRENT_DATE + 18, 'PROXIMO_VENCIMENTO', 'AGENDADO')
            ON CONFLICT DO NOTHING;

            IF v_te_clinico_id <> v_te_ecg_id THEN
                INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                    data_vencimento, status_validade, status_fluxo)
                VALUES (v_alfa_id, v_a_c5_id, v_te_clinico_id, v_a_m4_id, v_esp1_id, 12,
                        CURRENT_DATE - 5, 'VENCIDO', 'PENDENTE')
                ON CONFLICT DO NOTHING;
            END IF;

            -- C6 sem agendamento (em dia +650 dias)
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_vencimento, status_validade, status_fluxo)
            VALUES (v_alfa_id, v_a_c6_id, v_te_clinico_id, v_a_m6_id, v_esp1_id, 24,
                    CURRENT_DATE + 650, 'EM_DIA', 'PENDENTE')
            ON CONFLICT DO NOTHING;

            -- Documentos SST Alfa Metalurgia (criados pela SST; PCMSO dentro de 1 mês para alertar o especialista)
            IF NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_alfa_id AND tipo_documento_id = v_td_pgr_id) THEN
                INSERT INTO documentos (empresa_id, tipo_documento_id, especialista_id, sigilo_medico, validado_sst,
                                        validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade,
                                        status_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                        arquivo_sha256, enviado_por)
                VALUES (v_alfa_id, v_td_pgr_id, v_esp1_id, FALSE, TRUE, v_esp1_id, NOW(),
                        'PGR — Alfa Metalurgia 2026/2028',
                        'Programa de Gerenciamento de Riscos ocupacionais conforme NR-01.',
                        1, CURRENT_DATE - 120, CURRENT_DATE + 600, 'EM_DIA',
                        'PGR-Alfa-2026.pdf', 'empresa/' || v_alfa_id || '/PGR-Alfa-2026.pdf',
                        'application/pdf', 4096, v_sha_ficticio, v_esp1_id)
                RETURNING id INTO v_a_doc_pgr_id;
            ELSE
                SELECT id INTO v_a_doc_pgr_id FROM documentos WHERE empresa_id = v_alfa_id AND tipo_documento_id = v_td_pgr_id ORDER BY versao DESC LIMIT 1;
            END IF;

            IF v_td_pcmso_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_alfa_id AND tipo_documento_id = v_td_pcmso_id) THEN
                INSERT INTO documentos (empresa_id, tipo_documento_id, documento_base_id, especialista_id, sigilo_medico, validado_sst,
                                        validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade, status_validade,
                                        arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, enviado_por)
                VALUES (v_alfa_id, v_td_pcmso_id, v_a_doc_pgr_id, v_esp1_id, FALSE, TRUE, v_esp1_id, NOW(),
                        'PCMSO — Alfa Metalurgia 2026',
                        'Programa de Controle Médico de Saúde Ocupacional (NR-07) próximo do vencimento.',
                        1, CURRENT_DATE - 340, CURRENT_DATE + 20, 'PROXIMO_VENCIMENTO',
                        'PCMSO-Alfa-2026.pdf', 'empresa/' || v_alfa_id || '/PCMSO-Alfa-2026.pdf',
                        'application/pdf', 4096, v_sha_ficticio, v_esp1_id)
                RETURNING id INTO v_a_doc_pcmso_id;
            ELSE
                SELECT id INTO v_a_doc_pcmso_id FROM documentos WHERE empresa_id = v_alfa_id AND tipo_documento_id = v_td_pcmso_id ORDER BY versao DESC LIMIT 1;
            END IF;

            IF v_td_ltcat_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_alfa_id AND tipo_documento_id = v_td_ltcat_id) THEN
                INSERT INTO documentos (empresa_id, tipo_documento_id, especialista_id, sigilo_medico, validado_sst,
                                        validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade,
                                        status_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                        arquivo_sha256, enviado_por)
                VALUES (v_alfa_id, v_td_ltcat_id, v_esp2_id, FALSE, TRUE, v_esp2_id, NOW(),
                        'LTCAT — Caldeiraria Alfa Metalurgia',
                        'Laudo Técnico das Condições Ambientais do Trabalho vencido aguardando atualização.',
                        1, CURRENT_DATE - 390, CURRENT_DATE - 10, 'VENCIDO',
                        'LTCAT-Alfa-2025.pdf', 'empresa/' || v_alfa_id || '/LTCAT-Alfa-2025.pdf',
                        'application/pdf', 4096, v_sha_ficticio, v_esp2_id);
            END IF;

            IF v_td_sigilo_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_alfa_id AND tipo_documento_id = v_td_sigilo_id) THEN
                INSERT INTO documentos (empresa_id, tipo_documento_id, colaborador_id, medico_id, especialista_id, sigilo_medico,
                                        validado_sst, validado_por, validado_em, titulo, descricao, versao, data_emissao,
                                        data_validade, status_validade, arquivo_nome, arquivo_path, arquivo_mime_type,
                                        arquivo_tamanho, arquivo_sha256, enviado_por)
                VALUES (v_alfa_id, v_td_sigilo_id, v_a_c1_id, v_med1_id, v_esp1_id, TRUE, TRUE, v_esp1_id, NOW(),
                        'Prontuário Clínico Ocupacional — Carlos Henrique Souza',
                        'Registro clínico individual protegido por sigilo médico (NR-07).',
                        1, CURRENT_DATE - 5, CURRENT_DATE + 360, 'EM_DIA',
                        'Prontuario-Carlos-Alfa.pdf', 'empresa/' || v_alfa_id || '/Prontuario-Carlos-Alfa.pdf',
                        'application/pdf', 2048, v_sha_ficticio, v_esp1_id);
            END IF;

            -- Laudos técnicos Alfa Metalurgia
            SELECT id INTO v_a_laudo_pend_id FROM laudos WHERE empresa_id = v_alfa_id AND titulo = 'Laudo de Insalubridade (NR-15) — Alfa Metalurgia' LIMIT 1;
            IF v_a_laudo_pend_id IS NULL THEN
                INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status,
                                    data_emissao, data_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                    arquivo_sha256, criado_por)
                VALUES (v_alfa_id, v_tl_insal_id, v_a_c1_id, 'Laudo de Insalubridade (NR-15) — Alfa Metalurgia',
                        'Avaliação de exposição a agentes químicos e ruído na caldeiraria.', FALSE, 'AGUARDANDO_ASSINATURA',
                        CURRENT_DATE - 1, CURRENT_DATE + 365, 'Laudo-Insalubridade-Alfa.pdf',
                        'empresa/' || v_alfa_id || '/Laudo-Insalubridade-Alfa.pdf', 'application/pdf',
                        3072, v_sha_ficticio, v_esp1_id)
                RETURNING id INTO v_a_laudo_pend_id;
            END IF;

            IF NOT EXISTS (SELECT 1 FROM laudos WHERE empresa_id = v_alfa_id AND titulo = 'LTCAT Consolidado — Alfa Metalurgia') THEN
                INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status,
                                    data_emissao, data_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                    arquivo_sha256, criado_por, medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
                VALUES (v_alfa_id, v_tl_ltcat_id, v_a_c2_id, 'LTCAT Consolidado — Alfa Metalurgia',
                        'Avaliação quantitativa ambiental homologada pelo Médico do Trabalho.', FALSE, 'HOMOLOGADO',
                        CURRENT_DATE - 60, CURRENT_DATE + 300, 'Laudo-LTCAT-Hom-Alfa.pdf',
                        'empresa/' || v_alfa_id || '/Laudo-LTCAT-Hom-Alfa.pdf', 'application/pdf',
                        3072, v_sha_ficticio, v_esp1_id, v_med1_id, '215400', 'SP', NOW() - INTERVAL '45 days');
            END IF;

            SELECT id INTO v_a_laudo_rev_id FROM laudos WHERE empresa_id = v_alfa_id AND titulo = 'AET Ergonomia — Logística Interna Alfa' LIMIT 1;
            IF v_a_laudo_rev_id IS NULL THEN
                INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status,
                                    data_emissao, data_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                    arquivo_sha256, criado_por, medico_id, justificativa_recusa)
                VALUES (v_alfa_id, v_tl_ergo_id, v_a_c3_id, 'AET Ergonomia — Logística Interna Alfa',
                        'Análise ergonômica preliminar das docas e pontes rolantes.', FALSE, 'REVISADO_PENDENTE',
                        CURRENT_DATE - 6, CURRENT_DATE + 365, 'Laudo-AET-Rec-Alfa.pdf',
                        'empresa/' || v_alfa_id || '/Laudo-AET-Rec-Alfa.pdf', 'application/pdf',
                        3072, v_sha_ficticio, v_esp2_id, v_med2_id, 'Incluir anexos de dosimetria de ruído (NHO-01) e postura de carga.')
                RETURNING id INTO v_a_laudo_rev_id;
            END IF;

            -- Notificações Alfa Metalurgia
            IF v_a_ex_urg_id IS NOT NULL THEN
                INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_alfa_id, v_alfa_rh_id, v_a_ex_urg_id, 'URGENCIA', 0, CURRENT_DATE,
                        'URGENTE: Exame vencido em Alfa Metalurgia',
                        'O Exame Clínico de Carlos Henrique Souza está vencido e liberado para agendamento.')
                ON CONFLICT DO NOTHING;

                INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_sst_id, v_esp1_id, v_a_ex_urg_id, 'URGENCIA', 0, CURRENT_DATE,
                        'Vencimento crítico — Alfa Metalurgia',
                        'Exame Clínico de Carlos Henrique Souza vencido há 12 dias.')
                ON CONFLICT DO NOTHING;

                IF v_adm_sst_id IS NOT NULL THEN
                    INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                    VALUES (v_sst_id, v_adm_sst_id, v_a_ex_urg_id, 'URGENCIA', 0, CURRENT_DATE,
                            'Perda de prazo detectada — Alfa Metalurgia',
                            'A empresa cliente Alfa Metalurgia possui exame ocupacional vencido aguardando atendimento.')
                    ON CONFLICT DO NOTHING;
                END IF;
            END IF;

            IF v_a_ex_ag_id IS NOT NULL AND NOT EXISTS (
                SELECT 1 FROM notificacoes WHERE usuario_id = v_esp1_id AND exame_id = v_a_ex_ag_id AND tipo = 'EXAME_AGENDADO'
            ) THEN
                INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_sst_id, v_esp1_id, v_a_ex_ag_id, 'EXAME_AGENDADO', NULL, CURRENT_DATE,
                        'Exame agendado: Audiometria — Carlos Henrique Souza',
                        'O RH da Alfa Metalurgia agendou Audiometria para ' || TO_CHAR(CURRENT_DATE + 4, 'DD/MM/YYYY') || ' na Clínica MedSST Paulista.');
            END IF;

            IF v_a_doc_pcmso_id IS NOT NULL THEN
                INSERT INTO notificacoes (empresa_id, usuario_id, documento_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_sst_id, v_esp1_id, v_a_doc_pcmso_id, 'PREVENTIVO', 30, CURRENT_DATE,
                        'Alerta (1 mês) - Documento SST próximo do vencimento: PCMSO (Alfa Metalurgia)',
                        'O documento PCMSO (PCMSO — Alfa Metalurgia 2026, v1) da empresa Alfa Metalurgia vencerá em ' || TO_CHAR(CURRENT_DATE + 20, 'DD/MM/YYYY') || ' (faltam 20 dias).')
                ON CONFLICT DO NOTHING;
            END IF;

            IF v_a_laudo_pend_id IS NOT NULL AND NOT EXISTS (
                SELECT 1 FROM notificacoes WHERE usuario_id = v_med1_id AND laudo_id = v_a_laudo_pend_id AND tipo = 'LAUDO_PENDENTE_ASSINATURA'
            ) THEN
                INSERT INTO notificacoes (empresa_id, usuario_id, laudo_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_sst_id, v_med1_id, v_a_laudo_pend_id, 'LAUDO_PENDENTE_ASSINATURA', NULL, CURRENT_DATE,
                        'Novo laudo na fila médica — Alfa Metalurgia',
                        'Laudo de Insalubridade (NR-15) aguardando análise e assinatura CRM.');
            END IF;

            IF v_a_laudo_rev_id IS NOT NULL AND NOT EXISTS (
                SELECT 1 FROM notificacoes WHERE usuario_id = v_esp2_id AND laudo_id = v_a_laudo_rev_id AND tipo = 'LAUDO_REVISADO_PENDENTE'
            ) THEN
                INSERT INTO notificacoes (empresa_id, usuario_id, laudo_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_sst_id, v_esp2_id, v_a_laudo_rev_id, 'LAUDO_REVISADO_PENDENTE', NULL, CURRENT_DATE,
                        'Laudo devolvido para revisão — Alfa Metalurgia',
                        'Dra. Camila Ferreira solicitou ajustes no laudo AET Ergonomia — Logística Interna Alfa.');
            END IF;

            -- Conversas IA de exemplo
            IF NOT EXISTS (SELECT 1 FROM ia_conversas WHERE usuario_id = v_esp1_id) THEN
                INSERT INTO ia_conversas (empresa_id, usuario_id, titulo)
                VALUES (v_sst_id, v_esp1_id, 'Orientações NR-01 / NR-07 — Alfa Metalurgia')
                RETURNING id INTO v_conv_id;

                INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao)
                VALUES (v_conv_id, 'USUARIO', 'Quais exames são obrigatórios na NR-07 para soldadores expostos a ruído?', NULL);

                INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao, fontes)
                VALUES (v_conv_id, 'ASSISTENTE',
                        'Conforme a **NR-01** e a **NR-07 (Anexo II)**, colaboradores expostos a pressão sonora elevada devem realizar exame clínico e audiometria ocupacional conforme periodicidade definida no PCMSO.',
                        'RESPONDIDA', '[{"trecho_id":1,"norma":"NR-07","item":"7.5.6"}]'::jsonb);
            END IF;

            IF NOT EXISTS (SELECT 1 FROM ia_conversas WHERE usuario_id = v_alfa_rh_id) THEN
                INSERT INTO ia_conversas (empresa_id, usuario_id, titulo)
                VALUES (v_alfa_id, v_alfa_rh_id, 'Dúvidas PGR e PCMSO — Alfa Metalurgia')
                RETURNING id INTO v_conv_id;

                INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao)
                VALUES (v_conv_id, 'USUARIO', 'Como o PGR se integra ao PCMSO segundo as normas vigentes?', NULL);

                INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao, fontes)
                VALUES (v_conv_id, 'ASSISTENTE',
                        'Segundo a **NR-01 (item 1.5)** e a **NR-07 (item 7.5.1)**, o **PCMSO** deve ser elaborado considerando os riscos ocupacionais identificados no inventário de riscos do **PGR**.',
                        'RESPONDIDA', '[{"trecho_id":2,"norma":"NR-01","item":"1.5.3.1"}]'::jsonb);
            END IF;

            INSERT INTO logs_auditoria (empresa_id, usuario_id, acao, entidade, entidade_id, detalhes, ip_origem)
            VALUES (v_alfa_id, v_alfa_rh_id, 'CARGA_DADOS_FICTICIOS', 'empresas', v_alfa_id,
                    jsonb_build_object('empresa', 'Alfa Metalurgia', 'origem', '04_seed_empresa_teste.sql'), '127.0.0.1');
        END IF;
    END IF;

    -- =========================================================================
    -- 5. EMPRESA CLIENTE 2: Logística Beta Transportes S.A.
    -- =========================================================================
    INSERT INTO empresas (tipo, empresa_sst_id, cnpj, razao_social, nome_fantasia, setor_atuacao, porte, contato_nome, email_contato, telefone, ativa)
    VALUES ('CLIENTE', v_sst_id, '60701190000104', 'Logística Beta Transportes S.A.', 'Beta Logística',
            'Transporte Rodoviário e Armazenagem', 'GRANDE', 'Marcos Ribeiro',
            'contato@betalogistica.com.br', '(11) 4002-8899', TRUE)
    ON CONFLICT (cnpj) DO NOTHING;
    SELECT id INTO v_beta_id FROM empresas WHERE cnpj = '60701190000104';

    IF v_beta_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM logs_auditoria WHERE empresa_id = v_beta_id AND acao = 'CARGA_DADOS_FICTICIOS'
    ) THEN
        INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
        VALUES (v_beta_id, 'Marcos Ribeiro (RH Beta)', 'rh.beta@saluris.com.br',
                v_senha_padrao, FALSE, 'RH_EMPRESA', TRUE)
        ON CONFLICT DO NOTHING;
        SELECT id INTO v_beta_rh_id
          FROM usuarios
         WHERE empresa_id = v_beta_id AND perfil = 'RH_EMPRESA' AND ativo = TRUE
         ORDER BY id LIMIT 1;

        IF v_beta_rh_id IS NOT NULL THEN
            -- Unidades
            INSERT INTO unidades (empresa_id, nome, cidade, uf, ativa)
            VALUES (v_beta_id, 'Centro de Distribuição — Campinas', 'Campinas', 'SP', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_b_u1_id FROM unidades WHERE empresa_id = v_beta_id AND nome = 'Centro de Distribuição — Campinas';

            INSERT INTO unidades (empresa_id, nome, cidade, uf, ativa)
            VALUES (v_beta_id, 'Filial Portuária — Santos', 'Santos', 'SP', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_b_u2_id FROM unidades WHERE empresa_id = v_beta_id AND nome = 'Filial Portuária — Santos';

            -- Funções
            INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
            VALUES (v_beta_id, 'Motorista Carreteiro', 'Transporte rodoviário interestadual de cargas pesadas.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_b_f1_id FROM funcoes WHERE empresa_id = v_beta_id AND nome = 'Motorista Carreteiro';

            INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
            VALUES (v_beta_id, 'Operador de Empilhadeira', 'Movimentação e empilhamento em armazéns e docas.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_b_f2_id FROM funcoes WHERE empresa_id = v_beta_id AND nome = 'Operador de Empilhadeira';

            INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
            VALUES (v_beta_id, 'Assistente de Expedição', 'Conferência documental e apoio administrativo logístico.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_b_f3_id FROM funcoes WHERE empresa_id = v_beta_id AND nome = 'Assistente de Expedição';

            -- Setores
            INSERT INTO setores (empresa_id, nome, descricao, ativa)
            VALUES (v_beta_id, 'Transporte Rodoviário', 'Operação externa de frotas pesadas.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_b_s1_id FROM setores WHERE empresa_id = v_beta_id AND nome = 'Transporte Rodoviário';

            INSERT INTO setores (empresa_id, nome, descricao, ativa)
            VALUES (v_beta_id, 'Armazenagem e Docas', 'Recebimento, estocagem e carregamento.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_b_s2_id FROM setores WHERE empresa_id = v_beta_id AND nome = 'Armazenagem e Docas';

            INSERT INTO setores (empresa_id, nome, descricao, ativa)
            VALUES (v_beta_id, 'Administrativo Logístico', 'Torre de controle e roteirização.', TRUE)
            ON CONFLICT (empresa_id, nome) DO NOTHING;
            SELECT id INTO v_b_s3_id FROM setores WHERE empresa_id = v_beta_id AND nome = 'Administrativo Logístico';

            -- Matriz de Periodicidade Beta (Juliana e Roberto)
            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_beta_id, v_b_f1_id, v_b_s1_id, v_te_clinico_id, 12, TRUE, v_esp2_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_b_m1_id FROM matriz_exames WHERE funcao_id = v_b_f1_id AND setor_id = v_b_s1_id AND tipo_exame_id = v_te_clinico_id;

            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_beta_id, v_b_f1_id, v_b_s1_id, v_te_ecg_id, 12, TRUE, v_esp2_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_b_m2_id FROM matriz_exames WHERE funcao_id = v_b_f1_id AND setor_id = v_b_s1_id AND tipo_exame_id = v_te_ecg_id;

            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_beta_id, v_b_f2_id, v_b_s2_id, v_te_clinico_id, 12, TRUE, v_esp1_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_b_m3_id FROM matriz_exames WHERE funcao_id = v_b_f2_id AND setor_id = v_b_s2_id AND tipo_exame_id = v_te_clinico_id;

            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_beta_id, v_b_f2_id, v_b_s2_id, v_te_audio_id, 6, TRUE, v_esp2_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_b_m4_id FROM matriz_exames WHERE funcao_id = v_b_f2_id AND setor_id = v_b_s2_id AND tipo_exame_id = v_te_audio_id;

            INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
            VALUES (v_beta_id, v_b_f3_id, v_b_s3_id, v_te_clinico_id, 24, TRUE, v_esp1_id)
            ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
            SELECT id INTO v_b_m5_id FROM matriz_exames WHERE funcao_id = v_b_f3_id AND setor_id = v_b_s3_id AND tipo_exame_id = v_te_clinico_id;

            -- Colaboradores Beta (4, CPFs válidos)
            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_beta_id, v_b_u1_id, v_b_f1_id, v_b_s1_id, 'Thiago Nogueira Alves', '24839106533',
                    DATE '1984-05-14', CURRENT_DATE - INTERVAL '22 months', 'thiago.alves@betalogistica.com.br', TRUE, v_beta_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_b_c1_id FROM colaboradores WHERE empresa_id = v_beta_id AND cpf = '24839106533';

            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_beta_id, v_b_u2_id, v_b_f2_id, v_b_s2_id, 'Luciana Barbosa Lima', '61582493006',
                    DATE '1991-09-21', CURRENT_DATE - INTERVAL '14 months', 'luciana.lima@betalogistica.com.br', TRUE, v_beta_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_b_c2_id FROM colaboradores WHERE empresa_id = v_beta_id AND cpf = '61582493006';

            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_beta_id, v_b_u1_id, v_b_f1_id, v_b_s1_id, 'Bruno Carvalho Mendes', '90347128505',
                    DATE '1989-02-11', CURRENT_DATE - INTERVAL '36 months', 'bruno.mendes@betalogistica.com.br', TRUE, v_beta_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_b_c3_id FROM colaboradores WHERE empresa_id = v_beta_id AND cpf = '90347128505';

            INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
            VALUES (v_beta_id, v_b_u2_id, v_b_f3_id, v_b_s3_id, 'Vanessa Ribeiro Duarte', '47218560911',
                    DATE '1996-12-03', CURRENT_DATE - INTERVAL '3 months', 'vanessa.duarte@betalogistica.com.br', TRUE, v_beta_rh_id)
            ON CONFLICT (empresa_id, cpf) DO NOTHING;
            SELECT id INTO v_b_c4_id FROM colaboradores WHERE empresa_id = v_beta_id AND cpf = '47218560911';

            -- Exames Beta Logística
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_vencimento, status_validade, status_fluxo)
            VALUES (v_beta_id, v_b_c1_id, v_te_clinico_id, v_b_m1_id, v_esp2_id, 12,
                    CURRENT_DATE - 7, 'VENCIDO', 'PENDENTE')
            ON CONFLICT DO NOTHING;
            SELECT id INTO v_b_ex_urg_id
              FROM exames
             WHERE colaborador_id = v_b_c1_id AND tipo_exame_id = v_te_clinico_id AND status_fluxo IN ('PENDENTE', 'AGENDADO')
             ORDER BY id LIMIT 1;

            IF v_te_ecg_id <> v_te_clinico_id THEN
                INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                    data_vencimento, status_validade, status_fluxo)
                VALUES (v_beta_id, v_b_c1_id, v_te_ecg_id, v_b_m2_id, v_esp2_id, 12,
                        CURRENT_DATE + 18, 'PROXIMO_VENCIMENTO', 'PENDENTE')
                ON CONFLICT DO NOTHING;
            END IF;

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_vencimento, status_validade, status_fluxo)
            VALUES (v_beta_id, v_b_c2_id, v_te_clinico_id, v_b_m3_id, v_esp1_id, 12,
                    CURRENT_DATE + 5, 'Unidade Diagnóstica Santos — Av. Ana Costa, 280', v_beta_rh_id,
                    CURRENT_DATE + 12, 'PROXIMO_VENCIMENTO', 'AGENDADO')
            ON CONFLICT DO NOTHING;
            SELECT id INTO v_b_ex_ag_id
              FROM exames
             WHERE colaborador_id = v_b_c2_id AND tipo_exame_id = v_te_clinico_id AND status_fluxo = 'AGENDADO'
             ORDER BY id LIMIT 1;

            IF v_te_audio_id <> v_te_clinico_id THEN
                INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                    data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                                    status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256)
                SELECT v_beta_id, v_b_c2_id, v_te_audio_id, v_b_m4_id, v_esp2_id, 6,
                       CURRENT_DATE - 3, 'Unidade Diagnóstica Santos', v_beta_rh_id, CURRENT_DATE - 2, CURRENT_DATE + 175,
                       'EM_DIA', 'AGUARDANDO_ASSINATURA', 'audio-luciana-beta.pdf',
                       'empresa/' || v_beta_id || '/audio-luciana-beta.pdf', 'application/pdf', 2048, v_sha_ficticio
                 WHERE NOT EXISTS (
                     SELECT 1 FROM exames WHERE colaborador_id = v_b_c2_id AND tipo_exame_id = v_te_audio_id AND status_fluxo = 'AGUARDANDO_ASSINATURA'
                 );
            END IF;

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                                status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                                medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            SELECT v_beta_id, v_b_c3_id, v_te_clinico_id, v_b_m1_id, v_esp2_id, 12,
                   CURRENT_DATE - 25, 'Clínica MedSST Campinas', v_beta_rh_id, CURRENT_DATE - 22, CURRENT_DATE + 340,
                   'EM_DIA', 'HOMOLOGADO', 'aso-bruno-homolog-beta.pdf',
                   'empresa/' || v_beta_id || '/aso-bruno-homolog-beta.pdf', 'application/pdf', 2048, v_sha_ficticio,
                   v_med2_id, '198312', 'SP', NOW() - INTERVAL '19 days'
             WHERE NOT EXISTS (
                 SELECT 1 FROM exames WHERE colaborador_id = v_b_c3_id AND tipo_exame_id = v_te_clinico_id AND status_fluxo = 'HOMOLOGADO'
             );

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_vencimento, status_validade, status_fluxo)
            VALUES (v_beta_id, v_b_c3_id, v_te_clinico_id, v_b_m1_id, v_esp2_id, 12,
                    CURRENT_DATE + 340, 'EM_DIA', 'PENDENTE')
            ON CONFLICT DO NOTHING;

            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_vencimento, status_validade, status_fluxo)
            VALUES (v_beta_id, v_b_c4_id, v_te_clinico_id, v_b_m5_id, v_esp1_id, 24,
                    CURRENT_DATE + 640, 'EM_DIA', 'PENDENTE')
            ON CONFLICT DO NOTHING;

            -- Documentos SST Beta Logística
            IF NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_beta_id AND tipo_documento_id = v_td_pgr_id) THEN
                INSERT INTO documentos (empresa_id, tipo_documento_id, especialista_id, sigilo_medico, validado_sst,
                                        validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade,
                                        status_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                        arquivo_sha256, enviado_por)
                VALUES (v_beta_id, v_td_pgr_id, v_esp2_id, FALSE, TRUE, v_esp2_id, NOW(),
                        'PGR — Beta Logística 2026/2028',
                        'Programa de Gerenciamento de Riscos das operações de transporte e docas.',
                        1, CURRENT_DATE - 90, CURRENT_DATE + 540, 'EM_DIA',
                        'PGR-Beta-2026.pdf', 'empresa/' || v_beta_id || '/PGR-Beta-2026.pdf',
                        'application/pdf', 4096, v_sha_ficticio, v_esp2_id)
                RETURNING id INTO v_b_doc_pgr_id;
            ELSE
                SELECT id INTO v_b_doc_pgr_id FROM documentos WHERE empresa_id = v_beta_id AND tipo_documento_id = v_td_pgr_id ORDER BY versao DESC LIMIT 1;
            END IF;

            IF v_td_pcmso_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_beta_id AND tipo_documento_id = v_td_pcmso_id) THEN
                INSERT INTO documentos (empresa_id, tipo_documento_id, documento_base_id, especialista_id, sigilo_medico, validado_sst,
                                        validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade, status_validade,
                                        arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, enviado_por)
                VALUES (v_beta_id, v_td_pcmso_id, v_b_doc_pgr_id, v_esp2_id, FALSE, TRUE, v_esp2_id, NOW(),
                        'PCMSO — Beta Logística 2026',
                        'Programa de Controle Médico de Saúde Ocupacional com vencimento em 25 dias.',
                        1, CURRENT_DATE - 335, CURRENT_DATE + 25, 'PROXIMO_VENCIMENTO',
                        'PCMSO-Beta-2026.pdf', 'empresa/' || v_beta_id || '/PCMSO-Beta-2026.pdf',
                        'application/pdf', 4096, v_sha_ficticio, v_esp2_id)
                RETURNING id INTO v_b_doc_pcmso_id;
            ELSE
                SELECT id INTO v_b_doc_pcmso_id FROM documentos WHERE empresa_id = v_beta_id AND tipo_documento_id = v_td_pcmso_id ORDER BY versao DESC LIMIT 1;
            END IF;

            IF v_td_ltcat_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM documentos WHERE empresa_id = v_beta_id AND tipo_documento_id = v_td_ltcat_id) THEN
                INSERT INTO documentos (empresa_id, tipo_documento_id, especialista_id, sigilo_medico, validado_sst,
                                        validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade,
                                        status_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                        arquivo_sha256, enviado_por)
                VALUES (v_beta_id, v_td_ltcat_id, v_esp1_id, FALSE, TRUE, v_esp1_id, NOW(),
                        'LTCAT — Armazenagem e Docas Beta',
                        'Laudo Técnico das Condições Ambientais do Trabalho vigente.',
                        1, CURRENT_DATE - 80, CURRENT_DATE + 280, 'EM_DIA',
                        'LTCAT-Beta-2026.pdf', 'empresa/' || v_beta_id || '/LTCAT-Beta-2026.pdf',
                        'application/pdf', 4096, v_sha_ficticio, v_esp1_id);
            END IF;

            -- Laudos técnicos Beta Logística
            SELECT id INTO v_b_laudo_pend_id FROM laudos WHERE empresa_id = v_beta_id AND titulo = 'Laudo de Periculosidade (NR-16) — Beta Logística' LIMIT 1;
            IF v_b_laudo_pend_id IS NULL THEN
                INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status,
                                    data_emissao, data_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                    arquivo_sha256, criado_por)
                VALUES (v_beta_id, v_tl_peric_id, v_b_c1_id, 'Laudo de Periculosidade (NR-16) — Beta Logística',
                        'Avaliação de abastecimento e transporte de inflamáveis.', FALSE, 'AGUARDANDO_ASSINATURA',
                        CURRENT_DATE - 2, CURRENT_DATE + 365, 'Laudo-Periculosidade-Beta.pdf',
                        'empresa/' || v_beta_id || '/Laudo-Periculosidade-Beta.pdf', 'application/pdf',
                        3072, v_sha_ficticio, v_esp2_id)
                RETURNING id INTO v_b_laudo_pend_id;
            END IF;

            IF NOT EXISTS (SELECT 1 FROM laudos WHERE empresa_id = v_beta_id AND titulo = 'AET Docas e Armazenagem — Beta Logística') THEN
                INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status,
                                    data_emissao, data_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                    arquivo_sha256, criado_por, medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
                VALUES (v_beta_id, v_tl_ergo_id, v_b_c2_id, 'AET Docas e Armazenagem — Beta Logística',
                        'Análise ergonômica do trabalho homologada pelo Médico do Trabalho.', FALSE, 'HOMOLOGADO',
                        CURRENT_DATE - 40, CURRENT_DATE + 325, 'Laudo-AET-Hom-Beta.pdf',
                        'empresa/' || v_beta_id || '/Laudo-AET-Hom-Beta.pdf', 'application/pdf',
                        3072, v_sha_ficticio, v_esp2_id, v_med1_id, '215400', 'SP', NOW() - INTERVAL '30 days');
            END IF;

            -- Notificações Beta Logística
            IF v_b_ex_urg_id IS NOT NULL THEN
                INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_beta_id, v_beta_rh_id, v_b_ex_urg_id, 'URGENCIA', 0, CURRENT_DATE,
                        'URGENTE: Exame vencido em Beta Logística',
                        'O Exame Clínico de Thiago Nogueira Alves encontra-se vencido e aguardando agendamento.')
                ON CONFLICT DO NOTHING;

                INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_sst_id, v_esp2_id, v_b_ex_urg_id, 'URGENCIA', 0, CURRENT_DATE,
                        'Vencimento crítico — Beta Logística',
                        'Exame Clínico de Thiago Nogueira Alves vencido há 7 dias.')
                ON CONFLICT DO NOTHING;
            END IF;

            IF v_b_doc_pcmso_id IS NOT NULL THEN
                INSERT INTO notificacoes (empresa_id, usuario_id, documento_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_sst_id, v_esp2_id, v_b_doc_pcmso_id, 'PREVENTIVO', 30, CURRENT_DATE,
                        'Alerta (1 mês) - Documento SST próximo do vencimento: PCMSO (Beta Logística)',
                        'O documento PCMSO (PCMSO — Beta Logística 2026, v1) da empresa Beta Logística vencerá em ' || TO_CHAR(CURRENT_DATE + 25, 'DD/MM/YYYY') || ' (faltam 25 dias).')
                ON CONFLICT DO NOTHING;
            END IF;

            IF v_b_laudo_pend_id IS NOT NULL AND NOT EXISTS (
                SELECT 1 FROM notificacoes WHERE usuario_id = v_med2_id AND laudo_id = v_b_laudo_pend_id AND tipo = 'LAUDO_PENDENTE_ASSINATURA'
            ) THEN
                INSERT INTO notificacoes (empresa_id, usuario_id, laudo_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_sst_id, v_med2_id, v_b_laudo_pend_id, 'LAUDO_PENDENTE_ASSINATURA', NULL, CURRENT_DATE,
                        'Novo laudo na fila médica — Beta Logística',
                        'Laudo de Periculosidade (NR-16) aguardando análise e assinatura CRM.');
            END IF;

            IF NOT EXISTS (SELECT 1 FROM ia_conversas WHERE usuario_id = v_beta_rh_id) THEN
                INSERT INTO ia_conversas (empresa_id, usuario_id, titulo)
                VALUES (v_beta_id, v_beta_rh_id, 'Dúvidas sobre Periodicidade NR-07 — Beta Logística')
                RETURNING id INTO v_conv_id;

                INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao)
                VALUES (v_conv_id, 'USUARIO', 'Quando o exame periódico deve ser agendado pelo RH?', NULL);

                INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao, fontes)
                VALUES (v_conv_id, 'ASSISTENTE',
                        'O RH deve realizar o agendamento antes da data de vencimento do exame conforme a periodicidade definida no **PCMSO (NR-07)**.',
                        'RESPONDIDA', '[{"trecho_id":1,"norma":"NR-07","item":"7.5.6"}]'::jsonb);
            END IF;

            INSERT INTO logs_auditoria (empresa_id, usuario_id, acao, entidade, entidade_id, detalhes, ip_origem)
            VALUES (v_beta_id, v_beta_rh_id, 'CARGA_DADOS_FICTICIOS', 'empresas', v_beta_id,
                    jsonb_build_object('empresa', 'Beta Logística', 'origem', '04_seed_empresa_teste.sql'), '127.0.0.1');
        END IF;
    END IF;

    RAISE NOTICE 'Massa de dados fictícios verificada/aplicada (SST ID=%, Alfa ID=%, Beta ID=%).', v_sst_id, v_alfa_id, v_beta_id;
END $$;

COMMIT;
