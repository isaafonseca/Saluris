-- =============================================================================
-- SALURIS IA - Massa de dados fictícios vinculada à empresa "Teste" já criada.
-- Executado automaticamente pelo SchemaInitializer na inicialização do sistema
-- quando a empresa "Teste" existir. Script idempotente: não duplica registros.
-- =============================================================================
BEGIN;

DO $$
DECLARE
    v_emp_teste         RECORD;
    v_encontrou_teste   BOOLEAN := FALSE;
    v_empresas_disp     TEXT;
    v_total_pop         INT := 0;
    v_sst_id            BIGINT;
    v_esp1_id           BIGINT;
    v_esp2_id           BIGINT;
    v_med_id            BIGINT;
    v_med_crm           VARCHAR(20);
    v_med_uf            CHAR(2);
    v_med_nome          VARCHAR(150);
    v_senha_padrao      VARCHAR(100);

    v_cli_ids           BIGINT[] := ARRAY[]::BIGINT[];
    v_cli_id            BIGINT;
    v_cli_nome          TEXT;
    v_cli_tag           TEXT;
    v_idx               INT := 0;

    v_rh_id             BIGINT;
    v_adm_id            BIGINT;

    v_u1_id             BIGINT;
    v_u2_id             BIGINT;
    v_f1_id             BIGINT;
    v_f2_id             BIGINT;
    v_f3_id             BIGINT;
    v_s1_id             BIGINT;
    v_s2_id             BIGINT;
    v_s3_id             BIGINT;

    v_te_clinico_id     BIGINT;
    v_te_audio_id       BIGINT;
    v_te_espiro_id      BIGINT;
    v_te_ecg_id         BIGINT;

    v_m1_id             BIGINT;
    v_m2_id             BIGINT;
    v_m3_id             BIGINT;
    v_m4_id             BIGINT;
    v_m5_id             BIGINT;
    v_m6_id             BIGINT;

    v_c1_id             BIGINT;
    v_c2_id             BIGINT;
    v_c3_id             BIGINT;
    v_c4_id             BIGINT;
    v_c5_id             BIGINT;
    v_c6_id             BIGINT;

    v_ex_urg_id         BIGINT;

    v_td_pgr_id         BIGINT;
    v_td_pcmso_id       BIGINT;
    v_td_ltcat_id       BIGINT;
    v_td_sigilo_id      BIGINT;
    v_doc_pgr_id        BIGINT;
    v_doc_pcmso_id      BIGINT;
    v_doc_alvo_id       BIGINT;

    v_tl_ltcat_id       BIGINT;
    v_tl_insal_id       BIGINT;
    v_tl_ergo_id        BIGINT;
    v_laudo_pend_id     BIGINT;
    v_laudo_rev_id      BIGINT;
    v_titulo_laudo      TEXT;

    v_conv_id           BIGINT;
    v_sha_ficticio      CHAR(64) := REPEAT('a', 64);
    v_sufixo            TEXT;
