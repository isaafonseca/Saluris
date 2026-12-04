package br.com.saluris.controller;

import java.time.LocalDate;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Set;

import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import br.com.saluris.domain.entity.Documento;
import br.com.saluris.domain.entity.Exame;
import br.com.saluris.domain.entity.Laudo;
import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.domain.enums.StatusFluxoExame;
import br.com.saluris.domain.enums.StatusLaudo;
import br.com.saluris.domain.enums.StatusValidade;
import br.com.saluris.repository.DocumentoRepository;
import br.com.saluris.repository.EmpresaRepository;
import br.com.saluris.repository.ExameRepository;
import br.com.saluris.repository.LaudoRepository;
import br.com.saluris.repository.UsuarioRepository;
import br.com.saluris.security.Perfis;
import br.com.saluris.security.UsuarioPrincipal;
import br.com.saluris.service.DocumentoService;
import br.com.saluris.service.ExameService;
import br.com.saluris.service.LaudoService;
import br.com.saluris.shared.util.ValidadeCalculator;
import br.com.saluris.tenant.TenantContext;

/**
 * Endpoints operacionais da empresa de SST:
 * <ul>
 *   <li>Consulta geral a agendamentos, vencimentos e filas de atendimento para o Admin da empresa SST (sem sigilo médico).</li>
 *   <li>Fila de tratamento e consulta do Especialista em SST (apenas itens vinculados a ele).</li>
 * </ul>
 */
@RestController
@RequestMapping("/api/sst")
public class SstOperacaoController {

    public record FilasAtendimentoAdminResponse(
            List<ExameService.ExameResponse> agendamentos,
            List<ExameService.ExameResponse> vencimentosCriticos,
            List<ExameService.ExameResponse> filaExamesAssinatura,
            List<LaudoService.LaudoResponse> filaLaudosSemSigilo,
            List<DocumentoService.DocumentoResponse> filaDocumentosSemSigilo) {
    }

    public record FilaEspecialistaResponse(
            List<ExameService.ExameResponse> exames,
            List<DocumentoService.DocumentoResponse> documentos,
            List<LaudoService.LaudoResponse> laudos) {
    }

    public record MedicoResumoResponse(
            Long id,
            String nome,
            String crm,
            String crmUf) {
    }

    private final ExameRepository exameRepository;
    private final DocumentoRepository documentoRepository;
    private final LaudoRepository laudoRepository;
    private final UsuarioRepository usuarioRepository;
    private final EmpresaRepository empresaRepository;

    public SstOperacaoController(ExameRepository exameRepository,
            DocumentoRepository documentoRepository,
            LaudoRepository laudoRepository,
            UsuarioRepository usuarioRepository,
            EmpresaRepository empresaRepository) {
        this.exameRepository = exameRepository;
        this.documentoRepository = documentoRepository;
        this.laudoRepository = laudoRepository;
        this.usuarioRepository = usuarioRepository;
        this.empresaRepository = empresaRepository;
    }

    @GetMapping("/medicos")
    @PreAuthorize(Perfis.ESPECIALISTA_OU_RH)
    @Transactional(readOnly = true)
    public List<MedicoResumoResponse> listarMedicos() {
        Long empresaSstId;
        if (TenantContext.isUsuarioSst()) {
            empresaSstId = TenantContext.exigirEmpresaPropriaId();
        } else {
            Long minhaEmpresa = TenantContext.exigirEmpresaId();
            Long sstId = empresaRepository.findEmpresaSstIdById(minhaEmpresa);
            empresaSstId = sstId != null ? sstId : minhaEmpresa;
        }
        return usuarioRepository
                .findByEmpresaIdAndPerfilInAndAtivoTrue(empresaSstId, Set.of(Perfil.MEDICO_TRABALHO))
                .stream()
                .sorted(Comparator.comparing(Usuario::getNome))
                .map(u -> new MedicoResumoResponse(u.getId(), u.getNome(), u.getCrm(), u.getCrmUf()))
                .toList();
    }

