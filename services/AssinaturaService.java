package br.com.saluris.service;

import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Set;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import br.com.saluris.domain.entity.Documento;
import br.com.saluris.domain.entity.Exame;
import br.com.saluris.domain.entity.Laudo;
import br.com.saluris.domain.entity.MatrizExame;
import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.domain.enums.StatusFluxoExame;
import br.com.saluris.domain.enums.StatusLaudo;
import br.com.saluris.domain.enums.TipoNotificacao;
import br.com.saluris.exception.RecursoNaoEncontradoException;
import br.com.saluris.exception.RegraNegocioException;
import br.com.saluris.repository.DocumentoRepository;
import br.com.saluris.repository.EmpresaRepository;
import br.com.saluris.repository.ExameRepository;
import br.com.saluris.repository.LaudoRepository;
import br.com.saluris.repository.MatrizExameRepository;
import br.com.saluris.repository.UsuarioRepository;
import br.com.saluris.shared.util.ValidadeCalculator;
import br.com.saluris.tenant.TenantContext;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * Fila de assinaturas médicas de laudos e exames (Quadro 11 / RN05 / RF18-RF19).
 * <p>Ao homologar um exame, gera automaticamente o registro PENDENTE do próximo ciclo periódico.
 */
@Service
public class AssinaturaService {

    public record RecusaRequest(
            @NotBlank(message = "Informe a justificativa da recusa")
            @Size(max = 1000)
            String justificativa) {
    }

    public record FilaAssinaturasResponse(
            List<LaudoService.LaudoResponse> laudos,
            List<ExameService.ExameResponse> exames) {
    }

    public record FilaLaudosEDocumentosResponse(
            List<LaudoService.LaudoResponse> laudos,
            List<DocumentoService.DocumentoResponse> documentos) {
    }

    public record HistoricoMedicoResponse(
            List<LaudoService.LaudoResponse> laudos,
            List<ExameService.ExameResponse> exames,
            List<DocumentoService.DocumentoResponse> documentos) {
    }

    private final LaudoRepository laudoRepository;
    private final ExameRepository exameRepository;
    private final DocumentoRepository documentoRepository;
    private final EmpresaRepository empresaRepository;
    private final UsuarioRepository usuarioRepository;
    private final MatrizExameRepository matrizRepository;
    private final NotificacaoService notificacaoService;
    private final AuditoriaService auditoriaService;

    public AssinaturaService(LaudoRepository laudoRepository,
            ExameRepository exameRepository,
            DocumentoRepository documentoRepository,
            EmpresaRepository empresaRepository,
            UsuarioRepository usuarioRepository,
            MatrizExameRepository matrizRepository,
            NotificacaoService notificacaoService,
            AuditoriaService auditoriaService) {
        this.laudoRepository = laudoRepository;
        this.exameRepository = exameRepository;
        this.documentoRepository = documentoRepository;
        this.empresaRepository = empresaRepository;
        this.usuarioRepository = usuarioRepository;
        this.matrizRepository = matrizRepository;
        this.notificacaoService = notificacaoService;
        this.auditoriaService = auditoriaService;
    }

    @Transactional(readOnly = true)
    public FilaAssinaturasResponse listarPendentes() {
        return listarPendentes(null);
    }

    @Transactional(readOnly = true)
    public FilaAssinaturasResponse listarPendentes(Long empresaIdParam) {
        Long empresaId = TenantContext.resolverEmpresaIdOpcional(empresaIdParam);
        Long medicoId = TenantContext.exigirUsuario().getId();
        LocalDate hoje = LocalDate.now();
        List<LaudoService.LaudoResponse> laudos = laudosPendentes(empresaId, medicoId);
        List<ExameService.ExameResponse> exames = examesPendentes(empresaId, medicoId, hoje);
        return new FilaAssinaturasResponse(laudos, exames);
    }

    @Transactional(readOnly = true)
    public List<ExameService.ExameResponse> listarExamesPendentes(Long empresaIdParam) {
        Long empresaId = TenantContext.resolverEmpresaIdOpcional(empresaIdParam);
        Long medicoId = TenantContext.exigirUsuario().getId();
        return examesPendentes(empresaId, medicoId, LocalDate.now());
    }

