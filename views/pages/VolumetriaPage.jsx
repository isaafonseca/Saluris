import React, { useState, useEffect, useCallback } from 'react';
import {
  Activity,
  CheckCircle2,
  Clock,
  AlertTriangle,
  Filter,
  Users,
  Stethoscope,
} from 'lucide-react';
import {
  ResponsiveContainer,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  Tooltip,
  Legend,
} from 'recharts';
import { api } from '../api/client';
import { useEmpresa } from '../context/EmpresaContext';
import { useToast } from '../context/ToastContext';
import { AdminEmpresaSelector } from '../components/ui/AdminEmpresaSelector';
import { Table } from '../components/ui/Table';
import { Badge } from '../components/ui/Badge';
import { ClearFiltersButton, Loading, EmptyState } from '../components/ui/Common';

const CHART_COLORS = {
  HOMOLOGADOS: '#111827',
  EM_ANDAMENTO: '#d97706',
  RECUSADOS: '#dc2626',
};

export function VolumetriaPage() {
  const { activeEmpresaId } = useEmpresa();
  const toast = useToast();

  const [dataInicio, setDataInicio] = useState('');
  const [dataFim, setDataFim] = useState('');
  const [applied, setApplied] = useState({ dataInicio: '', dataFim: '' });
  const [volumetria, setVolumetria] = useState(null);
  const [loading, setLoading] = useState(false);

  const loadVolumetria = useCallback(
    async (filtros = applied) => {
      setLoading(true);
      try {
        const res = await api.get('/dashboard/volumetria', {
          empresaId: activeEmpresaId || undefined,
          dataInicio: filtros.dataInicio || undefined,
          dataFim: filtros.dataFim || undefined,
        });
        setVolumetria(res);
      } catch (err) {
        toast.error(err.detail || 'Erro ao carregar indicadores de volumetria e qualidade.');
      } finally {
        setLoading(false);
      }
    },
    [activeEmpresaId, applied, toast]
  );

  useEffect(() => {
    loadVolumetria(applied);
  }, [loadVolumetria, applied]);

  const handleAplicar = (e) => {
    e.preventDefault();
    let inicio = dataInicio;
    let fim = dataFim;
    if (inicio && fim && inicio > fim) {
      const tmp = inicio;
      inicio = fim;
      fim = tmp;
      setDataInicio(inicio);
      setDataFim(fim);
    }
    setApplied({ dataInicio: inicio, dataFim: fim });
  };

  const handleLimpar = () => {
    setDataInicio('');
    setDataFim('');
    setApplied({ dataInicio: '', dataFim: '' });
  };

  const especialistas = volumetria?.especialistas || [];
  const medicos = volumetria?.medicos || [];

  const chartData = [
    ...especialistas.map((p) => ({
      nome: p.nome,
      Homologados: (p.examesHomologados || 0) + (p.laudosHomologados || 0),
      Recusados: (p.examesRecusados || 0) + (p.laudosRecusados || 0),
    })),
    ...medicos.map((p) => ({
      nome: p.nome,
      Homologados: (p.examesHomologados || 0) + (p.laudosHomologados || 0),
      Recusados: (p.examesRecusados || 0) + (p.laudosRecusados || 0),
    })),
  ];

  const specialistColumns = [
    {
      header: 'Especialista SST',
      render: (p) => <span className="font-semibold">{p.nome}</span>,
    },
    {
      header: 'Exames Vinculados',
      render: (p) => p.examesGerenciados ?? 0,
    },
    {
      header: 'Exames Homologados',
      render: (p) => <Badge variant="success">{p.examesHomologados ?? 0}</Badge>,
    },
    {
      header: 'Exames Devolvidos',
      render: (p) => (
        <Badge variant={(p.examesRecusados || 0) > 0 ? 'danger' : 'neutral'}>
          {p.examesRecusados ?? 0}
        </Badge>
      ),
    },
    {
      header: 'Laudos Emitidos',
      render: (p) => p.laudosEmitidosOuAssinados ?? 0,
    },
    {
      header: 'Laudos Homologados / Recusados',
      render: (p) => `${p.laudosHomologados ?? 0} / ${p.laudosRecusados ?? 0}`,
    },
    {
      header: 'Documentos Validados',
      render: (p) => p.documentosValidados ?? 0,
    },
    {
      header: 'Taxa de Aprovação',
      render: (p) => (
        <Badge variant={(p.taxaAprovacaoPercentual ?? 100) >= 85 ? 'success' : 'warning'}>
          {Number(p.taxaAprovacaoPercentual ?? 100).toFixed(1)}%
        </Badge>
      ),
    },
  ];

  const medicoColumns = [
    {
      header: 'Médico do Trabalho',
      render: (p) => <span className="font-semibold">{p.nome}</span>,
    },
    {
      header: 'Exames Analisados',
      render: (p) => p.examesGerenciados ?? 0,
    },
    {
      header: 'Exames Homologados',
      render: (p) => <Badge variant="success">{p.examesHomologados ?? 0}</Badge>,
    },
    {
      header: 'Exames Recusados',
      render: (p) => (
        <Badge variant={(p.examesRecusados || 0) > 0 ? 'danger' : 'neutral'}>
          {p.examesRecusados ?? 0}
        </Badge>
      ),
    },
    {
      header: 'Laudos Direcionados',
      render: (p) => p.laudosEmitidosOuAssinados ?? 0,
    },
    {
      header: 'Laudos Homologados / Recusados',
      render: (p) => `${p.laudosHomologados ?? 0} / ${p.laudosRecusados ?? 0}`,
    },
    {
      header: 'Taxa de Homologação',
      render: (p) => (
        <Badge variant={(p.taxaAprovacaoPercentual ?? 100) >= 85 ? 'success' : 'warning'}>
          {Number(p.taxaAprovacaoPercentual ?? 100).toFixed(1)}%
        </Badge>
      ),
    },
  ];

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>Volumetria e Qualidade do Atendimento</h2>
          <p className="page-subtitle">
            Acompanhe o volume de atendimentos, entregas homologadas e taxas de devolução de Especialistas SST e Médicos do Trabalho (sem exposição de sigilo médico).
          </p>
        </div>
      </div>

      <AdminEmpresaSelector />

      <div className="card filter-card">
        <form onSubmit={handleAplicar}>
          <div className="filter-row">
            <div className="filter-item">
              <label className="form-label">
                <Filter size={14} /> Período Início
              </label>
              <input
                type="date"
                className="form-control"
                value={dataInicio}
                onChange={(e) => setDataInicio(e.target.value)}
              />
            </div>

            <div className="filter-item">
              <label className="form-label">Período Fim</label>
              <input
                type="date"
                className="form-control"
                value={dataFim}
                onChange={(e) => setDataFim(e.target.value)}
              />
            </div>

            <div className="filter-actions">
              <button type="submit" className="btn btn-primary" disabled={loading}>
                <Filter size={16} /> Aplicar Filtro
              </button>
            </div>
          </div>

          <ClearFiltersButton
            active={Boolean(dataInicio || dataFim || applied.dataInicio || applied.dataFim)}
            onClick={handleLimpar}
            disabled={loading}
          />
        </form>
      </div>

      {loading ? (
        <div className="card">
          <Loading />
        </div>
      ) : (
        <>
          <div className="kpi-grid">
            <div className="kpi-card kpi-primary">
              <div className="kpi-icon">
                <Activity size={24} />
              </div>
              <div className="kpi-info">
                <span className="kpi-label">Total de Exames no Período</span>
                <strong className="kpi-value">{volumetria?.totalExamesPeriodo ?? 0}</strong>
                <span className="kpi-sub">
                  {volumetria?.examesHomologados ?? 0} homologado(s)
                </span>
              </div>
            </div>

            <div className="kpi-card kpi-warning">
              <div className="kpi-icon">
                <Clock size={24} />
              </div>
              <div className="kpi-info">
                <span className="kpi-label">Exames Aguardando Assinatura</span>
                <strong className="kpi-value">{volumetria?.examesPendentesAssinatura ?? 0}</strong>
                <span className="kpi-sub">
                  {volumetria?.examesRecusados ?? 0} em revisão pendente
                </span>
              </div>
            </div>

            <div className="kpi-card kpi-success">
              <div className="kpi-icon">
                <CheckCircle2 size={24} />
              </div>
              <div className="kpi-info">
                <span className="kpi-label">Laudos no Período</span>
                <strong className="kpi-value">{volumetria?.totalLaudosPeriodo ?? 0}</strong>
                <span className="kpi-sub">
                  {volumetria?.laudosHomologados ?? 0} homologado(s) /{' '}
                  {volumetria?.laudosRecusados ?? 0} recusado(s)
                </span>
              </div>
            </div>

            <div className="kpi-card kpi-danger">
              <div className="kpi-icon">
                <AlertTriangle size={24} />
              </div>
              <div className="kpi-info">
                <span className="kpi-label">Taxa Geral de Recusa</span>
                <strong className="kpi-value">
                  {Number(volumetria?.taxaRecusaGeralPercentual ?? 0).toFixed(1)}%
                </strong>
                <span className="kpi-sub">Indicador de retrabalho técnico/médico</span>
              </div>
            </div>
          </div>

          <div className="card" style={{ marginBottom: '1.25rem' }}>
            <div className="card-header">
              <h3>Comparativo de Desempenho por Profissional</h3>
            </div>
            <div className="card-body chart-box">
              {chartData.length === 0 ? (
                <EmptyState
                  title="Nenhum profissional SST ativo"
                  description="Cadastre Especialistas SST e Médicos do Trabalho para acompanhar a volumetria."
                />
              ) : (
                <ResponsiveContainer width="100%" height={260}>
                  <BarChart data={chartData}>
                    <XAxis dataKey="nome" />
                    <YAxis allowDecimals={false} />
                    <Tooltip />
                    <Legend />
                    <Bar dataKey="Homologados" fill={CHART_COLORS.HOMOLOGADOS} radius={[4, 4, 0, 0]} />
                    <Bar dataKey="Recusados" fill={CHART_COLORS.RECUSADOS} radius={[4, 4, 0, 0]} />
                  </BarChart>
                </ResponsiveContainer>
              )}
            </div>
          </div>

          <div className="card" style={{ marginBottom: '1.25rem' }}>
            <div className="card-header">
              <div className="card-title-group">
                <Users size={20} className="text-primary" />
                <h3>Qualidade — Especialistas SST ({especialistas.length})</h3>
              </div>
            </div>
            <Table
              columns={specialistColumns}
              data={especialistas}
              rowKey="usuarioId"
              emptyTitle="Nenhum Especialista SST ativo cadastrado"
            />
          </div>

          <div className="card">
            <div className="card-header">
              <div className="card-title-group">
                <Stethoscope size={20} className="text-primary" />
                <h3>Qualidade — Médicos do Trabalho ({medicos.length})</h3>
              </div>
            </div>
            <Table
              columns={medicoColumns}
              data={medicos}
              rowKey="usuarioId"
              emptyTitle="Nenhum Médico do Trabalho ativo cadastrado"
            />
          </div>
        </>
      )}
    </div>
  );
}
