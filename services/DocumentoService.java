package br.com.saluris.service;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.HashMap;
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
import br.com.saluris.domain.entity.Documento;
import br.com.saluris.domain.entity.TipoDocumento;
import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.domain.enums.StatusValidade;
import br.com.saluris.domain.enums.TipoNotificacao;
import br.com.saluris.exception.RecursoNaoEncontradoException;
import br.com.saluris.exception.RegraNegocioException;
import br.com.saluris.repository.ColaboradorRepository;
import br.com.saluris.repository.DocumentoRepository;
import br.com.saluris.repository.EmpresaRepository;
import br.com.saluris.repository.TipoDocumentoRepository;
import br.com.saluris.repository.UsuarioRepository;
import br.com.saluris.security.UsuarioPrincipal;
import br.com.saluris.shared.util.ValidadeCalculator;
import br.com.saluris.tenant.TenantContext;

/**
 * Gestão de documentos SST como PGR, PCMSO e LTCAT (Quadros 08, 12 / RN06 / RF12-RF13 / RF20-RF21).
 */
@Service
public class DocumentoService {

    public record DocumentoResponse(
            Long id,
            Long tipoDocumentoId,
            String tipoDocumentoSigla,
            String tipoDocumentoNome,
            String titulo,
            String descricao,
            Integer versao,
            LocalDate dataEmissao,
            LocalDate dataValidade,
            long diasParaVencer,
            StatusValidade statusValidade,
            Long documentoBaseId,
            String documentoBaseTitulo,
            String arquivoNome,
            String enviadoPorNome,
            OffsetDateTime criadoEm,
            boolean vigente,
            boolean sigiloMedico,
            Long colaboradorId,
            String colaboradorNome,
            Long medicoResponsavelId,
            String medicoResponsavelNome,
            boolean validadoSst) {

        public DocumentoResponse(Long id, Long tipoDocumentoId, String tipoDocumentoSigla, String tipoDocumentoNome,
                String titulo, String descricao, Integer versao, LocalDate dataEmissao, LocalDate dataValidade,
                long diasParaVencer, StatusValidade statusValidade, Long documentoBaseId, String documentoBaseTitulo,
                String arquivoNome, String enviadoPorNome, OffsetDateTime criadoEm, boolean vigente) {
            this(id, tipoDocumentoId, tipoDocumentoSigla, tipoDocumentoNome, titulo, descricao, versao, dataEmissao,
                    dataValidade, diasParaVencer, statusValidade, documentoBaseId, documentoBaseTitulo, arquivoNome,
                    enviadoPorNome, criadoEm, vigente, false, null, null, null, null, true);
        }
    }

    private final DocumentoRepository documentoRepository;
    private final TipoDocumentoRepository tipoDocumentoRepository;
    private final ColaboradorRepository colaboradorRepository;
    private final EmpresaRepository empresaRepository;
    private final UsuarioRepository usuarioRepository;
    private final ArquivoStorageService arquivoStorageService;
    private final NotificacaoService notificacaoService;
    private final AuditoriaService auditoriaService;

    public DocumentoService(DocumentoRepository documentoRepository,
            TipoDocumentoRepository tipoDocumentoRepository,
            ColaboradorRepository colaboradorRepository,
            EmpresaRepository empresaRepository,
            UsuarioRepository usuarioRepository,
            ArquivoStorageService arquivoStorageService,
            NotificacaoService notificacaoService,
            AuditoriaService auditoriaService) {
        this.documentoRepository = documentoRepository;
        this.tipoDocumentoRepository = tipoDocumentoRepository;
        this.colaboradorRepository = colaboradorRepository;
        this.empresaRepository = empresaRepository;
        this.usuarioRepository = usuarioRepository;
        this.arquivoStorageService = arquivoStorageService;
        this.notificacaoService = notificacaoService;
        this.auditoriaService = auditoriaService;
    }

    @Transactional(readOnly = true)
    public List<DocumentoResponse> listar(Long empresaIdParam, boolean somenteVigentes) {
        Long empresaId = TenantContext.resolverEmpresaIdOpcional(empresaIdParam);
        List<Documento> todos = empresaId != null
                ? documentoRepository.findByEmpresaIdOrderByDataValidadeAsc(empresaId)
                : documentoRepository.findAll();
        Map<String, Integer> maiorVersao = calcularMaiorVersaoPorEmpresaETipo(todos);
        LocalDate hoje = LocalDate.now();
        UsuarioPrincipal atual = TenantContext.usuarioAtual().orElse(null);
        return todos.stream()
                .filter(d -> atual == null || podeAcessarDocumento(d, atual))
                .map(d -> paraResposta(d, hoje,
                        d.getVersao().equals(maiorVersao.get(chaveEmpresaTipo(d)))))
                .filter(d -> !somenteVigentes || d.vigente())
                .toList();
    }