    @Transactional(readOnly = true)
    public FilaLaudosEDocumentosResponse listarLaudosEDocumentosPendentes(Long empresaIdParam) {
        Long empresaId = TenantContext.resolverEmpresaIdOpcional(empresaIdParam);
        Long medicoId = TenantContext.exigirUsuario().getId();
        LocalDate hoje = LocalDate.now();
        List<LaudoService.LaudoResponse> laudos = laudosPendentes(empresaId, medicoId);
        List<Documento> todosDocs = documentoRepository.findAll();
        Map<String, Integer> maiorVersao = DocumentoService.calcularMaiorVersaoPorEmpresaETipo(todosDocs);
        List<DocumentoService.DocumentoResponse> documentos = todosDocs.stream()
                .filter(d -> empresaId == null || d.getEmpresaId().equals(empresaId))
                .filter(d -> d.getMedicoResponsavel() != null && medicoId.equals(d.getMedicoResponsavel().getId()))
                .sorted(Comparator.comparing(Documento::getCriadoEm, Comparator.nullsLast(Comparator.reverseOrder())))
                .map(d -> DocumentoService.paraResposta(d, hoje,
                        d.getVersao().equals(maiorVersao.get(DocumentoService.chaveEmpresaTipo(d)))))
                .toList();
        return new FilaLaudosEDocumentosResponse(laudos, documentos);
    }

    @Transactional(readOnly = true)
    public HistoricoMedicoResponse listarHistorico(Long empresaIdParam) {
        Long empresaId = TenantContext.resolverEmpresaIdOpcional(empresaIdParam);
        Long medicoId = TenantContext.exigirUsuario().getId();
        LocalDate hoje = LocalDate.now();

        List<LaudoService.LaudoResponse> laudos = laudoRepository.findAll().stream()
                .filter(l -> empresaId == null || l.getEmpresaId().equals(empresaId))
                .filter(l -> !l.isSigiloMedico()
                        || (l.getAssinatura() != null && l.getAssinatura().getMedico() != null
                                && medicoId.equals(l.getAssinatura().getMedico().getId())))
                .filter(l -> l.getStatus() == StatusLaudo.HOMOLOGADO || l.getStatus() == StatusLaudo.REVISADO_PENDENTE)
                .sorted(Comparator.comparing(Laudo::getCriadoEm, Comparator.nullsLast(Comparator.reverseOrder())))
                .map(LaudoService::paraResposta)
                .toList();

        List<ExameService.ExameResponse> exames = exameRepository.findAll().stream()
                .filter(e -> empresaId == null || e.getEmpresaId().equals(empresaId))
                .filter(e -> e.getStatusFluxo() == StatusFluxoExame.HOMOLOGADO
                        || e.getStatusFluxo() == StatusFluxoExame.REVISADO_PENDENTE)
                .filter(e -> e.getAssinatura() == null
                        || e.getAssinatura().getMedico() == null
                        || medicoId.equals(e.getAssinatura().getMedico().getId()))
                .sorted(Comparator.comparing(Exame::getCriadoEm, Comparator.nullsLast(Comparator.reverseOrder())))
                .map(e -> ExameService.paraResposta(e, hoje))
                .toList();

        List<Documento> todosDocs = documentoRepository.findAll();
        Map<String, Integer> maiorVersao = DocumentoService.calcularMaiorVersaoPorEmpresaETipo(todosDocs);
        List<DocumentoService.DocumentoResponse> documentos = todosDocs.stream()
                .filter(d -> empresaId == null || d.getEmpresaId().equals(empresaId))
                .filter(d -> !d.isSigiloMedico()
                        || (d.getMedicoResponsavel() != null && medicoId.equals(d.getMedicoResponsavel().getId())))
                .sorted(Comparator.comparing(Documento::getCriadoEm, Comparator.nullsLast(Comparator.reverseOrder())))
                .map(d -> DocumentoService.paraResposta(d, hoje,
                        d.getVersao().equals(maiorVersao.get(DocumentoService.chaveEmpresaTipo(d)))))
                .toList();

        return new HistoricoMedicoResponse(laudos, exames, documentos);
    }

    private List<LaudoService.LaudoResponse> laudosPendentes(Long empresaId, Long medicoId) {
        return laudoRepository.findAll().stream()
                .filter(l -> empresaId == null || l.getEmpresaId().equals(empresaId))
                .filter(l -> l.getStatus() == StatusLaudo.AGUARDANDO_ASSINATURA)
                .filter(l -> l.getAssinatura() == null
                        || l.getAssinatura().getMedico() == null
                        || medicoId.equals(l.getAssinatura().getMedico().getId()))
                .sorted(Comparator.comparing(Laudo::getCriadoEm, Comparator.nullsLast(Comparator.reverseOrder())))
                .map(LaudoService::paraResposta)
                .toList();
    }