BEGIN
    -- 0. Reaproveita um hash BCrypt válido já existente no banco (ou fallback padrão)
    SELECT senha_hash INTO v_senha_padrao FROM usuarios ORDER BY id LIMIT 1;
    IF v_senha_padrao IS NULL THEN
        v_senha_padrao := '$2a$12$K9b7i5w8l0dC8m2o9yR8Xe5J5l0E3Q4R9k8l7m6n5o4p3q2r1s0tU';
    END IF;

    -- 1. Catálogos globais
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

    SELECT id INTO v_td_sigilo_id FROM tipos_documento WHERE sigilo_medico = TRUE ORDER BY id LIMIT 1;
    IF v_td_sigilo_id IS NULL THEN
        SELECT id INTO v_td_sigilo_id FROM tipos_documento WHERE UPPER(sigla) = 'PRONT' LIMIT 1;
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
    END IF;

    SELECT id INTO v_tl_ltcat_id FROM tipos_laudo WHERE ativo = TRUE ORDER BY id LIMIT 1;
    SELECT id INTO v_tl_insal_id FROM tipos_laudo WHERE ativo = TRUE AND LOWER(nome) LIKE '%insalubridade%' ORDER BY id LIMIT 1;
    v_tl_insal_id := COALESCE(v_tl_insal_id, v_tl_ltcat_id);
    SELECT id INTO v_tl_ergo_id FROM tipos_laudo WHERE ativo = TRUE AND LOWER(nome) LIKE '%ergon%' ORDER BY id LIMIT 1;
    v_tl_ergo_id := COALESCE(v_tl_ergo_id, v_tl_ltcat_id);

    v_td_pcmso_id := COALESCE(v_td_pcmso_id, v_td_pgr_id);
    v_td_ltcat_id := COALESCE(v_td_ltcat_id, v_td_pgr_id);

    IF v_te_clinico_id IS NULL OR v_td_pgr_id IS NULL OR v_tl_ltcat_id IS NULL THEN
        RAISE NOTICE 'Catálogos base ausentes (tipos_exame=%, tipos_documento=%, tipos_laudo=%) — seed 04_seed_empresa_teste.sql ignorado.',
            v_te_clinico_id, v_td_pgr_id, v_tl_ltcat_id;
        RETURN;
    END IF;

    -- 2. Itera por todas as empresas ativas com nome contendo "Teste" (priorizando correspondência exata)
    FOR v_emp_teste IN
        SELECT id, tipo, empresa_sst_id, razao_social, nome_fantasia
          FROM empresas
         WHERE ativa = TRUE
           AND (nome_fantasia ILIKE '%teste%' OR razao_social ILIKE '%teste%')
         ORDER BY
             CASE WHEN LOWER(TRIM(COALESCE(nome_fantasia, ''))) = 'teste'
                    OR LOWER(TRIM(COALESCE(razao_social, ''))) = 'teste' THEN 0 ELSE 1 END,
             id
    LOOP
        v_encontrou_teste := TRUE;

        -- Resolve empresa SST
        IF v_emp_teste.tipo = 'SST' THEN
            v_sst_id := v_emp_teste.id;
        ELSE
            v_sst_id := v_emp_teste.empresa_sst_id;
            IF v_sst_id IS NULL THEN
                RAISE NOTICE 'A empresa cliente "Teste" (ID %) não possui empresa_sst_id vinculada — ignorada.', v_emp_teste.id;
                CONTINUE;
            END IF;
        END IF;

        -- 3. Reaproveita ou cria equipe SST mínima (2 especialistas + 1 médico)
        v_esp1_id := NULL;
        v_esp2_id := NULL;
        v_med_id := NULL;

        SELECT id INTO v_esp1_id
          FROM usuarios
         WHERE empresa_id = v_sst_id AND perfil = 'ESPECIALISTA_SST' AND ativo = TRUE
         ORDER BY id LIMIT 1;

        IF v_esp1_id IS NULL THEN
            INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
            VALUES (
                v_sst_id,
                'Roberto Mendes (Especialista SST)',
                CASE WHEN NOT EXISTS (SELECT 1 FROM usuarios WHERE LOWER(email) = 'especialista1.teste@saluris.com.br')
                     THEN 'especialista1.teste@saluris.com.br'
                     ELSE 'esp1.teste.' || v_sst_id || '@saluris.com.br' END,
                v_senha_padrao, FALSE, 'ESPECIALISTA_SST', TRUE
            )
            RETURNING id INTO v_esp1_id;
        END IF;

        SELECT id INTO v_esp2_id
          FROM usuarios
         WHERE empresa_id = v_sst_id AND perfil = 'ESPECIALISTA_SST' AND ativo = TRUE AND id <> v_esp1_id
         ORDER BY id LIMIT 1;

        IF v_esp2_id IS NULL THEN
            INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
            VALUES (
                v_sst_id,
                'Juliana Nogueira (Especialista SST)',
                CASE WHEN NOT EXISTS (SELECT 1 FROM usuarios WHERE LOWER(email) = 'especialista2.teste@saluris.com.br')
                     THEN 'especialista2.teste@saluris.com.br'
                     ELSE 'esp2.teste.' || v_sst_id || '@saluris.com.br' END,
                v_senha_padrao, FALSE, 'ESPECIALISTA_SST', TRUE
            )
            RETURNING id INTO v_esp2_id;
        END IF;

        SELECT id, nome, crm, crm_uf INTO v_med_id, v_med_nome, v_med_crm, v_med_uf
          FROM usuarios
         WHERE empresa_id = v_sst_id AND perfil = 'MEDICO_TRABALHO' AND ativo = TRUE
         ORDER BY id LIMIT 1;

        IF v_med_id IS NULL THEN
            INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, crm, crm_uf, ativo)
            VALUES (
                v_sst_id,
                'Dr. Eduardo Vasconcelos (Médico do Trabalho)',
                CASE WHEN NOT EXISTS (SELECT 1 FROM usuarios WHERE LOWER(email) = 'medico1.teste@saluris.com.br')
                     THEN 'medico1.teste@saluris.com.br'
                     ELSE 'med.teste.' || v_sst_id || '@saluris.com.br' END,
                v_senha_padrao, FALSE, 'MEDICO_TRABALHO', '215400', 'SP', TRUE
            )
            RETURNING id, nome, crm, crm_uf INTO v_med_id, v_med_nome, v_med_crm, v_med_uf;
        END IF;
        v_med_crm := COALESCE(NULLIF(TRIM(v_med_crm), ''), '215400');
        v_med_uf  := COALESCE(NULLIF(TRIM(v_med_uf), ''), 'SP');

        -- 4. Define empresas clientes vinculadas a popular
        v_cli_ids := ARRAY[]::BIGINT[];
        IF v_emp_teste.tipo = 'SST' THEN
            SELECT ARRAY(
                SELECT id FROM empresas WHERE empresa_sst_id = v_sst_id AND ativa = TRUE ORDER BY id
            ) INTO v_cli_ids;

            IF COALESCE(array_length(v_cli_ids, 1), 0) < 2 THEN
                IF NOT EXISTS (SELECT 1 FROM empresas WHERE cnpj = '34028316000103') THEN
                    INSERT INTO empresas (tipo, empresa_sst_id, cnpj, razao_social, nome_fantasia, setor_atuacao, porte, contato_nome, email_contato, telefone, ativa)
                    VALUES ('CLIENTE', v_sst_id, '34028316000103', 'Indústria Alfa Metalurgia Ltda.', 'Alfa Metalurgia',
                            'Metalurgia e Usinagem Industrial', 'MEDIO', 'Patrícia Ferreira', 'contato@alfametalurgia.com.br', '(11) 3344-5500', TRUE)
                    RETURNING id INTO v_cli_id;
                    v_cli_ids := array_append(v_cli_ids, v_cli_id);
                END IF;
            END IF;

            IF COALESCE(array_length(v_cli_ids, 1), 0) < 2 THEN
                IF NOT EXISTS (SELECT 1 FROM empresas WHERE cnpj = '60701190000104') THEN
                    INSERT INTO empresas (tipo, empresa_sst_id, cnpj, razao_social, nome_fantasia, setor_atuacao, porte, contato_nome, email_contato, telefone, ativa)
                    VALUES ('CLIENTE', v_sst_id, '60701190000104', 'Logística Beta Transportes S.A.', 'Beta Logística',
                            'Transporte Rodoviário e Armazenagem', 'GRANDE', 'Marcos Ribeiro', 'contato@betalogistica.com.br', '(11) 4002-8899', TRUE)
                    RETURNING id INTO v_cli_id;
                    v_cli_ids := array_append(v_cli_ids, v_cli_id);
                END IF;
            END IF;
        ELSE
            v_cli_ids := ARRAY[v_emp_teste.id];
        END IF;

        -- 5. Popula cada empresa cliente que ainda não recebeu a carga de teste
        FOREACH v_cli_id IN ARRAY v_cli_ids LOOP
            IF EXISTS (
                SELECT 1 FROM logs_auditoria WHERE empresa_id = v_cli_id AND acao = 'CARGA_DADOS_TESTE'
            ) THEN
                CONTINUE;
            END IF;

        v_idx := v_idx + 1;
        SELECT COALESCE(NULLIF(TRIM(nome_fantasia), ''), razao_social) INTO v_cli_tag
          FROM empresas WHERE id = v_cli_id;
        v_sufixo := CASE WHEN v_idx = 1 THEN '' ELSE ' (' || v_cli_tag || ')' END;

        -- Representante RH da empresa cliente
        SELECT id INTO v_rh_id
          FROM usuarios
         WHERE empresa_id = v_cli_id AND perfil = 'RH_EMPRESA' AND ativo = TRUE
         ORDER BY id LIMIT 1;

        IF v_rh_id IS NULL THEN
            INSERT INTO usuarios (empresa_id, nome, email, senha_hash, deve_trocar_senha, perfil, ativo)
            VALUES (
                v_cli_id,
                'Gestor RH — ' || v_cli_tag,
                CASE WHEN NOT EXISTS (SELECT 1 FROM usuarios WHERE LOWER(email) = 'rh.cliente' || v_cli_id || '@saluris.com.br')
                     THEN 'rh.cliente' || v_cli_id || '@saluris.com.br'
                     ELSE 'rh.teste.' || v_cli_id || '@saluris.com.br' END,
                v_senha_padrao, FALSE, 'RH_EMPRESA', TRUE
            )
            RETURNING id INTO v_rh_id;
        END IF;

        -- Unidades
        INSERT INTO unidades (empresa_id, nome, cidade, uf, ativa)
        VALUES (v_cli_id, 'Unidade Matriz — ' || v_cli_tag, 'São Paulo', 'SP', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;
        SELECT id INTO v_u1_id FROM unidades WHERE empresa_id = v_cli_id AND nome = 'Unidade Matriz — ' || v_cli_tag;

        INSERT INTO unidades (empresa_id, nome, cidade, uf, ativa)
        VALUES (v_cli_id, 'Unidade Filial — ' || v_cli_tag, 'Campinas', 'SP', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;
        SELECT id INTO v_u2_id FROM unidades WHERE empresa_id = v_cli_id AND nome = 'Unidade Filial — ' || v_cli_tag;

        -- Funções
        INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
        VALUES (v_cli_id, 'Soldador Industrial', 'Operações de solda MIG/MAG com exposição a fumos metálicos e ruído.', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;
        SELECT id INTO v_f1_id FROM funcoes WHERE empresa_id = v_cli_id AND nome = 'Soldador Industrial';

        INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
        VALUES (v_cli_id, 'Operador Logístico', 'Movimentação de cargas, empilhadeira e conferência de estoque.', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;
        SELECT id INTO v_f2_id FROM funcoes WHERE empresa_id = v_cli_id AND nome = 'Operador Logístico';

        INSERT INTO funcoes (empresa_id, nome, descricao, ativa)
        VALUES (v_cli_id, 'Analista Administrativo', 'Atividades administrativas em escritório.', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;
        SELECT id INTO v_f3_id FROM funcoes WHERE empresa_id = v_cli_id AND nome = 'Analista Administrativo';

        -- Setores
        INSERT INTO setores (empresa_id, nome, descricao, ativo)
        VALUES (v_cli_id, 'Produção / Caldeiraria', 'Área fabril com ruído contínuo e partículas em suspensão.', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;
        SELECT id INTO v_s1_id FROM setores WHERE empresa_id = v_cli_id AND nome = 'Produção / Caldeiraria';

        INSERT INTO setores (empresa_id, nome, descricao, ativo)
        VALUES (v_cli_id, 'Expedição e Logística', 'Docas e pátio de movimentação.', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;
        SELECT id INTO v_s2_id FROM setores WHERE empresa_id = v_cli_id AND nome = 'Expedição e Logística';

        INSERT INTO setores (empresa_id, nome, descricao, ativo)
        VALUES (v_cli_id, 'Administrativo', 'Escritórios centrais.', TRUE)
        ON CONFLICT (empresa_id, nome) DO NOTHING;
        SELECT id INTO v_s3_id FROM setores WHERE empresa_id = v_cli_id AND nome = 'Administrativo';

        -- Matriz de periodicidade (esp1 = 4 regras, esp2 = 2 regras)
        INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
        VALUES (v_cli_id, v_f1_id, v_s1_id, v_te_clinico_id, 12, TRUE, v_esp1_id)
        ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
        SELECT id INTO v_m1_id FROM matriz_exames WHERE funcao_id = v_f1_id AND setor_id = v_s1_id AND tipo_exame_id = v_te_clinico_id;

        INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
        VALUES (v_cli_id, v_f1_id, v_s1_id, v_te_audio_id, 6, TRUE, v_esp1_id)
        ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
        SELECT id INTO v_m2_id FROM matriz_exames WHERE funcao_id = v_f1_id AND setor_id = v_s1_id AND tipo_exame_id = v_te_audio_id;

        INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
        VALUES (v_cli_id, v_f1_id, v_s1_id, v_te_espiro_id, 12, TRUE, v_esp2_id)
        ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
        SELECT id INTO v_m3_id FROM matriz_exames WHERE funcao_id = v_f1_id AND setor_id = v_s1_id AND tipo_exame_id = v_te_espiro_id;

        INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
        VALUES (v_cli_id, v_f2_id, v_s2_id, v_te_clinico_id, 12, TRUE, v_esp1_id)
        ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
        SELECT id INTO v_m4_id FROM matriz_exames WHERE funcao_id = v_f2_id AND setor_id = v_s2_id AND tipo_exame_id = v_te_clinico_id;

        INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
        VALUES (v_cli_id, v_f2_id, v_s2_id, v_te_ecg_id, 12, TRUE, v_esp2_id)
        ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
        SELECT id INTO v_m5_id FROM matriz_exames WHERE funcao_id = v_f2_id AND setor_id = v_s2_id AND tipo_exame_id = v_te_ecg_id;

        INSERT INTO matriz_exames (empresa_id, funcao_id, setor_id, tipo_exame_id, periodicidade_meses, obrigatorio, configurado_por)
        VALUES (v_cli_id, v_f3_id, v_s3_id, v_te_clinico_id, 24, TRUE, v_esp1_id)
        ON CONFLICT (funcao_id, setor_id, tipo_exame_id) DO NOTHING;
        SELECT id INTO v_m6_id FROM matriz_exames WHERE funcao_id = v_f3_id AND setor_id = v_s3_id AND tipo_exame_id = v_te_clinico_id;

        -- Colaboradores (6 por empresa cliente, CPFs válidos)
        INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
        VALUES (v_cli_id, v_u1_id, v_f1_id, v_s1_id, 'Carlos Henrique Souza' || v_sufixo, '52998224725',
                DATE '1988-03-12', CURRENT_DATE - INTERVAL '18 months', 'carlos.souza.' || v_cli_id || '@teste.com.br', TRUE, v_rh_id)
        ON CONFLICT (empresa_id, cpf) DO NOTHING;
        SELECT id INTO v_c1_id FROM colaboradores WHERE empresa_id = v_cli_id AND cpf = '52998224725';

        INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
        VALUES (v_cli_id, v_u1_id, v_f1_id, v_s1_id, 'Mariana Lima Santos' || v_sufixo, '11144477735',
                DATE '1992-07-25', CURRENT_DATE - INTERVAL '24 months', 'mariana.santos.' || v_cli_id || '@teste.com.br', TRUE, v_rh_id)
        ON CONFLICT (empresa_id, cpf) DO NOTHING;
        SELECT id INTO v_c2_id FROM colaboradores WHERE empresa_id = v_cli_id AND cpf = '11144477735';

        INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
        VALUES (v_cli_id, v_u2_id, v_f2_id, v_s2_id, 'Felipe Augusto Pereira' || v_sufixo, '12345678909',
                DATE '1990-11-04', CURRENT_DATE - INTERVAL '10 months', 'felipe.pereira.' || v_cli_id || '@teste.com.br', TRUE, v_rh_id)
        ON CONFLICT (empresa_id, cpf) DO NOTHING;
        SELECT id INTO v_c3_id FROM colaboradores WHERE empresa_id = v_cli_id AND cpf = '12345678909';

        INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
        VALUES (v_cli_id, v_u1_id, v_f1_id, v_s1_id, 'Aline Cristina Rocha' || v_sufixo, '39053344705',
                DATE '1995-01-19', CURRENT_DATE - INTERVAL '15 months', 'aline.rocha.' || v_cli_id || '@teste.com.br', TRUE, v_rh_id)
        ON CONFLICT (empresa_id, cpf) DO NOTHING;
        SELECT id INTO v_c4_id FROM colaboradores WHERE empresa_id = v_cli_id AND cpf = '39053344705';

        INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
        VALUES (v_cli_id, v_u2_id, v_f2_id, v_s2_id, 'Gabriel Martins Costa' || v_sufixo, '71428793860',
                DATE '1985-09-30', CURRENT_DATE - INTERVAL '30 months', 'gabriel.costa.' || v_cli_id || '@teste.com.br', TRUE, v_rh_id)
        ON CONFLICT (empresa_id, cpf) DO NOTHING;
        SELECT id INTO v_c5_id FROM colaboradores WHERE empresa_id = v_cli_id AND cpf = '71428793860';

        -- Colaborador 6: apenas PENDENTE sem agendamento (visível só para RH até ser agendado)
        INSERT INTO colaboradores (empresa_id, unidade_id, funcao_id, setor_id, nome, cpf, data_nascimento, data_admissao, email, ativo, criado_por)
        VALUES (v_cli_id, v_u1_id, v_f3_id, v_s3_id, 'Beatriz Oliveira Dias (Sem Agendamento)' || v_sufixo, '84215936098',
                DATE '1998-06-08', CURRENT_DATE - INTERVAL '2 months', 'beatriz.dias.' || v_cli_id || '@teste.com.br', TRUE, v_rh_id)
        ON CONFLICT (empresa_id, cpf) DO NOTHING;
        SELECT id INTO v_c6_id FROM colaboradores WHERE empresa_id = v_cli_id AND cpf = '84215936098';

        -- Exames (cobrindo todos os fluxos e prazos)
        -- C1
        v_ex_urg_id := NULL;
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_vencimento, status_validade, status_fluxo)
        VALUES (v_cli_id, v_c1_id, v_te_clinico_id, v_m1_id, v_esp1_id, 12,
                CURRENT_DATE - 12, 'VENCIDO', 'PENDENTE')
        ON CONFLICT DO NOTHING;
        SELECT id INTO v_ex_urg_id
          FROM exames
         WHERE colaborador_id = v_c1_id AND tipo_exame_id = v_te_clinico_id AND status_fluxo IN ('PENDENTE', 'AGENDADO')
         ORDER BY id LIMIT 1;

        IF v_te_audio_id <> v_te_clinico_id THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_agendada, local_clinica, observacoes, agendado_por, data_vencimento, status_validade, status_fluxo)
            VALUES (v_cli_id, v_c1_id, v_te_audio_id, v_m2_id, v_esp1_id, 6,
                    CURRENT_DATE + 4, 'Clínica Ocupacional Central — Av. Paulista, 900', 'Agendado pelo RH para periódico.',
                    v_rh_id, CURRENT_DATE + 14, 'PROXIMO_VENCIMENTO', 'AGENDADO')
            ON CONFLICT DO NOTHING;
        END IF;

        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                            status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256)
        SELECT v_cli_id, v_c1_id, v_te_espiro_id, v_m3_id, v_esp2_id, 12,
               CURRENT_DATE - 2, 'Clínica Ocupacional Integrada', v_rh_id, CURRENT_DATE - 1, CURRENT_DATE + 330,
               'EM_DIA', 'AGUARDANDO_ASSINATURA', 'aso-espiro-' || v_cli_id || '.pdf',
               'empresa/' || v_cli_id || '/aso-espiro-' || v_cli_id || '.pdf', 'application/pdf', 2048, v_sha_ficticio
         WHERE NOT EXISTS (
             SELECT 1 FROM exames WHERE colaborador_id = v_c1_id AND tipo_exame_id = v_te_espiro_id AND status_fluxo = 'AGUARDANDO_ASSINATURA'
         );

        -- C2
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                            status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                            medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
        SELECT v_cli_id, v_c2_id, v_te_clinico_id, v_m1_id, v_esp1_id, 12,
               CURRENT_DATE - 30, 'Clínica Ocupacional Integrada', v_rh_id, CURRENT_DATE - 25, CURRENT_DATE + 340,
               'EM_DIA', 'HOMOLOGADO', 'aso-clinico-homolog-' || v_cli_id || '.pdf',
               'empresa/' || v_cli_id || '/aso-clinico-homolog-' || v_cli_id || '.pdf', 'application/pdf', 2048, v_sha_ficticio,
               v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '20 days'
         WHERE NOT EXISTS (
             SELECT 1 FROM exames WHERE colaborador_id = v_c2_id AND tipo_exame_id = v_te_clinico_id AND status_fluxo = 'HOMOLOGADO'
         );

        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_vencimento, status_validade, status_fluxo)
        VALUES (v_cli_id, v_c2_id, v_te_clinico_id, v_m1_id, v_esp1_id, 12,
                CURRENT_DATE + 330, 'EM_DIA', 'PENDENTE')
        ON CONFLICT DO NOTHING;

        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                            status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                            medico_id, justificativa_recusa)
        SELECT v_cli_id, v_c2_id, v_te_audio_id, v_m2_id, v_esp1_id, 6,
               CURRENT_DATE - 5, 'Clínica Ocupacional Integrada', v_rh_id, CURRENT_DATE - 3, CURRENT_DATE + 12,
               'PROXIMO_VENCIMENTO', 'REVISADO_PENDENTE', 'audiometria-revisao-' || v_cli_id || '.pdf',
               'empresa/' || v_cli_id || '/audiometria-revisao-' || v_cli_id || '.pdf', 'application/pdf', 2048, v_sha_ficticio,
               v_med_id, 'Traçado audiométrico sem assinatura do fonoaudiólogo responsável.'
         WHERE NOT EXISTS (
             SELECT 1 FROM exames WHERE colaborador_id = v_c2_id AND tipo_exame_id = v_te_audio_id AND status_fluxo = 'REVISADO_PENDENTE'
         );

        -- C3
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_vencimento, status_validade, status_fluxo)
        VALUES (v_cli_id, v_c3_id, v_te_clinico_id, v_m4_id, v_esp1_id, 12,
                CURRENT_DATE + 8, 'Unidade Diagnóstica Campinas — Rua Barão de Jaguara, 310', v_rh_id,
                CURRENT_DATE + 20, 'PROXIMO_VENCIMENTO', 'AGENDADO')
        ON CONFLICT DO NOTHING;

        IF v_te_ecg_id <> v_te_clinico_id THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_vencimento, status_validade, status_fluxo)
            VALUES (v_cli_id, v_c3_id, v_te_ecg_id, v_m5_id, v_esp2_id, 12,
                    CURRENT_DATE + 22, 'PROXIMO_VENCIMENTO', 'PENDENTE')
            ON CONFLICT DO NOTHING;
        END IF;

        -- C4
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                            status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256)
        SELECT v_cli_id, v_c4_id, v_te_espiro_id, v_m3_id, v_esp2_id, 12,
               CURRENT_DATE - 2, 'Clínica Ocupacional Integrada', v_rh_id, CURRENT_DATE - 1, CURRENT_DATE + 360,
               'EM_DIA', 'AGUARDANDO_ASSINATURA', 'espiro-pendente-' || v_cli_id || '.pdf',
               'empresa/' || v_cli_id || '/espiro-pendente-' || v_cli_id || '.pdf', 'application/pdf', 2048, v_sha_ficticio
         WHERE NOT EXISTS (
             SELECT 1 FROM exames WHERE colaborador_id = v_c4_id AND tipo_exame_id = v_te_espiro_id AND status_fluxo = 'AGUARDANDO_ASSINATURA'
         );

        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_realizacao, data_vencimento,
                            status_validade, status_fluxo, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256,
                            medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
        SELECT v_cli_id, v_c4_id, v_te_ecg_id, v_m5_id, v_esp2_id, 12,
               CURRENT_DATE - 20, 'Clínica Ocupacional Integrada', v_rh_id, CURRENT_DATE - 18, CURRENT_DATE + 345,
               'EM_DIA', 'HOMOLOGADO', 'ecg-homolog-' || v_cli_id || '.pdf',
               'empresa/' || v_cli_id || '/ecg-homolog-' || v_cli_id || '.pdf', 'application/pdf', 2048, v_sha_ficticio,
               v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '15 days'
         WHERE NOT EXISTS (
             SELECT 1 FROM exames WHERE colaborador_id = v_c4_id AND tipo_exame_id = v_te_ecg_id AND status_fluxo = 'HOMOLOGADO'
         );

        -- C5
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_agendada, local_clinica, agendado_por, data_vencimento, status_validade, status_fluxo)
        VALUES (v_cli_id, v_c5_id, v_te_ecg_id, v_m5_id, v_esp2_id, 12,
                CURRENT_DATE + 3, 'Clínica Cardiológica Ocupacional — Campinas', v_rh_id,
                CURRENT_DATE + 18, 'PROXIMO_VENCIMENTO', 'AGENDADO')
        ON CONFLICT DO NOTHING;

        IF v_te_clinico_id <> v_te_ecg_id THEN
            INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                                data_vencimento, status_validade, status_fluxo)
            VALUES (v_cli_id, v_c5_id, v_te_clinico_id, v_m4_id, v_esp1_id, 12,
                    CURRENT_DATE - 5, 'VENCIDO', 'PENDENTE')
            ON CONFLICT DO NOTHING;
        END IF;

        -- C6 (sem agendamento)
        INSERT INTO exames (empresa_id, colaborador_id, tipo_exame_id, matriz_exame_id, especialista_id, periodicidade_meses,
                            data_vencimento, status_validade, status_fluxo)
        VALUES (v_cli_id, v_c6_id, v_te_clinico_id, v_m6_id, v_esp1_id, 24,
                CURRENT_DATE + 650, 'EM_DIA', 'PENDENTE')
        ON CONFLICT DO NOTHING;

        -- Documentos SST
        v_doc_pgr_id := NULL;
        IF v_td_pgr_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM documentos WHERE empresa_id = v_cli_id AND tipo_documento_id = v_td_pgr_id
        ) THEN
            INSERT INTO documentos (empresa_id, tipo_documento_id, especialista_id, sigilo_medico, validado_sst,
                                    validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade,
                                    status_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                    arquivo_sha256, enviado_por)
            VALUES (v_cli_id, v_td_pgr_id, v_esp1_id, FALSE, TRUE, v_esp1_id, NOW(),
                    'PGR — ' || v_cli_tag || ' 2026/2028',
                    'Programa de Gerenciamento de Riscos ocupacionais conforme NR-01.',
                    1, CURRENT_DATE - 120, CURRENT_DATE + 600, 'EM_DIA',
                    'PGR-' || v_cli_id || '.pdf', 'empresa/' || v_cli_id || '/PGR-' || v_cli_id || '.pdf',
                    'application/pdf', 4096, v_sha_ficticio, v_esp1_id)
            RETURNING id INTO v_doc_pgr_id;
        ELSE
            SELECT id INTO v_doc_pgr_id
              FROM documentos
             WHERE empresa_id = v_cli_id AND tipo_documento_id = v_td_pgr_id
             ORDER BY versao DESC LIMIT 1;
        END IF;

        v_doc_pcmso_id := NULL;
        IF v_td_pcmso_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM documentos WHERE empresa_id = v_cli_id AND tipo_documento_id = v_td_pcmso_id
        ) THEN
            INSERT INTO documentos (empresa_id, tipo_documento_id, documento_base_id, especialista_id, sigilo_medico, validado_sst,
                                    validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade, status_validade,
                                    arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho, arquivo_sha256, enviado_por)
            VALUES (v_cli_id, v_td_pcmso_id, v_doc_pgr_id, v_esp1_id, FALSE, TRUE,
                    v_esp1_id, NOW(),
                    'PCMSO — ' || v_cli_tag || ' 2026',
                    'Programa de Controle Médico de Saúde Ocupacional com vencimento próximo (dentro de 1 mês).',
                    1, CURRENT_DATE - 330, CURRENT_DATE + 20, 'PROXIMO_VENCIMENTO',
                    'PCMSO-' || v_cli_id || '.pdf', 'empresa/' || v_cli_id || '/PCMSO-' || v_cli_id || '.pdf',
                    'application/pdf', 4096, v_sha_ficticio, v_esp1_id)
            RETURNING id INTO v_doc_pcmso_id;
        ELSE
            SELECT id INTO v_doc_pcmso_id
              FROM documentos
             WHERE empresa_id = v_cli_id AND tipo_documento_id = v_td_pcmso_id
             ORDER BY versao DESC LIMIT 1;
        END IF;
        v_doc_alvo_id := COALESCE(v_doc_pcmso_id, v_doc_pgr_id);

        IF v_td_ltcat_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM documentos WHERE empresa_id = v_cli_id AND tipo_documento_id = v_td_ltcat_id
        ) THEN
            INSERT INTO documentos (empresa_id, tipo_documento_id, especialista_id, sigilo_medico, validado_sst,
                                    validado_por, validado_em, titulo, descricao, versao, data_emissao, data_validade,
                                    status_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                    arquivo_sha256, enviado_por)
            VALUES (v_cli_id, v_td_ltcat_id, v_esp2_id, FALSE, TRUE, v_esp2_id, NOW(),
                    'LTCAT — Setor Produção ' || v_cli_tag,
                    'Laudo Técnico das Condições Ambientais do Trabalho vencido para renovação.',
                    1, CURRENT_DATE - 390, CURRENT_DATE - 10, 'VENCIDO',
                    'LTCAT-' || v_cli_id || '.pdf', 'empresa/' || v_cli_id || '/LTCAT-' || v_cli_id || '.pdf',
                    'application/pdf', 4096, v_sha_ficticio, v_esp2_id);
        END IF;

        IF v_td_sigilo_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM documentos WHERE empresa_id = v_cli_id AND tipo_documento_id = v_td_sigilo_id
        ) THEN
            INSERT INTO documentos (empresa_id, tipo_documento_id, colaborador_id, medico_id, especialista_id, sigilo_medico,
                                    validado_sst, validado_por, validado_em, titulo, descricao, versao, data_emissao,
                                    data_validade, status_validade, arquivo_nome, arquivo_path, arquivo_mime_type,
                                    arquivo_tamanho, arquivo_sha256, enviado_por)
            VALUES (v_cli_id, v_td_sigilo_id, v_c1_id, v_med_id, v_esp1_id, TRUE,
                    TRUE, v_esp1_id, NOW(),
                    'Prontuário Clínico Ocupacional — Carlos Henrique Souza' || v_sufixo,
                    'Documento clínico protegido por sigilo médico (NR-07).',
                    1, CURRENT_DATE - 2, CURRENT_DATE + 365, 'EM_DIA',
                    'Prontuario-Sigilo-' || v_cli_id || '.pdf', 'empresa/' || v_cli_id || '/Prontuario-Sigilo-' || v_cli_id || '.pdf',
                    'application/pdf', 2048, v_sha_ficticio, v_esp1_id);
        END IF;

        -- Laudos técnicos (AGUARDANDO_ASSINATURA, HOMOLOGADO, REVISADO_PENDENTE)
        v_titulo_laudo := 'Laudo de Insalubridade (NR-15) — ' || v_cli_tag;
        SELECT id INTO v_laudo_pend_id FROM laudos WHERE empresa_id = v_cli_id AND titulo = v_titulo_laudo ORDER BY id LIMIT 1;
        IF v_laudo_pend_id IS NULL THEN
            INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status,
                                data_emissao, data_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                arquivo_sha256, criado_por)
            VALUES (v_cli_id, v_tl_insal_id, v_c1_id, v_titulo_laudo,
                    'Avaliação de exposição a agentes químicos e ruído na caldeiraria.', FALSE, 'AGUARDANDO_ASSINATURA',
                    CURRENT_DATE - 1, CURRENT_DATE + 365, 'Laudo-Insalubridade-' || v_cli_id || '.pdf',
                    'empresa/' || v_cli_id || '/Laudo-Insalubridade-' || v_cli_id || '.pdf', 'application/pdf',
                    3072, v_sha_ficticio, v_esp1_id)
            RETURNING id INTO v_laudo_pend_id;
        END IF;

        IF NOT EXISTS (SELECT 1 FROM laudos WHERE empresa_id = v_cli_id AND titulo = 'LTCAT Consolidado — ' || v_cli_tag) THEN
            INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status,
                                data_emissao, data_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                arquivo_sha256, criado_por, medico_id, crm_assinatura, crm_uf_assinatura, assinado_em)
            VALUES (v_cli_id, v_tl_ltcat_id, v_c2_id, 'LTCAT Consolidado — ' || v_cli_tag,
                    'Avaliação quantitativa ambiental homologada pelo Médico do Trabalho.', FALSE, 'HOMOLOGADO',
                    CURRENT_DATE - 60, CURRENT_DATE + 300, 'Laudo-LTCAT-Hom-' || v_cli_id || '.pdf',
                    'empresa/' || v_cli_id || '/Laudo-LTCAT-Hom-' || v_cli_id || '.pdf', 'application/pdf',
                    3072, v_sha_ficticio, v_esp1_id, v_med_id, v_med_crm, v_med_uf, NOW() - INTERVAL '45 days');
        END IF;

        v_titulo_laudo := 'AET Ergonomia — Logística ' || v_cli_tag;
        SELECT id INTO v_laudo_rev_id FROM laudos WHERE empresa_id = v_cli_id AND titulo = v_titulo_laudo ORDER BY id LIMIT 1;
        IF v_laudo_rev_id IS NULL THEN
            INSERT INTO laudos (empresa_id, tipo_laudo_id, colaborador_id, titulo, descricao, sigilo_medico, status,
                                data_emissao, data_validade, arquivo_nome, arquivo_path, arquivo_mime_type, arquivo_tamanho,
                                arquivo_sha256, criado_por, medico_id, justificativa_recusa)
            VALUES (v_cli_id, v_tl_ergo_id, v_c3_id, v_titulo_laudo,
                    'Análise ergonômica preliminar das docas e empilhadeiras.', FALSE, 'REVISADO_PENDENTE',
                    CURRENT_DATE - 6, CURRENT_DATE + 365, 'Laudo-AET-Rec-' || v_cli_id || '.pdf',
                    'empresa/' || v_cli_id || '/Laudo-AET-Rec-' || v_cli_id || '.pdf', 'application/pdf',
                    3072, v_sha_ficticio, v_esp2_id, v_med_id, 'Incluir anexos de dosimetria de ruído (NHO-01) e postura de carga.')
            RETURNING id INTO v_laudo_rev_id;
        END IF;

        -- Notificações (respeitando ck_notif_marco e ck_notif_um_alvo)
        IF v_ex_urg_id IS NOT NULL THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem)
            VALUES (v_cli_id, v_rh_id, v_ex_urg_id, 'URGENCIA', 0, CURRENT_DATE,
                    'URGENTE: Exame vencido em ' || v_cli_tag,
                    'Há exame ocupacional vencido aguardando agendamento pelo RH.')
            ON CONFLICT DO NOTHING;

            INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem)
            VALUES (v_sst_id, v_esp1_id, v_ex_urg_id, 'URGENCIA', 0, CURRENT_DATE,
                    'Vencimento crítico em ' || v_cli_tag,
                    'Exame vencido vinculado à sua responsabilidade técnica.')
            ON CONFLICT DO NOTHING;

            FOR v_adm_id IN
                SELECT id FROM usuarios WHERE empresa_id = v_sst_id AND perfil = 'ADMIN_EMPRESA' AND ativo = TRUE
            LOOP
                INSERT INTO notificacoes (empresa_id, usuario_id, exame_id, tipo, marco_dias, data_referencia, titulo, mensagem)
                VALUES (v_sst_id, v_adm_id, v_ex_urg_id, 'URGENCIA', 0, CURRENT_DATE,
                        'Perda de prazo detectada — ' || v_cli_tag,
                        'A empresa cliente ' || v_cli_tag || ' possui exame vencido.')
                ON CONFLICT DO NOTHING;
            END LOOP;
        END IF;

        IF v_doc_alvo_id IS NOT NULL THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, documento_id, tipo, marco_dias, data_referencia, titulo, mensagem)
            VALUES (v_cli_id, v_rh_id, v_doc_alvo_id, 'PREVENTIVO', 30, CURRENT_DATE,
                    'Alerta (1 mês) - Documento SST próximo do vencimento (' || v_cli_tag || ')',
                    'Falta menos de 1 mês para o vencimento do documento da empresa ' || v_cli_tag || '.')
            ON CONFLICT DO NOTHING;

            INSERT INTO notificacoes (empresa_id, usuario_id, documento_id, tipo, marco_dias, data_referencia, titulo, mensagem)
            VALUES (v_sst_id, v_esp1_id, v_doc_alvo_id, 'PREVENTIVO', 30, CURRENT_DATE,
                    'Alerta (1 mês) - Documento SST próximo do vencimento (' || v_cli_tag || ')',
                    'Falta menos de 1 mês para o vencimento do documento vinculado a você na empresa ' || v_cli_tag || '.')
            ON CONFLICT DO NOTHING;
        END IF;

        IF v_laudo_pend_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_med_id AND laudo_id = v_laudo_pend_id AND tipo = 'LAUDO_PENDENTE_ASSINATURA'
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, laudo_id, tipo, marco_dias, data_referencia, titulo, mensagem)
            VALUES (v_sst_id, v_med_id, v_laudo_pend_id, 'LAUDO_PENDENTE_ASSINATURA', NULL, CURRENT_DATE,
                    'Novo laudo na fila médica — ' || v_cli_tag,
                    'Laudo de Insalubridade aguardando análise e assinatura CRM.');
        END IF;

        IF v_laudo_rev_id IS NOT NULL AND NOT EXISTS (
            SELECT 1 FROM notificacoes WHERE usuario_id = v_esp2_id AND laudo_id = v_laudo_rev_id AND tipo = 'LAUDO_REVISADO_PENDENTE'
        ) THEN
            INSERT INTO notificacoes (empresa_id, usuario_id, laudo_id, tipo, marco_dias, data_referencia, titulo, mensagem)
            VALUES (v_sst_id, v_esp2_id, v_laudo_rev_id, 'LAUDO_REVISADO_PENDENTE', NULL, CURRENT_DATE,
                    'Laudo devolvido para revisão — ' || v_cli_tag,
                    'O médico solicitou ajustes no laudo AET Ergonomia.');
        END IF;

        -- Conversas IA de exemplo (Especialista SST e RH)
        IF NOT EXISTS (SELECT 1 FROM ia_conversas WHERE usuario_id = v_esp1_id) THEN
            INSERT INTO ia_conversas (empresa_id, usuario_id, titulo)
            VALUES (v_sst_id, v_esp1_id, 'Orientações NR-01 / NR-07 — ' || v_cli_tag)
            RETURNING id INTO v_conv_id;

            INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao)
            VALUES (v_conv_id, 'USUARIO', 'Quais exames são obrigatórios na NR-07 para soldadores expostos a ruído?', NULL);

            INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao, fontes)
            VALUES (v_conv_id, 'ASSISTENTE',
                    'Conforme a **NR-01** e a **NR-07 (Anexo II)**, colaboradores expostos a pressão sonora elevada devem realizar exame clínico e audiometria ocupacional conforme periodicidade definida no PCMSO.',
                    'RESPONDIDA', '[{"trecho_id":1,"norma":"NR-07","item":"7.5.6"}]'::jsonb);
        END IF;

        IF NOT EXISTS (SELECT 1 FROM ia_conversas WHERE usuario_id = v_rh_id) THEN
            INSERT INTO ia_conversas (empresa_id, usuario_id, titulo)
            VALUES (v_cli_id, v_rh_id, 'Dúvidas PGR e PCMSO — ' || v_cli_tag)
            RETURNING id INTO v_conv_id;

            INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao)
            VALUES (v_conv_id, 'USUARIO', 'Como o PGR se integra ao PCMSO segundo as normas vigentes?', NULL);

            INSERT INTO ia_mensagens (conversa_id, papel, conteudo, classificacao, fontes)
            VALUES (v_conv_id, 'ASSISTENTE',
                    'Segundo a **NR-01 (item 1.5)** e a **NR-07 (item 7.5.1)**, o **PCMSO** deve ser elaborado considerando os riscos ocupacionais identificados no inventário de riscos do **PGR**.',
                    'RESPONDIDA', '[{"trecho_id":2,"norma":"NR-01","item":"1.5.3.1"}]'::jsonb);
        END IF;

        -- Log de auditoria
        INSERT INTO logs_auditoria (empresa_id, usuario_id, acao, entidade, entidade_id, detalhes, ip_origem)
        VALUES (v_cli_id, v_rh_id, 'CARGA_DADOS_TESTE', 'empresas', v_cli_id,
                jsonb_build_object('empresa', v_cli_tag, 'origem', '04_seed_empresa_teste.sql'), '127.0.0.1');

        v_total_pop := v_total_pop + 1;
        RAISE NOTICE 'Massa de teste populada para a empresa cliente "%" (ID %, SST ID %).', v_cli_tag, v_cli_id, v_sst_id;
        END LOOP;
    END LOOP;

    IF NOT v_encontrou_teste THEN
        SELECT STRING_AGG(id || ':' || COALESCE(NULLIF(TRIM(nome_fantasia), ''), razao_social) || '(' || tipo || ')', ', ' ORDER BY id)
          INTO v_empresas_disp
          FROM empresas;
        RAISE NOTICE 'Nenhuma empresa ativa com nome "Teste" encontrada. Empresas existentes: %', COALESCE(v_empresas_disp, 'nenhuma');
    ELSIF v_total_pop = 0 THEN
        RAISE NOTICE 'Empresas "Teste" encontradas já possuíam a carga CARGA_DADOS_TESTE aplicada.';
    ELSE
        RAISE NOTICE 'Carga 04_seed_empresa_teste.sql concluída: % empresa(s) cliente(s) populada(s).', v_total_pop;
    END IF;
END $$;

COMMIT;
