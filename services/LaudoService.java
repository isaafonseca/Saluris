package br.com.saluris.service;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.Set;

import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;

import br.com.saluris.domain.entity.ArquivoPdf;
import br.com.saluris.domain.entity.AssinaturaMedica;
import br.com.saluris.domain.entity.Colaborador;
import br.com.saluris.domain.entity.Laudo;
import br.com.saluris.domain.entity.TipoLaudo;
import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.domain.enums.StatusLaudo;
import br.com.saluris.domain.enums.TipoNotificacao;
import br.com.saluris.exception.RecursoNaoEncontradoException;
import br.com.saluris.exception.RegraNegocioException;
import br.com.saluris.repository.ColaboradorRepository;
import br.com.saluris.repository.EmpresaRepository;
import br.com.saluris.repository.LaudoRepository;
import br.com.saluris.repository.TipoLaudoRepository;
import br.com.saluris.repository.UsuarioRepository;
import br.com.saluris.security.UsuarioPrincipal;
import br.com.saluris.tenant.TenantContext;

/**
 * Gestão de laudos e documentos técnicos em PDF (Quadro 07 / RF09-RF11).
 */
@Service
public class LaudoService {

    public record LaudoResponse(
            Long id,
            Long tipoLaudoId,
            String tipoLaudoNome,
            String titulo,
            String descricao,
            StatusLaudo status,
            LocalDate dataEmissao,
            LocalDate dataValidade,
            Long colaboradorId,
            String colaboradorNome,
            String arquivoNome,
            String criadoPorNome,
            String medicoNome,
            String crmAssinatura,
            String crmUfAssinatura,
            OffsetDateTime assinadoEm,
            String justificativaRecusa,
            OffsetDateTime criadoEm,
            boolean sigiloMedico) {

        public LaudoResponse(Long id, Long tipoLaudoId, String tipoLaudoNome, String titulo, String descricao,
                StatusLaudo status, LocalDate dataEmissao, LocalDate dataValidade, Long colaboradorId,
                String colaboradorNome, String arquivoNome, String criadoPorNome, String medicoNome,
                String crmAssinatura, String crmUfAssinatura, OffsetDateTime assinadoEm,
                String justificativaRecusa, OffsetDateTime criadoEm) {
            this(id, tipoLaudoId, tipoLaudoNome, titulo, descricao, status, dataEmissao, dataValidade,
                    colaboradorId, colaboradorNome, arquivoNome, criadoPorNome, medicoNome,
                    crmAssinatura, crmUfAssinatura, assinadoEm, justificativaRecusa, criadoEm, false);
        }
    }

    private final LaudoRepository laudoRepository;
    private final TipoLaudoRepository tipoLaudoRepository;
    private final ColaboradorRepository colaboradorRepository;
    private final EmpresaRepository empresaRepository;
    private final UsuarioRepository usuarioRepository;
    private final ArquivoStorageService arquivoStorageService;
    private final NotificacaoService notificacaoService;
    private final AuditoriaService auditoriaService;

    public LaudoService(LaudoRepository laudoRepository,
            TipoLaudoRepository tipoLaudoRepository,
            ColaboradorRepository colaboradorRepository,
            EmpresaRepository empresaRepository,
            UsuarioRepository usuarioRepository,
            ArquivoStorageService arquivoStorageService,
            NotificacaoService notificacaoService,
            AuditoriaService auditoriaService) {
        this.laudoRepository = laudoRepository;
        this.tipoLaudoRepository = tipoLaudoRepository;
        this.colaboradorRepository = colaboradorRepository;
        this.empresaRepository = empresaRepository;
        this.usuarioRepository = usuarioRepository;
        this.arquivoStorageService = arquivoStorageService;
        this.notificacaoService = notificacaoService;
        this.auditoriaService = auditoriaService;
    }

