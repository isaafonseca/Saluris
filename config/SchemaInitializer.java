package br.com.saluris.config;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.SQLWarning;
import java.sql.Statement;

import javax.sql.DataSource;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.annotation.Order;
import org.springframework.core.io.ClassPathResource;

/**
 * Inicializa o schema e os seeds do PostgreSQL automaticamente caso as tabelas ainda não existam.
 * <p>Executa antes do {@link AdminBootstrapRunner} ({@code @Order(1)}) e aplica a massa
 * complementar após o {@link LocalDemoSeedRunner} ({@code @Order(4)}).
 */
@Configuration
@Order(1)
public class SchemaInitializer implements ApplicationRunner {

    private static final Logger log = LoggerFactory.getLogger(SchemaInitializer.class);

    private final DataSource dataSource;
    private final SalurisProperties props;

    public SchemaInitializer(DataSource dataSource, SalurisProperties props) {
        this.dataSource = dataSource;
        this.props = props;
    }

    @Override
    public void run(ApplicationArguments args) throws Exception {
        if (props.db() != null && !props.db().autoInit()) {
            return;
        }
        try (Connection conn = dataSource.getConnection()) {
            String product = conn.getMetaData().getDatabaseProductName();
            if (product == null || !product.toLowerCase().contains("postgresql")) {
                return;
            }
            if (!tabelaExiste(conn, "empresas")) {
                log.info("Aplicando scripts de criação do banco (01_schema.sql, 02_seed.sql, 03_nr_seed.sql)...");
                executarScript(conn, "db/01_schema.sql");
                executarScript(conn, "db/02_seed.sql");
                executarScript(conn, "db/03_nr_seed.sql");
                log.info("Banco de dados inicializado com sucesso.");
            } else {
                garantirConstraintPerfilUsuarios(conn);
                garantirConstraintMarcoNotificacoes(conn);
                garantirMigracoesAdicionais(conn);
                if (contarRegistros(conn, "nr_trechos") == 0) {
                    log.info("Populando base de conhecimento de NRs (03_nr_seed.sql)...");
                    executarScript(conn, "db/03_nr_seed.sql");
                }
            }
        }
    }

    /**
     * Executa {@code db/04_seed_empresa_teste.sql} após os runners de bootstrap
     * ({@code @Order(2)} e {@code @Order(3)}) para vincular e popular empresas,
     * colaboradores, exames, laudos e documentos sobre as contas existentes.
     */
    @Bean
    @Order(4)
    public ApplicationRunner seedDadosFicticiosRunner() {
        return args -> {
            if (props.db() != null && !props.db().autoInit()) {
                return;
            }
            try (Connection conn = dataSource.getConnection()) {
                String product = conn.getMetaData().getDatabaseProductName();
                if (product == null || !product.toLowerCase().contains("postgresql")) {
                    return;
                }
                if (!tabelaExiste(conn, "empresas")) {
                    return;
                }
                log.info("Verificando massa de dados de teste (04_seed_empresa_teste.sql)...");
                try {
                    executarScript(conn, "db/04_seed_empresa_teste.sql");
                } catch (SQLException e) {
                    log.error("Falha ao aplicar massa de dados de teste (04_seed_empresa_teste.sql): {}", e.getMessage(), e);
                    try (Statement rb = conn.createStatement()) {
                        rb.execute("ROLLBACK");
                    } catch (SQLException ignored) {
                        // Conexão já fora de transação aberta
                    }
                }
            }
        };
    }

