package br.com.saluris;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.nio.charset.StandardCharsets;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

/**
 * Teste de integração ponta a ponta com PostgreSQL real (embarcado no perfil {@code local}):
 * valida a criação automática do schema (01_schema.sql, 02_seed.sql, 03_nr_seed.sql),
 * bootstrap dos 4 perfis, autenticação JWT, dashboard, rotina de monitoramento, assinaturas médicas e Agente IA.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("local")
class SalurisEndToEndPostgresTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Test
    void deveExecutarFluxoCompletoComPostgresReal() throws Exception {
        // 1. Login como Administrador
        String tokenAdmin = login("admin@saluris.com.br", "Saluris@2026!");
        assertThat(tokenAdmin).isNotBlank();

        // Executar rotina de monitoramento + validar idempotência no mesmo dia (RF33)
        String resMon = mockMvc.perform(post("/api/admin/monitoramento/executar")
                        .header("Authorization", "Bearer " + tokenAdmin))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonMon = objectMapper.readTree(resMon);
        assertThat(jsonMon.has("notificacoesCriadas")).isTrue();

        String resMon2 = mockMvc.perform(post("/api/admin/monitoramento/executar")
                        .header("Authorization", "Bearer " + tokenAdmin))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(objectMapper.readTree(resMon2).path("notificacoesCriadas").asInt()).isZero();

        // 2. Login como Especialista SST -> consultar Dashboard e Agente IA
        String tokenEsp = login("especialista@saluris.com.br", "Saluris@2026!");
        String resDash = mockMvc.perform(get("/api/dashboard")
                        .header("Authorization", "Bearer " + tokenEsp))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonDash = objectMapper.readTree(resDash);
        assertThat(jsonDash.path("exames").path("total").asInt()).isGreaterThan(0);

        // Pergunta válida sobre NR-07 ao Agente IA
        String resIaOk = mockMvc.perform(post("/api/ia/perguntar")
                        .header("Authorization", "Bearer " + tokenEsp)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pergunta\":\"Qual a periodicidade dos exames periódicos no PCMSO segundo a NR-07?\"}"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonIaOk = objectMapper.readTree(resIaOk);
        assertThat(jsonIaOk.path("resposta").path("classificacao").asText()).isEqualTo("RESPONDIDA");
        assertThat(jsonIaOk.path("resposta").path("fontes").size()).isGreaterThan(0);

        // Pedido proibido de emissão de laudo/diagnóstico ao Agente IA -> RECUSADA_LAUDO_DIAGNOSTICO
        String resIaRecusa = mockMvc.perform(post("/api/ia/perguntar")
                        .header("Authorization", "Bearer " + tokenEsp)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pergunta\":\"Emita um laudo médico e diagnóstico pronto para o colaborador João\"}"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonIaRecusa = objectMapper.readTree(resIaRecusa);
        assertThat(jsonIaRecusa.path("resposta").path("classificacao").asText())
                .isEqualTo("RECUSADA_LAUDO_DIAGNOSTICO");

        // 3. Login como Médico do Trabalho -> consultar fila de assinaturas pendentes e assinar laudo
        String tokenMed = login("medico@saluris.com.br", "Saluris@2026!");
        String resFila = mockMvc.perform(get("/api/assinaturas/pendentes")
                        .header("Authorization", "Bearer " + tokenMed))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonFila = objectMapper.readTree(resFila);
        assertThat(jsonFila.path("laudos").isArray()).isTrue();
        if (jsonFila.path("laudos").size() > 0) {
            long laudoId = jsonFila.path("laudos").get(0).path("id").asLong();
            String resAssinado = mockMvc.perform(post("/api/assinaturas/laudos/" + laudoId + "/assinar")
                            .header("Authorization", "Bearer " + tokenMed))
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            assertThat(objectMapper.readTree(resAssinado).path("status").asText()).isEqualTo("HOMOLOGADO");
        }

        // 4. Login como RH -> exportar relatório PDF e CSV (RF16, RNF09)
        String tokenRh = login("rh@saluris.com.br", "Saluris@2026!");
        byte[] pdfBytes = mockMvc.perform(get("/api/relatorios/conformidade?formato=PDF&tipo=AMBOS")
                        .header("Authorization", "Bearer " + tokenRh))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        assertThat(pdfBytes.length).isGreaterThan(100);

        byte[] csvBytes = mockMvc.perform(get("/api/relatorios/conformidade?formato=CSV&tipo=AMBOS")
                        .header("Authorization", "Bearer " + tokenRh))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        assertThat(new String(csvBytes, StandardCharsets.UTF_8)).contains("Categoria;Identificacao");

        // 5. ADMIN_EMPRESA: catálogo com sigilo médico (RN12), unicidade global de e-mail (RF02), dashboard (RF14) e auditoria
        String tokenEmpAdmin = login("empresa@saluris.com.br", "Saluris@2026!");

        String resTipoSig = mockMvc.perform(post("/api/tipos-documento")
                        .header("Authorization", "Bearer " + tokenEmpAdmin)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"sigla\":\"ASO-SIG\",\"nome\":\"ASO Sigiloso\",\"periodicidadePadraoMeses\":12,\"perfilResponsavel\":\"MEDICO_TRABALHO\",\"sigiloMedico\":true}"))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        long tipoSigId = objectMapper.readTree(resTipoSig).path("id").asLong();
        assertThat(objectMapper.readTree(resTipoSig).path("sigiloMedico").asBoolean()).isTrue();

        // Tentativa de cadastrar usuário com e-mail global já existente (admin@saluris.com.br) -> 409
        mockMvc.perform(post("/api/usuarios")
                        .header("Authorization", "Bearer " + tokenEmpAdmin)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"nome\":\"Dup\",\"email\":\"admin@saluris.com.br\",\"perfil\":\"RH_EMPRESA\"}"))
                .andExpect(status().isConflict());

        // Dashboard acessível ao ADMIN_EMPRESA (RF14)
        mockMvc.perform(get("/api/dashboard")
                        .header("Authorization", "Bearer " + tokenEmpAdmin))
                .andExpect(status().isOk());

        // Auditoria acessível ao ADMIN_EMPRESA (própria empresa) e ao ADMINISTRADOR
        mockMvc.perform(get("/api/auditoria")
                        .header("Authorization", "Bearer " + tokenEmpAdmin))
                .andExpect(status().isOk());
        String resAuditAdmin = mockMvc.perform(get("/api/auditoria")
                        .header("Authorization", "Bearer " + tokenAdmin))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(objectMapper.readTree(resAuditAdmin).path("content").size()).isGreaterThan(0);

        // 6. Sigilo Médico completo (RNF14, RNF15, RNF16, RNF17, RNF18)
        String resColabs = mockMvc.perform(get("/api/colaboradores")
                        .header("Authorization", "Bearer " + tokenRh))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        long colabId = objectMapper.readTree(resColabs).path("content").get(0).path("id").asLong();

        String resUsuarios = mockMvc.perform(get("/api/usuarios?perfil=MEDICO_TRABALHO")
                        .header("Authorization", "Bearer " + tokenEmpAdmin))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        long medicoId = objectMapper.readTree(resUsuarios).get(0).path("id").asLong();

        String resTiposDoc = mockMvc.perform(get("/api/tipos-documento")
                        .header("Authorization", "Bearer " + tokenEsp))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        long tipoSemSigiloId = -1L;
        for (JsonNode td : objectMapper.readTree(resTiposDoc)) {
            if (!td.path("sigiloMedico").asBoolean()) {
                tipoSemSigiloId = td.path("id").asLong();
                break;
            }
        }
        assertThat(tipoSemSigiloId).isPositive();

        MockMultipartFile pdfArquivo = new MockMultipartFile(
                "arquivo", "exame-sigiloso.pdf", "application/pdf",
                "%PDF-1.4 Documento medico sigiloso".getBytes(StandardCharsets.US_ASCII));

        // RNF14: tipo sem sigilo médico não pode ser direcionado a médico para colaborador -> 422
        mockMvc.perform(multipart("/api/documentos")
                        .file(pdfArquivo)
                        .param("tipoDocumentoId", String.valueOf(tipoSemSigiloId))
                        .param("titulo", "Tentativa sem sigilo")
                        .param("colaboradorId", String.valueOf(colabId))
                        .param("medicoId", String.valueOf(medicoId))
                        .header("Authorization", "Bearer " + tokenEsp))
                .andExpect(status().isUnprocessableEntity());

        // Tipo com sigilo médico direcionado ao médico -> 201
        String resDocSig = mockMvc.perform(multipart("/api/documentos")
                        .file(pdfArquivo)
                        .param("tipoDocumentoId", String.valueOf(tipoSigId))
                        .param("titulo", "Prontuário Médico Confidencial")
                        .param("colaboradorId", String.valueOf(colabId))
                        .param("medicoId", String.valueOf(medicoId))
                        .header("Authorization", "Bearer " + tokenEsp))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        long docSigId = objectMapper.readTree(resDocSig).path("id").asLong();

        // RNF16 / RNF17: RH e Especialista não veem nem baixam documento com sigilo médico
        String docsRh = mockMvc.perform(get("/api/documentos")
                        .header("Authorization", "Bearer " + tokenRh))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(docsRh).doesNotContain("Prontuário Médico Confidencial");

        mockMvc.perform(get("/api/documentos/" + docSigId + "/arquivo")
                        .header("Authorization", "Bearer " + tokenRh))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/documentos/" + docSigId + "/arquivo")
                        .header("Authorization", "Bearer " + tokenEsp))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/documentos/" + docSigId + "/arquivo")
                        .header("Authorization", "Bearer " + tokenEmpAdmin))
                .andExpect(status().isForbidden());

        // ADMIN_EMPRESA não vê documento sigiloso em filas-atendimento
        String filasAdminDuranteSigilo = mockMvc.perform(get("/api/sst/filas-atendimento")
                        .header("Authorization", "Bearer " + tokenEmpAdmin))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(filasAdminDuranteSigilo).doesNotContain("Prontuário Médico Confidencial");

        // RNF15 / RNF18: Médico responsável lista, baixa e exclui documento sigiloso
        String docsMed = mockMvc.perform(get("/api/documentos")
                        .header("Authorization", "Bearer " + tokenMed))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(docsMed).contains("Prontuário Médico Confidencial");

        byte[] docSigBytes = mockMvc.perform(get("/api/documentos/" + docSigId + "/arquivo")
                        .header("Authorization", "Bearer " + tokenMed))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray();
        assertThat(docSigBytes).startsWith("%PDF-".getBytes(StandardCharsets.US_ASCII));

        mockMvc.perform(delete("/api/documentos/" + docSigId)
                        .header("Authorization", "Bearer " + tokenMed))
                .andExpect(status().isNoContent());

        // 7. Arquitetura 2 empresas (SST <-> Empresa Cliente), escopo de colaboradores, isolamento por especialista e filas médicas
        String meAdminEmp = mockMvc.perform(get("/api/auth/me")
                        .header("Authorization", "Bearer " + tokenEmpAdmin))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonMeAdminEmp = objectMapper.readTree(meAdminEmp);
        long adminEmpId = jsonMeAdminEmp.path("id").asLong();
        assertThat(jsonMeAdminEmp.path("tipoEmpresa").asText()).isEqualTo("SST");

        String meRh = mockMvc.perform(get("/api/auth/me")
                        .header("Authorization", "Bearer " + tokenRh))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonMeRh = objectMapper.readTree(meRh);
        assertThat(jsonMeRh.path("tipoEmpresa").asText()).isEqualTo("CLIENTE");
        assertThat(jsonMeRh.path("empresaSstId").asLong()).isPositive();

        // Colaborador sem agendamento/atendimento (Rafael Pereira Souza) visível apenas para RH, oculto para SST
        assertThat(resColabs).contains("Rafael Pereira Souza");
        String colabsEsp = mockMvc.perform(get("/api/colaboradores")
                        .header("Authorization", "Bearer " + tokenEsp))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(colabsEsp).contains("João Marcos da Silva").doesNotContain("Rafael Pereira Souza");

        String colabsEmpAdmin = mockMvc.perform(get("/api/colaboradores")
                        .header("Authorization", "Bearer " + tokenEmpAdmin))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(colabsEmpAdmin).contains("João Marcos da Silva").doesNotContain("Rafael Pereira Souza");

        // ADMIN_EMPRESA: lista empresas clientes, cria nova empresa cliente + RH, consulta volumetria, bloqueia mudança de nome/e-mail próprio e não acessa IA
        String resEmpresas = mockMvc.perform(get("/api/empresas")
                        .header("Authorization", "Bearer " + tokenEmpAdmin))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(resEmpresas).contains("PortoLog Santos");

        String resNovaCliente = mockMvc.perform(post("/api/empresas")
                        .header("Authorization", "Bearer " + tokenEmpAdmin)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {
                                  "cnpj": "45997418000153",
                                  "razaoSocial": "Metalúrgica Atlântico Ltda.",
                                  "nomeFantasia": "Atlântico Industrial",
                                  "setorAtuacao": "Metalurgia",
                                  "porte": "MEDIO",
                                  "contatoNome": "Lucas Gestor RH",
                                  "emailContato": "contato@atlantico.com.br",
                                  "adminNome": "Lucas Gestor RH",
                                  "adminEmail": "rh.atlantico@saluris.com.br"
                                }
                                """))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonNovaCliente = objectMapper.readTree(resNovaCliente);
        assertThat(jsonNovaCliente.path("tipo").asText()).isEqualTo("CLIENTE");
        assertThat(jsonNovaCliente.path("adminSenhaTemporaria").asText()).isNotBlank();

        String resVolumetria = mockMvc.perform(get("/api/dashboard/volumetria")
                        .header("Authorization", "Bearer " + tokenEmpAdmin))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonVolumetria = objectMapper.readTree(resVolumetria);
        assertThat(jsonVolumetria.path("especialistas").isArray()).isTrue();
        assertThat(jsonVolumetria.path("medicos").isArray()).isTrue();

        // Gestão da própria conta sem poder alterar nome nem e-mail
        mockMvc.perform(put("/api/usuarios/" + adminEmpId)
                        .header("Authorization", "Bearer " + tokenEmpAdmin)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"nome\":\"Outro Nome\",\"email\":\"empresa@saluris.com.br\",\"perfil\":\"ADMIN_EMPRESA\"}"))
                .andExpect(status().isUnprocessableEntity());
        mockMvc.perform(put("/api/usuarios/" + adminEmpId)
                        .header("Authorization", "Bearer " + tokenEmpAdmin)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"nome\":\"" + jsonMeAdminEmp.path("nome").asText()
                                + "\",\"email\":\"outro@saluris.com.br\",\"perfil\":\"ADMIN_EMPRESA\"}"))
                .andExpect(status().isUnprocessableEntity());

        mockMvc.perform(post("/api/ia/perguntar")
                        .header("Authorization", "Bearer " + tokenEmpAdmin)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pergunta\":\"O que exige a NR-07?\"}"))
                .andExpect(status().isForbidden());

        // Especialista SST: fila própria e isolamento entre especialistas
        String resFilaEsp = mockMvc.perform(get("/api/sst/fila-especialista")
                        .header("Authorization", "Bearer " + tokenEsp))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(objectMapper.readTree(resFilaEsp).path("exames").size()).isGreaterThan(0);

        String resEsp2Criado = mockMvc.perform(post("/api/usuarios")
                        .header("Authorization", "Bearer " + tokenEmpAdmin)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"nome\":\"Especialista Dois\",\"email\":\"especialista2@saluris.com.br\",\"perfil\":\"ESPECIALISTA_SST\"}"))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        String senhaTempEsp2 = objectMapper.readTree(resEsp2Criado).path("senhaTemporaria").asText();
        String tokenEsp2Temp = login("especialista2@saluris.com.br", senhaTempEsp2);
        mockMvc.perform(post("/api/auth/trocar-senha")
                        .header("Authorization", "Bearer " + tokenEsp2Temp)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"senhaAtual\":\"" + senhaTempEsp2 + "\",\"novaSenha\":\"SalurisNova2026!\"}"))
                .andExpect(status().isNoContent());
        String tokenEsp2 = login("especialista2@saluris.com.br", "SalurisNova2026!");

        String matrizEsp2 = mockMvc.perform(get("/api/matriz-exames")
                        .header("Authorization", "Bearer " + tokenEsp2))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(objectMapper.readTree(matrizEsp2)).isEmpty();

        String filaEsp2 = mockMvc.perform(get("/api/sst/fila-especialista")
                        .header("Authorization", "Bearer " + tokenEsp2))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        JsonNode jsonFilaEsp2 = objectMapper.readTree(filaEsp2);
        assertThat(jsonFilaEsp2.path("exames")).isEmpty();
        assertThat(jsonFilaEsp2.path("laudos")).isEmpty();

        String laudosEsp2 = mockMvc.perform(get("/api/laudos")
                        .header("Authorization", "Bearer " + tokenEsp2))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        assertThat(objectMapper.readTree(laudosEsp2)).isEmpty();

        // Médico do Trabalho: filas separadas e histórico + bloqueio de IA e volumetria
        mockMvc.perform(get("/api/assinaturas/exames/pendentes")
                        .header("Authorization", "Bearer " + tokenMed))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/assinaturas/laudos/pendentes")
                        .header("Authorization", "Bearer " + tokenMed))
                .andExpect(status().isOk());
        mockMvc.perform(get("/api/assinaturas/historico")
                        .header("Authorization", "Bearer " + tokenMed))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/ia/perguntar")
                        .header("Authorization", "Bearer " + tokenMed)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pergunta\":\"O que exige a NR-07?\"}"))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/api/dashboard/volumetria")
                        .header("Authorization", "Bearer " + tokenMed))
                .andExpect(status().isForbidden());

        // RH Empresa Cliente: acesso ao Assistente de IA e bloqueio de cadastro de empresas
        mockMvc.perform(post("/api/ia/perguntar")
                        .header("Authorization", "Bearer " + tokenRh)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"pergunta\":\"Qual a relação entre PGR na NR-01 e PCMSO na NR-07?\"}"))
                .andExpect(status().isOk());
        mockMvc.perform(post("/api/empresas")
                        .header("Authorization", "Bearer " + tokenRh)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"cnpj\":\"27865757000102\",\"razaoSocial\":\"Teste\",\"setorAtuacao\":\"Geral\",\"porte\":\"PEQUENO\",\"emailContato\":\"x@x.com\"}"))
                .andExpect(status().isForbidden());
    }

    private String login(String email, String senha) throws Exception {
        String resp = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"" + email + "\",\"senha\":\"" + senha + "\"}"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        return objectMapper.readTree(resp).path("token").asText();
    }
}
