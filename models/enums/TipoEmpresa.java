package br.com.saluris.domain.enums;

/** Tipo de empresa na plataforma: prestadora de SST ou empresa cliente atendida. */
public enum TipoEmpresa {

    SST("Empresa de SST"),
    CLIENTE("Empresa Cliente");

    private final String rotulo;

    TipoEmpresa(String rotulo) {
        this.rotulo = rotulo;
    }

    public String getRotulo() {
        return rotulo;
    }
}