    @Transactional
    public DocumentoResponse criar(Long tipoDocumentoId, String titulo, String descricao,
            LocalDate dataEmissao, LocalDate dataValidade, Long documentoBaseId, MultipartFile arquivo) {
        return criar(tipoDocumentoId, titulo, descricao, dataEmissao, dataValidade,
                documentoBaseId, null, null, null, arquivo);
    }

    @Transactional
    public DocumentoResponse criar(Long tipoDocumentoId, String titulo, String descricao,
            LocalDate dataEmissao, LocalDate dataValidade, Long documentoBaseId,
            Long colaboradorId, Long medicoId, Boolean requerAssinaturaMedica, MultipartFile arquivo) {
        return criar(tipoDocumentoId, titulo, descricao, dataEmissao, dataValidade,
                documentoBaseId, colaboradorId, medicoId, requerAssinaturaMedica, null, null, arquivo);
    }

    @Transactional
    public DocumentoResponse criar(Long tipoDocumentoId, String titulo, String descricao,
            LocalDate dataEmissao, LocalDate dataValidade, Long documentoBaseId,
            Long colaboradorId, Long medicoId, Boolean requerAssinaturaMedica,
            Long empresaIdParam, Long especialistaId, MultipartFile arquivo) {
        if (tipoDocumentoId == null) {
            throw new RegraNegocioException("Informe o tipo de documento SST.");
        }
        if (titulo == null || titulo.isBlank()) {
            throw new RegraNegocioException("Informe o título do documento.");
        }
        LocalDate hoje = LocalDate.now();
        LocalDate emissaoFinal = dataEmissao != null ? dataEmissao : hoje;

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
        Long sstId = empresaRepository.findEmpresaSstIdById(empresaId);
        Long empresaSstId = sstId != null ? sstId : empresaId;

        TipoDocumento tipo = tipoDocumentoRepository.findById(tipoDocumentoId)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Tipo de documento não encontrado."));

        LocalDate validadeFinal = dataValidade != null
                ? dataValidade
                : emissaoFinal.plusMonths(tipo.getPeriodicidadePadraoMeses());
        if (!validadeFinal.isAfter(emissaoFinal)) {
            throw new RegraNegocioException("A data de validade deve ser posterior à data de emissão.");
        }

        Documento docBase = null;
        if (documentoBaseId != null) {
            docBase = documentoRepository.findByIdAndEmpresaId(documentoBaseId, empresaId)
                    .orElseThrow(() -> new RecursoNaoEncontradoException("Documento base não encontrado na empresa."));
        }

        boolean sigilo = tipo.isSigiloMedico();
        if (colab != null && (medicoId != null || Boolean.TRUE.equals(requerAssinaturaMedica)) && !sigilo) {
            throw new RegraNegocioException(
                    "Para direcionar documento vinculado ao colaborador para assinatura médica, o tipo de documento deve possuir a definição de sigilo médico habilitada (RNF14).");
        }

        Usuario medicoResponsavel = null;
        if (medicoId != null) {
            medicoResponsavel = usuarioRepository.findByIdAndEmpresaId(medicoId, empresaSstId)
                    .or(() -> usuarioRepository.findByIdAndEmpresaId(medicoId, empresaId))
                    .orElseThrow(() -> new RecursoNaoEncontradoException("Médico responsável não encontrado na empresa SST."));
            AssinaturaMedica.atribuidaA(medicoResponsavel, empresaId, empresaSstId);
        }

        Usuario autor = usuarioRepository.findById(TenantContext.exigirUsuario().getId())
                .orElseThrow(() -> new RecursoNaoEncontradoException("Usuário não encontrado."));

        Usuario especialistaResp = null;
        if (autor.getPerfil() == Perfil.ESPECIALISTA_SST) {
            especialistaResp = autor;
        } else if (especialistaId != null) {
            especialistaResp = usuarioRepository.findByIdAndEmpresaId(especialistaId, empresaSstId)
                    .or(() -> usuarioRepository.findByIdAndEmpresaId(especialistaId, empresaId))
                    .filter(u -> u.getPerfil() == Perfil.ESPECIALISTA_SST && u.isAtivo())
                    .orElseThrow(() -> new RecursoNaoEncontradoException("Especialista em SST responsável não encontrado."));
        }

        int proximaVersao = documentoRepository
                .findTopByEmpresaIdAndTipoDocumentoIdOrderByVersaoDesc(empresaId, tipo.getId())
                .map(d -> d.getVersao() + 1)
                .orElse(1);

        ArquivoPdf pdf = arquivoStorageService.armazenarPdf(arquivo, empresaId);
        StatusValidade statusVal = ValidadeCalculator.classificar(validadeFinal, hoje);

        Documento d = new Documento();
        d.setEmpresaId(empresaId);
        d.setTipoDocumento(tipo);
        d.setDocumentoBase(docBase);
        d.setColaborador(colab);
        d.setMedicoResponsavel(medicoResponsavel);
        d.setEspecialistaResponsavel(especialistaResp);
        d.setSigiloMedico(sigilo);
        d.setValidadoSst(true);
        if (autor.getPerfil() == Perfil.ESPECIALISTA_SST) {
            d.setValidadoPor(autor);
            d.setValidadoEm(OffsetDateTime.now());
        }
        d.setTitulo(titulo.trim());
        d.setDescricao(descricao != null && !descricao.isBlank() ? descricao.trim() : null);
        d.setVersao(proximaVersao);
        d.setDataEmissao(emissaoFinal);
        d.setDataValidade(validadeFinal);
        d.setStatusValidade(statusVal);
        d.setArquivo(pdf);
        d.setEnviadoPor(autor);

        Documento salvo = documentoRepository.save(d);

        Map<String, Object> detalhes = new HashMap<>();
        detalhes.put("sigla", tipo.getSigla());
        detalhes.put("titulo", salvo.getTitulo());
        detalhes.put("versao", salvo.getVersao());
        detalhes.put("dataValidade", salvo.getDataValidade().toString());
        detalhes.put("arquivo", pdf.getNome());
        detalhes.put("sigiloMedico", sigilo);
        if (colab != null) {
            detalhes.put("colaboradorId", colab.getId());
        }
        auditoriaService.registrar("CRIAR_DOCUMENTO", "documentos", salvo.getId(), empresaId, detalhes);

        if (sigilo) {
            String tituloSig = "Documento médico sigiloso direcionado: " + salvo.getTitulo();
            String msgSig = "O documento " + tipo.getSigla() + " (" + salvo.getTitulo()
                    + ") com sigilo médico foi registrado e direcionado para análise médica.";
            if (medicoResponsavel != null) {
                notificacaoService.notificarUsuario(medicoResponsavel,
                        TipoNotificacao.LAUDO_PENDENTE_ASSINATURA, tituloSig, msgSig, null, salvo, null, null);
            } else {
                notificacaoService.notificarPerfisDaEmpresa(empresaSstId, Set.of(Perfil.MEDICO_TRABALHO),
                        TipoNotificacao.LAUDO_PENDENTE_ASSINATURA, tituloSig, msgSig, null, salvo, null, null);
            }
            return paraResposta(salvo, hoje, true);
        }

        if (autor.getPerfil() == Perfil.RH_EMPRESA
                && ("PGR".equalsIgnoreCase(tipo.getSigla()) || "PCMSO".equalsIgnoreCase(tipo.getSigla()))) {
            String tSst = "Novo " + tipo.getSigla() + " enviado pelo RH para validação";
            String mSst = "O RH enviou o documento " + tipo.getSigla() + " ('" + salvo.getTitulo()
                    + "', v" + salvo.getVersao() + ") para validação técnica do Especialista em SST.";
            if (especialistaResp != null) {
                notificacaoService.notificarUsuario(especialistaResp,
                        TipoNotificacao.PREVENTIVO, tSst, mSst, null, salvo, null, null);
            } else {
                notificacaoService.notificarPerfisDaEmpresa(empresaSstId, Set.of(Perfil.ESPECIALISTA_SST),
                        TipoNotificacao.PREVENTIVO, tSst, mSst, null, salvo, null, null);
            }
        }

        List<Usuario> responsaveis = new ArrayList<>(
                usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(empresaId, Set.of(Perfil.RH_EMPRESA)));
        if (especialistaResp != null && especialistaResp.isAtivo()) {
            responsaveis.add(especialistaResp);
        } else {
            responsaveis.addAll(usuarioRepository.findByEmpresaIdAndPerfilInAndAtivoTrue(
                    empresaSstId, Set.of(Perfil.ESPECIALISTA_SST)));
        }

        String empresaNome = empresaRepository.findById(empresaId)
                .map(emp -> emp.getNomeFantasia() != null && !emp.getNomeFantasia().isBlank()
                        ? emp.getNomeFantasia()
                        : emp.getRazaoSocial())
                .orElse("Empresa #" + empresaId);

        if (statusVal == StatusValidade.VENCIDO) {
            String t = "Documento SST cadastrado já vencido: " + tipo.getSigla() + " (" + empresaNome + ")";
            String msg = "O documento " + tipo.getSigla() + " (" + salvo.getTitulo()
                    + ", versão " + salvo.getVersao() + ") da empresa " + empresaNome
                    + " foi registrado com data de validade " + salvo.getDataValidade() + ", encontrando-se vencido.";
            for (Usuario resp : responsaveis) {
                notificacaoService.registrarAlertaDocumento(resp, salvo, 0, hoje, t, msg);
            }
        } else if (statusVal == StatusValidade.PROXIMO_VENCIMENTO
                || ValidadeCalculator.dentroDeUmMes(validadeFinal, hoje)) {
            // RF12: dispara alerta preventivo imediato caso já nasça dentro da janela de 1 mês
            long dias = ValidadeCalculator.diasParaVencer(validadeFinal, hoje);
            int marco = dias <= 7 ? 7 : (dias <= 14 ? 14 : (dias <= 15 ? 15 : 30));
            String t = "Alerta (" + (marco == 30 ? "1 mês" : dias + " dia(s)")
                    + ") - Documento SST próximo do vencimento: " + tipo.getSigla() + " (" + empresaNome + ")";
            String msg = "O documento " + tipo.getSigla() + " (" + salvo.getTitulo() + ", v" + salvo.getVersao()
                    + ") da empresa " + empresaNome + " vencerá em " + salvo.getDataValidade()
                    + " (faltam " + dias + " dia(s)).";
            for (Usuario resp : responsaveis) {
                notificacaoService.registrarAlertaDocumento(resp, salvo, marco, hoje, t, msg);
            }
        }

        return paraResposta(salvo, hoje, true);
    }

