import React, { useState, useEffect, useCallback } from 'react';
import {
  FileText,
  FileCheck2,
  Stethoscope,
  Calendar,
  Filter,
  AlertCircle,
} from 'lucide-react';
import { api } from '../api/client';
import { useToast } from '../context/ToastContext';
import {
  formatDate,
  STATUS_VALIDADE_LABELS,
  STATUS_FLUXO_EXAME_LABELS,
  STATUS_LAUDO_LABELS,
} from '../utils/formatters';
import { Table } from '../components/ui/Table';
import { Modal } from '../components/ui/Modal';
import {
  Badge,
  ValidadeBadge,
  FluxoExameBadge,
  LaudoStatusBadge,
} from '../components/ui/Badge';
import {
  ClearFiltersButton,
  FormField,
  Loading,
  Pagination,
} from '../components/ui/Common';

function getTodayLocalIso() {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

export function ConsultaRhPage() {
  const toast = useToast();

  const [tab, setTab] = useState('documentos');
  const [documentos, setDocumentos] = useState([]);
  const [laudos, setLaudos] = useState([]);
  const [exames, setExames] = useState([]);
  const [tiposExame, setTiposExame] = useState([]);
  const [colaboradores, setColaboradores] = useState([]);

  const [somenteVigentes, setSomenteVigentes] = useState(false);
  const [statusLaudo, setStatusLaudo] = useState('');

  // Filtros exames
  const [statusValidade, setStatusValidade] = useState('');
  const [statusFluxo, setStatusFluxo] = useState('');
  const [tipoExameId, setTipoExameId] = useState('');
  const [colaboradorId, setColaboradorId] = useState('');
  const [incluirHistorico, setIncluirHistorico] = useState(true);
  const [page, setPage] = useState(0);
  const [totalPages, setTotalPages] = useState(0);
  const [totalElements, setTotalElements] = useState(0);

  const [loading, setLoading] = useState(false);

  // Modal Agendar Exame
  const [agendarModal, setAgendarModal] = useState({ open: false, exame: null });
  const [agendarForm, setAgendarForm] = useState({
    dataAgendada: '',
    localClinica: '',
    observacoes: '',
  });
  const [agendarErrors, setAgendarErrors] = useState({});
  const [agendarMsg, setAgendarMsg] = useState('');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    Promise.all([
      api.get('/tipos-exame', { ativos: true }),
      api.get('/colaboradores', { page: 0, size: 200 }),
    ])
      .then(([te, col]) => {
        setTiposExame(Array.isArray(te) ? te : []);
        setColaboradores(col?.content || []);
      })
      .catch(() => {});
  }, []);

  const loadDados = useCallback(async () => {
    setLoading(true);
    try {
      const [docsRes, laudosRes, examesRes] = await Promise.all([
        api.get('/documentos', { somenteVigentes: somenteVigentes ? true : undefined }),
        api.get('/laudos', { status: statusLaudo || undefined }),
        api.get('/exames', {
          statusValidade: statusValidade || undefined,
          statusFluxo: statusFluxo || undefined,
          tipoExameId: tipoExameId || undefined,
          colaboradorId: colaboradorId || undefined,
          incluirHistorico: incluirHistorico ? true : false,
          page,
          size: 15,
        }),
      ]);
      setDocumentos(Array.isArray(docsRes) ? docsRes : []);
      setLaudos(Array.isArray(laudosRes) ? laudosRes : []);
      setExames(examesRes?.content || []);
      setTotalPages(examesRes?.totalPages || 0);
      setTotalElements(examesRes?.totalElements || 0);
    } catch (err) {
      toast.error(err.detail || 'Erro ao consultar documentos, laudos e exames.');
    } finally {
      setLoading(false);
    }
  }, [
    somenteVigentes,
    statusLaudo,
    statusValidade,
    statusFluxo,
    tipoExameId,
    colaboradorId,
    incluirHistorico,
    page,
    toast,
  ]);

  useEffect(() => {
    loadDados();
  }, [loadDados]);

  const openAgendar = (exame) => {
    setAgendarModal({ open: true, exame });
    setAgendarForm({
      dataAgendada: exame.dataAgendada || '',
      localClinica: exame.localClinica || '',
      observacoes: exame.observacoes || '',
    });
    setAgendarErrors({});
    setAgendarMsg('');
  };

  const handleAgendarSubmit = async (e) => {
    e.preventDefault();
    setAgendarErrors({});
    setAgendarMsg('');

    const today = getTodayLocalIso();
    if (!agendarForm.dataAgendada || agendarForm.dataAgendada <= today) {
      setAgendarErrors({ dataAgendada: 'A data agendada deve ser futura.' });
      return;
    }
    if (!agendarForm.localClinica.trim()) {
      setAgendarErrors({ localClinica: 'Informe o local ou clínica.' });
      return;
    }

    setSaving(true);
    try {
      await api.post(`/exames/${agendarModal.exame.id}/agendar`, {
        dataAgendada: agendarForm.dataAgendada,
        localClinica: agendarForm.localClinica.trim(),
        observacoes: agendarForm.observacoes.trim() || null,
      });
      toast.success('Exame agendado com sucesso!');
      setAgendarModal({ open: false, exame: null });
      loadDados();
    } catch (err) {
      setAgendarMsg(err.detail || 'Erro ao agendar exame.');
      if (err.erros) setAgendarErrors(err.erros);
    } finally {
      setSaving(false);
    }
  };

  const docColumns = [
    {
      header: 'Programa / Sigla',
      render: (d) => (
        <div className="flex-gap-sm">
          <Badge variant="info">{d.tipoDocumentoSigla || d.tipoDocumentoNome}</Badge>
          <span className="text-xs text-muted">v{d.versao}</span>
          {d.vigente && <Badge variant="success">Vigente</Badge>}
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
          <FileText size={14} /> Abrir PDF
        </button>
      ),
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
      header: 'Colaborador / Escopo',
      render: (l) => l.colaboradorNome || 'Geral da Empresa',
    },
    {
      header: 'Emissão / Validade',
      render: (l) =>
        `${formatDate(l.dataEmissao)}${l.dataValidade ? ` até ${formatDate(l.dataValidade)}` : ''}`,
    },
    {
      header: 'Status / Homologação',
      render: (l) => (
        <div>
          <LaudoStatusBadge status={l.status} />
          {l.medicoNome && (
            <div className="text-xs text-muted" style={{ marginTop: 4 }}>
              Dr(a). {l.medicoNome}
            </div>
          )}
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
          <FileText size={14} /> Abrir PDF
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
      header: 'Agendamento / Realização',
      render: (ex) => (
        <div className="text-sm">
          {ex.dataAgendada && <div>Agendado: {formatDate(ex.dataAgendada)}</div>}
          {ex.dataRealizacao && (
            <div className="text-xs text-muted">Realizado: {formatDate(ex.dataRealizacao)}</div>
          )}
          {!ex.dataAgendada && !ex.dataRealizacao && <span className="text-muted">—</span>}
        </div>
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
                : `Em ${ex.diasParaVencer} dia(s)`}
            </div>
          )}
        </div>
      ),
    },
    {
      header: 'Validade / Fluxo',
      render: (ex) => (
        <div className="flex-gap-sm">
          <ValidadeBadge status={ex.statusValidade} />
          <FluxoExameBadge status={ex.statusFluxo} />
        </div>
      ),
    },
    {
      header: 'Ações',
      render: (ex) => {
        const aguardaJanela =
          (ex.statusFluxo === 'PENDENTE' || ex.statusFluxo === 'AGENDADO') && !ex.podeAgendar;
        return (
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
                <FileText size={14} /> PDF
              </button>
            )}
            {ex.podeAgendar ? (
              <button
                type="button"
                className="btn btn-primary btn-sm"
                onClick={() => openAgendar(ex)}
              >
                <Calendar size={14} /> {ex.statusFluxo === 'AGENDADO' ? 'Reagendar' : 'Agendar'}
              </button>
            ) : aguardaJanela ? (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 2 }}>
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  disabled
                  title={
                    ex.dataLiberacaoAgendamento
                      ? `O agendamento será liberado em ${formatDate(ex.dataLiberacaoAgendamento)} (1 mês antes do vencimento)`
                      : 'Agendamento liberado apenas quando faltar 1 mês para o vencimento'
                  }
                >
                  <Calendar size={14} /> Agendar
                </button>
                {ex.dataLiberacaoAgendamento && (
                  <span className="text-xs text-muted">
                    Libera em {formatDate(ex.dataLiberacaoAgendamento)}
                  </span>
                )}
              </div>
            ) : (
              !ex.possuiArquivo && <span className="text-muted">—</span>
            )}
          </div>
        );
      },
    },
  ];

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>Documentos, Laudos e Exames da Empresa</h2>
          <p className="page-subtitle">
            Consulte vencimentos e históricos de documentos SST, laudos e exames vinculados à empresa cliente e aos colaboradores.
          </p>
        </div>
      </div>

      <div className="tabs-bar">
        <button
          type="button"
          className={`tab-btn ${tab === 'documentos' ? 'active' : ''}`}
          onClick={() => setTab('documentos')}
        >
          <FileText size={16} /> Documentos ({documentos.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'laudos' ? 'active' : ''}`}
          onClick={() => setTab('laudos')}
        >
          <FileCheck2 size={16} /> Laudos ({laudos.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'exames' ? 'active' : ''}`}
          onClick={() => setTab('exames')}
        >
          <Stethoscope size={16} /> Exames ({totalElements})
        </button>
      </div>

      {tab === 'documentos' && (
        <div className="card filter-card" style={{ marginBottom: '1rem' }}>
          <label className="checkbox-field">
            <input
              type="checkbox"
              checked={somenteVigentes}
              onChange={(e) => setSomenteVigentes(e.target.checked)}
            />
            <span>Exibir apenas versões vigentes de cada tipo de documento</span>
          </label>
        </div>
      )}

      {tab === 'laudos' && (
        <div className="card filter-card" style={{ marginBottom: '1rem' }}>
          <div className="filter-row">
            <div className="filter-item">
              <label className="form-label">
                <Filter size={14} /> Status do Laudo
              </label>
              <select
                className="form-control"
                value={statusLaudo}
                onChange={(e) => setStatusLaudo(e.target.value)}
              >
                <option value="">Todos</option>
                {Object.entries(STATUS_LAUDO_LABELS).map(([k, label]) => (
                  <option key={k} value={k}>
                    {label}
                  </option>
                ))}
              </select>
            </div>
          </div>
          <ClearFiltersButton
            active={Boolean(statusLaudo)}
            onClick={() => setStatusLaudo('')}
          />
        </div>
      )}

      {tab === 'exames' && (
        <div className="card filter-card" style={{ marginBottom: '1rem' }}>
          <div className="filter-row">
            <div className="filter-item">
              <label className="form-label">
                <Filter size={14} /> Colaborador
              </label>
              <select
                className="form-control"
                value={colaboradorId}
                onChange={(e) => {
                  setColaboradorId(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Todos</option>
                {colaboradores.map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.nome}
                  </option>
                ))}
              </select>
            </div>

            <div className="filter-item">
              <label className="form-label">Tipo de Exame</label>
              <select
                className="form-control"
                value={tipoExameId}
                onChange={(e) => {
                  setTipoExameId(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Todos</option>
                {tiposExame.map((t) => (
                  <option key={t.id} value={t.id}>
                    {t.nome}
                  </option>
                ))}
              </select>
            </div>

            <div className="filter-item">
              <label className="form-label">Validade</label>
              <select
                className="form-control"
                value={statusValidade}
                onChange={(e) => {
                  setStatusValidade(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Todas</option>
                {Object.entries(STATUS_VALIDADE_LABELS).map(([k, label]) => (
                  <option key={k} value={k}>
                    {label}
                  </option>
                ))}
              </select>
            </div>

            <div className="filter-item">
              <label className="form-label">Situação</label>
              <select
                className="form-control"
                value={statusFluxo}
                onChange={(e) => {
                  setStatusFluxo(e.target.value);
                  setPage(0);
                }}
              >
                <option value="">Todas</option>
                {Object.entries(STATUS_FLUXO_EXAME_LABELS).map(([k, label]) => (
                  <option key={k} value={k}>
                    {label}
                  </option>
                ))}
              </select>
            </div>

            <div className="filter-item" style={{ justifyContent: 'flex-end' }}>
              <label className="checkbox-field" style={{ marginTop: 24 }}>
                <input
                  type="checkbox"
                  checked={incluirHistorico}
                  onChange={(e) => {
                    setIncluirHistorico(e.target.checked);
                    setPage(0);
                  }}
                />
                <span>Incluir histórico homologado</span>
              </label>
            </div>
          </div>

          <ClearFiltersButton
            active={Boolean(colaboradorId || tipoExameId || statusValidade || statusFluxo)}
            onClick={() => {
              setColaboradorId('');
              setTipoExameId('');
              setStatusValidade('');
              setStatusFluxo('');
              setPage(0);
            }}
          />
        </div>
      )}

      <div className="card">
        {loading ? (
          <Loading />
        ) : tab === 'documentos' ? (
          <Table
            columns={docColumns}
            data={documentos}
            emptyTitle="Nenhum documento encontrado"
          />
        ) : tab === 'laudos' ? (
          <Table
            columns={laudoColumns}
            data={laudos}
            emptyTitle="Nenhum laudo técnico encontrado"
          />
        ) : (
          <>
            <Table
              columns={exameColumns}
              data={exames}
              emptyTitle="Nenhum exame encontrado"
            />
            <Pagination
              page={page}
              totalPages={totalPages}
              totalElements={totalElements}
              onPageChange={setPage}
            />
          </>
        )}
      </div>

      {/* Modal Agendar Exame */}
      <Modal
        isOpen={agendarModal.open}
        onClose={() => setAgendarModal({ open: false, exame: null })}
        title={`Agendar Exame — ${agendarModal.exame?.colaboradorNome || ''}`}
        footer={
          <>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => setAgendarModal({ open: false, exame: null })}
              disabled={saving}
            >
              Cancelar
            </button>
            <button type="submit" form="rh-agendar-form" className="btn btn-primary" disabled={saving}>
              {saving ? 'Salvando...' : 'Agendar Exame'}
            </button>
          </>
        }
      >
        {agendarMsg && (
          <div className="alert alert-danger" style={{ marginBottom: '1rem' }}>
            <AlertCircle size={18} />
            <span>{agendarMsg}</span>
          </div>
        )}
        <p className="text-sm text-muted" style={{ marginBottom: '1rem' }}>
          Exame: <strong>{agendarModal.exame?.tipoExameNome}</strong> • Vencimento:{' '}
          <strong>{formatDate(agendarModal.exame?.dataVencimento)}</strong>
        </p>
        <form id="rh-agendar-form" onSubmit={handleAgendarSubmit}>
          <FormField
            label="Data Agendada (deve ser futura)"
            required
            error={agendarErrors.dataAgendada}
          >
            <input
              type="date"
              className="form-control"
              value={agendarForm.dataAgendada}
              onChange={(e) => setAgendarForm({ ...agendarForm, dataAgendada: e.target.value })}
              required
            />
          </FormField>

          <FormField
            label="Local / Clínica Ocupacional"
            required
            error={agendarErrors.localClinica}
          >
            <input
              type="text"
              className="form-control"
              placeholder="Informe a clínica onde o colaborador fará o exame"
              value={agendarForm.localClinica}
              onChange={(e) => setAgendarForm({ ...agendarForm, localClinica: e.target.value })}
              required
            />
          </FormField>

          <FormField label="Observações" error={agendarErrors.observacoes}>
            <textarea
              className="form-control"
              rows={3}
              placeholder="Instruções de preparo, endereço ou horário..."
              value={agendarForm.observacoes}
              onChange={(e) => setAgendarForm({ ...agendarForm, observacoes: e.target.value })}
            />
          </FormField>
        </form>
      </Modal>
    </div>
  );
}