    private List<ExameService.ExameResponse> examesPendentes(Long empresaId, Long medicoId, LocalDate hoje) {
        return exameRepository.findByStatusFluxoNot(StatusFluxoExame.HOMOLOGADO).stream()
                .filter(e -> empresaId == null || e.getEmpresaId().equals(empresaId))
                .filter(e -> e.getStatusFluxo() == StatusFluxoExame.AGUARDANDO_ASSINATURA)
                .filter(e -> e.getAssinatura() == null
                        || e.getAssinatura().getMedico() == null
                        || medicoId.equals(e.getAssinatura().getMedico().getId()))
                .sorted(Comparator.comparing(Exame::getCriadoEm, Comparator.nullsLast(Comparator.naturalOrder())))
                .map(e -> ExameService.paraResposta(e, hoje))
                .toList();
    }

    @Transactional
    public LaudoService.LaudoResponse assinarLaudo(Long id) {
        Usuario medico = medicoLogado();
        Laudo laudo = laudoRepository.findById(id)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Laudo não encontrado."));
        TenantContext.exigirMesmaEmpresa(laudo.getEmpresaId());
        exigirMedicoResponsavelSeAtribuido(laudo, medico);
        laudo.homologar(medico, medico.getEmpresaId());

        auditoriaService.registrar("ASSINAR_LAUDO", "laudos", laudo.getId(), laudo.getEmpresaId(),
                Map.of("crm", medico.getCrm() + "/" + medico.getCrmUf(), "titulo", laudo.getTitulo()));

        String titulo = "Laudo homologado: " + laudo.getTitulo();
        String msg = "O laudo '" + laudo.getTitulo() + "' foi assinado e homologado pelo Dr(a). "
                + medico.getNome() + " (CRM " + medico.getCrm() + "/" + medico.getCrmUf() + ").";
        notificacaoService.notificarUsuario(laudo.getCriadoPor(),
                TipoNotificacao.LAUDO_HOMOLOGADO, titulo, msg, null, null, laudo, null);

        return LaudoService.paraResposta(laudo);
    }

    @Transactional
    public LaudoService.LaudoResponse recusarLaudo(Long id, RecusaRequest req) {
        Usuario medico = medicoLogado();
        Laudo laudo = laudoRepository.findById(id)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Laudo não encontrado."));
        TenantContext.exigirMesmaEmpresa(laudo.getEmpresaId());
        exigirMedicoResponsavelSeAtribuido(laudo, medico);
        laudo.recusar(medico, medico.getEmpresaId(), req.justificativa());

        auditoriaService.registrar("RECUSAR_LAUDO", "laudos", laudo.getId(), laudo.getEmpresaId(),
                Map.of("justificativa", req.justificativa().trim(), "titulo", laudo.getTitulo()));

        String titulo = "Laudo em revisão pendente: " + laudo.getTitulo();
        String msg = "O laudo '" + laudo.getTitulo() + "' foi devolvido para revisão pelo Dr(a). "
                + medico.getNome() + ". Justificativa: " + req.justificativa().trim();
        notificacaoService.notificarUsuario(laudo.getCriadoPor(),
                TipoNotificacao.LAUDO_REVISADO_PENDENTE, titulo, msg, null, null, laudo, null);

        return LaudoService.paraResposta(laudo);
    }

    @Transactional
    public ExameService.ExameResponse assinarExame(Long id) {
        Usuario medico = medicoLogado();
        Exame exame = exameRepository.findById(id)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Exame não encontrado."));
        TenantContext.exigirMesmaEmpresa(exame.getEmpresaId());
        exame.homologar(medico, medico.getEmpresaId());

        auditoriaService.registrar("ASSINAR_EXAME", "exames", exame.getId(), exame.getEmpresaId(),
                Map.of("crm", medico.getCrm() + "/" + medico.getCrmUf(),
                        "colaborador", exame.getColaborador().getNome(),
                        "tipoExame", exame.getTipoExame().getNome()));

        LocalDate hoje = LocalDate.now();
        gerarProximoCicloSeNecessario(exame, hoje);

        String titulo = "Exame homologado: " + exame.getTipoExame().getNome() + " - " + exame.getColaborador().getNome();
        String msg = "O exame " + exame.getTipoExame().getNome() + " do colaborador "
                + exame.getColaborador().getNome() + " foi homologado pelo Dr(a). " + medico.getNome()
                + " (CRM " + medico.getCrm() + "/" + medico.getCrmUf() + ").";
        notificarRhEEspecialista(exame, TipoNotificacao.EXAME_HOMOLOGADO, titulo, msg);

        return ExameService.paraResposta(exame, hoje);
    }

