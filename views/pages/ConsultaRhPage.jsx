import React, { useState, useEffect, useCallback, useMemo } from 'react';
import {
  FileText,
  FileCheck2,
  Stethoscope,
  Upload,
  Filter,
  AlertCircle,
  Link2,
} from 'lucide-react';
import { api } from '../api/client';
import { useToast } from '../context/ToastContext';
import {
  formatDate,
  STATUS_VALIDADE_LABELS,
  STATUS_FLUXO_EXAME_LABELS,
  STATUS_LAUDO_LABELS,
  validatePdfFile,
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

export function ConsultaRhPage() {
  const toast = useToast();

  const [tab, setTab] = useState('documentos');
  const [documentos, setDocumentos] = useState([]);
  const [laudos, setLaudos] = useState([]);
  const [exames, setExames] = useState([]);
  const [tiposDoc, setTiposDoc] = useState([]);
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

  // Modal upload documento (PGR / PCMSO / gerais)
  const [uploadModal, setUploadModal] = useState(false);
  const [docForm, setDocForm] = useState({
    tipoDocumentoId: '',
    titulo: '',
    descricao: '',
    dataEmissao: '',
    dataValidade: '',
    documentoBaseId: '',
    arquivo: null,
  });
  const [uploadError, setUploadError] = useState('');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    Promise.all([
      api.get('/tipos-documento', { ativos: true }),
      api.get('/tipos-exame', { ativos: true }),
      api.get('/colaboradores', { page: 0, size: 200 }),
    ])
      .then(([td, te, col]) => {
        setTiposDoc((Array.isArray(td) ? td : []).filter((d) => !d.sigiloMedico));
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

  const pgrVigente = useMemo(
    () =>
      documentos.find(
        (d) => d.vigente && (d.tipoDocumentoSigla || '').toUpperCase() === 'PGR'
      ),
    [documentos]
  );

  const selectedTipoDoc = useMemo(
    () => tiposDoc.find((t) => String(t.id) === String(docForm.tipoDocumentoId)),
    [tiposDoc, docForm.tipoDocumentoId]
  );

  const openUploadModal = () => {
    const today = new Date().toISOString().slice(0, 10);
    const defaultTipo = tiposDoc[0];
    setDocForm({
      tipoDocumentoId: defaultTipo ? String(defaultTipo.id) : '',
      titulo: '',
      descricao: '',
      dataEmissao: today,
      dataValidade: '',
      documentoBaseId:
        (defaultTipo?.sigla || '').toUpperCase() === 'PCMSO' && pgrVigente
          ? String(pgrVigente.id)
          : '',
      arquivo: null,
    });
    setUploadError('');
    setUploadModal(true);
  };

  const handleUploadSubmit = async (e) => {
    e.preventDefault();
    setUploadError('');
    const pdfErr = validatePdfFile(docForm.arquivo);
    if (pdfErr) {
      setUploadError(pdfErr);
      return;
    }
    setSaving(true);
    try {
      await api.upload(
        '/documentos',
        {
          tipoDocumentoId: docForm.tipoDocumentoId,
          titulo: docForm.titulo.trim(),
          descricao: docForm.descricao.trim() || undefined,
          dataEmissao: docForm.dataEmissao || undefined,
          dataValidade: docForm.dataValidade || undefined,
          documentoBaseId: docForm.documentoBaseId || undefined,
        },
        docForm.arquivo
      );
      toast.success('Documento SST enviado com sucesso!');
      setUploadModal(false);
      loadDados();
    } catch (err) {
      setUploadError(err.detail || 'Erro ao enviar documento.');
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

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>Documentos, Laudos e Exames da Empresa</h2>
          <p className="page-subtitle">
            Consulte vencimentos e históricos de documentos SST, laudos e exames vinculados à empresa cliente e aos colaboradores.
          </p>
        </div>
        <button type="button" className="btn btn-primary" onClick={openUploadModal}>
          <Upload size={16} /> Enviar Documento SST
        </button>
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

      {/* Modal Enviar Documento (PGR/PCMSO/etc.) */}
      <Modal
        isOpen={uploadModal}
        onClose={() => setUploadModal(false)}
        title="Enviar Documento SST"
        size="lg"
        footer={
          <>
            <button type="button" className="btn btn-secondary" onClick={() => setUploadModal(false)}>
              Cancelar
            </button>
            <button type="submit" form="rh-doc-form" className="btn btn-primary" disabled={saving}>
              {saving ? 'Enviando...' : 'Salvar Documento'}
            </button>
          </>
        }
      >
        {uploadError && (
          <div className="alert alert-danger" style={{ marginBottom: '1rem' }}>
            <AlertCircle size={18} />
            <span>{uploadError}</span>
          </div>
        )}
        <form id="rh-doc-form" onSubmit={handleUploadSubmit}>
          <FormField label="Tipo de Documento SST" required>
            <select
              className="form-control"
              value={docForm.tipoDocumentoId}
              onChange={(e) => {
                const nextId = e.target.value;
                const obj = tiposDoc.find((t) => String(t.id) === String(nextId));
                const isPcmso = (obj?.sigla || '').toUpperCase() === 'PCMSO';
                setDocForm((prev) => ({
                  ...prev,
                  tipoDocumentoId: nextId,
                  documentoBaseId: isPcmso && pgrVigente ? String(pgrVigente.id) : '',
                }));
              }}
              required
            >
              <option value="">-- Selecione --</option>
              {tiposDoc.map((t) => (
                <option key={t.id} value={t.id}>
                  {t.sigla ? `${t.sigla} - ${t.nome}` : t.nome}
                </option>
              ))}
            </select>
          </FormField>

          {(selectedTipoDoc?.sigla || '').toUpperCase() === 'PCMSO' && pgrVigente && (
            <div className="alert alert-info" style={{ marginBottom: '1rem' }}>
              <Link2 size={16} />
              <span>
                PGR vigente detectado (<strong>{pgrVigente.titulo}</strong>) e vinculado automaticamente como documento base.
              </span>
            </div>
          )}

          <FormField label="Título" required>
            <input
              type="text"
              className="form-control"
              value={docForm.titulo}
              onChange={(e) => setDocForm({ ...docForm, titulo: e.target.value })}
              required
            />
          </FormField>

          <FormField label="Descrição">
            <textarea
              rows={2}
              className="form-control"
              value={docForm.descricao}
              onChange={(e) => setDocForm({ ...docForm, descricao: e.target.value })}
            />
          </FormField>

          <div className="form-row-2">
            <FormField label="Data de Emissão">
              <input
                type="date"
                className="form-control"
                value={docForm.dataEmissao}
                onChange={(e) => setDocForm({ ...docForm, dataEmissao: e.target.value })}
              />
            </FormField>
            <FormField label="Data de Validade (opcional)">
              <input
                type="date"
                className="form-control"
                value={docForm.dataValidade}
                onChange={(e) => setDocForm({ ...docForm, dataValidade: e.target.value })}
              />
            </FormField>
          </div>

          <FormField label="Arquivo PDF" required>
            <input
              type="file"
              accept="application/pdf,.pdf"
              className="form-control"
              onChange={(e) => setDocForm({ ...docForm, arquivo: e.target.files?.[0] || null })}
              required
            />
          </FormField>
        </form>
      </Modal>
    </div>
  );
}
