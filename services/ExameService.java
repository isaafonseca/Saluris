package br.com.saluris.service;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Set;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import br.com.saluris.domain.entity.ArquivoPdf;
import br.com.saluris.domain.entity.AssinaturaMedica;
import br.com.saluris.domain.entity.Colaborador;
import br.com.saluris.domain.entity.Documento;
import br.com.saluris.domain.entity.Exame;
import br.com.saluris.domain.entity.MatrizExame;
import br.com.saluris.domain.entity.TipoExame;
import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.domain.enums.StatusFluxoExame;
import br.com.saluris.domain.enums.StatusValidade;
import br.com.saluris.domain.enums.TipoNotificacao;
import br.com.saluris.exception.RecursoNaoEncontradoException;
import br.com.saluris.exception.RegraNegocioException;
import br.com.saluris.repository.DocumentoRepository;
import br.com.saluris.repository.EmpresaRepository;
import br.com.saluris.repository.ExameRepository;
import br.com.saluris.repository.MatrizExameRepository;
import br.com.saluris.repository.UsuarioRepository;
import br.com.saluris.security.UsuarioPrincipal;
import br.com.saluris.shared.dto.PageResponse;
import br.com.saluris.shared.util.ValidadeCalculator;
import br.com.saluris.tenant.TenantContext;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

/**
 * Gestão de exames ocupacionais: listagem, agendamento (Quadro 14 / RF25), envio de resultado em PDF
 * e criação de ciclos de exames.
 */
@Service
public class ExameService {

    public static final Set<StatusFluxoExame> STATUS_EM_ABERTO = Set.of(
            StatusFluxoExame.PENDENTE,
            StatusFluxoExame.AGENDADO,
            StatusFluxoExame.REALIZADO,
            StatusFluxoExame.AGUARDANDO_ASSINATURA,
            StatusFluxoExame.REVISADO_PENDENTE);

    public record AgendarExameRequest(
            @NotNull(message = "Informe a data agendada") LocalDate dataAgendada,
            @NotBlank(message = "Informe o local ou clínica") @Size(max = 200) String localClinica,
            @Size(max = 1000) String observacoes) {
    }

    public record ExameResponse(
            Long id,
            Long colaboradorId,
            String colaboradorNome,
            Long tipoExameId,
            String tipoExameNome,
            Integer periodicidadeMeses,
            LocalDate dataAgendada,
            String localClinica,
            String observacoes,
            LocalDate dataRealizacao,
            LocalDate dataVencimento,
            long diasParaVencer,
            StatusValidade statusValidade,
            StatusFluxoExame statusFluxo,
            boolean possuiArquivo,
            String medicoNome,
            String crmAssinatura,
            String crmUfAssinatura,
            OffsetDateTime assinadoEm,
            String justificativaRecusa,
            boolean podeAgendar,
            LocalDate dataLiberacaoAgendamento) {

        public ExameResponse(Long id, Long colaboradorId, String colaboradorNome, Long tipoExameId,
                String tipoExameNome, Integer periodicidadeMeses, LocalDate dataAgendada, String localClinica,
                String observacoes, LocalDate dataRealizacao, LocalDate dataVencimento, long diasParaVencer,
                StatusValidade statusValidade, StatusFluxoExame statusFluxo, boolean possuiArquivo,
                String medicoNome, String crmAssinatura, String crmUfAssinatura, OffsetDateTime assinadoEm,
                String justificativaRecusa) {
            this(id, colaboradorId, colaboradorNome, tipoExameId, tipoExameNome, periodicidadeMeses, dataAgendada,
                    localClinica, observacoes, dataRealizacao, dataVencimento, diasParaVencer, statusValidade,
                    statusFluxo, possuiArquivo, medicoNome, crmAssinatura, crmUfAssinatura, assinadoEm,
                    justificativaRecusa, false, ValidadeCalculator.inicioJanelaUmMes(dataVencimento));
        }
    }