    @Transactional(readOnly = true)
    public List<LaudoResponse> listar(Long empresaIdParam, StatusLaudo status) {
        Long empresaId = TenantContext.resolverEmpresaIdOpcional(empresaIdParam);
        List<Laudo> lista;
        if (empresaId != null) {
            lista = status != null
                    ? laudoRepository.findByEmpresaIdAndStatusOrderByCriadoEmDesc(empresaId, status)
                    : laudoRepository.findByEmpresaIdOrderByCriadoEmDesc(empresaId);
        } else {
            lista = laudoRepository.findAll().stream()
                    .filter(l -> status == null || l.getStatus() == status)
                    .toList();
        }
        UsuarioPrincipal atual = TenantContext.usuarioAtual().orElse(null);
        return lista.stream()
                .filter(l -> atual == null || podeAcessarLaudo(l, atual))
                .map(LaudoService::paraResposta)
                .toList();
    }

    @Transactional
    public LaudoResponse criar(Long tipoLaudoId, String titulo, String descricao,
            LocalDate dataEmissao, LocalDate dataValidade, Long colaboradorId, MultipartFile arquivo) {
        return criar(tipoLaudoId, titulo, descricao, dataEmissao, dataValidade, colaboradorId, null, arquivo);
    }

    @Transactional
    public LaudoResponse criar(Long tipoLaudoId, String titulo, String descricao,
            LocalDate dataEmissao, LocalDate dataValidade, Long colaboradorId, Long medicoId, MultipartFile arquivo) {
        return criar(tipoLaudoId, titulo, descricao, dataEmissao, dataValidade, colaboradorId, medicoId, null, arquivo);
    }

    @Transactional
    public LaudoResponse criar(Long tipoLaudoId, String titulo, String descricao,
            LocalDate dataEmissao, LocalDate dataValidade, Long colaboradorId, Long medicoId,
            Long empresaIdParam, MultipartFile arquivo) {
        if (tipoLaudoId == null) {
            throw new RegraNegocioException("Informe o tipo de laudo.");
        }
        if (titulo == null || titulo.isBlank()) {
            throw new RegraNegocioException("Informe o título do laudo.");
        }
        LocalDate emissao = dataEmissao != null ? dataEmissao : LocalDate.now();
        if (dataValidade != null && dataValidade.isBefore(emissao)) {
            throw new RegraNegocioException("A data de validade não pode ser anterior à data de emissão.");
        }

        Colaborador colab = null;
        Long empresaId;
        if (colaboradorId != null) {
            colab = colaboradorRepository.findById(colaboradorId)
                    .orElseThrow(() -> new RecursoNaoEncontradoException("Colaborador não encontrado."));
            TenantContext.exigirMesmaEmpresa(colab.getEmpresaId());
            if (empresaIdParam != null && !colab.getEmpresaId().equals(empresaIdParam)) {
                throw new RegraNegocioException("Colaborador não pertence à empresa informada.");
            }
            empresaId = colab.getEmpresaId();
        } else {
            empresaId = TenantContext.resolverEmpresaId(empresaIdParam);
        }
        Long empresaSstId = resolverEmpresaSst(empresaId);

        TipoLaudo tipo = tipoLaudoRepository.findById(tipoLaudoId)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Tipo de laudo não encontrado."));

        boolean sigilo = tipo.isSigiloMedico();
        if (colab != null && medicoId != null && !sigilo) {
            throw new RegraNegocioException(
                    "Para direcionar laudo vinculado ao colaborador a um médico responsável, o tipo de laudo deve possuir a definição de sigilo médico habilitada (RNF14).");
        }

        Usuario medicoResponsavel = null;
        if (medicoId != null) {
            medicoResponsavel = usuarioRepository.findByIdAndEmpresaId(medicoId, empresaSstId)
                    .or(() -> usuarioRepository.findByIdAndEmpresaId(medicoId, empresaId))
                    .orElseThrow(() -> new RecursoNaoEncontradoException("Médico responsável não encontrado na empresa SST."));
        }

        Usuario autor = usuarioRepository.findById(TenantContext.exigirUsuario().getId())
                .orElseThrow(() -> new RecursoNaoEncontradoException("Usuário não encontrado."));

        ArquivoPdf pdf = arquivoStorageService.armazenarPdf(arquivo, empresaId);

        Laudo l = new Laudo();
        l.setEmpresaId(empresaId);
        l.setTipoLaudo(tipo);
        l.setColaborador(colab);
        l.setTitulo(titulo.trim());
        l.setDescricao(descricao != null && !descricao.isBlank() ? descricao.trim() : null);
        l.setSigiloMedico(sigilo);
        l.setStatus(StatusLaudo.AGUARDANDO_ASSINATURA);
        l.setDataEmissao(emissao);
        l.setDataValidade(dataValidade);
        l.setArquivo(pdf);
        l.setCriadoPor(autor);
        if (medicoResponsavel != null) {
            l.setAssinatura(AssinaturaMedica.atribuidaA(medicoResponsavel, empresaId, empresaSstId));
        }

        Laudo salvo = laudoRepository.save(l);

        auditoriaService.registrar("CRIAR_LAUDO", "laudos", salvo.getId(), empresaId,
                Map.of("titulo", salvo.getTitulo(), "tipoLaudo", tipo.getNome(), "arquivo", pdf.getNome()));

        String tituloNotif = "Novo laudo aguardando assinatura: " + salvo.getTitulo();
        String msg = "O laudo técnico '" + salvo.getTitulo() + "' (" + tipo.getNome()
                + ") foi emitido por " + autor.getNome() + " e aguarda assinatura médica.";
        if (medicoResponsavel != null) {
            notificacaoService.notificarUsuario(medicoResponsavel,
                    TipoNotificacao.LAUDO_PENDENTE_ASSINATURA, tituloNotif, msg, null, null, salvo, null);
        } else {
            notificacaoService.notificarPerfisDaEmpresa(empresaSstId,
                    Set.of(Perfil.MEDICO_TRABALHO),
                    TipoNotificacao.LAUDO_PENDENTE_ASSINATURA, tituloNotif, msg, null, null, salvo, null);
        }

        return paraResposta(salvo);
    }

