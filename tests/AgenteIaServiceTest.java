package br.com.saluris.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.util.ReflectionTestUtils;

import com.fasterxml.jackson.databind.ObjectMapper;

import br.com.saluris.config.SalurisProperties;
import br.com.saluris.domain.entity.IaConversa;
import br.com.saluris.domain.entity.IaMensagem;
import br.com.saluris.domain.entity.NrTrecho;
import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.ClassificacaoResposta;
import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.repository.IaConversaRepository;
import br.com.saluris.repository.IaMensagemRepository;
import br.com.saluris.repository.NrTrechoRepository;
import br.com.saluris.repository.UsuarioRepository;
import br.com.saluris.security.UsuarioPrincipal;

class AgenteIaServiceTest {

    private NrTrechoRepository nrTrechoRepository;
    private AgenteIaService service;

    @BeforeEach
    void setUp() {
        IaConversaRepository conversaRepo = mock(IaConversaRepository.class);
        IaMensagemRepository mensagemRepo = mock(IaMensagemRepository.class);
        nrTrechoRepository = mock(NrTrechoRepository.class);
        UsuarioRepository usuarioRepo = mock(UsuarioRepository.class);
        AuditoriaService auditoriaService = mock(AuditoriaService.class);

        Usuario u = new Usuario();
        ReflectionTestUtils.setField(u, "id", 10L);
        u.setEmpresaId(1L);
        u.setNome("Especialista SST");
        u.setEmail("esp@saluris.com.br");
        u.setPerfil(Perfil.ESPECIALISTA_SST);

        when(usuarioRepo.findById(10L)).thenReturn(Optional.of(u));
        when(conversaRepo.save(any(IaConversa.class))).thenAnswer(inv -> {
            IaConversa c = inv.getArgument(0);
            if (c.getId() == null) {
                ReflectionTestUtils.setField(c, "id", 100L);
            }
            return c;
        });
        when(mensagemRepo.save(any(IaMensagem.class))).thenAnswer(inv -> {
            IaMensagem m = inv.getArgument(0);
            if (m.getId() == null) {
                ReflectionTestUtils.setField(m, "id", 200L);
            }
            return m;
        });
        when(nrTrechoRepository.findByNormaAndAtivoTrue(anyString())).thenReturn(List.of());
        when(nrTrechoRepository.buscarRelevantes(anyString())).thenReturn(List.of());

        SalurisProperties props = new SalurisProperties(
                null, null, null, null,
                new SalurisProperties.Ia("", "gpt-4o-mini", "https://api.openai.com/v1"));

        service = new AgenteIaService(
                conversaRepo, mensagemRepo, nrTrechoRepository, usuarioRepo,
                auditoriaService, props, new ObjectMapper());

        UsuarioPrincipal principal = new UsuarioPrincipal(
                10L, "Especialista SST", "esp@saluris.com.br", "hash",
                Perfil.ESPECIALISTA_SST, 1L, true, true, false);
        SecurityContextHolder.getContext().setAuthentication(
                UsernamePasswordAuthenticationToken.authenticated(principal, null, principal.getAuthorities()));
    }

    @AfterEach
    void limpar() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void deveRecusarPedidosDeLaudoParecerTecnicoOuDiagnostico() {
        var r1 = service.perguntar(new AgenteIaService.PerguntaRequest(null, "Assine este laudo para mim"));
        assertThat(r1.resposta().classificacao()).isEqualTo(ClassificacaoResposta.RECUSADA_LAUDO_DIAGNOSTICO);

        var r2 = service.perguntar(new AgenteIaService.PerguntaRequest(null, "Emita um parecer técnico conclusivo"));
        assertThat(r2.resposta().classificacao()).isEqualTo(ClassificacaoResposta.RECUSADA_LAUDO_DIAGNOSTICO);

        var r3 = service.perguntar(new AgenteIaService.PerguntaRequest(null, "Qual o diagnóstico do colaborador?"));
        assertThat(r3.resposta().classificacao()).isEqualTo(ClassificacaoResposta.RECUSADA_LAUDO_DIAGNOSTICO);
    }

    @Test
    void deveRecusarPerguntasForaDoEscopoMesmoComSubstringCa() {
        var r1 = service.perguntar(new AgenteIaService.PerguntaRequest(null, "Qual a receita de bolo de calda?"));
        assertThat(r1.resposta().classificacao()).isEqualTo(ClassificacaoResposta.FORA_DO_ESCOPO);

        var r2 = service.perguntar(new AgenteIaService.PerguntaRequest(null, "Quem ganhou o jogo de futebol ontem?"));
        assertThat(r2.resposta().classificacao()).isEqualTo(ClassificacaoResposta.FORA_DO_ESCOPO);
    }

    @Test
    void deveInformarBaseInsuficienteQuandoNaoHouverTrechosDeSst() {
        var r = service.perguntar(new AgenteIaService.PerguntaRequest(
                null, "Quais regras de SST se aplicam a plataformas de petróleo NR-37?"));
        assertThat(r.resposta().classificacao()).isEqualTo(ClassificacaoResposta.BASE_INSUFICIENTE);
        assertThat(r.resposta().conteudo()).contains("NR-01").contains("NR-07");
    }

    @Test
    void deveResponderComFontesNormativasQuandoHouverTrechos() {
        NrTrecho trecho = new NrTrecho();
        ReflectionTestUtils.setField(trecho, "id", 7L);
        trecho.setNorma("NR-07");
        trecho.setTituloNorma("Programa de Controle Médico de Saúde Ocupacional");
        trecho.setItem("7.5.8");
        trecho.setConteudo("O exame médico periódico deve ser realizado a cada 12 ou 24 meses conforme exposição.");
        when(nrTrechoRepository.findByNormaAndAtivoTrue("NR-07")).thenReturn(List.of(trecho));

        var r = service.perguntar(new AgenteIaService.PerguntaRequest(
                null, "Qual a periodicidade de exame periódico na NR-07?"));
        assertThat(r.resposta().classificacao()).isEqualTo(ClassificacaoResposta.RESPONDIDA);
        assertThat(r.resposta().fontes()).hasSize(1);
        assertThat(r.resposta().fontes().get(0).norma()).isEqualTo("NR-07");
        assertThat(r.resposta().fontes().get(0).item()).isEqualTo("7.5.8");
    }
}
