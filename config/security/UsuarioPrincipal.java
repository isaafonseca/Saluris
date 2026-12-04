package br.com.saluris.security;

import java.util.Collection;
import java.util.List;
import java.util.Set;

import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.userdetails.UserDetails;

import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.domain.enums.TipoEmpresa;
import lombok.AllArgsConstructor;
import lombok.Getter;

/**
 * Usuário autenticado. Carrega o {@code empresaId} (tenant), o tipo de empresa ({@code SST} ou {@code CLIENTE}),
 * o {@code empresaSstId} e o conjunto de empresas permitidas no isolamento multi-tenant.
 */
@Getter
@AllArgsConstructor
public class UsuarioPrincipal implements UserDetails {

    private final Long id;
    private final String nome;
    private final String email;
    private final String senhaHash;
    private final Perfil perfil;
    /** {@code null} apenas para o ADMINISTRADOR (T.I. da plataforma). */
    private final Long empresaId;
    private final boolean ativo;
    private final boolean empresaAtiva;
    private final boolean deveTrocarSenha;
    private final TipoEmpresa tipoEmpresa;
    private final Long empresaSstId;
    private final Set<Long> empresasPermitidas;
    private final Set<Long> empresasClientesPermitidas;

    /** Construtor retrocompatível para testes unitários. */
    public UsuarioPrincipal(Long id, String nome, String email, String senhaHash, Perfil perfil,
            Long empresaId, boolean ativo, boolean empresaAtiva, boolean deveTrocarSenha) {
        this(id, nome, email, senhaHash, perfil, empresaId, ativo, empresaAtiva, deveTrocarSenha,
                null, empresaId,
                empresaId != null ? Set.of(empresaId) : Set.of(),
                empresaId != null ? Set.of(empresaId) : Set.of());
    }

    public static UsuarioPrincipal de(Usuario u, boolean empresaAtiva) {
        Long empId = u.getEmpresaId();
        Set<Long> set = empId != null ? Set.of(empId) : Set.of();
        return new UsuarioPrincipal(u.getId(), u.getNome(), u.getEmail(), u.getSenhaHash(), u.getPerfil(),
                empId, u.isAtivo(), empresaAtiva, u.isDeveTrocarSenha(), null, empId, set, set);
    }

    public static UsuarioPrincipal de(Usuario u, boolean empresaAtiva, TipoEmpresa tipoEmpresa,
            Long empresaSstId, Set<Long> empresasPermitidas, Set<Long> empresasClientesPermitidas) {
        return new UsuarioPrincipal(u.getId(), u.getNome(), u.getEmail(), u.getSenhaHash(), u.getPerfil(),
                u.getEmpresaId(), u.isAtivo(), empresaAtiva, u.isDeveTrocarSenha(),
                tipoEmpresa, empresaSstId,
                empresasPermitidas != null ? empresasPermitidas : Set.of(),
                empresasClientesPermitidas != null ? empresasClientesPermitidas : Set.of());
    }

    public boolean isAdministrador() {
        return perfil == Perfil.ADMINISTRADOR;
    }

    public boolean isAdminEmpresa() {
        return perfil == Perfil.ADMIN_EMPRESA;
    }

    public boolean isUsuarioSst() {
        return perfil == Perfil.ADMIN_EMPRESA || perfil == Perfil.ESPECIALISTA_SST || perfil == Perfil.MEDICO_TRABALHO;
    }

    public boolean isRhCliente() {
        return perfil == Perfil.RH_EMPRESA;
    }

    public boolean podeAcessarEmpresa(Long targetEmpresaId) {
        return targetEmpresaId != null && empresasPermitidas.contains(targetEmpresaId);
    }

    public boolean podeAcessarEmpresaCliente(Long targetEmpresaId) {
        return targetEmpresaId != null && empresasClientesPermitidas.contains(targetEmpresaId);
    }

    @Override
    public Collection<? extends GrantedAuthority> getAuthorities() {
        return List.of(new SimpleGrantedAuthority(perfil.role()));
    }

    @Override
    public String getPassword() {
        return senhaHash;
    }

    @Override
    public String getUsername() {
        return email;
    }

    /** Usuários de uma empresa desativada ficam bloqueados. */
    @Override
    public boolean isAccountNonLocked() {
        return empresaAtiva;
    }

    @Override
    public boolean isEnabled() {
        return ativo;
    }
}