    @Transactional
    public LaudoResponse reenviar(Long id, MultipartFile arquivo) {
        Laudo l = buscarDoTenant(id);
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        if (atual.getPerfil() == Perfil.ESPECIALISTA_SST
                && (l.getCriadoPor() == null || !l.getCriadoPor().getId().equals(atual.getId()))) {
            throw new AccessDeniedException("Acesso negado: este laudo pertence a outro Especialista em SST.");
        }
        Long empresaSstId = resolverEmpresaSst(l.getEmpresaId());
        ArquivoPdf pdf = arquivoStorageService.armazenarPdf(arquivo, l.getEmpresaId());
        l.reenviar(pdf, empresaSstId);

        auditoriaService.registrar("REENVIAR_LAUDO", "laudos", l.getId(), l.getEmpresaId(),
                Map.of("titulo", l.getTitulo(), "arquivo", pdf.getNome()));

        String tituloNotif = "Laudo revisado e reenviado para assinatura: " + l.getTitulo();
        String msg = "O laudo '" + l.getTitulo() + "' foi corrigido e reenviado para validação médica.";
        Usuario medicoResponsavel = l.getAssinatura() != null ? l.getAssinatura().getMedico() : null;
        if (medicoResponsavel != null) {
            notificacaoService.notificarUsuario(medicoResponsavel,
                    TipoNotificacao.LAUDO_PENDENTE_ASSINATURA, tituloNotif, msg, null, null, l, null);
        } else {
            notificacaoService.notificarPerfisDaEmpresa(empresaSstId,
                    Set.of(Perfil.MEDICO_TRABALHO),
                    TipoNotificacao.LAUDO_PENDENTE_ASSINATURA, tituloNotif, msg, null, null, l, null);
        }

        return paraResposta(l);
    }

