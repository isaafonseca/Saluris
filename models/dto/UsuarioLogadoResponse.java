package br.com.saluris.auth.dto;

import br.com.saluris.domain.enums.Perfil;
import br.com.saluris.domain.enums.TipoEmpresa;

/** Dados do usuário logado (sem informações sensíveis). */
public record UsuarioLogadoResponse(
        Long id,
        String nome,
        String email,
        Perfil perfil,
        Long empresaId,
        String empresaNome,
        boolean deveTrocarSenha,
        String crm,
        String crmUf,
        TipoEmpresa tipoEmpresa,
        Long empresaSstId) {

    public UsuarioLogadoResponse(Long id, String nome, String email, Perfil perfil, Long empresaId,
            String empresaNome, boolean deveTrocarSenha, String crm, String crmUf) {
        this(id, nome, email, perfil, empresaId, empresaNome, deveTrocarSenha, crm, crmUf, null, empresaId);
    }
}