    private final ExameRepository exameRepository;
    private final EmpresaRepository empresaRepository;
    private final UsuarioRepository usuarioRepository;
    private final DocumentoRepository documentoRepository;
    private final MatrizExameRepository matrizExameRepository;
    private final ArquivoStorageService arquivoStorageService;
    private final NotificacaoService notificacaoService;
    private final EmailService emailService;
    private final AuditoriaService auditoriaService;

    public ExameService(ExameRepository exameRepository,
            EmpresaRepository empresaRepository,
            UsuarioRepository usuarioRepository,
            DocumentoRepository documentoRepository,
            MatrizExameRepository matrizExameRepository,
            ArquivoStorageService arquivoStorageService,
            NotificacaoService notificacaoService,
            EmailService emailService,
            AuditoriaService auditoriaService) {
        this.exameRepository = exameRepository;
        this.empresaRepository = empresaRepository;
        this.usuarioRepository = usuarioRepository;
        this.documentoRepository = documentoRepository;
        this.matrizExameRepository = matrizExameRepository;
        this.arquivoStorageService = arquivoStorageService;
        this.notificacaoService = notificacaoService;
        this.emailService = emailService;
        this.auditoriaService = auditoriaService;
    }

    @Transactional(readOnly = true)
    public PageResponse<ExameResponse> listar(Long empresaIdParam, Long colaboradorId, Long tipoExameId,
            StatusValidade statusValidade, StatusFluxoExame statusFluxo, boolean incluirHistorico, Pageable pageable) {
        Long empresaId = TenantContext.resolverEmpresaIdOpcional(empresaIdParam);
        Long especialistaId = TenantContext.isEspecialista() ? TenantContext.exigirUsuario().getId() : null;
        LocalDate hoje = LocalDate.now();
        Page<Exame> page = exameRepository.filtrar(empresaId, colaboradorId, tipoExameId, statusValidade, statusFluxo,
                incluirHistorico, especialistaId, pageable);
        return PageResponse.de(page, e -> paraResposta(e, hoje));
    }

    @Transactional
    public ExameResponse agendar(Long id, AgendarExameRequest req) {
        Exame exame = buscarDoTenant(id);
        Colaborador colab = exame.getColaborador();
        if (!colab.isAtivo()) {
            throw new RegraNegocioException("Não é possível agendar exame para um colaborador desativado.");
        }

        LocalDate hoje = LocalDate.now();
        if (!ValidadeCalculator.dentroDeUmMes(exame.getDataVencimento(), hoje)) {
            LocalDate liberacao = ValidadeCalculator.inicioJanelaUmMes(exame.getDataVencimento());
            throw new RegraNegocioException(
                    "O agendamento só é permitido quando faltar 1 mês ou menos para o vencimento do exame (liberado a partir de "
                            + liberacao + ").");
        }
        // RF22: PGR e PCMSO vigentes são obrigatórios antes de qualquer agendamento ocupacional
        validarDocumentosBaseVigentes(exame.getEmpresaId(), hoje);

        // RF25: Bloqueia agendamento caso não haja periodicidade configurada para função + setor
        MatrizExame regra = matrizExameRepository.findByFuncaoIdAndSetorIdAndTipoExameId(
                        colab.getFuncao().getId(), colab.getSetor().getId(), exame.getTipoExame().getId())
                .orElseThrow(() -> new RegraNegocioException(
                        "Agendamento bloqueado: não há periodicidade configurada na matriz de exames para a combinação Função '"
                                + colab.getFuncao().getNome() + "' + Setor '" + colab.getSetor().getNome()
                                + "'. Aguarde a configuração pelo Especialista em SST."));
        if (exame.getMatrizExame() == null) {
            exame.setMatrizExame(regra);
        }
        if (exame.getEspecialistaResponsavel() == null && regra.getConfiguradoPor() != null) {
            exame.setEspecialistaResponsavel(regra.getConfiguradoPor());
        }

        Usuario agendador = usuarioRepository.findById(TenantContext.exigirUsuario().getId())
                .orElseThrow(() -> new RecursoNaoEncontradoException("Usuário não encontrado."));
        exame.agendar(req.dataAgendada(), req.localClinica().trim(),
                req.observacoes() != null && !req.observacoes().isBlank() ? req.observacoes().trim() : null,
                agendador);

        auditoriaService.registrar("AGENDAR_EXAME", "exames", exame.getId(), exame.getEmpresaId(),
                Map.of("colaborador", colab.getNome(),
                        "tipoExame", exame.getTipoExame().getNome(),
                        "dataAgendada", req.dataAgendada().toString(),
                        "localClinica", exame.getLocalClinica()));

        String titulo = "Exame agendado: " + exame.getTipoExame().getNome() + " - " + colab.getNome();
        String msg = "O exame " + exame.getTipoExame().getNome() + " do colaborador " + colab.getNome()
                + " foi agendado para " + req.dataAgendada() + " no local/clínica: " + exame.getLocalClinica() + ".";
        notificacaoService.notificarPerfisDaEmpresa(exame.getEmpresaId(),
                Set.of(Perfil.RH_EMPRESA),
                TipoNotificacao.EXAME_AGENDADO, titulo, msg, exame, null, null, null);
        if (exame.getEspecialistaResponsavel() != null && exame.getEspecialistaResponsavel().isAtivo()) {
            notificacaoService.notificarUsuario(exame.getEspecialistaResponsavel(),
                    TipoNotificacao.EXAME_AGENDADO, titulo, msg, exame, null, null, null);
        } else {
            notificacaoService.notificarPerfisDaEmpresa(resolverEmpresaSst(exame.getEmpresaId()),
                    Set.of(Perfil.ESPECIALISTA_SST),
                    TipoNotificacao.EXAME_AGENDADO, titulo, msg, exame, null, null, null);
        }

        if (colab.getEmail() != null && !colab.getEmail().isBlank()) {
            emailService.enfileirar(null, colab.getEmail(), "[Saluris IA] " + titulo, msg, false);
        }
        return paraResposta(exame, hoje);
    }