    private void garantirMigracoesAdicionais(Connection conn) throws SQLException {
        if (tabelaExiste(conn, "empresas")) {
            try (Statement st = conn.createStatement()) {
                st.execute("""
                        ALTER TABLE empresas ADD COLUMN IF NOT EXISTS tipo VARCHAR(15) NOT NULL DEFAULT 'SST';
                        ALTER TABLE empresas ADD COLUMN IF NOT EXISTS empresa_sst_id BIGINT;
                        ALTER TABLE empresas DROP CONSTRAINT IF EXISTS ck_empresas_tipo;
                        ALTER TABLE empresas ADD CONSTRAINT ck_empresas_tipo CHECK (tipo IN ('SST', 'CLIENTE'));
                        ALTER TABLE empresas DROP CONSTRAINT IF EXISTS ck_empresas_tipo_sst;
                        ALTER TABLE empresas ADD CONSTRAINT ck_empresas_tipo_sst CHECK (
                            (tipo = 'SST' AND empresa_sst_id IS NULL)
                            OR (tipo = 'CLIENTE' AND empresa_sst_id IS NOT NULL)
                        );
                        """);
            }
        }
        if (tabelaExiste(conn, "envios_email")) {
            try (Statement st = conn.createStatement()) {
                st.execute("ALTER TABLE envios_email ALTER COLUMN status TYPE VARCHAR(25);");
            }
        }
        if (tabelaExiste(conn, "tipos_exame")) {
            try (Statement st = conn.createStatement()) {
                st.execute("ALTER TABLE tipos_exame ADD COLUMN IF NOT EXISTS perfil_responsavel VARCHAR(30);");
            }
        }
        if (tabelaExiste(conn, "tipos_documento")) {
            try (Statement st = conn.createStatement()) {
                st.execute("""
                        ALTER TABLE tipos_documento ADD COLUMN IF NOT EXISTS perfil_responsavel VARCHAR(30);
                        ALTER TABLE tipos_documento ADD COLUMN IF NOT EXISTS sigilo_medico BOOLEAN NOT NULL DEFAULT FALSE;
                        """);
            }
        }
        if (tabelaExiste(conn, "tipos_laudo")) {
            try (Statement st = conn.createStatement()) {
                st.execute("""
                        ALTER TABLE tipos_laudo ADD COLUMN IF NOT EXISTS perfil_responsavel VARCHAR(30);
                        ALTER TABLE tipos_laudo ADD COLUMN IF NOT EXISTS sigilo_medico BOOLEAN NOT NULL DEFAULT FALSE;
                        """);
            }
        }
        if (tabelaExiste(conn, "matriz_exames")) {
            try (Statement st = conn.createStatement()) {
                st.execute("""
                        ALTER TABLE matriz_exames DROP CONSTRAINT IF EXISTS fk_matriz_configurado_por;
                        ALTER TABLE matriz_exames ADD CONSTRAINT fk_matriz_configurado_por
                            FOREIGN KEY (configurado_por) REFERENCES usuarios (id) ON DELETE RESTRICT;
                        """);
            }
        }
        if (tabelaExiste(conn, "exames")) {
            try (Statement st = conn.createStatement()) {
                st.execute("""
                        ALTER TABLE exames ADD COLUMN IF NOT EXISTS especialista_id BIGINT;
                        ALTER TABLE exames DROP CONSTRAINT IF EXISTS fk_exames_medico;
                        ALTER TABLE exames ADD CONSTRAINT fk_exames_medico
                            FOREIGN KEY (medico_id) REFERENCES usuarios (id) ON DELETE RESTRICT;
                        """);
            }
        }
        if (tabelaExiste(conn, "documentos")) {
            try (Statement st = conn.createStatement()) {
                st.execute("""
                        ALTER TABLE documentos ADD COLUMN IF NOT EXISTS colaborador_id BIGINT;
                        ALTER TABLE documentos ADD COLUMN IF NOT EXISTS medico_id BIGINT;
                        ALTER TABLE documentos ADD COLUMN IF NOT EXISTS especialista_id BIGINT;
                        ALTER TABLE documentos ADD COLUMN IF NOT EXISTS sigilo_medico BOOLEAN NOT NULL DEFAULT FALSE;
                        ALTER TABLE documentos ADD COLUMN IF NOT EXISTS validado_sst BOOLEAN NOT NULL DEFAULT TRUE;
                        ALTER TABLE documentos ADD COLUMN IF NOT EXISTS validado_por BIGINT;
                        ALTER TABLE documentos ADD COLUMN IF NOT EXISTS validado_em TIMESTAMPTZ;
                        ALTER TABLE documentos DROP CONSTRAINT IF EXISTS fk_documentos_medico;
                        ALTER TABLE documentos ADD CONSTRAINT fk_documentos_medico
                            FOREIGN KEY (medico_id) REFERENCES usuarios (id) ON DELETE RESTRICT;
                        ALTER TABLE documentos DROP CONSTRAINT IF EXISTS fk_documentos_validado_por;
                        ALTER TABLE documentos ADD CONSTRAINT fk_documentos_validado_por
                            FOREIGN KEY (validado_por) REFERENCES usuarios (id) ON DELETE RESTRICT;
                        ALTER TABLE documentos DROP CONSTRAINT IF EXISTS fk_documentos_enviado_por;
                        ALTER TABLE documentos ADD CONSTRAINT fk_documentos_enviado_por
                            FOREIGN KEY (enviado_por) REFERENCES usuarios (id) ON DELETE RESTRICT;
                        """);
            }
        }
        if (tabelaExiste(conn, "laudos")) {
            try (Statement st = conn.createStatement()) {
                st.execute("""
                        ALTER TABLE laudos ADD COLUMN IF NOT EXISTS sigilo_medico BOOLEAN NOT NULL DEFAULT FALSE;
                        ALTER TABLE laudos DROP CONSTRAINT IF EXISTS fk_laudos_criado_por;
                        ALTER TABLE laudos ADD CONSTRAINT fk_laudos_criado_por
                            FOREIGN KEY (criado_por) REFERENCES usuarios (id) ON DELETE RESTRICT;
                        ALTER TABLE laudos DROP CONSTRAINT IF EXISTS fk_laudos_medico;
                        ALTER TABLE laudos ADD CONSTRAINT fk_laudos_medico
                            FOREIGN KEY (medico_id) REFERENCES usuarios (id) ON DELETE RESTRICT;
                        """);
            }
        }
        if (tabelaExiste(conn, "notificacoes")) {
            try (Statement st = conn.createStatement()) {
                st.execute("""
                        ALTER TABLE notificacoes DROP CONSTRAINT IF EXISTS fk_notif_usuario;
                        ALTER TABLE notificacoes ADD CONSTRAINT fk_notif_usuario
                            FOREIGN KEY (usuario_id) REFERENCES usuarios (id) ON DELETE CASCADE;
                        ALTER TABLE notificacoes DROP CONSTRAINT IF EXISTS fk_notif_exame;
                        ALTER TABLE notificacoes ADD CONSTRAINT fk_notif_exame
                            FOREIGN KEY (exame_id) REFERENCES exames (id) ON DELETE CASCADE;
                        ALTER TABLE notificacoes DROP CONSTRAINT IF EXISTS fk_notif_documento;
                        ALTER TABLE notificacoes ADD CONSTRAINT fk_notif_documento
                            FOREIGN KEY (documento_id) REFERENCES documentos (id) ON DELETE CASCADE;
                        ALTER TABLE notificacoes DROP CONSTRAINT IF EXISTS fk_notif_laudo;
                        ALTER TABLE notificacoes ADD CONSTRAINT fk_notif_laudo
                            FOREIGN KEY (laudo_id) REFERENCES laudos (id) ON DELETE CASCADE;
                        ALTER TABLE notificacoes DROP CONSTRAINT IF EXISTS fk_notif_colaborador;
                        ALTER TABLE notificacoes ADD CONSTRAINT fk_notif_colaborador
                            FOREIGN KEY (colaborador_id) REFERENCES colaboradores (id) ON DELETE CASCADE;
                        """);
            }
        }
    }

