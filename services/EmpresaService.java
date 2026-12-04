package br.com.saluris.service;

import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.stream.Collectors;

import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Sort;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import br.com.saluris.domain.entity.Empresa;
import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.domain.enums.PorteEmpresa;
import br.com.saluris.domain.enums.TipoEmpresa;
import br.com.saluris.exception.ConflitoException;
import br.com.saluris.exception.RecursoNaoEncontradoException;
import br.com.saluris.exception.RegraNegocioException;
import br.com.saluris.repository.EmpresaRepository;
import br.com.saluris.repository.UsuarioRepository;
import br.com.saluris.security.UsuarioPrincipal;
import br.com.saluris.shared.validation.Cnpj;
import br.com.saluris.shared.validation.DocumentosBr;
import br.com.saluris.tenant.TenantContext;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

@Service
public class EmpresaService {

    public record EmpresaForm(
            @NotBlank(message = "Informe o CNPJ") @Cnpj String cnpj,
            @NotBlank(message = "Informe a razão social") @Size(max = 200) String razaoSocial,
            @Size(max = 200) String nomeFantasia,
            @NotBlank(message = "Informe o setor de atuação") @Size(max = 150) String setorAtuacao,
            @NotNull(message = "Informe o porte da empresa") PorteEmpresa porte,
            @Size(max = 150) String contatoNome,
            @NotBlank(message = "Informe o e-mail de contato") @Email @Size(max = 255) String emailContato,
            @Size(max = 20) String telefone,
            @Email(message = "E-mail do administrador da empresa inválido") @Size(max = 255) String adminEmail,
            @Size(max = 150) String adminNome,
            Boolean adminAtivo,
            Boolean redefinirSenhaAdmin) {

        public EmpresaForm(String cnpj, String razaoSocial, String nomeFantasia, String setorAtuacao,
                PorteEmpresa porte, String contatoNome, String emailContato, String telefone) {
            this(cnpj, razaoSocial, nomeFantasia, setorAtuacao, porte, contatoNome, emailContato, telefone,
                    null, null, null, null);
        }

        public EmpresaForm(String cnpj, String razaoSocial, String nomeFantasia, String setorAtuacao,
                PorteEmpresa porte, String contatoNome, String emailContato, String telefone,
                String adminEmail, String adminNome) {
            this(cnpj, razaoSocial, nomeFantasia, setorAtuacao, porte, contatoNome, emailContato, telefone,
                    adminEmail, adminNome, null, null);
        }
    }

    public record EmpresaResponse(
            Long id,
            String cnpj,
            String razaoSocial,
            String nomeFantasia,
            String setorAtuacao,
            PorteEmpresa porte,
            String contatoNome,
            String emailContato,
            String telefone,
            boolean ativa,
            Long adminUsuarioId,
            String adminEmail,
            String adminNome,
            Boolean adminAtivo,
            String adminSenhaTemporaria,
            TipoEmpresa tipo,
            Long empresaSstId) {

        public EmpresaResponse(Long id, String cnpj, String razaoSocial, String nomeFantasia, String setorAtuacao,
                PorteEmpresa porte, String contatoNome, String emailContato, String telefone, boolean ativa) {
            this(id, cnpj, razaoSocial, nomeFantasia, setorAtuacao, porte, contatoNome, emailContato, telefone, ativa,
                    null, null, null, null, null, null, null);
        }

        public EmpresaResponse(Long id, String cnpj, String razaoSocial, String nomeFantasia, String setorAtuacao,
                PorteEmpresa porte, String contatoNome, String emailContato, String telefone, boolean ativa,
                String adminEmail, String adminNome, String adminSenhaTemporaria) {
            this(id, cnpj, razaoSocial, nomeFantasia, setorAtuacao, porte, contatoNome, emailContato, telefone, ativa,
                    null, adminEmail, adminNome, null, adminSenhaTemporaria, null, null);
        }

        public EmpresaResponse(Long id, String cnpj, String razaoSocial, String nomeFantasia, String setorAtuacao,
                PorteEmpresa porte, String contatoNome, String emailContato, String telefone, boolean ativa,
                Long adminUsuarioId, String adminEmail, String adminNome, Boolean adminAtivo,
                String adminSenhaTemporaria) {
            this(id, cnpj, razaoSocial, nomeFantasia, setorAtuacao, porte, contatoNome, emailContato, telefone, ativa,
                    adminUsuarioId, adminEmail, adminNome, adminAtivo, adminSenhaTemporaria, null, null);
        }
    }

