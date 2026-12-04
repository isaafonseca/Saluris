package br.com.saluris.service;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import br.com.saluris.domain.entity.Documento;
import br.com.saluris.domain.entity.Empresa;
import br.com.saluris.domain.entity.Exame;
import br.com.saluris.domain.entity.MatrizExame;
import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.domain.enums.StatusFluxoExame;
import br.com.saluris.domain.enums.StatusValidade;
import br.com.saluris.domain.enums.TipoNotificacao;
import br.com.saluris.repository.DocumentoRepository;
import br.com.saluris.repository.EmpresaRepository;
import br.com.saluris.repository.ExameRepository;
import br.com.saluris.repository.MatrizExameRepository;
import br.com.saluris.repository.UsuarioRepository;
import br.com.saluris.shared.util.ValidadeCalculator;

/**
 * Rotina diária (CRON à meia-noite, 00h00) de monitoramento de prazos, atualização de status de validade
 * e envio de alertas automáticos em 30, 15, 14 (duas semanas), 7 dias e urgência para vencidos (RF31-RF35).
 */
@Service
public class MonitoramentoService {

    private static final Logger log = LoggerFactory.getLogger(MonitoramentoService.class);

    public record ResultadoMonitoramentoResponse(
            int examesAtualizados,
            int documentosAtualizados,
            int notificacoesCriadas,
            int emailsEnfileirados) {
    }

    private final ExameRepository exameRepository;
    private final DocumentoRepository documentoRepository;
    private final EmpresaRepository empresaRepository;
    private final MatrizExameRepository matrizRepository;
    private final UsuarioRepository usuarioRepository;
    private final NotificacaoService notificacaoService;
    private final AuditoriaService auditoriaService;
    private final PlatformTransactionManager transactionManager;

    public MonitoramentoService(ExameRepository exameRepository,
            DocumentoRepository documentoRepository,
            EmpresaRepository empresaRepository,
            MatrizExameRepository matrizRepository,
            UsuarioRepository usuarioRepository,
            NotificacaoService notificacaoService,
            AuditoriaService auditoriaService,
            PlatformTransactionManager transactionManager) {
        this.exameRepository = exameRepository;
        this.documentoRepository = documentoRepository;
        this.empresaRepository = empresaRepository;
        this.matrizRepository = matrizRepository;
        this.usuarioRepository = usuarioRepository;
        this.notificacaoService = notificacaoService;
        this.auditoriaService = auditoriaService;
        this.transactionManager = transactionManager;
    }

    @EventListener(ApplicationReadyEvent.class)
    public void executarAoIniciarAplicacao() {
        try {
            TransactionTemplate tx = new TransactionTemplate(transactionManager);
            tx.executeWithoutResult(status -> {
                ResultadoMonitoramentoResponse res = executarAgora();
                log.info("Monitoramento inicial de prazos concluído: {}", res);
            });
        } catch (Exception e) {
            log.warn("Não foi possível executar o monitoramento inicial de prazos: {}", e.getMessage());
        }
    }

    @Scheduled(cron = "0 0 0 * * *", zone = "America/Sao_Paulo")
    @Transactional
    public void executarRotinaDiariaAgendada() {
        log.info("Iniciando rotina automática diária de monitoramento de prazos (00h00 - meia-noite)...");
        ResultadoMonitoramentoResponse res = executarAgora();
        log.info("Rotina diária concluída: {}", res);
    }

