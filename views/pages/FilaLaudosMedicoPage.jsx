import React, { useState, useEffect, useCallback } from 'react';
import {
  CheckCircle2,
  XCircle,
  FileText,
  FileCheck2,
  Trash2,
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
import { Badge, LaudoStatusBadge, ValidadeBadge } from '../components/ui/Badge';
import { FormField, Loading, ConfirmDialog } from '../components/ui/Common';

export function FilaLaudosMedicoPage() {
  const { user } = useAuth();
  const { activeEmpresaId } = useEmpresa();
  const toast = useToast();

  const [laudos, setLaudos] = useState([]);
  const [documentos, setDocumentos] = useState([]);
  const [loading, setLoading] = useState(true);

  const [signModal, setSignModal] = useState({ open: false, laudo: null });
  const [rejectModal, setRejectModal] = useState({ open: false, laudo: null });
  const [deleteDialog, setDeleteDialog] = useState({ open: false, tipo: null, item: null });
  const [justificativa, setJustificativa] = useState('');
  const [rejectError, setRejectError] = useState('');
  const [processing, setProcessing] = useState(false);

  const loadFila = useCallback(async () => {
    setLoading(true);
    try {
      const res = await api.get('/assinaturas/laudos/pendentes', {
        empresaId: activeEmpresaId || undefined,
      });
      setLaudos(Array.isArray(res?.laudos) ? res.laudos : []);
      setDocumentos(Array.isArray(res?.documentos) ? res.documentos : []);
    } catch (err) {
      toast.error(err.detail || 'Erro ao carregar fila de laudos e documentos.');
    } finally {
      setLoading(false);
    }
  }, [activeEmpresaId, toast]);

  useEffect(() => {
    loadFila();
  }, [loadFila]);

  const handleConfirmSign = async () => {
    if (!signModal.laudo) return;
    setProcessing(true);
    try {
      await api.post(`/assinaturas/laudos/${signModal.laudo.id}/assinar`);
      toast.success('Laudo assinado e homologado com sucesso!');
      setSignModal({ open: false, laudo: null });
      loadFila();
    } catch (err) {
      toast.error(err.detail || 'Erro ao assinar laudo.');
    } finally {
      setProcessing(false);
    }
  };

  const handleConfirmReject = async (e) => {
    e.preventDefault();
    if (!justificativa.trim()) {
      setRejectError('Informe a justificativa técnica para devolução.');
      return;
    }
    setProcessing(true);
    try {
      await api.post(`/assinaturas/laudos/${rejectModal.laudo.id}/recusar`, {
        justificativa: justificativa.trim(),
      });
      toast.info('Laudo devolvido ao Especialista SST para revisão.');
      setRejectModal({ open: false, laudo: null });
      loadFila();
    } catch (err) {
      setRejectError(err.detail || 'Erro ao recusar laudo.');
    } finally {
      setProcessing(false);
    }
  };

  const handleConfirmDelete = async () => {
    if (!deleteDialog.item) return;
    setProcessing(true);
    try {
      const endpoint =
        deleteDialog.tipo === 'laudo'
          ? `/laudos/${deleteDialog.item.id}`
          : `/documentos/${deleteDialog.item.id}`;
      await api.delete(endpoint);
      toast.success('Registro sigiloso excluído permanentemente.');
      setDeleteDialog({ open: false, tipo: null, item: null });
      loadFila();
    } catch (err) {
      toast.error(err.detail || 'Erro ao excluir registro.');
    } finally {
      setProcessing(false);
    }
  };

  const laudoColumns = [
    {
      header: 'Tipo / Título do Laudo',
      render: (l) => (
        <div>
          <div className="flex-gap-sm">
            <Badge variant="info">{l.tipoLaudoNome}</Badge>
            {l.sigiloMedico && <Badge variant="danger">Sigilo Médico</Badge>}
          </div>
          <div className="font-semibold" style={{ marginTop: 4 }}>
            {l.titulo}
          </div>
          {l.descricao && <div className="text-xs text-muted">{l.descricao}</div>}
        </div>
      ),
    },
    {
      header: 'Colaborador / Escopo',
      render: (l) => l.colaboradorNome || 'Geral da Empresa',
    },
    {
      header: 'Emissão / Elaborado por',
      render: (l) => (
        <div className="text-sm">
          <div>Emissão: {formatDate(l.dataEmissao)}</div>
          <div className="text-xs text-muted">Por: {l.criadoPorNome || 'Especialista SST'}</div>
        </div>
      ),
    },
    {
      header: 'Status',
      render: (l) => <LaudoStatusBadge status={l.status} />,
    },
    {
      header: 'Ações',
      render: (l) => (
        <div className="table-actions">
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            onClick={() =>
              api
                .openPdfInNewTab(`/laudos/${l.id}/arquivo`)
                .catch((err) => toast.error(err.detail || 'Erro ao abrir PDF.'))
            }
          >
            <FileText size={14} /> PDF
          </button>
          <button
            type="button"
            className="btn btn-primary btn-sm"
            onClick={() => setSignModal({ open: true, laudo: l })}
          >
            <CheckCircle2 size={14} /> Assinar
          </button>
          <button
            type="button"
            className="btn btn-outline-danger btn-sm"
            onClick={() => {
              setRejectModal({ open: true, laudo: l });
              setJustificativa('');
              setRejectError('');
            }}
          >
            <XCircle size={14} /> Recusar
          </button>
          {l.sigiloMedico && (
            <button
              type="button"
              className="btn btn-outline-danger btn-sm"
              onClick={() => setDeleteDialog({ open: true, tipo: 'laudo', item: l })}
              title="Excluir laudo sigiloso"
            >
              <Trash2 size={14} />
            </button>
          )}
        </div>
      ),
    },
  ];

  const docColumns = [
    {
      header: 'Tipo / Sigilo',
      render: (d) => (
        <div className="flex-gap-sm">
          <Badge variant="info">{d.tipoDocumentoSigla || d.tipoDocumentoNome}</Badge>
          {d.sigiloMedico && <Badge variant="danger">Sigilo Médico</Badge>}
        </div>
      ),
    },
    {
      header: 'Título',
      render: (d) => <span className="font-semibold">{d.titulo}</span>,
    },
    {
      header: 'Colaborador',
      render: (d) => d.colaboradorNome || 'Geral da Empresa',
    },
    {
      header: 'Validade',
      render: (d) => <ValidadeBadge status={d.statusValidade} />,
    },
    {
      header: 'Ações',
      render: (d) => (
        <div className="table-actions">
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            onClick={() =>
              api
                .openPdfInNewTab(`/documentos/${d.id}/arquivo`)
                .catch((err) => toast.error(err.detail || 'Erro ao abrir PDF.'))
            }
          >
            <FileText size={14} /> Abrir PDF
          </button>
          {d.sigiloMedico && d.colaboradorId && (
            <button
              type="button"
              className="btn btn-outline-danger btn-sm"
              onClick={() => setDeleteDialog({ open: true, tipo: 'documento', item: d })}
              title="Excluir documento médico sigiloso"
            >
              <Trash2 size={14} />
            </button>
          )}
        </div>
      ),
    },
  ];

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>Fila de Laudos e Documentos</h2>
          <p className="page-subtitle">
            Homologue laudos técnicos pendentes e consulte documentos médicos sigilosos direcionados à sua análise.
          </p>
        </div>
      </div>

      <AdminEmpresaSelector />

      {loading ? (
        <div className="card">
          <Loading />
        </div>
      ) : (
        <>
          <div className="card" style={{ marginBottom: '1.25rem' }}>
            <div className="card-header">
              <div className="card-title-group">
                <FileCheck2 size={20} className="text-primary" />
                <h3>Laudos Aguardando Assinatura ({laudos.length})</h3>
              </div>
            </div>
            <Table
              columns={laudoColumns}
              data={laudos}
              emptyTitle="Nenhum laudo aguardando assinatura"
            />
          </div>

          <div className="card">
            <div className="card-header">
              <div className="card-title-group">
                <FileText size={20} className="text-primary" />
                <h3>Documentos Médicos Direcionados ({documentos.length})</h3>
              </div>
            </div>
            <Table
              columns={docColumns}
              data={documentos}
              emptyTitle="Nenhum documento médico direcionado a você"
            />
          </div>
        </>
      )}

      <Modal
        isOpen={signModal.open}
        onClose={() => setSignModal({ open: false, laudo: null })}
        title="Assinar e Homologar Laudo"
        footer={
          <>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => setSignModal({ open: false, laudo: null })}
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
          <p>Confirmar assinatura digital do laudo técnico:</p>
          <div className="crm-doc-summary">
            <strong>{signModal.laudo?.titulo}</strong>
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
        onClose={() => setRejectModal({ open: false, laudo: null })}
        title="Recusar Laudo Técnico"
        footer={
          <>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => setRejectModal({ open: false, laudo: null })}
              disabled={processing}
            >
              Cancelar
            </button>
            <button type="submit" form="med-laudo-reject" className="btn btn-danger" disabled={processing}>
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
        <form id="med-laudo-reject" onSubmit={handleConfirmReject}>
          <FormField label="Justificativa Técnica" required>
            <textarea
              rows={4}
              className="form-control"
              value={justificativa}
              onChange={(e) => setJustificativa(e.target.value)}
              required
            />
          </FormField>
        </form>
      </Modal>

      <ConfirmDialog
        isOpen={deleteDialog.open}
        onClose={() => setDeleteDialog({ open: false, tipo: null, item: null })}
        onConfirm={handleConfirmDelete}
        title="Excluir registro com sigilo médico"
        message={`Deseja excluir permanentemente "${deleteDialog.item?.titulo}"? Esta ação não pode ser desfeita.`}
        confirmLabel="Excluir"
        variant="danger"
        loading={processing}
      />
    </div>
  );
}