    private record AdminSyncResult(Usuario admin, String senhaTemporaria) {
    }

    private final EmpresaRepository empresaRepository;
    private final UsuarioRepository usuarioRepository;
    private final PasswordEncoder passwordEncoder;
    private final EmailService emailService;
    private final AuditoriaService auditoriaService;

    public EmpresaService(EmpresaRepository empresaRepository,
            UsuarioRepository usuarioRepository,
            PasswordEncoder passwordEncoder,
            EmailService emailService,
            AuditoriaService auditoriaService) {
        this.empresaRepository = empresaRepository;
        this.usuarioRepository = usuarioRepository;
        this.passwordEncoder = passwordEncoder;
        this.emailService = emailService;
        this.auditoriaService = auditoriaService;
    }

    @Transactional(readOnly = true)
    public List<EmpresaResponse> listar() {
        UsuarioPrincipal atual = TenantContext.exigirUsuario();
        List<Empresa> lista;
        if (atual.isAdministrador()) {
            lista = empresaRepository.findAll(Sort.by(Sort.Direction.ASC, "razaoSocial"));
        } else if (atual.isUsuarioSst()) {
            lista = empresaRepository.findByEmpresaSstIdOrderByRazaoSocialAsc(atual.getEmpresaSstId());
        } else {
            lista = empresaRepository.findById(atual.getEmpresaId()).map(List::of).orElse(List.of());
        }
        Map<Long, Usuario> representantes = carregarRepresentantesVisiveis();
        return lista.stream()
                .map(e -> paraResposta(e, representantes.get(e.getId()), null))
                .toList();
    }

    @Transactional(readOnly = true)
    public EmpresaResponse buscar(Long id) {
        Empresa e = buscarEntidade(id);
        Usuario principal = podeVerContaPrincipal()
                ? usuarioRepository.findFirstByEmpresaIdAndPerfilOrderByIdAsc(e.getId(), perfilPrincipalPara(e))
                        .orElse(null)
                : null;
        return paraResposta(e, principal, null);
    }

    @Transactional
    public EmpresaResponse criar(EmpresaForm form) {
        String cnpj = DocumentosBr.somenteDigitos(form.cnpj());
        if (empresaRepository.existsByCnpj(cnpj)) {
            throw new ConflitoException("Já existe uma empresa cadastrada com este CNPJ.");
        }
        boolean ehAdminSst = TenantContext.isAdminEmpresa();
        if (!TenantContext.isAdministrador() && !ehAdminSst) {
            throw new AccessDeniedException("Sem permissão para cadastrar empresas.");
        }
        if (form.adminEmail() == null || form.adminEmail().isBlank()) {
            throw new RegraNegocioException(ehAdminSst
                    ? "Informe o e-mail do representante de RH da Empresa Cliente."
                    : "Informe o e-mail da Conta Principal (Administrador da Empresa de SST).");
        }
        String adminEmail = form.adminEmail().trim().toLowerCase(Locale.ROOT);
        if (usuarioRepository.existsGlobalByEmailIgnoreCase(adminEmail)) {
            throw new ConflitoException("Já existe um usuário cadastrado com este e-mail.");
        }

        Empresa e = new Empresa();
        preencher(e, form, cnpj);
        if (ehAdminSst) {
            e.setTipo(TipoEmpresa.CLIENTE);
            e.setEmpresaSstId(TenantContext.exigirEmpresaPropriaId());
        } else {
            e.setTipo(TipoEmpresa.SST);
            e.setEmpresaSstId(null);
        }
        Empresa salva = empresaRepository.save(e);

        Perfil perfilConta = ehAdminSst ? Perfil.RH_EMPRESA : Perfil.ADMIN_EMPRESA;
        String adminNome = resolverNomeAdminEmpresa(form.adminNome(), salva, ehAdminSst);
        String senhaTemporaria = UsuarioService.gerarSenhaTemporaria();
        Usuario responsavel = new Usuario();
        responsavel.setEmpresaId(salva.getId());
        responsavel.setNome(adminNome);
        responsavel.setEmail(adminEmail);
        responsavel.setPerfil(perfilConta);
        responsavel.setSenhaHash(passwordEncoder.encode(senhaTemporaria));
        responsavel.setDeveTrocarSenha(true);
        responsavel.setAtivo(form.adminAtivo() == null || form.adminAtivo());
        Usuario respSalvo = usuarioRepository.save(responsavel);

        auditoriaService.registrar("CRIAR_EMPRESA", "empresas", salva.getId(), salva.getId(),
                Map.of("cnpj", cnpj, "razaoSocial", salva.getRazaoSocial(),
                        "tipo", salva.getTipo().name(), "responsavelEmail", adminEmail));

        enfileirarEmailCredenciaisAdminEmpresa(respSalvo, salva, senhaTemporaria, true);

        return paraResposta(salva, respSalvo, senhaTemporaria);
    }