    @Transactional
    public ResultadoMonitoramentoResponse executarAgora() {
        LocalDate hoje = LocalDate.now();
        int examesAtualizados = 0;
        int documentosAtualizados = 0;
        int notificacoesCriadas = 0;

        List<Exame> examesAbertos = exameRepository.findByStatusFluxoNot(StatusFluxoExame.HOMOLOGADO);
        for (Exame ex : examesAbertos) {
            try {
                var colab = ex.getColaborador();
                if (colab == null || colab.getFuncao() == null || colab.getSetor() == null || ex.getTipoExame() == null) {
                    log.warn("Inconsistência (RF35): dados referenciais incompletos no exame ID {}. Mantendo status anterior ({}).",
                            ex.getId(), ex.getStatusValidade());
                    auditoriaService.registrar("INCONSISTENCIA_MONITORAMENTO", "exames", ex.getId(), ex.getEmpresaId(),
                            Map.of("motivo", "Dados referenciais incompletos no exame", "statusAnterior", String.valueOf(ex.getStatusValidade())));
                    continue;
                }
                MatrizExame regra = matrizRepository.findByFuncaoIdAndSetorIdAndTipoExameId(
                        colab.getFuncao().getId(), colab.getSetor().getId(), ex.getTipoExame().getId()).orElse(null);

                // Quadro 17 (Fluxo alternativo 3a) / RF35: periodicidade não configurada para função + setor
                if (regra == null && ex.getMatrizExame() == null) {
                    log.warn("Inconsistência (RF35): periodicidade não configurada para função '{}' + setor '{}' no exame ID {} (colaborador '{}'). Mantendo status anterior ({}).",
                            colab.getFuncao().getNome(), colab.getSetor().getNome(), ex.getId(), colab.getNome(), ex.getStatusValidade());
                    auditoriaService.registrar("INCONSISTENCIA_PERIODICIDADE", "exames", ex.getId(), ex.getEmpresaId(),
                            Map.of("colaborador", colab.getNome(),
                                    "funcao", colab.getFuncao().getNome(),
                                    "setor", colab.getSetor().getNome(),
                                    "tipoExame", ex.getTipoExame().getNome(),
                                    "statusAnterior", String.valueOf(ex.getStatusValidade())));
                    if (colab.isAtivo()) {
                        String tituloInc = "Periodicidade não configurada: " + colab.getFuncao().getNome() + " / " + colab.getSetor().getNome();
                        String msgInc = "O exame '" + ex.getTipoExame().getNome() + "' do colaborador " + colab.getNome()
                                + " está sem periodicidade configurada na matriz para a combinação Função '"
                                + colab.getFuncao().getNome() + "' + Setor '" + colab.getSetor().getNome() + "'.";
                        Long empresaSstId = resolverEmpresaSst(ex.getEmpresaId());
                        List<Usuario> especialistas = ex.getEspecialistaResponsavel() != null
                                && ex.getEspecialistaResponsavel().isAtivo()
                                ? List.of(ex.getEspecialistaResponsavel())
                                : usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(
                                        empresaSstId, Set.of(Perfil.ESPECIALISTA_SST));
                        for (Usuario esp : especialistas) {
                            if (notificacaoService.registrarAlertaInconsistenciaExame(esp, ex, hoje, tituloInc, msgInc)) {
                                notificacoesCriadas++;
                            }
                        }
                    }
                    continue;
                }

                // Quadro 17 (Passo 3) / RF34: recalcula data de vencimento (data de realização + periodicidade)
                if (regra != null) {
                    ex.setPeriodicidadeMeses(regra.getPeriodicidadeMeses());
                    ex.setMatrizExame(regra);
                }
                if (ex.getDataRealizacao() != null && ex.getPeriodicidadeMeses() != null) {
                    LocalDate vencRecalculado = ex.getDataRealizacao().plusMonths(ex.getPeriodicidadeMeses());
                    ex.setDataVencimento(vencRecalculado);
                }

                StatusValidade novoStatus = ValidadeCalculator.classificar(ex.getDataVencimento(), hoje);
                if (ex.getStatusValidade() != novoStatus) {
                    ex.setStatusValidade(novoStatus);
                    examesAtualizados++;
                }
                if (!colab.isAtivo()) {
                    continue;
                }
                Integer marco = ValidadeCalculator.marcoAlertaHoje(ex.getDataVencimento(), hoje);
                if (marco != null) {
                    long dias = ValidadeCalculator.diasParaVencer(ex.getDataVencimento(), hoje);
                    String titulo = marco == 0
                            ? "URGENTE - Exame vencido: " + ex.getTipoExame().getNome() + " (" + ex.getColaborador().getNome() + ")"
                            : "Alerta (" + marco + " dias) - Exame próximo do vencimento: " + ex.getTipoExame().getNome();
                    String msg = marco == 0
                            ? "O exame " + ex.getTipoExame().getNome() + " do colaborador " + ex.getColaborador().getNome()
                                    + " venceu em " + ex.getDataVencimento() + " (" + (-dias) + " dia(s) em atraso)."
                            : "O exame " + ex.getTipoExame().getNome() + " do colaborador " + ex.getColaborador().getNome()
                                    + " vencerá em " + ex.getDataVencimento() + " (faltam " + marco + " dias).";

                    Long empresaSstId = resolverEmpresaSst(ex.getEmpresaId());
                    List<Usuario> responsaveis = new ArrayList<>(
                            usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(
                                    ex.getEmpresaId(), Set.of(Perfil.RH_EMPRESA)));
                    if (ex.getEspecialistaResponsavel() != null && ex.getEspecialistaResponsavel().isAtivo()) {
                        responsaveis.add(ex.getEspecialistaResponsavel());
                    } else {
                        responsaveis.addAll(usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(
                                empresaSstId, Set.of(Perfil.ESPECIALISTA_SST)));
                    }
                    if (marco == 0 || marco <= 7) {
                        responsaveis.addAll(usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(
                                empresaSstId, Set.of(Perfil.ADMIN_EMPRESA)));
                    }
                    for (Usuario u : responsaveis) {
                        if (notificacaoService.registrarAlertaExame(u, ex, marco, hoje, titulo, msg)) {
                            notificacoesCriadas++;
                        }
                    }
                }
            } catch (Exception e) {
                log.error("Inconsistência (RF35) ao processar exame ID {}: {}. Mantendo status anterior ({}).",
                        ex.getId(), e.getMessage(), ex.getStatusValidade());
                auditoriaService.registrar("INCONSISTENCIA_MONITORAMENTO", "exames", ex.getId(), ex.getEmpresaId(),
                        Map.of("erro", e.getMessage() != null ? e.getMessage() : e.getClass().getSimpleName(),
                                "statusAnterior", String.valueOf(ex.getStatusValidade())));
            }
        }

        List<Documento> todosDocs = documentoRepository.findAll();
        Map<Long, String> nomesEmpresas = new HashMap<>();
        Map<String, Integer> maiorVersaoPorEmpresaTipo = todosDocs.stream()
                .collect(Collectors.toMap(
                        d -> d.getEmpresaId() + ":" + d.getTipoDocumento().getId(),
                        Documento::getVersao,
                        Math::max));

        for (Documento d : todosDocs) {
            try {
                if (d.getDataValidade() == null || d.getDataEmissao() == null || d.getDataValidade().isBefore(d.getDataEmissao())) {
                    log.warn("Inconsistência (RF35): datas inválidas no documento ID {}. Mantendo status anterior ({}).",
                            d.getId(), d.getStatusValidade());
                    auditoriaService.registrar("INCONSISTENCIA_MONITORAMENTO", "documentos", d.getId(), d.getEmpresaId(),
                            Map.of("motivo", "Datas de emissão/validade inconsistentes", "statusAnterior", String.valueOf(d.getStatusValidade())));
                    continue;
                }
                StatusValidade novoStatus = ValidadeCalculator.classificar(d.getDataValidade(), hoje);
                if (d.getStatusValidade() != novoStatus) {
                    d.setStatusValidade(novoStatus);
                    documentosAtualizados++;
                }
                String chave = d.getEmpresaId() + ":" + d.getTipoDocumento().getId();
                boolean vigente = d.getVersao().equals(maiorVersaoPorEmpresaTipo.get(chave));
                if (!vigente) {
                    continue;
                }
                Integer marco = ValidadeCalculator.marcoAlertaHoje(d.getDataValidade(), hoje);
                boolean dentroUmMes = !d.getDataValidade().isBefore(hoje)
                        && ValidadeCalculator.dentroDeUmMes(d.getDataValidade(), hoje);
                if (marco != null || dentroUmMes) {
                    long dias = ValidadeCalculator.diasParaVencer(d.getDataValidade(), hoje);
                    String sigla = d.getTipoDocumento().getSigla();
                    String nomeEmpresa = resolverNomeEmpresa(d.getEmpresaId(), nomesEmpresas);

                    Long empresaSstId = resolverEmpresaSst(d.getEmpresaId());
                    List<Usuario> responsaveis;
                    if (d.isSigiloMedico()) {
                        Usuario medico = d.getMedicoResponsavel();
                        responsaveis = (medico != null && medico.isAtivo())
                                ? List.of(medico)
                                : usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(
                                        empresaSstId, Set.of(Perfil.MEDICO_TRABALHO));
                    } else {
                        responsaveis = new ArrayList<>(
                                usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(
                                        d.getEmpresaId(), Set.of(Perfil.RH_EMPRESA)));
                        if (d.getEspecialistaResponsavel() != null && d.getEspecialistaResponsavel().isAtivo()) {
                            responsaveis.add(d.getEspecialistaResponsavel());
                        } else {
                            responsaveis.addAll(usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(
                                    empresaSstId, Set.of(Perfil.ESPECIALISTA_SST)));
                        }
                        if (marco != null && (marco == 0 || marco <= 7)) {
                            responsaveis.addAll(usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(
                                    empresaSstId, Set.of(Perfil.ADMIN_EMPRESA)));
                        }
                    }

                    if (marco != null) {
                        String titulo = marco == 0
                                ? "URGENTE - Documento SST vencido: " + sigla + " (" + nomeEmpresa + ")"
                                : "Alerta (" + (marco == 30 ? "1 mês" : dias + " dias")
                                        + ") - Documento SST próximo do vencimento: " + sigla + " (" + nomeEmpresa + ")";
                        String msg = marco == 0
                                ? "O documento " + sigla + " (" + d.getTitulo() + ", v" + d.getVersao()
                                        + ") da empresa " + nomeEmpresa + " venceu em " + d.getDataValidade()
                                        + " (" + (-dias) + " dia(s) em atraso)."
                                : "O documento " + sigla + " (" + d.getTitulo() + ", v" + d.getVersao()
                                        + ") da empresa " + nomeEmpresa + " vencerá em " + d.getDataValidade()
                                        + " (faltam " + dias + " dia(s)).";
                        for (Usuario u : responsaveis) {
                            if (notificacaoService.registrarAlertaDocumento(u, d, marco, hoje, titulo, msg)) {
                                notificacoesCriadas++;
                            }
                        }
                    } else {
                        String titulo = "Alerta (1 mês) - Documento SST próximo do vencimento: "
                                + sigla + " (" + nomeEmpresa + ")";
                        String msg = "O documento " + sigla + " (" + d.getTitulo() + ", v" + d.getVersao()
                                + ") da empresa " + nomeEmpresa + " vencerá em " + d.getDataValidade()
                                + " (faltam " + dias + " dia(s)).";
                        for (Usuario u : responsaveis) {
                            if (notificacaoService.registrarAlertaDocumentoUmMesSeNaoNotificado(u, d, hoje, titulo, msg)) {
                                notificacoesCriadas++;
                            }
                        }
                    }
                }
            } catch (Exception e) {
                log.error("Inconsistência (RF35) ao processar documento ID {}: {}. Mantendo status anterior ({}).",
                        d.getId(), e.getMessage(), d.getStatusValidade());
                auditoriaService.registrar("INCONSISTENCIA_MONITORAMENTO", "documentos", d.getId(), d.getEmpresaId(),
                        Map.of("erro", e.getMessage() != null ? e.getMessage() : e.getClass().getSimpleName(),
                                "statusAnterior", String.valueOf(d.getStatusValidade())));
            }
        }

        return new ResultadoMonitoramentoResponse(
                examesAtualizados, documentosAtualizados, notificacoesCriadas, notificacoesCriadas);
    }

    private Long resolverEmpresaSst(Long empresaClienteId) {
        Long sstId = empresaRepository.findEmpresaSstIdById(empresaClienteId);
        return sstId != null ? sstId : empresaClienteId;
    }

    private String resolverNomeEmpresa(Long empresaId, Map<Long, String> cache) {
        return cache.computeIfAbsent(empresaId, id -> empresaRepository.findById(id)
                .map(Empresa::getNomeFantasia)
                .filter(n -> n != null && !n.isBlank())
                .or(() -> empresaRepository.findById(id).map(Empresa::getRazaoSocial))
                .orElse("Empresa #" + id));
    }
}
