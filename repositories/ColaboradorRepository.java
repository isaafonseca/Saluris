package br.com.saluris.repository;

import java.util.List;
import java.util.Optional;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import br.com.saluris.domain.entity.Colaborador;

public interface ColaboradorRepository extends JpaRepository<Colaborador, Long> {

    Optional<Colaborador> findByIdAndEmpresaId(Long id, Long empresaId);

    boolean existsByEmpresaIdAndCpf(Long empresaId, String cpf);

    Optional<Colaborador> findByEmpresaIdAndCpf(Long empresaId, String cpf);

    Page<Colaborador> findByEmpresaId(Long empresaId, Pageable pageable);

    @Query("""
            SELECT c FROM Colaborador c
            WHERE (:empresaId IS NULL OR c.empresaId = :empresaId)
              AND (LOWER(c.nome) LIKE LOWER(CONCAT('%', :busca, '%'))
                   OR (:buscaDigitos IS NOT NULL AND :buscaDigitos <> '' AND c.cpf LIKE CONCAT('%', :buscaDigitos, '%')))
            """)
    Page<Colaborador> buscarPorEmpresa(@Param("empresaId") Long empresaId,
            @Param("busca") String busca,
            @Param("buscaDigitos") String buscaDigitos,
            Pageable pageable);

    @Query("""
            SELECT DISTINCT c FROM Colaborador c
            WHERE (:empresaId IS NULL OR c.empresaId = :empresaId)
              AND (:busca IS NULL OR :busca = ''
                   OR LOWER(c.nome) LIKE LOWER(CONCAT('%', :busca, '%'))
                   OR (:buscaDigitos IS NOT NULL AND :buscaDigitos <> '' AND c.cpf LIKE CONCAT('%', :buscaDigitos, '%')))
              AND EXISTS (
                  SELECT 1 FROM Exame e
                  WHERE e.colaborador.id = c.id
                    AND (e.dataAgendada IS NOT NULL OR e.dataRealizacao IS NOT NULL
                         OR e.statusFluxo <> br.com.saluris.domain.enums.StatusFluxoExame.PENDENTE)
                    AND (:especialistaId IS NULL
                         OR e.especialistaResponsavel.id = :especialistaId
                         OR (e.matrizExame IS NOT NULL AND e.matrizExame.configuradoPor.id = :especialistaId)
                         OR EXISTS (SELECT 1 FROM Laudo l WHERE l.colaborador.id = c.id AND l.criadoPor.id = :especialistaId)
                         OR EXISTS (SELECT 1 FROM Documento d WHERE d.colaborador.id = c.id AND d.especialistaResponsavel.id = :especialistaId))
              )
            """)
    Page<Colaborador> buscarParaSst(@Param("empresaId") Long empresaId,
            @Param("busca") String busca,
            @Param("buscaDigitos") String buscaDigitos,
            @Param("especialistaId") Long especialistaId,
            Pageable pageable);

    @Query("""
            SELECT COUNT(e) > 0 FROM Exame e
            WHERE e.colaborador.id = :colaboradorId
              AND (e.dataAgendada IS NOT NULL OR e.dataRealizacao IS NOT NULL
                   OR e.statusFluxo <> br.com.saluris.domain.enums.StatusFluxoExame.PENDENTE)
              AND (:especialistaId IS NULL
                   OR e.especialistaResponsavel.id = :especialistaId
                   OR (e.matrizExame IS NOT NULL AND e.matrizExame.configuradoPor.id = :especialistaId)
                   OR EXISTS (SELECT 1 FROM Laudo l WHERE l.colaborador.id = :colaboradorId AND l.criadoPor.id = :especialistaId)
                   OR EXISTS (SELECT 1 FROM Documento d WHERE d.colaborador.id = :colaboradorId AND d.especialistaResponsavel.id = :especialistaId))
            """)
    boolean colaboradorAcessivelParaSst(@Param("colaboradorId") Long colaboradorId,
            @Param("especialistaId") Long especialistaId);

    List<Colaborador> findByEmpresaIdAndFuncaoIdAndSetorIdAndAtivoTrue(Long empresaId, Long funcaoId, Long setorId);
}