    @Transactional
    public EmpresaResponse atualizar(Long id, EmpresaForm form) {
        Empresa e = buscarEmpresaGerenciavel(id);
        String cnpj = DocumentosBr.somenteDigitos(form.cnpj());
        empresaRepository.findByCnpj(cnpj)
                .filter(outra -> !outra.getId().equals(id))
                .ifPresent(outra -> {
                    throw new ConflitoException("Já existe outra empresa cadastrada com este CNPJ.");
                });
        preencher(e, form, cnpj);

        AdminSyncResult sync = sincronizarAdminPrincipal(e, form);
        String adminEmailLog = sync.admin() != null ? sync.admin().getEmail() : "";
        auditoriaService.registrar("ATUALIZAR_EMPRESA", "empresas", e.getId(), e.getId(),
                Map.of("cnpj", cnpj, "razaoSocial", e.getRazaoSocial(), "responsavelEmail", adminEmailLog));
        return paraResposta(e, sync.admin(), sync.senhaTemporaria());
    }

    private AdminSyncResult sincronizarAdminPrincipal(Empresa e, EmpresaForm form) {
        Perfil perfilConta = perfilPrincipalPara(e);
        boolean ehCliente = e.getTipo() == TipoEmpresa.CLIENTE;
        Usuario adminAtual = usuarioRepository
                .findFirstByEmpresaIdAndPerfilOrderByIdAsc(e.getId(), perfilConta)
                .orElse(null);

        String novoEmail = (form.adminEmail() != null && !form.adminEmail().isBlank())
                ? form.adminEmail().trim().toLowerCase(Locale.ROOT)
                : null;

        if (adminAtual == null) {
            if (novoEmail == null) {
                return new AdminSyncResult(null, null);
            }
            if (usuarioRepository.existsGlobalByEmailIgnoreCase(novoEmail)) {
                throw new ConflitoException("Já existe um usuário cadastrado com este e-mail.");
            }
            String senhaTemporaria = UsuarioService.gerarSenhaTemporaria();
            Usuario novoAdmin = new Usuario();
            novoAdmin.setEmpresaId(e.getId());
            novoAdmin.setNome(resolverNomeAdminEmpresa(form.adminNome(), e, ehCliente));
            novoAdmin.setEmail(novoEmail);
            novoAdmin.setPerfil(perfilConta);
            novoAdmin.setSenhaHash(passwordEncoder.encode(senhaTemporaria));
            novoAdmin.setDeveTrocarSenha(true);
            novoAdmin.setAtivo(form.adminAtivo() == null || form.adminAtivo());
            Usuario salvo = usuarioRepository.save(novoAdmin);
            enfileirarEmailCredenciaisAdminEmpresa(salvo, e, senhaTemporaria, true);
            return new AdminSyncResult(salvo, senhaTemporaria);
        }

        if (form.adminEmail() != null && novoEmail == null) {
            throw new RegraNegocioException("Informe o e-mail do responsável da empresa.");
        }

        boolean emailAlterado = false;
        if (novoEmail != null) {
            final Long adminId = adminAtual.getId();
            if (usuarioRepository.existsGlobalByEmailIgnoreCaseAndIdNot(novoEmail, adminId)) {
                throw new ConflitoException("Já existe outro usuário cadastrado com este e-mail.");
            }
            emailAlterado = !novoEmail.equalsIgnoreCase(adminAtual.getEmail());
            adminAtual.setEmail(novoEmail);
        }

        if (form.adminNome() != null && !form.adminNome().isBlank()) {
            adminAtual.setNome(resolverNomeAdminEmpresa(form.adminNome(), e, ehCliente));
        }
        if (form.adminAtivo() != null) {
            adminAtual.setAtivo(form.adminAtivo());
        }

        String novaSenha = null;
        if (emailAlterado || Boolean.TRUE.equals(form.redefinirSenhaAdmin())) {
            novaSenha = UsuarioService.gerarSenhaTemporaria();
            adminAtual.setSenhaHash(passwordEncoder.encode(novaSenha));
            adminAtual.setDeveTrocarSenha(true);
            enfileirarEmailCredenciaisAdminEmpresa(adminAtual, e, novaSenha, false);
        }

        Usuario atualizado = usuarioRepository.save(adminAtual);
        return new AdminSyncResult(atualizado, novaSenha);
    }

