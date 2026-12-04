import React, { useState, useEffect, useCallback } from 'react';
import {
  FileCheck2,
  Stethoscope,
  FileText,
} from 'lucide-react';
import { api } from '../api/client';
import { useEmpresa } from '../context/EmpresaContext';
import { useToast } from '../context/ToastContext';
import { formatDate, formatDateTime } from '../utils/formatters';
import { AdminEmpresaSelector } from '../components/ui/AdminEmpresaSelector';
import { Table } from '../components/ui/Table';
import {
  Badge,
  LaudoStatusBadge,
  FluxoExameBadge,
  ValidadeBadge,
} from '../components/ui/Badge';
import { Loading } from '../components/ui/Common';

export function HistoricoMedicoPage() {
  const { activeEmpresaId } = useEmpresa();
  const toast = useToast();

  const [tab, setTab] = useState('laudos');
  const [historico, setHistorico] = useState({ laudos: [], exames: [], documentos: [] });
  const [loading, setLoading] = useState(true);

  const loadHistorico = useCallback(async () => {
    setLoading(true);
    try {
      const res = await api.get('/assinaturas/historico', {
        empresaId: activeEmpresaId || undefined,
      });
      setHistorico({
        laudos: Array.isArray(res?.laudos) ? res.laudos : [],
        exames: Array.isArray(res?.exames) ? res.exames : [],
        documentos: Array.isArray(res?.documentos) ? res.documentos : [],
      });
    } catch (err) {
      toast.error(err.detail || 'Erro ao carregar histórico médico.');
    } finally {
      setLoading(false);
    }
  }, [activeEmpresaId, toast]);

  useEffect(() => {
    loadHistorico();
  }, [loadHistorico]);

  const laudoColumns = [
    {
      header: 'Tipo / Título',
      render: (l) => (
        <div>
          <Badge variant="info">{l.tipoLaudoNome}</Badge>
          <div className="font-semibold" style={{ marginTop: 4 }}>
            {l.titulo}
          </div>
        </div>
      ),
    },
    {
      header: 'Colaborador',
      render: (l) => l.colaboradorNome || 'Geral da Empresa',
    },
    {
      header: 'Status',
      render: (l) => <LaudoStatusBadge status={l.status} />,
    },
    {
      header: 'Assinatura / Data',
      render: (l) => (
        <div className="text-sm">
          <div>{l.medicoNome || '—'}</div>
          <div className="text-xs text-muted">{formatDateTime(l.assinadoEm)}</div>
        </div>
      ),
    },
    {
      header: 'Arquivo',
      render: (l) => (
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
      ),
    },
  ];

  const exameColumns = [
    {
      header: 'Colaborador',
      render: (ex) => <span className="font-semibold">{ex.colaboradorNome}</span>,
    },
    {
      header: 'Exame',
      render: (ex) => ex.tipoExameNome,
    },
    {
      header: 'Realização / Validade',
      render: (ex) =>
        `${formatDate(ex.dataRealizacao)} (vence ${formatDate(ex.dataVencimento)})`,
    },
    {
      header: 'Status',
      render: (ex) => <FluxoExameBadge status={ex.statusFluxo} />,
    },
    {
      header: 'Assinatura',
      render: (ex) => (
        <div className="text-sm">
          <div>{ex.medicoNome || '—'}</div>
          <div className="text-xs text-muted">{formatDateTime(ex.assinadoEm)}</div>
        </div>
      ),
    },
    {
      header: 'Arquivo',
      render: (ex) =>
        ex.possuiArquivo ? (
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            onClick={() =>
              api
                .openPdfInNewTab(`/exames/${ex.id}/arquivo`)
                .catch((err) => toast.error(err.detail || 'Erro ao abrir PDF.'))
            }
          >
            <FileText size={14} /> PDF
          </button>
        ) : (
          <span className="text-muted">—</span>
        ),
    },
  ];

  const docColumns = [
    {
      header: 'Programa / Sigla',
      render: (d) => (
        <div className="flex-gap-sm">
          <Badge variant="info">{d.tipoDocumentoSigla || d.tipoDocumentoNome}</Badge>
          <span className="text-xs text-muted">v{d.versao}</span>
          {d.sigiloMedico && <Badge variant="danger">Sigilo Médico</Badge>}
        </div>
      ),
    },
    {
      header: 'Título',
      render: (d) => <span className="font-semibold">{d.titulo}</span>,
    },
    {
      header: 'Emissão / Validade',
      render: (d) => `${formatDate(d.dataEmissao)} até ${formatDate(d.dataValidade)}`,
    },
    {
      header: 'Situação',
      render: (d) => <ValidadeBadge status={d.statusValidade} />,
    },
    {
      header: 'Arquivo',
      render: (d) => (
        <button
          type="button"
          className="btn btn-secondary btn-sm"
          onClick={() =>
            api
              .openPdfInNewTab(`/documentos/${d.id}/arquivo`)
              .catch((err) => toast.error(err.detail || 'Erro ao abrir PDF.'))
          }
        >
          <FileText size={14} /> PDF
        </button>
      ),
    },
  ];

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>Consulta de Histórico de Documentos Gerais</h2>
          <p className="page-subtitle">
            Histórico de laudos homologados ou recusados, exames avaliados e documentos gerais das empresas clientes vinculadas.
          </p>
        </div>
      </div>

      <AdminEmpresaSelector />

      <div className="tabs-bar">
        <button
          type="button"
          className={`tab-btn ${tab === 'laudos' ? 'active' : ''}`}
          onClick={() => setTab('laudos')}
        >
          <FileCheck2 size={16} /> Laudos ({historico.laudos.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'exames' ? 'active' : ''}`}
          onClick={() => setTab('exames')}
        >
          <Stethoscope size={16} /> Exames ({historico.exames.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'documentos' ? 'active' : ''}`}
          onClick={() => setTab('documentos')}
        >
          <FileText size={16} /> Documentos Gerais ({historico.documentos.length})
        </button>
      </div>

      <div className="card">
        {loading ? (
          <Loading />
        ) : tab === 'laudos' ? (
          <Table columns={laudoColumns} data={historico.laudos} emptyTitle="Nenhum laudo no histórico" />
        ) : tab === 'exames' ? (
          <Table columns={exameColumns} data={historico.exames} emptyTitle="Nenhum exame no histórico" />
        ) : (
          <Table columns={docColumns} data={historico.documentos} emptyTitle="Nenhum documento geral encontrado" />
        )}
      </div>
    </div>
  );
}
