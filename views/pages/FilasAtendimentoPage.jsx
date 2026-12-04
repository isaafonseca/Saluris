import React, { useState, useEffect, useCallback } from 'react';
import {
  Calendar,
  Clock,
  Stethoscope,
  FileCheck2,
  FileText,
  Info,
} from 'lucide-react';
import { api } from '../api/client';
import { useEmpresa } from '../context/EmpresaContext';
import { useToast } from '../context/ToastContext';
import { formatDate } from '../utils/formatters';
import { AdminEmpresaSelector } from '../components/ui/AdminEmpresaSelector';
import { Table } from '../components/ui/Table';
import {
  Badge,
  ValidadeBadge,
  FluxoExameBadge,
  LaudoStatusBadge,
} from '../components/ui/Badge';
import { Loading } from '../components/ui/Common';

export function FilasAtendimentoPage() {
  const { activeEmpresaId } = useEmpresa();
  const toast = useToast();

  const [tab, setTab] = useState('agendamentos');
  const [filas, setFilas] = useState(null);
  const [loading, setLoading] = useState(true);

  const loadFilas = useCallback(async () => {
    setLoading(true);
    try {
      const res = await api.get('/sst/filas-atendimento', {
        empresaId: activeEmpresaId || undefined,
      });
      setFilas(res);
    } catch (err) {
      toast.error(err.detail || 'Erro ao carregar filas de atendimento.');
    } finally {
      setLoading(false);
    }
  }, [activeEmpresaId, toast]);

  useEffect(() => {
    loadFilas();
  }, [loadFilas]);

  const agendamentos = filas?.agendamentos || [];
  const vencimentos = filas?.vencimentosCriticos || [];
  const filaExames = filas?.filaExamesAssinatura || [];
  const filaLaudos = filas?.filaLaudosSemSigilo || [];
  const filaDocs = filas?.filaDocumentosSemSigilo || [];

  const exameColumns = [
    {
      header: 'Colaborador',
      render: (ex) => <span className="font-semibold">{ex.colaboradorNome}</span>,
    },
    {
      header: 'Tipo de Exame',
      render: (ex) => ex.tipoExameNome,
    },
    {
      header: 'Agendamento / Local',
      render: (ex) =>
        ex.dataAgendada ? (
          <div>
            <div>{formatDate(ex.dataAgendada)}</div>
            {ex.localClinica && <div className="text-xs text-muted">{ex.localClinica}</div>}
          </div>
        ) : (
          <span className="text-muted">—</span>
        ),
    },
    {
      header: 'Vencimento',
      render: (ex) => (
        <div>
          <span className="font-semibold">{formatDate(ex.dataVencimento)}</span>
          {ex.diasParaVencer !== null && ex.diasParaVencer !== undefined && (
            <div className="text-xs text-muted">
              {ex.diasParaVencer < 0
                ? `Vencido há ${Math.abs(ex.diasParaVencer)} dia(s)`
                : `Faltam ${ex.diasParaVencer} dia(s)`}
            </div>
          )}
        </div>
      ),
    },
    {
      header: 'Validade',
      render: (ex) => <ValidadeBadge status={ex.statusValidade} />,
    },
    {
      header: 'Situação / Fluxo',
      render: (ex) => <FluxoExameBadge status={ex.statusFluxo} />,
    },
  ];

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
      header: 'Elaborado por',
      render: (l) => l.criadoPorNome || 'Especialista SST',
    },
    {
      header: 'Emissão / Validade',
      render: (l) =>
        `${formatDate(l.dataEmissao)}${l.dataValidade ? ` até ${formatDate(l.dataValidade)}` : ''}`,
    },
    {
      header: 'Status',
      render: (l) => <LaudoStatusBadge status={l.status} />,
    },
  ];

  const docColumns = [
    {
      header: 'Programa / Sigla',
      render: (d) => (
        <div className="flex-gap-sm">
          <Badge variant="info">{d.tipoDocumentoSigla || d.tipoDocumentoNome}</Badge>
          <span className="text-xs text-muted">v{d.versao}</span>
        </div>
      ),
    },
    {
      header: 'Título',
      render: (d) => <span className="font-semibold">{d.titulo}</span>,
    },
    {
      header: 'Validade',
      render: (d) => formatDate(d.dataValidade),
    },
    {
      header: 'Situação',
      render: (d) => (
        <div className="flex-gap-sm">
          <ValidadeBadge status={d.statusValidade} />
          <Badge variant={d.validadoSst ? 'success' : 'warning'}>
            {d.validadoSst ? 'Validado SST' : 'Pendente validação'}
          </Badge>
        </div>
      ),
    },
  ];

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>Agendamentos, Vencimentos e Filas de Atendimento</h2>
          <p className="page-subtitle">
            Consulta operacional consolidada das empresas clientes vinculadas, respeitando integralmente o sigilo médico.
          </p>
        </div>
      </div>

      <AdminEmpresaSelector />

      <div className="alert alert-info" style={{ marginBottom: '1rem' }}>
        <Info size={18} style={{ flexShrink: 0, marginTop: 2 }} />
        <span>
          <strong>Sigilo Médico Preservado (RNF14–RNF17):</strong> documentos e laudos marcados com sigilo médico são exibidos exclusivamente ao Médico do Trabalho responsável e não aparecem nesta consulta.
        </span>
      </div>

      <div className="tabs-bar">
        <button
          type="button"
          className={`tab-btn ${tab === 'agendamentos' ? 'active' : ''}`}
          onClick={() => setTab('agendamentos')}
        >
          <Calendar size={16} /> Agendamentos ({agendamentos.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'vencimentos' ? 'active' : ''}`}
          onClick={() => setTab('vencimentos')}
        >
          <Clock size={16} /> Vencimentos Críticos ({vencimentos.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'exames' ? 'active' : ''}`}
          onClick={() => setTab('exames')}
        >
          <Stethoscope size={16} /> Fila de Exames ({filaExames.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'laudos' ? 'active' : ''}`}
          onClick={() => setTab('laudos')}
        >
          <FileCheck2 size={16} /> Fila de Laudos ({filaLaudos.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'documentos' ? 'active' : ''}`}
          onClick={() => setTab('documentos')}
        >
          <FileText size={16} /> Documentos Pendentes ({filaDocs.length})
        </button>
      </div>

      <div className="card">
        {loading ? (
          <Loading />
        ) : tab === 'agendamentos' ? (
          <Table
            columns={exameColumns}
            data={agendamentos}
            emptyTitle="Nenhum agendamento em aberto"
            emptyDescription="Quando o RH das empresas clientes agendar exames, eles serão listados aqui."
          />
        ) : tab === 'vencimentos' ? (
          <Table
            columns={exameColumns}
            data={vencimentos}
            emptyTitle="Nenhum vencimento crítico no momento"
            emptyDescription="Todos os exames monitorados estão em dia."
          />
        ) : tab === 'exames' ? (
          <Table
            columns={exameColumns}
            data={filaExames}
            emptyTitle="Fila de exames vazia"
            emptyDescription="Não há exames aguardando assinatura médica ou revisão pendente."
          />
        ) : tab === 'laudos' ? (
          <Table
            columns={laudoColumns}
            data={filaLaudos}
            emptyTitle="Fila de laudos não sigilosos vazia"
          />
        ) : (
          <Table
            columns={docColumns}
            data={filaDocs}
            emptyTitle="Nenhum documento pendente ou próximo do vencimento"
          />
        )}
      </div>
    </div>
  );
}
