import React, { useState, useEffect, useCallback } from 'react';
import {
  CheckCircle2,
  XCircle,
  FileText,
  Stethoscope,
  ShieldCheck,
  AlertCircle,
} from 'lucide-react';
import { api } from '../api/client';
import { useAuth } from '../context/AuthContext';
import { useEmpresa } from '../context/EmpresaContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/formatters';
import { AdminEmpresaSelector } from '../components/ui/AdminEmpresaSelector';
import { Table } from '../components/ui/Table';
import { Modal } from '../components/ui/Modal';
import { FluxoExameBadge } from '../components/ui/Badge';
import { FormField, Loading, EmptyState } from '../components/ui/Common';

export function FilaExamesMedicoPage() {
  const { user } = useAuth();
  const { activeEmpresaId } = useEmpresa();
  const toast = useToast();

  const [exames, setExames] = useState([]);
  const [loading, setLoading] = useState(true);
  const [signModal, setSignModal] = useState({ open: false, exame: null });
  const [rejectModal, setRejectModal] = useState({ open: false, exame: null });
  const [justificativa, setJustificativa] = useState('');
  const [rejectError, setRejectError] = useState('');
  const [processing, setProcessing] = useState(false);

  const loadExames = useCallback(async () => {
    setLoading(true);
    try {
      const res = await api.get('/assinaturas/exames/pendentes', {
        empresaId: activeEmpresaId || undefined,
      });
      setExames(Array.isArray(res) ? res : []);
    } catch (err) {
      toast.error(err.detail || 'Erro ao carregar fila de assinatura de exames.');
    } finally {
      setLoading(false);
    }
  }, [activeEmpresaId, toast]);

  useEffect(() => {
    loadExames();
  }, [loadExames]);

  const handleConfirmSign = async () => {
    if (!signModal.exame) return;
    setProcessing(true);
    try {
      await api.post(`/assinaturas/exames/${signModal.exame.id}/assinar`);
      toast.success('Exame assinado e homologado com sucesso!');
      setSignModal({ open: false, exame: null });
      loadExames();
    } catch (err) {
      toast.error(err.detail || 'Erro ao assinar exame.');
    } finally {
      setProcessing(false);
    }
  };

  const handleConfirmReject = async (e) => {
    e.preventDefault();
    if (!justificativa.trim()) {
      setRejectError('Informe a justificativa técnica para devolução do exame.');
      return;
    }
    setProcessing(true);
    try {
      await api.post(`/assinaturas/exames/${rejectModal.exame.id}/recusar`, {
        justificativa: justificativa.trim(),
      });
      toast.info('Exame devolvido com status "Revisado Pendente".');
      setRejectModal({ open: false, exame: null });
      loadExames();
    } catch (err) {
      setRejectError(err.detail || 'Erro ao recusar exame.');
    } finally {
      setProcessing(false);
    }
  };

  const columns = [
    {
      header: 'Colaborador',
      render: (ex) => <span className="font-semibold">{ex.colaboradorNome}</span>,
    },
    {
      header: 'Exame Ocupacional',
      render: (ex) => ex.tipoExameNome,
    },
    {
      header: 'Realização / Vencimento',
      render: (ex) => (
        <div className="text-sm">
          <div>Realizado: {formatDate(ex.dataRealizacao)}</div>
          <div className="text-xs text-muted">Validade: {formatDate(ex.dataVencimento)}</div>
        </div>
      ),
    },
    {
      header: 'Status',
      render: (ex) => <FluxoExameBadge status={ex.statusFluxo} />,
    },
    {
      header: 'Ações Médicas',
      render: (ex) => (
        <div className="table-actions">
          {ex.possuiArquivo && (
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              onClick={() =>
                api
                  .openPdfInNewTab(`/exames/${ex.id}/arquivo`)
                  .catch((err) => toast.error(err.detail || 'Erro ao abrir PDF.'))
              }
            >
              <FileText size={14} /> Visualizar PDF
            </button>
          )}
          <button
            type="button"
            className="btn btn-primary btn-sm"
            onClick={() => setSignModal({ open: true, exame: ex })}
          >
            <CheckCircle2 size={14} /> Assinar
          </button>
          <button
            type="button"
            className="btn btn-outline-danger btn-sm"
            onClick={() => {
              setRejectModal({ open: true, exame: ex });
              setJustificativa('');
              setRejectError('');
            }}
          >
            <XCircle size={14} /> Recusar
          </button>
        </div>
      ),
    },
  ];

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>Fila de Assinatura de Exames</h2>
          <p className="page-subtitle">
            Exames ocupacionais realizados aguardando validação clínica, carimbo CRM e homologação médica.
          </p>
        </div>
      </div>

      <AdminEmpresaSelector />

      <div className="card">
        <div className="card-header">
          <div className="card-title-group">
            <Stethoscope size={20} className="text-primary" />
            <h3>Exames Pendentes de Assinatura ({exames.length})</h3>
          </div>
        </div>
        {loading ? (
          <Loading />
        ) : exames.length === 0 ? (
          <EmptyState
            icon={CheckCircle2}
            title="Fila de exames em dia"
            description="Não há exames ocupacionais aguardando sua assinatura médica no momento."
          />
        ) : (
          <Table columns={columns} data={exames} />
        )}
      </div>

      <Modal
        isOpen={signModal.open}
        onClose={() => setSignModal({ open: false, exame: null })}
        title="Assinar e Homologar Exame"
        footer={
          <>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => setSignModal({ open: false, exame: null })}
              disabled={processing}
            >
              Cancelar
            </button>
            <button
              type="button"
              className="btn btn-primary"
              onClick={handleConfirmSign}
              disabled={processing}
            >
              <ShieldCheck size={16} />
              {processing ? 'Assinando...' : 'Confirmar Assinatura CRM'}
            </button>
          </>
        }
      >
        <div className="crm-confirmation-box">
          <p>Você está prestes a assinar e homologar clinicamente o exame:</p>
          <div className="crm-doc-summary">
            <strong>
              {signModal.exame?.colaboradorNome} — {signModal.exame?.tipoExameNome}
            </strong>
          </div>
          <div className="crm-stamp">
            <ShieldCheck size={20} />
            <div>
              <strong>{user?.nome}</strong>
              <div>
                CRM {user?.crm || '—'}/{user?.crmUf || '—'}
              </div>
            </div>
          </div>
        </div>
      </Modal>

      <Modal
        isOpen={rejectModal.open}
        onClose={() => setRejectModal({ open: false, exame: null })}
        title="Recusar Exame e Solicitar Revisão"
        footer={
          <>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => setRejectModal({ open: false, exame: null })}
              disabled={processing}
            >
              Cancelar
            </button>
            <button type="submit" form="med-exame-reject" className="btn btn-danger" disabled={processing}>
              {processing ? 'Registrando...' : 'Confirmar Recusa'}
            </button>
          </>
        }
      >
        {rejectError && (
          <div className="alert alert-danger" style={{ marginBottom: '1rem' }}>
            <AlertCircle size={18} />
            <span>{rejectError}</span>
          </div>
        )}
        <form id="med-exame-reject" onSubmit={handleConfirmReject}>
          <FormField label="Justificativa Técnica da Recusa" required>
            <textarea
              rows={4}
              className="form-control"
              placeholder="Descreva a inconsistência clínica ou documental identificada..."
              value={justificativa}
              onChange={(e) => setJustificativa(e.target.value)}
              required
            />
          </FormField>
        </form>
      </Modal>
    </div>
  );
}
