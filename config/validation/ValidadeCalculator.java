package br.com.saluris.shared.util;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

import br.com.saluris.domain.enums.StatusValidade;

/**
 * Cálculo de dias restantes, classificação de status de validade (RN08 / RF31-RF34)
 * e marcos de alerta (30, 15, 14 [duas semanas], 7 e 0 dias).
 */
public final class ValidadeCalculator {

    private ValidadeCalculator() {
    }

    public static long diasParaVencer(LocalDate dataVencimento, LocalDate hoje) {
        return ChronoUnit.DAYS.between(hoje, dataVencimento);
    }

    /** Data a partir da qual falta 1 mês para o vencimento. */
    public static LocalDate inicioJanelaUmMes(LocalDate dataVencimento) {
        return dataVencimento != null ? dataVencimento.minusMonths(1) : null;
    }

    /** Retorna true quando hoje já está a 1 mês ou menos do vencimento (incluindo já vencidos). */
    public static boolean dentroDeUmMes(LocalDate dataVencimento, LocalDate hoje) {
        LocalDate inicio = inicioJanelaUmMes(dataVencimento);
        return inicio != null && hoje != null && !hoje.isBefore(inicio);
    }

    public static StatusValidade classificar(LocalDate dataVencimento, LocalDate hoje) {
        long dias = diasParaVencer(dataVencimento, hoje);
        if (dias < 0) {
            return StatusValidade.VENCIDO;
        }
        if (dias <= 30) {
            return StatusValidade.PROXIMO_VENCIMENTO;
        }
        return StatusValidade.EM_DIA;
    }

    /**
     * Retorna o marco de alerta aplicável hoje ({@code 30}, {@code 15}, {@code 14} [duas semanas], {@code 7} para preventivo;
     * {@code 0} para urgência no 1º dia de atraso e a cada 7 dias subsequentes), ou {@code null} se não houver alerta hoje.
     */
    public static Integer marcoAlertaHoje(LocalDate dataVencimento, LocalDate hoje) {
        long dias = diasParaVencer(dataVencimento, hoje);
        if (dias == 30 || dias == 15 || dias == 14 || dias == 7) {
            return (int) dias;
        }
        if (dias < 0) {
            long atraso = -dias;
            if ((atraso - 1) % 7 == 0) {
                return 0;
            }
        }
        return null;
    }
}