    private void validarDocumentosBaseVigentes(Long empresaId, LocalDate hoje) {
        List<Documento> docs = documentoRepository.findByEmpresaIdOrderByDataValidadeAsc(empresaId);
        boolean pgrVigente = possuiDocumentoSiglaVigente(docs, "PGR", hoje);
        boolean pcmsoVigente = possuiDocumentoSiglaVigente(docs, "PCMSO", hoje);
        if (!pgrVigente && !pcmsoVigente) {
            throw new RegraNegocioException(
                    "Agendamento bloqueado: a empresa deve possuir PGR e PCMSO vigentes disponibilizados pela equipe de SST antes de agendar procedimentos ocupacionais.");
        }
        if (!pgrVigente) {
            throw new RegraNegocioException(
                    "Agendamento bloqueado: a empresa deve possuir PGR vigente disponibilizado pela equipe de SST antes de agendar procedimentos ocupacionais.");
        }
        if (!pcmsoVigente) {
            throw new RegraNegocioException(
                    "Agendamento bloqueado: a empresa deve possuir PCMSO vigente disponibilizado pela equipe de SST antes de agendar procedimentos ocupacionais.");
        }
    }

    private static boolean possuiDocumentoSiglaVigente(List<Documento> docs, String sigla, LocalDate hoje) {
        return docs.stream()
                .filter(d -> d.getTipoDocumento() != null && sigla.equalsIgnoreCase(d.getTipoDocumento().getSigla()))
                .max(Comparator.comparing(Documento::getVersao))
                .map(d -> d.getDataValidade() != null && !d.getDataValidade().isBefore(hoje))
                .orElse(false);
    }

