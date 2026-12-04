import React, { useEffect } from 'react';
import { Building2 } from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import { useEmpresa } from '../../context/EmpresaContext';
import { formatCNPJ } from '../../utils/formatters';

export function AdminEmpresaSelector({ label }) {
  const { isAdmin, isSstUser } = useAuth();
  const { empresas, selectedEmpresaId, setSelectedEmpresaId, loadingEmpresas } = useEmpresa();

  // Ao entrar ou trocar de página, inicia sempre em todas
  useEffect(() => {
    setSelectedEmpresaId('');
  }, [setSelectedEmpresaId]);

  if (!isAdmin && !isSstUser) return null;

  const resolvedLabel =
    label || (isSstUser ? 'Filtrar por empresa cliente:' : 'Visualizando dados da empresa:');
  const defaultOption = isSstUser
    ? '-- Todas as empresas clientes --'
    : '-- Selecione uma empresa (Todas) --';

  return (
    <div className="admin-empresa-bar">
      <div className="admin-empresa-label">
        <Building2 size={18} />
        <span>{resolvedLabel}</span>
      </div>
      <div className="admin-empresa-select-wrap">
        <select
          className="form-control"
          value={selectedEmpresaId}
          onChange={(e) => setSelectedEmpresaId(e.target.value)}
          disabled={loadingEmpresas}
        >
          <option value="">{defaultOption}</option>
          {empresas.map((emp) => (
            <option key={emp.id} value={emp.id}>
              {emp.nomeFantasia || emp.razaoSocial} ({formatCNPJ(emp.cnpj)}) {!emp.ativa ? '[Inativa]' : ''}
            </option>
          ))}
        </select>
      </div>
    </div>
  );
}
