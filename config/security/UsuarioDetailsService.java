package br.com.saluris.security;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.core.userdetails.UsernameNotFoundException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import br.com.saluris.domain.entity.Empresa;
import br.com.saluris.domain.entity.Usuario;
import br.com.saluris.domain.enums.TipoEmpresa;
import br.com.saluris.repository.EmpresaRepository;
import br.com.saluris.repository.UsuarioRepository;

@Service
public class UsuarioDetailsService implements UserDetailsService {

    private final UsuarioRepository usuarioRepository;
    private final EmpresaRepository empresaRepository;

    public UsuarioDetailsService(UsuarioRepository usuarioRepository, EmpresaRepository empresaRepository) {
        this.usuarioRepository = usuarioRepository;
        this.empresaRepository = empresaRepository;
    }

    @Override
    @Transactional(readOnly = true)
    public UsuarioPrincipal loadUserByUsername(String email) throws UsernameNotFoundException {
        Usuario usuario = usuarioRepository.findByEmailIgnoreCase(email == null ? "" : email.trim())
                .orElseThrow(() -> new UsernameNotFoundException("Usuário não encontrado"));
        return montar(usuario);
    }

    /**
     * Recarrega o usuário a cada requisição autenticada por JWT, garantindo que desativações de
     * usuário/empresa e mudanças de perfil tenham efeito imediato.
     */
    @Transactional(readOnly = true)
    public UsuarioPrincipal loadById(Long id) throws UsernameNotFoundException {
        Usuario usuario = usuarioRepository.findById(id)
                .orElseThrow(() -> new UsernameNotFoundException("Usuário não encontrado"));
        return montar(usuario);
    }

    private UsuarioPrincipal montar(Usuario usuario) {
        if (usuario.getEmpresaId() == null) {
            return UsuarioPrincipal.de(usuario, true, null, null, Set.of(), Set.of());
        }
        Empresa emp = empresaRepository.findById(usuario.getEmpresaId()).orElse(null);
        if (emp == null) {
            return UsuarioPrincipal.de(usuario, false, null, null, Set.of(), Set.of());
        }
        if (emp.getTipo() == TipoEmpresa.SST) {
            List<Long> clientes = empresaRepository.findIdsByEmpresaSstId(emp.getId());
            Set<Long> permitidas = new LinkedHashSet<>();
            permitidas.add(emp.getId());
            permitidas.addAll(clientes);
            return UsuarioPrincipal.de(
                    usuario,
                    emp.isAtiva(),
                    TipoEmpresa.SST,
                    emp.getId(),
                    Set.copyOf(permitidas),
                    Set.copyOf(clientes));
        }
        boolean sstAtiva = emp.getEmpresaSstId() == null
                || empresaRepository.findById(emp.getEmpresaSstId()).map(Empresa::isAtiva).orElse(false);
        Set<Long> propria = Set.of(emp.getId());
        return UsuarioPrincipal.de(
                usuario,
                emp.isAtiva() && sstAtiva,
                TipoEmpresa.CLIENTE,
                emp.getEmpresaSstId(),
                propria,
                propria);
    }
}
