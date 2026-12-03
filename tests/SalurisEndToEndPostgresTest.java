package br.com.saluris;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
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