    private void garantirConstraintPerfilUsuarios(Connection conn) throws SQLException {
        if (!tabelaExiste(conn, "usuarios")) {
            return;
        }
        try (Statement st = conn.createStatement()) {
            st.execute("""
                    ALTER TABLE usuarios DROP CONSTRAINT IF EXISTS ck_usuarios_perfil;
                    ALTER TABLE usuarios ADD CONSTRAINT ck_usuarios_perfil CHECK (
                        perfil IN ('ADMINISTRADOR', 'ADMIN_EMPRESA', 'ESPECIALISTA_SST', 'MEDICO_TRABALHO', 'RH_EMPRESA')
                    );
                    """);
        }
    }

    private void garantirConstraintMarcoNotificacoes(Connection conn) throws SQLException {
        if (!tabelaExiste(conn, "notificacoes")) {
            return;
        }
        try (Statement st = conn.createStatement()) {
            st.execute("""
                    ALTER TABLE notificacoes DROP CONSTRAINT IF EXISTS ck_notif_marco;
                    ALTER TABLE notificacoes ADD CONSTRAINT ck_notif_marco CHECK (
                        (tipo = 'PREVENTIVO' AND marco_dias IN (30, 15, 14, 7))
                        OR (tipo = 'URGENCIA' AND marco_dias = 0)
                        OR (tipo NOT IN ('PREVENTIVO', 'URGENCIA') AND marco_dias IS NULL)
                    );
                    """);
        }
    }

    private boolean tabelaExiste(Connection conn, String tabela) throws SQLException {
        try (ResultSet rs = conn.getMetaData().getTables(null, "public", tabela, new String[] { "TABLE" })) {
            return rs.next();
        }
    }

    private long contarRegistros(Connection conn, String tabela) throws SQLException {
        try (Statement st = conn.createStatement();
                ResultSet rs = st.executeQuery("SELECT COUNT(*) FROM " + tabela)) {
            return rs.next() ? rs.getLong(1) : 0L;
        }
    }

    private void executarScript(Connection conn, String classpathPath) throws IOException, SQLException {
        ClassPathResource res = new ClassPathResource(classpathPath);
        if (!res.exists()) {
            log.warn("Script {} não encontrado no classpath.", classpathPath);
            return;
        }
        String sql = new String(res.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
        try (Statement st = conn.createStatement()) {
            st.execute(sql);
            for (SQLWarning w = st.getWarnings(); w != null; w = w.getNextWarning()) {
                log.info("[{}] {}", classpathPath, w.getMessage());
            }
        }
    }
}