    private void enfileirarEmailCredenciaisAdminEmpresa(Usuario adminSalvo, Empresa empresa,
            String senhaTemporaria, boolean criacaoInicial) {
        boolean ehCliente = empresa.getTipo() == TipoEmpresa.CLIENTE;
        String assunto = criacaoInicial
                ? (ehCliente ? "[Saluris IA] Acesso do RH da Empresa Cliente criado"
                        : "[Saluris IA] Conta Principal da Empresa SST criada")
                : "[Saluris IA] Credenciais de acesso atualizadas";
        String intro = ehCliente
                ? "A empresa cliente " + empresa.getRazaoSocial()
                        + " foi cadastrada no sistema Saluris IA com o seu acesso de RH.\n"
                : (criacaoInicial
                        ? "A empresa de SST " + empresa.getRazaoSocial()
                                + " foi cadastrada no sistema Saluris IA e vinculada ao seu e-mail como Conta Principal.\n"
                        : "Os dados ou credenciais da Conta Principal da empresa " + empresa.getRazaoSocial()
                                + " foram atualizados no sistema Saluris IA.\n");
        String corpoEmail = "Olá, " + adminSalvo.getNome() + "!\n\n"
                + intro
                + "E-mail de acesso: " + adminSalvo.getEmail() + "\n"
                + "Senha temporária: " + senhaTemporaria + "\n\n"
                + "No primeiro acesso você deverá definir uma senha definitiva.";
        emailService.enfileirar(null, adminSalvo.getEmail(), assunto, corpoEmail, true);
    }

    @Transactional
    public EmpresaResponse alterarAtiva(Long id, boolean ativa) {
        Empresa e = buscarEmpresaGerenciavel(id);
        e.setAtiva(ativa);
        auditoriaService.registrar(ativa ? "ATIVAR_EMPRESA" : "DESATIVAR_EMPRESA", "empresas", e.getId(), e.getId(),
                Map.of("ativa", ativa));
        return buscar(e.getId());
    }

    @Transactional
    public void excluir(Long id) {
        Empresa e = buscarEmpresaGerenciavel(id);
        String cnpj = e.getCnpj();
        String razaoSocial = e.getRazaoSocial();
        try {
            if (e.getTipo() == TipoEmpresa.SST && !empresaRepository.findIdsByEmpresaSstId(e.getId()).isEmpty()) {
                throw new RegraNegocioException(
                        "Não é possível excluir uma Empresa de SST que possui empresas clientes vinculadas.");
            }
            List<Usuario> usuariosDaEmpresa = usuarioRepository.filtrar(e.getId(), null);
            boolean possuiOperacionais = e.getTipo() == TipoEmpresa.SST
                    && usuariosDaEmpresa.stream().anyMatch(u -> u.getPerfil().isOperacionalEmpresa());
            if (possuiOperacionais) {
                throw new RegraNegocioException(
                        "Não é possível excluir a empresa porque ela possui usuários operacionais vinculados. Desative a empresa para preservar o histórico legal.");
            }
            if (!usuariosDaEmpresa.isEmpty()) {
                usuarioRepository.deleteAll(usuariosDaEmpresa);
                usuarioRepository.flush();
            }
            empresaRepository.delete(e);
            empresaRepository.flush();
            auditoriaService.registrar("EXCLUIR_EMPRESA", "empresas", id, null,
                    Map.of("cnpj", cnpj, "razaoSocial", razaoSocial));
        } catch (DataIntegrityViolationException ex) {
            throw new RegraNegocioException(
                    "Não é possível excluir a empresa porque existem colaboradores, exames, documentos ou laudos vinculados. Desative a empresa para manter a integridade legal.");
        }
    }

