package br.com.saluris.tenant;

import java.util.Optional;

import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.AuthenticationCredentialsNotFoundException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.exception.RegraNegocioException;
import br.com.saluris.security.UsuarioPrincipal;

/** Acesso ao usuário/tenant da requisição atual e regras de resolução de empresa. */
public final class TenantContext {

    private TenantContext() {
    }

    public static Optional<UsuarioPrincipal> usuarioAtual() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth != null && auth.isAuthenticated() && auth.getPrincipal() instanceof UsuarioPrincipal p) {
            return Optional.of(p);
        }
        return Optional.empty();
    }

    public static UsuarioPrincipal exigirUsuario() {
        return usuarioAtual().orElseThrow(
                () -> new AuthenticationCredentialsNotFoundException("Usuário não autenticado"));
    }

    public static boolean isAdministrador() {
        return usuarioAtual().map(UsuarioPrincipal::isAdministrador).orElse(false);
    }

    public static boolean isAdminEmpresa() {
        return usuarioAtual().map(UsuarioPrincipal::isAdminEmpresa).orElse(false);
    }

    public static boolean isUsuarioSst() {
        return usuarioAtual().map(UsuarioPrincipal::isUsuarioSst).orElse(false);
    }

    public static boolean isEspecialista() {
        return usuarioAtual().map(u -> u.getPerfil() == Perfil.ESPECIALISTA_SST).orElse(false);
    }

    public static boolean isMedico() {
        return usuarioAtual().map(u -> u.getPerfil() == Perfil.MEDICO_TRABALHO).orElse(false);
    }

    public static boolean isRh() {
        return usuarioAtual().map(u -> u.getPerfil() == Perfil.RH_EMPRESA).orElse(false);
    }

    public static Long exigirEmpresaId() {
        UsuarioPrincipal usuario = exigirUsuario();
        if (usuario.isAdministrador() || usuario.getEmpresaId() == null) {
            throw new RegraNegocioException("Esta operação exige usuário vinculado a uma empresa.");
        }
        return usuario.getEmpresaId();
    }

    public static Long exigirEmpresaPropriaId() {
        return exigirEmpresaId();
    }

    /**
     * Resolve a empresa em que a operação deve ocorrer:
     * <ul>
     *   <li>ADMINISTRADOR: exige {@code solicitada}.</li>
     *   <li>RH_EMPRESA: sempre a própria empresa cliente.</li>
     *   <li>Usuários da Empresa SST: aceita {@code solicitada} se estiver no conjunto permitido;
     *       se omitida, usa a única empresa cliente vinculada (ou a própria SST se não houver cliente).</li>
     * </ul>
     */
    public static Long resolverEmpresaId(Long solicitada) {
        UsuarioPrincipal usuario = exigirUsuario();
        if (usuario.isAdministrador()) {
            if (solicitada == null) {
                throw new RegraNegocioException("Informe a empresa.");
            }
            return solicitada;
        }
        if (usuario.isUsuarioSst()) {
            if (solicitada != null) {
                if (!usuario.podeAcessarEmpresa(solicitada)) {
                    throw new AccessDeniedException("Acesso negado a dados de outra empresa.");
                }
                return solicitada;
            }
            if (usuario.getEmpresasClientesPermitidas().size() == 1) {
                return usuario.getEmpresasClientesPermitidas().iterator().next();
            }
            if (usuario.getEmpresasClientesPermitidas().isEmpty()) {
                return usuario.getEmpresaId();
            }
            throw new RegraNegocioException("Informe a empresa cliente para esta operação.");
        }
        if (solicitada != null && !solicitada.equals(usuario.getEmpresaId())) {
            throw new AccessDeniedException("Acesso negado a dados de outra empresa.");
        }
        return usuario.getEmpresaId();
    }

    /**
     * Resolve a empresa em consultas de listagem/dashboard:
     * para ADMINISTRADOR ou usuário SST permite {@code null} (todas as empresas sob seu escopo),
     * ou uma empresa específica permitida; para RH_EMPRESA retorna sempre a própria empresa.
     */
    public static Long resolverEmpresaIdOpcional(Long solicitada) {
        UsuarioPrincipal usuario = exigirUsuario();
        if (usuario.isAdministrador()) {
            return solicitada;
        }
        if (usuario.isUsuarioSst()) {
            if (solicitada != null && !usuario.podeAcessarEmpresa(solicitada)) {
                throw new AccessDeniedException("Acesso negado a dados de outra empresa.");
            }
            return solicitada;
        }
        if (solicitada != null && !solicitada.equals(usuario.getEmpresaId())) {
            throw new AccessDeniedException("Acesso negado a dados de outra empresa.");
        }
        return usuario.getEmpresaId();
    }

    /** Garante que um registro já carregado pertence a uma empresa acessível pelo usuário. */
    public static void exigirMesmaEmpresa(Long empresaIdDoRegistro) {
        UsuarioPrincipal usuario = exigirUsuario();
        if (!usuario.isAdministrador() && !usuario.podeAcessarEmpresa(empresaIdDoRegistro)) {
            throw new AccessDeniedException("Acesso negado a dados de outra empresa.");
        }
    }
}