    @GetMapping("/filas-atendimento")
    @PreAuthorize(Perfis.ADMIN_EMPRESA)
    @Transactional(readOnly = true)
    public FilasAtendimentoAdminResponse consultarFilasAtendimento(
            @RequestParam(required = false) Long empresaId) {
        Long filtroEmpresa = TenantContext.resolverEmpresaIdOpcional(empresaId);
        LocalDate hoje = LocalDate.now();

        List<Exame> examesAbertos = (filtroEmpresa != null
                ? exameRepository.findByEmpresaIdAndStatusFluxoNotOrderByDataVencimentoAsc(
                        filtroEmpresa, StatusFluxoExame.HOMOLOGADO)
                : exameRepository.findByStatusFluxoNot(StatusFluxoExame.HOMOLOGADO))
                .stream()
                .filter(e -> e.getColaborador().isAtivo())
                .toList();

        List<ExameService.ExameResponse> agendamentos = examesAbertos.stream()
                .filter(e -> e.getStatusFluxo() == StatusFluxoExame.AGENDADO || e.getDataAgendada() != null)
                .sorted(Comparator.comparing(Exame::getDataAgendada, Comparator.nullsLast(Comparator.naturalOrder())))
                .map(e -> ExameService.paraResposta(e, hoje))
                .toList();

        List<ExameService.ExameResponse> vencimentosCriticos = examesAbertos.stream()
                .filter(e -> ValidadeCalculator.classificar(e.getDataVencimento(), hoje) != StatusValidade.EM_DIA)
                .sorted(Comparator.comparing(Exame::getDataVencimento))
                .map(e -> ExameService.paraResposta(e, hoje))
                .toList();

        List<ExameService.ExameResponse> filaExamesAssinatura = examesAbertos.stream()
                .filter(e -> e.getStatusFluxo() == StatusFluxoExame.AGUARDANDO_ASSINATURA
                        || e.getStatusFluxo() == StatusFluxoExame.REVISADO_PENDENTE)
                .sorted(Comparator.comparing(Exame::getCriadoEm, Comparator.nullsLast(Comparator.naturalOrder())))
                .map(e -> ExameService.paraResposta(e, hoje))
                .toList();

        // Respeita sigilo médico: ADMIN_EMPRESA não enxerga laudos ou documentos sigilosos
        List<LaudoService.LaudoResponse> filaLaudosSemSigilo = laudoRepository.findAll().stream()
                .filter(l -> filtroEmpresa == null || l.getEmpresaId().equals(filtroEmpresa))
                .filter(l -> !l.isSigiloMedico())
                .filter(l -> l.getStatus() == StatusLaudo.AGUARDANDO_ASSINATURA
                        || l.getStatus() == StatusLaudo.REVISADO_PENDENTE)
                .sorted(Comparator.comparing(Laudo::getCriadoEm, Comparator.nullsLast(Comparator.reverseOrder())))
                .map(LaudoService::paraResposta)
                .toList();

        List<Documento> todosDocs = filtroEmpresa != null
                ? documentoRepository.findByEmpresaIdOrderByDataValidadeAsc(filtroEmpresa)
                : documentoRepository.findAll();
        Map<String, Integer> maiorVersao = DocumentoService.calcularMaiorVersaoPorEmpresaETipo(todosDocs);
        List<DocumentoService.DocumentoResponse> filaDocumentosSemSigilo = todosDocs.stream()
                .filter(d -> !d.isSigiloMedico())
                .filter(d -> !d.isValidadoSst()
                        || ValidadeCalculator.classificar(d.getDataValidade(), hoje) != StatusValidade.EM_DIA)
                .sorted(Comparator.comparing(Documento::getDataValidade))
                .map(d -> DocumentoService.paraResposta(d, hoje,
                        d.getVersao().equals(maiorVersao.get(DocumentoService.chaveEmpresaTipo(d)))))
                .toList();

        return new FilasAtendimentoAdminResponse(
                agendamentos, vencimentosCriticos, filaExamesAssinatura,
                filaLaudosSemSigilo, filaDocumentosSemSigilo);
    }

    @GetMapping("/fila-especialista")
    @PreAuthorize(Perfis.ESPECIALISTA)
    @Transactional(readOnly = true)
    public FilaEspecialistaResponse consultarFilaEspecialista(
            @RequestParam(required = false) Long empresaId) {
        Long filtroEmpresa = TenantContext.resolverEmpresaIdOpcional(empresaId);
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        LocalDate hoje = LocalDate.now();

        List<ExameService.ExameResponse> exames = exameRepository.findByStatusFluxoNot(StatusFluxoExame.HOMOLOGADO)
                .stream()
                .filter(e -> filtroEmpresa == null || e.getEmpresaId().equals(filtroEmpresa))
                .filter(e -> ExameService.estaVinculadoAoEspecialista(e, atual.getId()))
                .sorted(Comparator.comparing(Exame::getDataVencimento))
                .map(e -> ExameService.paraResposta(e, hoje))
                .toList();

        List<Documento> todosDocs = filtroEmpresa != null
                ? documentoRepository.findByEmpresaIdOrderByDataValidadeAsc(filtroEmpresa)
                : documentoRepository.findAll();
        Map<String, Integer> maiorVersao = DocumentoService.calcularMaiorVersaoPorEmpresaETipo(todosDocs);
        List<DocumentoService.DocumentoResponse> documentos = todosDocs.stream()
                .filter(d -> DocumentoService.podeAcessarDocumento(d, atual))
                .sorted(Comparator.comparing(Documento::getDataValidade))
                .map(d -> DocumentoService.paraResposta(d, hoje,
                        d.getVersao().equals(maiorVersao.get(DocumentoService.chaveEmpresaTipo(d)))))
                .toList();

        List<LaudoService.LaudoResponse> laudos = laudoRepository.findAll().stream()
                .filter(l -> filtroEmpresa == null || l.getEmpresaId().equals(filtroEmpresa))
                .filter(l -> LaudoService.podeAcessarLaudo(l, atual))
                .sorted(Comparator.comparing(Laudo::getCriadoEm, Comparator.nullsLast(Comparator.reverseOrder())))
                .map(LaudoService::paraResposta)
                .toList();

        return new FilaEspecialistaResponse(exames, documentos, laudos);
    }
}