    @Transactional
    public ExameService.ExameResponse recusarExame(Long id, RecusaRequest req) {
        Usuario medico = medicoLogado();
        Exame exame = exameRepository.findById(id)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Exame não encontrado."));
        TenantContext.exigirMesmaEmpresa(exame.getEmpresaId());
        exame.recusar(medico, medico.getEmpresaId(), req.justificativa());

        auditoriaService.registrar("RECUSAR_EXAME", "exames", exame.getId(), exame.getEmpresaId(),
                Map.of("justificativa", req.justificativa().trim(),
                        "colaborador", exame.getColaborador().getNome()));

        String titulo = "Exame devolvido para revisão: " + exame.getTipoExame().getNome();
        String msg = "O exame " + exame.getTipoExame().getNome() + " do colaborador "
                + exame.getColaborador().getNome() + " foi recusado pelo Dr(a). " + medico.getNome()
                + ". Justificativa: " + req.justificativa().trim();
        notificarRhEEspecialista(exame, TipoNotificacao.EXAME_REVISADO_PENDENTE, titulo, msg);

        return ExameService.paraResposta(exame, LocalDate.now());
    }

    private void notificarRhEEspecialista(Exame exame, TipoNotificacao tipo, String titulo, String msg) {
        notificacaoService.notificarPerfisDaEmpresa(exame.getEmpresaId(),
                Set.of(Perfil.RH_EMPRESA),
                tipo, titulo, msg, exame, null, null, null);
        if (exame.getEspecialistaResponsavel() != null && exame.getEspecialistaResponsavel().isAtivo()) {
            notificacaoService.notificarUsuario(exame.getEspecialistaResponsavel(),
                    tipo, titulo, msg, exame, null, null, null);
        } else {
            Long sstId = empresaRepository.findEmpresaSstIdById(exame.getEmpresaId());
            Long empresaSstId = sstId != null ? sstId : exame.getEmpresaId();
            notificacaoService.notificarPerfisDaEmpresa(empresaSstId,
                    Set.of(Perfil.ESPECIALISTA_SST),
                    tipo, titulo, msg, exame, null, null, null);
        }
    }

    private void gerarProximoCicloSeNecessario(Exame homologado, LocalDate hoje) {
        var colab = homologado.getColaborador();
        if (!colab.isAtivo()) {
            return;
        }
        boolean jaExisteAberto = exameRepository.existsByColaboradorIdAndTipoExameIdAndStatusFluxoIn(
                colab.getId(), homologado.getTipoExame().getId(), ExameService.STATUS_EM_ABERTO);
        if (jaExisteAberto) {
            return;
        }
        MatrizExame regraAtual = matrizRepository
                .findByFuncaoIdAndSetorIdAndTipoExameId(
                        colab.getFuncao().getId(), colab.getSetor().getId(), homologado.getTipoExame().getId())
                .orElse(homologado.getMatrizExame());
        if (regraAtual != null && !regraAtual.isObrigatorio()) {
            return;
        }
        int periodicidade = regraAtual != null ? regraAtual.getPeriodicidadeMeses() : homologado.getPeriodicidadeMeses();
        LocalDate base = homologado.getDataRealizacao() != null ? homologado.getDataRealizacao() : hoje;
        LocalDate proximoVencimento = base.plusMonths(periodicidade);

        Exame proximo = new Exame();
        proximo.setEmpresaId(homologado.getEmpresaId());
        proximo.setColaborador(colab);
        proximo.setTipoExame(homologado.getTipoExame());
        proximo.setMatrizExame(regraAtual);
        Usuario resp = homologado.getEspecialistaResponsavel();
        if (resp == null && regraAtual != null) {
            resp = regraAtual.getConfiguradoPor();
        }
        proximo.setEspecialistaResponsavel(resp);
        proximo.setPeriodicidadeMeses(periodicidade);
        proximo.setDataVencimento(proximoVencimento);
        proximo.setStatusValidade(ValidadeCalculator.classificar(proximoVencimento, hoje));
        proximo.setStatusFluxo(StatusFluxoExame.PENDENTE);
        exameRepository.save(proximo);
    }

    private static void exigirMedicoResponsavelSeAtribuido(Laudo laudo, Usuario medicoLogado) {
        if (laudo.getAssinatura() != null && laudo.getAssinatura().getMedico() != null
                && !laudo.getAssinatura().getMedico().getId().equals(medicoLogado.getId())) {
            throw new RegraNegocioException(
                    "Este laudo está direcionado exclusivamente ao Médico do Trabalho responsável indicado no cadastro.");
        }
    }

    private Usuario medicoLogado() {
        Long id = TenantContext.exigirUsuario().getId();
        return usuarioRepository.findById(id)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Médico não encontrado."));
    }
}