    @Transactional
    public DocumentoResponse validar(Long id) {
        Documento d = buscarDoTenant(id);
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        if (!podeAcessarDocumento(d, atual)) {
            throw new AccessDeniedException(
                    "Acesso negado: documento protegido por sigilo médico ou fora da sua responsabilidade.");
        }
        Usuario especialista = usuarioRepository.findById(atual.getId())
                .orElseThrow(() -> new RecursoNaoEncontradoException("Usuário não encontrado."));
        d.setValidadoSst(true);
        if (d.getEspecialistaResponsavel() == null) {
            d.setEspecialistaResponsavel(especialista);
        }
        d.setValidadoPor(especialista);
        d.setValidadoEm(OffsetDateTime.now());
        auditoriaService.registrar("VALIDAR_DOCUMENTO", "documentos", d.getId(), d.getEmpresaId(),
                Map.of("sigla", d.getTipoDocumento().getSigla(), "titulo", d.getTitulo()));
        LocalDate hoje = LocalDate.now();
        return paraResposta(d, hoje, true);
    }

    @Transactional
    public void excluir(Long id) {
        Documento d = buscarDoTenant(id);
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        boolean ehMedicoResponsavel = d.isSigiloMedico()
                && d.getColaborador() != null
                && d.getMedicoResponsavel() != null
                && d.getMedicoResponsavel().getId().equals(atual.getId());
        if (!ehMedicoResponsavel) {
            throw new AccessDeniedException(
                    "Somente o Médico do Trabalho responsável pode excluir documentos médicos sigilosos de colaboradores.");
        }
        ArquivoPdf arquivo = d.getArquivo();
        documentoRepository.delete(d);
        documentoRepository.flush();
        arquivoStorageService.removerArquivoSeExistir(arquivo);
        auditoriaService.registrar("EXCLUIR_DOCUMENTO", "documentos", id, d.getEmpresaId(),
                Map.of("titulo", d.getTitulo(), "sigiloMedico", true));
    }