    @Transactional
    public ArquivoStorageService.PdfCarregado baixarArquivo(Long id) {
        Laudo l = buscarDoTenant(id);
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        if (!podeAcessarLaudo(l, atual)) {
            throw new AccessDeniedException(
                    "Acesso negado: laudo protegido por sigilo médico ou fora da sua responsabilidade.");
        }
        ArquivoStorageService.PdfCarregado pdf = arquivoStorageService.carregarPdf(l.getArquivo());
        auditoriaService.registrar("EXPORTAR_LAUDO", "laudos", l.getId(), l.getEmpresaId(),
                Map.of("titulo", l.getTitulo(), "arquivo", l.getArquivo().getNome()));
        return pdf;
    }

    @Transactional
    public void excluir(Long id) {
        Laudo l = buscarDoTenant(id);
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        boolean ehMedicoResponsavel = l.isSigiloMedico()
                && l.getAssinatura() != null
                && l.getAssinatura().getMedico() != null
                && l.getAssinatura().getMedico().getId().equals(atual.getId());
        if (!ehMedicoResponsavel) {
            throw new AccessDeniedException(
                    "Somente o Médico do Trabalho responsável pode excluir laudos protegidos por sigilo médico.");
        }
        ArquivoPdf arquivo = l.getArquivo();
        laudoRepository.delete(l);
        laudoRepository.flush();
        arquivoStorageService.removerArquivoSeExistir(arquivo);
        auditoriaService.registrar("EXCLUIR_LAUDO", "laudos", id, l.getEmpresaId(),
                Map.of("titulo", l.getTitulo(), "sigiloMedico", true));
    }

    public static boolean podeAcessarLaudo(Laudo l, UsuarioPrincipal atual) {
        if (atual == null) {
            return false;
        }
        Perfil perfil = atual.getPerfil();
        if (perfil == Perfil.MEDICO_TRABALHO) {
            return l.getAssinatura() == null
                    || l.getAssinatura().getMedico() == null
                    || l.getAssinatura().getMedico().getId().equals(atual.getId());
        }
        if (perfil == Perfil.ESPECIALISTA_SST) {
            return !l.isSigiloMedico()
                    && l.getCriadoPor() != null
                    && l.getCriadoPor().getId().equals(atual.getId());
        }
        if (perfil == Perfil.RH_EMPRESA || perfil == Perfil.ADMIN_EMPRESA) {
            return !l.isSigiloMedico();
        }
        return false;
    }

    public Laudo buscarDoTenant(Long id) {
        Laudo l = laudoRepository.findById(id)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Laudo não encontrado."));
        if (TenantContext.isAdministrador()) {
            return l;
        }
        TenantContext.exigirMesmaEmpresa(l.getEmpresaId());
        return l;
    }

    private Long resolverEmpresaSst(Long empresaClienteId) {
        Long sstId = empresaRepository.findEmpresaSstIdById(empresaClienteId);
        return sstId != null ? sstId : empresaClienteId;
    }

    public static LaudoResponse paraResposta(Laudo l) {
        AssinaturaMedica a = l.getAssinatura();
        String medicoNome = a != null && a.getMedico() != null ? a.getMedico().getNome() : null;
        return new LaudoResponse(
                l.getId(),
                l.getTipoLaudo().getId(),
                l.getTipoLaudo().getNome(),
                l.getTitulo(),
                l.getDescricao(),
                l.getStatus(),
                l.getDataEmissao(),
                l.getDataValidade(),
                l.getColaborador() != null ? l.getColaborador().getId() : null,
                l.getColaborador() != null ? l.getColaborador().getNome() : null,
                l.getArquivo() != null ? l.getArquivo().getNome() : null,
                l.getCriadoPor() != null ? l.getCriadoPor().getNome() : null,
                medicoNome,
                a != null ? a.getCrmAssinatura() : null,
                a != null ? a.getCrmUfAssinatura() : null,
                a != null ? a.getAssinadoEm() : null,
                a != null ? a.getJustificativaRecusa() : null,
                l.getCriadoEm(),
                l.isSigiloMedico());
    }
}