    @Transactional
    public ExameResponse registrarResultado(Long id, LocalDate dataRealizacao, MultipartFile arquivo) {
        if (dataRealizacao == null) {
            throw new RegraNegocioException("Informe a data de realização do exame.");
        }
        LocalDate hoje = LocalDate.now();
        if (dataRealizacao.isAfter(hoje)) {
            throw new RegraNegocioException("A data de realização do exame não pode ser futura.");
        }
        Exame exame = buscarDoTenant(id);
        if (!exame.getColaborador().isAtivo()) {
            throw new RegraNegocioException("Não é possível registrar resultado de exame para um colaborador desativado.");
        }
        if (exame.getStatusFluxo() == StatusFluxoExame.HOMOLOGADO) {
            throw new RegraNegocioException("Este exame já foi homologado.");
        }
        ArquivoPdf pdf = arquivoStorageService.armazenarPdf(arquivo, exame.getEmpresaId());
        exame.setDataRealizacao(dataRealizacao);
        exame.setDataVencimento(dataRealizacao.plusMonths(exame.getPeriodicidadeMeses()));
        exame.setStatusValidade(ValidadeCalculator.classificar(exame.getDataVencimento(), hoje));
        exame.setArquivo(pdf);
        exame.enviarParaAssinatura();

        auditoriaService.registrar("REGISTRAR_RESULTADO_EXAME", "exames", exame.getId(), exame.getEmpresaId(),
                Map.of("colaborador", exame.getColaborador().getNome(),
                        "tipoExame", exame.getTipoExame().getNome(),
                        "dataRealizacao", dataRealizacao.toString(),
                        "arquivo", pdf.getNome()));

        String titulo = "Exame aguardando assinatura: " + exame.getTipoExame().getNome();
        String msg = "O exame " + exame.getTipoExame().getNome() + " do colaborador "
                + exame.getColaborador().getNome() + " aguarda validação e assinatura médica.";
        notificacaoService.notificarPerfisDaEmpresa(resolverEmpresaSst(exame.getEmpresaId()),
                Set.of(Perfil.MEDICO_TRABALHO),
                TipoNotificacao.EXAME_PENDENTE_ASSINATURA, titulo, msg, exame, null, null, null);

        return paraResposta(exame, hoje);
    }

    @Transactional
    public ArquivoStorageService.PdfCarregado baixarArquivo(Long id) {
        Exame exame = buscarDoTenant(id);
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        if (atual.getPerfil() == Perfil.MEDICO_TRABALHO
                && exame.getAssinatura() != null
                && exame.getAssinatura().getMedico() != null
                && !exame.getAssinatura().getMedico().getId().equals(atual.getId())) {
            throw new AccessDeniedException(
                    "Acesso negado: este exame está atribuído a outro Médico do Trabalho.");
        }
        ArquivoStorageService.PdfCarregado pdf = arquivoStorageService.carregarPdf(exame.getArquivo());
        auditoriaService.registrar("EXPORTAR_EXAME", "exames", exame.getId(), exame.getEmpresaId(),
                Map.of("colaborador", exame.getColaborador().getNome(),
                        "tipoExame", exame.getTipoExame().getNome(),
                        "arquivo", exame.getArquivo().getNome()));
        return pdf;
    }

    /**
     * Cria um ciclo em aberto (PENDENTE) para o colaborador a partir de um item da matriz.
     */
    @Transactional
    public Exame criarCicloPendente(Colaborador colab, MatrizExame item, LocalDate dataBase, LocalDate hoje) {
        Exame e = new Exame();
        e.setEmpresaId(colab.getEmpresaId());
        e.setColaborador(colab);
        e.setTipoExame(item.getTipoExame());
        e.setMatrizExame(item);
        e.setEspecialistaResponsavel(item.getConfiguradoPor());
        e.setPeriodicidadeMeses(item.getPeriodicidadeMeses());
        LocalDate venc = dataBase.plusMonths(item.getPeriodicidadeMeses());
        e.setDataVencimento(venc);
        e.setStatusValidade(ValidadeCalculator.classificar(venc, hoje));
        e.setStatusFluxo(StatusFluxoExame.PENDENTE);
        return exameRepository.save(e);
    }