    @Transactional
    public ArquivoStorageService.PdfCarregado baixarArquivo(Long id) {
        Documento d = buscarDoTenant(id);
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        if (!podeAcessarDocumento(d, atual)) {
            throw new AccessDeniedException(
                    "Acesso negado: documento protegido por sigilo médico ou fora da sua responsabilidade.");
        }
        ArquivoStorageService.PdfCarregado pdf = arquivoStorageService.carregarPdf(d.getArquivo());
        auditoriaService.registrar("EXPORTAR_DOCUMENTO", "documentos", d.getId(), d.getEmpresaId(),
                Map.of("titulo", d.getTitulo(), "arquivo", d.getArquivo().getNome()));
        return pdf;
    }

    public static boolean podeAcessarDocumento(Documento d, UsuarioPrincipal atual) {
        if (atual == null) {
            return false;
        }
        Perfil perfil = atual.getPerfil();
        if (perfil == Perfil.MEDICO_TRABALHO) {
            return d.getMedicoResponsavel() != null && d.getMedicoResponsavel().getId().equals(atual.getId());
        }
        if (perfil == Perfil.ESPECIALISTA_SST) {
            if (d.isSigiloMedico()) {
                return false;
            }
            if (d.getEspecialistaResponsavel() != null) {
                return d.getEspecialistaResponsavel().getId().equals(atual.getId());
            }
            if (d.getEnviadoPor() != null && d.getEnviadoPor().getId().equals(atual.getId())) {
                return true;
            }
            return !d.isValidadoSst()
                    || (d.getEnviadoPor() != null && d.getEnviadoPor().getPerfil() == Perfil.RH_EMPRESA);
        }
        if (perfil == Perfil.RH_EMPRESA || perfil == Perfil.ADMIN_EMPRESA) {
            return !d.isSigiloMedico();
        }
        return false;
    }

