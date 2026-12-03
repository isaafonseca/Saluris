package br.com.saluris.security;

/**
 * Expressões SpEL para {@code @PreAuthorize}, evitando strings soltas nos controllers.
 * Ex.: {@code @PreAuthorize(Perfis.ADMIN)}.
 */
public final class Perfis {

    public static final String ADMIN = "hasRole('ADMINISTRADOR')";
    public static final String ADMIN_EMPRESA = "hasRole('ADMIN_EMPRESA')";
    public static final String GERENCIAR_USUARIOS = "hasAnyRole('ADMINISTRADOR','ADMIN_EMPRESA')";
    public static final String ESPECIALISTA = "hasRole('ESPECIALISTA_SST')";
    public static final String MEDICO = "hasRole('MEDICO_TRABALHO')";
    public static final String RH = "hasRole('RH_EMPRESA')";

    /** Especialista SST ou RH (ex.: documentos SST, Agente IA). */
    public static final String ESPECIALISTA_OU_RH = "hasAnyRole('ESPECIALISTA_SST','RH_EMPRESA')";

    /** Dashboard e relatórios de conformidade (Quadros 09 e 10). */
    public static final String CONFORMIDADE = "hasAnyRole('ESPECIALISTA_SST','RH_EMPRESA')";

    /** Dashboard e relatórios incluindo Administrador da Empresa (RF14, RF17). */
    public static final String CONFORMIDADE_E_ADMIN_EMPRESA = "hasAnyRole('ADMIN_EMPRESA','ESPECIALISTA_SST','RH_EMPRESA')";

    /** Perfis operacionais da empresa (exclui o Administrador de T.I.). */
    public static final String OPERACIONAL = "hasAnyRole('ESPECIALISTA_SST','MEDICO_TRABALHO','RH_EMPRESA')";

    /** Todos os perfis vinculados a uma empresa (exclui o Administrador de T.I.). */
    public static final String EMPRESA_USUARIOS = "hasAnyRole('ADMIN_EMPRESA','ESPECIALISTA_SST','MEDICO_TRABALHO','RH_EMPRESA')";

    /** Qualquer usuário autenticado. */
    public static final String AUTENTICADO = "isAuthenticated()";

    private Perfis() {
    }
}
