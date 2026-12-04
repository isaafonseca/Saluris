package br.com.saluris.repository;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import br.com.saluris.domain.entity.Empresa;
import br.com.saluris.domain.enums.TipoEmpresa;

public interface EmpresaRepository extends JpaRepository<Empresa, Long> {

    boolean existsByCnpj(String cnpj);

    Optional<Empresa> findByCnpj(String cnpj);

    List<Empresa> findByTipoOrderByRazaoSocialAsc(TipoEmpresa tipo);

    List<Empresa> findByEmpresaSstIdOrderByRazaoSocialAsc(Long empresaSstId);

    Optional<Empresa> findByIdAndEmpresaSstId(Long id, Long empresaSstId);

    @Query(value = "SELECT id FROM empresas WHERE empresa_sst_id = :sstId", nativeQuery = true)
    List<Long> findIdsByEmpresaSstId(@Param("sstId") Long sstId);

    @Query(value = "SELECT empresa_sst_id FROM empresas WHERE id = :empresaId", nativeQuery = true)
    Long findEmpresaSstIdById(@Param("empresaId") Long empresaId);
}