    /**
     * Calcula a data base para recálculo de vencimento de um exame em aberto (RF08):
     * 1) dataRealizacao do próprio registro, se houver;
     * 2) dataRealizacao do último exame HOMOLOGADO do mesmo tipo;
     * 3) dataAdmissao do colaborador.
     */
    @Transactional(readOnly = true)
    public LocalDate obterDataBaseRecalculo(Exame exameAberto) {
        if (exameAberto.getDataRealizacao() != null) {
            return exameAberto.getDataRealizacao();
        }
        return exameRepository.findTopByColaboradorIdAndTipoExameIdAndStatusFluxoOrderByDataRealizacaoDesc(
                        exameAberto.getColaborador().getId(),
                        exameAberto.getTipoExame().getId(),
                        StatusFluxoExame.HOMOLOGADO)
                .map(Exame::getDataRealizacao)
                .filter(java.util.Objects::nonNull)
                .orElse(exameAberto.getColaborador().getDataAdmissao());
    }

    @Transactional(readOnly = true)
    public LocalDate obterDataBaseNovoExame(Colaborador colab, TipoExame tipoExame) {
        return exameRepository.findTopByColaboradorIdAndTipoExameIdAndStatusFluxoOrderByDataRealizacaoDesc(
                        colab.getId(), tipoExame.getId(), StatusFluxoExame.HOMOLOGADO)
                .map(Exame::getDataRealizacao)
                .filter(java.util.Objects::nonNull)
                .orElse(colab.getDataAdmissao());
    }

    public Exame buscarDoTenant(Long id) {
        Exame exame = exameRepository.findById(id)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Exame não encontrado."));
        if (TenantContext.isAdministrador()) {
            return exame;
        }
        TenantContext.exigirMesmaEmpresa(exame.getEmpresaId());
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        if (atual.getPerfil() == Perfil.ESPECIALISTA_SST && !estaVinculadoAoEspecialista(exame, atual.getId())) {
            throw new AccessDeniedException("Acesso negado: este exame não está vinculado a você.");
        }
        return exame;
    }

    public static boolean estaVinculadoAoEspecialista(Exame e, Long especialistaId) {
        if (e == null || especialistaId == null) {
            return false;
        }
        if (e.getEspecialistaResponsavel() != null) {
            return especialistaId.equals(e.getEspecialistaResponsavel().getId());
        }
        return e.getMatrizExame() != null
                && e.getMatrizExame().getConfiguradoPor() != null
                && especialistaId.equals(e.getMatrizExame().getConfiguradoPor().getId());
    }

    private Long resolverEmpresaSst(Long empresaClienteId) {
        Long sstId = empresaRepository.findEmpresaSstIdById(empresaClienteId);
        return sstId != null ? sstId : empresaClienteId;
    }

    public static ExameResponse paraResposta(Exame e, LocalDate hoje) {
        AssinaturaMedica a = e.getAssinatura();
        String medicoNome = a != null && a.getMedico() != null ? a.getMedico().getNome() : null;
        LocalDate dataLiberacao = ValidadeCalculator.inicioJanelaUmMes(e.getDataVencimento());
        boolean statusPermiteAgendar = e.getStatusFluxo() == StatusFluxoExame.PENDENTE
                || e.getStatusFluxo() == StatusFluxoExame.AGENDADO;
        boolean colabAtivo = e.getColaborador() == null || e.getColaborador().isAtivo();
        boolean podeAgendar = statusPermiteAgendar && colabAtivo
                && ValidadeCalculator.dentroDeUmMes(e.getDataVencimento(), hoje);
        return new ExameResponse(
                e.getId(),
                e.getColaborador().getId(),
                e.getColaborador().getNome(),
                e.getTipoExame().getId(),
                e.getTipoExame().getNome(),
                e.getPeriodicidadeMeses(),
                e.getDataAgendada(),
                e.getLocalClinica(),
                e.getObservacoes(),
                e.getDataRealizacao(),
                e.getDataVencimento(),
                ValidadeCalculator.diasParaVencer(e.getDataVencimento(), hoje),
                e.getStatusValidade(),
                e.getStatusFluxo(),
                e.getArquivo() != null && e.getArquivo().getPath() != null,
                medicoNome,
                a != null ? a.getCrmAssinatura() : null,
                a != null ? a.getCrmUfAssinatura() : null,
                a != null ? a.getAssinadoEm() : null,
                a != null ? a.getJustificativaRecusa() : null,
                podeAgendar,
                dataLiberacao);
    }
}