    public Documento buscarDoTenant(Long id) {
        Documento d = documentoRepository.findById(id)
                .orElseThrow(() -> new RecursoNaoEncontradoException("Documento não encontrado."));
        if (TenantContext.isAdministrador()) {
            return d;
        }
        TenantContext.exigirMesmaEmpresa(d.getEmpresaId());
        return d;
    }

    public static Map<Long, Integer> calcularMaiorVersaoPorTipo(List<Documento> docs) {
        Map<Long, Integer> mapa = new HashMap<>();
        for (Documento d : docs) {
            Long tipoId = d.getTipoDocumento().getId();
            mapa.merge(tipoId, d.getVersao(), Math::max);
        }
        return mapa;
    }

    public static Map<String, Integer> calcularMaiorVersaoPorEmpresaETipo(List<Documento> docs) {
        Map<String, Integer> mapa = new HashMap<>();
        for (Documento d : docs) {
            mapa.merge(chaveEmpresaTipo(d), d.getVersao(), Math::max);
        }
        return mapa;
    }

    public static String chaveEmpresaTipo(Documento d) {
        return d.getEmpresaId() + ":" + d.getTipoDocumento().getId();
    }

    public static DocumentoResponse paraResposta(Documento d, LocalDate hoje, boolean vigente) {
        return new DocumentoResponse(
                d.getId(),
                d.getTipoDocumento().getId(),
                d.getTipoDocumento().getSigla(),
                d.getTipoDocumento().getNome(),
                d.getTitulo(),
                d.getDescricao(),
                d.getVersao(),
                d.getDataEmissao(),
                d.getDataValidade(),
                ValidadeCalculator.diasParaVencer(d.getDataValidade(), hoje),
                d.getStatusValidade(),
                d.getDocumentoBase() != null ? d.getDocumentoBase().getId() : null,
                d.getDocumentoBase() != null ? d.getDocumentoBase().getTitulo() : null,
                d.getArquivo() != null ? d.getArquivo().getNome() : null,
                d.getEnviadoPor() != null ? d.getEnviadoPor().getNome() : null,
                d.getCriadoEm(),
                vigente,
                d.isSigiloMedico(),
                d.getColaborador() != null ? d.getColaborador().getId() : null,
                d.getColaborador() != null ? d.getColaborador().getNome() : null,
                d.getMedicoResponsavel() != null ? d.getMedicoResponsavel().getId() : null,
                d.getMedicoResponsavel() != null ? d.getMedicoResponsavel().getNome() : null,
                d.isValidadoSst());
    }
}