    private Empresa buscarEmpresaGerenciavel(Long id) {
        Empresa e = buscarEntidade(id);
        if (TenantContext.isAdministrador()) {
            return e;
        }
        if (TenantContext.isAdminEmpresa()) {
            Long minhaSstId = TenantContext.exigirEmpresaPropriaId();
            if (e.getTipo() != TipoEmpresa.CLIENTE || !Objects.equals(e.getEmpresaSstId(), minhaSstId)) {
                throw new AccessDeniedException(
                        "O Administrador da Empresa SST gerencia apenas as empresas clientes vinculadas à sua empresa.");
            }
            return e;
        }
        throw new AccessDeniedException("Sem permissão para gerenciar empresas.");
    }

    @Transactional(readOnly = true)
    public Empresa buscarEntidade(Long id) {
        List<Empresa> visiveis = empresaRepository.findAll();
        return visiveis.stream()
                .filter(e -> e.getId().equals(id))
                .findFirst()
                .orElseThrow(() -> new RecursoNaoEncontradoException("Empresa não encontrada."));
    }

    private Map<Long, Usuario> carregarRepresentantesVisiveis() {
        if (!podeVerContaPrincipal()) {
            return Map.of();
        }
        Map<Long, Usuario> mapa = usuarioRepository.findByPerfil(Perfil.ADMIN_EMPRESA).stream()
                .filter(u -> u.getEmpresaId() != null)
                .collect(Collectors.toMap(
                        Usuario::getEmpresaId,
                        u -> u,
                        (a, b) -> (a.getId() != null && b.getId() != null && a.getId() <= b.getId()) ? a : b));
        usuarioRepository.findByPerfil(Perfil.RH_EMPRESA).stream()
                .filter(u -> u.getEmpresaId() != null)
                .forEach(u -> mapa.putIfAbsent(u.getEmpresaId(), u));
        return mapa;
    }

    private static Perfil perfilPrincipalPara(Empresa e) {
        return e.getTipo() == TipoEmpresa.CLIENTE ? Perfil.RH_EMPRESA : Perfil.ADMIN_EMPRESA;
    }

    private static boolean podeVerContaPrincipal() {
        return TenantContext.isAdministrador() || TenantContext.isAdminEmpresa();
    }

    private static String resolverNomeAdminEmpresa(String informado, Empresa empresa, boolean ehCliente) {
        String prefixo = ehCliente ? "RH — " : "Admin — ";
        String base = (informado != null && !informado.isBlank())
                ? informado.trim()
                : prefixo + (empresa.getNomeFantasia() != null && !empresa.getNomeFantasia().isBlank()
                        ? empresa.getNomeFantasia()
                        : empresa.getRazaoSocial());
        return base.length() <= 150 ? base : base.substring(0, 150);
    }

    private static void preencher(Empresa e, EmpresaForm form, String cnpj) {
        e.setCnpj(cnpj);
        e.setRazaoSocial(form.razaoSocial().trim());
        e.setNomeFantasia(form.nomeFantasia() != null && !form.nomeFantasia().isBlank() ? form.nomeFantasia().trim() : null);
        e.setSetorAtuacao(form.setorAtuacao().trim());
        e.setPorte(form.porte());
        e.setContatoNome(form.contatoNome() != null && !form.contatoNome().isBlank() ? form.contatoNome().trim() : null);
        e.setEmailContato(form.emailContato().trim().toLowerCase());
        e.setTelefone(form.telefone() != null && !form.telefone().isBlank() ? form.telefone().trim() : null);
    }

    public static EmpresaResponse paraResposta(Empresa e) {
        return paraResposta(e, null, null);
    }

    public static EmpresaResponse paraResposta(Empresa e, Usuario adminPrincipal, String senhaTemporaria) {
        return new EmpresaResponse(
                e.getId(),
                e.getCnpj(),
                e.getRazaoSocial(),
                e.getNomeFantasia(),
                e.getSetorAtuacao(),
                e.getPorte(),
                e.getContatoNome(),
                e.getEmailContato(),
                e.getTelefone(),
                e.isAtiva(),
                adminPrincipal != null ? adminPrincipal.getId() : null,
                adminPrincipal != null ? adminPrincipal.getEmail() : null,
                adminPrincipal != null ? adminPrincipal.getNome() : null,
                adminPrincipal != null ? adminPrincipal.isAtivo() : null,
                senhaTemporaria,
                e.getTipo(),
                e.getEmpresaSstId());
    }
}
