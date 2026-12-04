import React, { useState, useEffect, useCallback, useMemo } from 'react';
import {
  FileText,
  FileCheck2,
  Stethoscope,
  Upload,
  CheckCircle2,
  RefreshCw,
  AlertCircle,
} from 'lucide-react';
import { api } from '../api/client';
import { useEmpresa } from '../context/EmpresaContext';
import { useToast } from '../context/ToastContext';
import { formatDate, validatePdfFile } from '../utils/formatters';
import { AdminEmpresaSelector } from '../components/ui/AdminEmpresaSelector';
import { Table } from '../components/ui/Table';
import { Modal } from '../components/ui/Modal';
import {
  Badge,
  ValidadeBadge,
  FluxoExameBadge,
  LaudoStatusBadge,
} from '../components/ui/Badge';
import { FormField, Loading } from '../components/ui/Common';

export function FilaEspecialistaPage() {
  const { empresas, activeEmpresaId } = useEmpresa();
  const toast = useToast();

  const [tab, setTab] = useState('documentos');
  const [fila, setFila] = useState({ exames: [], documentos: [], laudos: [] });
  const [examesHistorico, setExamesHistorico] = useState([]);
  const [incluirHistoricoExames, setIncluirHistoricoExames] = useState(false);
  const [loading, setLoading] = useState(true);

  const [tiposDoc, setTiposDoc] = useState([]);
  const [tiposLaudo, setTiposLaudo] = useState([]);
  const [medicos, setMedicos] = useState([]);
  const [colaboradores, setColaboradores] = useState([]);

  // Modal Novo Documento
  const [docModal, setDocModal] = useState(false);
  const [docForm, setDocForm] = useState({
    empresaId: '',
    tipoDocumentoId: '',
    titulo: '',
    descricao: '',
    dataEmissao: '',
    dataValidade: '',
    documentoBaseId: '',
    colaboradorId: '',
    medicoId: '',
    arquivo: null,
  });

  // Modal Novo Laudo
  const [laudoModal, setLaudoModal] = useState(false);
  const [laudoForm, setLaudoForm] = useState({
    empresaId: '',
    tipoLaudoId: '',
    titulo: '',
    descricao: '',
    dataEmissao: '',
    dataValidade: '',
    colaboradorId: '',
    medicoId: '',
    arquivo: null,
  });

  // Modal Reenviar Laudo
  const [reenviarModal, setReenviarModal] = useState({ open: false, laudo: null });
  const [reenviarFile, setReenviarFile] = useState(null);

  // Modal Registrar Resultado Exame
  const [resModal, setResModal] = useState({ open: false, exame: null });
  const [resData, setResData] = useState('');
  const [resFile, setResFile] = useState(null);

  const [modalError, setModalError] = useState('');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    Promise.all([
      api.get('/tipos-documento', { ativos: true }),
      api.get('/tipos-laudo', { ativos: true }),
      api.get('/sst/medicos'),
      api.get('/colaboradores', { page: 0, size: 200 }),
    ])
      .then(([td, tl, med, col]) => {
        setTiposDoc(Array.isArray(td) ? td : []);
        setTiposLaudo(Array.isArray(tl) ? tl : []);
        setMedicos(Array.isArray(med) ? med : []);
        setColaboradores(col?.content || []);
      })
      .catch(() => {});
  }, []);

  const loadFila = useCallback(async () => {
    setLoading(true);
    try {
      const res = await api.get('/sst/fila-especialista', {
        empresaId: activeEmpresaId || undefined,
      });
      setFila({
        exames: Array.isArray(res?.exames) ? res.exames : [],
        documentos: Array.isArray(res?.documentos) ? res.documentos : [],
        laudos: Array.isArray(res?.laudos) ? res.laudos : [],
      });
      if (incluirHistoricoExames) {
        const histRes = await api.get('/exames', {
          empresaId: activeEmpresaId || undefined,
          incluirHistorico: true,
          page: 0,
          size: 50,
        });
        setExamesHistorico(histRes?.content || []);
      }
    } catch (err) {
      toast.error(err.detail || 'Erro ao carregar fila de tratamento do especialista.');
    } finally {
      setLoading(false);
    }
  }, [activeEmpresaId, incluirHistoricoExames, toast]);

  useEffect(() => {
    loadFila();
  }, [loadFila]);

  const selectedTipoDoc = useMemo(
    () => tiposDoc.find((t) => String(t.id) === String(docForm.tipoDocumentoId)),
    [tiposDoc, docForm.tipoDocumentoId]
  );

  const selectedTipoLaudo = useMemo(
    () => tiposLaudo.find((t) => String(t.id) === String(laudoForm.tipoLaudoId)),
    [tiposLaudo, laudoForm.tipoLaudoId]
  );

  const pgrVigente = useMemo(
    () =>
      fila.documentos.find(
        (d) => d.vigente && (d.tipoDocumentoSigla || '').toUpperCase() === 'PGR'
      ),
    [fila.documentos]
  );

  const defaultEmpresaParaModal = () =>
    activeEmpresaId || (empresas.length === 1 ? String(empresas[0].id) : '');

  const openNovoDoc = () => {
    const today = new Date().toISOString().slice(0, 10);
    const defaultTipo = tiposDoc[0];
    setDocForm({
      empresaId: defaultEmpresaParaModal(),
      tipoDocumentoId: defaultTipo ? String(defaultTipo.id) : '',
      titulo: '',
      descricao: '',
      dataEmissao: today,
      dataValidade: '',
      documentoBaseId:
        (defaultTipo?.sigla || '').toUpperCase() === 'PCMSO' && pgrVigente
          ? String(pgrVigente.id)
          : '',
      colaboradorId: '',
      medicoId: '',
      arquivo: null,
    });
    setModalError('');
    setDocModal(true);
  };

  const handleDocSubmit = async (e) => {
    e.preventDefault();
    setModalError('');
    if (!docForm.empresaId && !docForm.colaboradorId) {
      setModalError('Selecione a empresa cliente ou um colaborador.');
      return;
    }
    const pdfErr = validatePdfFile(docForm.arquivo);
    if (pdfErr) {
      setModalError(pdfErr);
      return;
    }
    setSaving(true);
    try {
      await api.upload(
        '/documentos',
        {
          empresaId: docForm.empresaId || undefined,
          tipoDocumentoId: docForm.tipoDocumentoId,
          titulo: docForm.titulo.trim(),
          descricao: docForm.descricao.trim() || undefined,
          dataEmissao: docForm.dataEmissao || undefined,
          dataValidade: docForm.dataValidade || undefined,
          documentoBaseId: docForm.documentoBaseId || undefined,
          colaboradorId: docForm.colaboradorId || undefined,
          medicoId: docForm.medicoId || undefined,
        },
        docForm.arquivo
      );
      toast.success('Documento SST registrado com sucesso!');
      setDocModal(false);
      loadFila();
    } catch (err) {
      setModalError(err.detail || 'Erro ao enviar documento.');
    } finally {
      setSaving(false);
    }
  };

  const handleValidarDoc = async (docId) => {
    try {
      await api.post(`/documentos/${docId}/validar`);
      toast.success('Documento validado e vinculado à sua responsabilidade!');
      loadFila();
    } catch (err) {
      toast.error(err.detail || 'Erro ao validar documento.');
    }
  };

  const openNovoLaudo = () => {
    const today = new Date().toISOString().slice(0, 10);
    setLaudoForm({
      empresaId: defaultEmpresaParaModal(),
      tipoLaudoId: tiposLaudo[0]?.id ? String(tiposLaudo[0].id) : '',
      titulo: '',
      descricao: '',
      dataEmissao: today,
      dataValidade: '',
      colaboradorId: '',
      medicoId: '',
      arquivo: null,
    });
    setModalError('');
    setLaudoModal(true);
  };

  const handleLaudoSubmit = async (e) => {
    e.preventDefault();
    setModalError('');
    if (!laudoForm.empresaId && !laudoForm.colaboradorId) {
      setModalError('Selecione a empresa cliente ou um colaborador.');
      return;
    }
    const pdfErr = validatePdfFile(laudoForm.arquivo);
    if (pdfErr) {
      setModalError(pdfErr);
      return;
    }
    setSaving(true);
    try {
      await api.upload(
        '/laudos',
        {
          empresaId: laudoForm.empresaId || undefined,
          tipoLaudoId: laudoForm.tipoLaudoId,
          titulo: laudoForm.titulo.trim(),
          descricao: laudoForm.descricao.trim() || undefined,
          dataEmissao: laudoForm.dataEmissao || undefined,
          dataValidade: laudoForm.dataValidade || undefined,
          colaboradorId: laudoForm.colaboradorId || undefined,
          medicoId: laudoForm.medicoId || undefined,
        },
        laudoForm.arquivo
      );
      toast.success('Laudo enviado para a fila de assinatura do Médico do Trabalho.');
      setLaudoModal(false);
      loadFila();
    } catch (err) {
      setModalError(err.detail || 'Erro ao emitir laudo.');
    } finally {
      setSaving(false);
    }
  };

  const handleReenviarSubmit = async (e) => {
    e.preventDefault();
    setModalError('');
    const pdfErr = validatePdfFile(reenviarFile);
    if (pdfErr) {
      setModalError(pdfErr);
      return;
    }
    setSaving(true);
    try {
      await api.upload(`/laudos/${reenviarModal.laudo.id}/reenviar`, {}, reenviarFile);
      toast.success('Laudo corrigido e reenviado ao médico!');
      setReenviarModal({ open: false, laudo: null });
      loadFila();
    } catch (err) {
      setModalError(err.detail || 'Erro ao reenviar laudo.');
    } finally {
      setSaving(false);
    }
  };

  const handleResultadoSubmit = async (e) => {
    e.preventDefault();
    setModalError('');
    const pdfErr = validatePdfFile(resFile);
    if (pdfErr) {
      setModalError(pdfErr);
      return;
    }
    setSaving(true);
    try {
      await api.upload(
        `/exames/${resModal.exame.id}/resultado`,
        { dataRealizacao: resData },
        resFile
      );
      toast.success('Resultado registrado e enviado para assinatura médica!');
      setResModal({ open: false, exame: null });
      loadFila();
    } catch (err) {
      setModalError(err.detail || 'Erro ao registrar resultado.');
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
      header: 'Validade',
      render: (d) => formatDate(d.dataValidade),
    },
    {
      header: 'Status',
      render: (d) => (
        <div className="flex-gap-sm">
          <ValidadeBadge status={d.statusValidade} />
          <Badge variant={d.validadoSst ? 'success' : 'warning'}>
            {d.validadoSst ? 'Validado' : 'Aguardando validação'}
          </Badge>
        </div>
      ),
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
            <FileText size={14} /> PDF
          </button>
          {!d.validadoSst && (
            <button
              type="button"
              className="btn btn-primary btn-sm"
              onClick={() => handleValidarDoc(d.id)}
            >
              <CheckCircle2 size={14} /> Validar SST
            </button>
          )}
        </div>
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
          {l.justificativaRecusa && l.status === 'REVISADO_PENDENTE' && (
            <div className="rejection-note" style={{ marginTop: 6 }}>
              Recusa médica: {l.justificativaRecusa}
            </div>
          )}
        </div>
      ),
    },
    {
      header: 'Colaborador',
      render: (l) => l.colaboradorNome || 'Geral da Empresa',
    },
    {
      header: 'Emissão / Validade',
      render: (l) =>
        `${formatDate(l.dataEmissao)}${l.dataValidade ? ` até ${formatDate(l.dataValidade)}` : ''}`,
    },
    {
      header: 'Status / Médico',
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
          {l.status === 'REVISADO_PENDENTE' && (
            <button
              type="button"
              className="btn btn-primary btn-sm"
              onClick={() => {
                setReenviarModal({ open: true, laudo: l });
                setReenviarFile(null);
                setModalError('');
              }}
            >
              <RefreshCw size={14} /> Reenviar
            </button>
          )}
        </div>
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
      header: 'Agendamento / Vencimento',
      render: (ex) => (
        <div>
          {ex.dataAgendada && (
            <div className="text-xs text-muted">Agendado: {formatDate(ex.dataAgendada)}</div>
          )}
          <div className="font-semibold">Vence: {formatDate(ex.dataVencimento)}</div>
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
              <FileText size={14} /> PDF
            </button>
          )}
          {ex.statusFluxo !== 'HOMOLOGADO' && (
            <button
              type="button"
              className="btn btn-primary btn-sm"
              onClick={() => {
                setResModal({ open: true, exame: ex });
                setResData(new Date().toISOString().slice(0, 10));
                setResFile(null);
                setModalError('');
              }}
            >
              <Upload size={14} /> Enviar Resultado
            </button>
          )}
        </div>
      ),
    },
  ];

  const listaExames = incluirHistoricoExames ? examesHistorico : fila.exames;

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>Fila de Tratamento e Consulta do Especialista</h2>
          <p className="page-subtitle">
            Trate e consulte exclusivamente documentos, laudos técnicos e exames vinculados à sua responsabilidade.
          </p>
        </div>
        <div className="flex-gap-sm">
          <button type="button" className="btn btn-secondary" onClick={openNovoDoc}>
            <Upload size={16} /> Novo Documento
          </button>
          <button type="button" className="btn btn-primary" onClick={openNovoLaudo}>
            <FileCheck2 size={16} /> Emitir Laudo
          </button>
        </div>
      </div>

      <AdminEmpresaSelector />

      <div className="tabs-bar">
        <button
          type="button"
          className={`tab-btn ${tab === 'documentos' ? 'active' : ''}`}
          onClick={() => setTab('documentos')}
        >
          <FileText size={16} /> Documentos ({fila.documentos.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'laudos' ? 'active' : ''}`}
          onClick={() => setTab('laudos')}
        >
          <FileCheck2 size={16} /> Laudos ({fila.laudos.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'exames' ? 'active' : ''}`}
          onClick={() => setTab('exames')}
        >
          <Stethoscope size={16} /> Exames ({fila.exames.length})
        </button>
      </div>

      {tab === 'exames' && (
        <div className="card filter-card" style={{ marginBottom: '1rem' }}>
          <label className="checkbox-field">
            <input
              type="checkbox"
              checked={incluirHistoricoExames}
              onChange={(e) => setIncluirHistoricoExames(e.target.checked)}
            />
            <span>Incluir histórico de exames já homologados vinculados a mim</span>
          </label>
        </div>
      )}

      <div className="card">
        {loading ? (
          <Loading />
        ) : tab === 'documentos' ? (
          <Table
            columns={docColumns}
            data={fila.documentos}
            emptyTitle="Nenhum documento vinculado a você"
          />
        ) : tab === 'laudos' ? (
          <Table
            columns={laudoColumns}
            data={fila.laudos}
            emptyTitle="Nenhum laudo emitido por você"
          />
        ) : (
          <Table
            columns={exameColumns}
            data={listaExames}
            emptyTitle="Nenhum exame vinculado à sua responsabilidade"
          />
        )}
      </div>

      {/* Modal Novo Documento */}
      <Modal
        isOpen={docModal}
        onClose={() => setDocModal(false)}
        title="Registrar Documento SST"
        size="lg"
        footer={
          <>
            <button type="button" className="btn btn-secondary" onClick={() => setDocModal(false)}>
              Cancelar
            </button>
            <button type="submit" form="esp-doc-form" className="btn btn-primary" disabled={saving}>
              {saving ? 'Enviando...' : 'Salvar Documento'}
            </button>
          </>
        }
      >
        {modalError && (
          <div className="alert alert-danger" style={{ marginBottom: '1rem' }}>
            <AlertCircle size={18} />
            <span>{modalError}</span>
          </div>
        )}
        <form id="esp-doc-form" onSubmit={handleDocSubmit}>
          <div className="form-row-2">
            <FormField label="Empresa Cliente" required={!docForm.colaboradorId}>
              <select
                className="form-control"
                value={docForm.empresaId}
                onChange={(e) => setDocForm({ ...docForm, empresaId: e.target.value })}
              >
                <option value="">-- Selecione --</option>
                {empresas.map((emp) => (
                  <option key={emp.id} value={emp.id}>
                    {emp.nomeFantasia || emp.razaoSocial}
                  </option>
                ))}
              </select>
            </FormField>
            <FormField label="Tipo de Documento" required>
              <select
                className="form-control"
                value={docForm.tipoDocumentoId}
                onChange={(e) => {
                  const nextId = e.target.value;
                  const tipoObj = tiposDoc.find((t) => String(t.id) === String(nextId));
                  const sigla = (tipoObj?.sigla || '').toUpperCase();
                  setDocForm((prev) => ({
                    ...prev,
                    tipoDocumentoId: nextId,
                    documentoBaseId:
                      sigla === 'PCMSO' && pgrVigente ? String(pgrVigente.id) : prev.documentoBaseId,
                  }));
                }}
                required
              >
                <option value="">-- Selecione --</option>
                {tiposDoc.map((t) => (
                  <option key={t.id} value={t.id}>
                    {t.sigla ? `${t.sigla} - ${t.nome}` : t.nome}
                    {t.sigiloMedico ? ' [Sigilo Médico]' : ''}
                  </option>
                ))}
              </select>
            </FormField>
          </div>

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

          {selectedTipoDoc?.sigiloMedico && (
            <div className="form-row-2">
              <FormField label="Colaborador (opcional)">
                <select
                  className="form-control"
                  value={docForm.colaboradorId}
                  onChange={(e) => setDocForm({ ...docForm, colaboradorId: e.target.value })}
                >
                  <option value="">-- Geral da Empresa --</option>
                  {colaboradores.map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.nome}
                    </option>
                  ))}
                </select>
              </FormField>
              <FormField label="Médico Responsável">
                <select
                  className="form-control"
                  value={docForm.medicoId}
                  onChange={(e) => setDocForm({ ...docForm, medicoId: e.target.value })}
                >
                  <option value="">-- Qualquer Médico SST --</option>
                  {medicos.map((m) => (
                    <option key={m.id} value={m.id}>
                      {m.nome} (CRM {m.crm}/{m.crmUf})
                    </option>
                  ))}
                </select>
              </FormField>
            </div>
          )}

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

      {/* Modal Emitir Laudo */}
      <Modal
        isOpen={laudoModal}
        onClose={() => setLaudoModal(false)}
        title="Emitir Laudo Técnico"
        size="lg"
        footer={
          <>
            <button type="button" className="btn btn-secondary" onClick={() => setLaudoModal(false)}>
              Cancelar
            </button>
            <button type="submit" form="esp-laudo-form" className="btn btn-primary" disabled={saving}>
              {saving ? 'Enviando...' : 'Enviar para Assinatura'}
            </button>
          </>
        }
      >
        {modalError && (
          <div className="alert alert-danger" style={{ marginBottom: '1rem' }}>
            <AlertCircle size={18} />
            <span>{modalError}</span>
          </div>
        )}
        <form id="esp-laudo-form" onSubmit={handleLaudoSubmit}>
          <div className="form-row-2">
            <FormField label="Empresa Cliente" required={!laudoForm.colaboradorId}>
              <select
                className="form-control"
                value={laudoForm.empresaId}
                onChange={(e) => setLaudoForm({ ...laudoForm, empresaId: e.target.value })}
              >
                <option value="">-- Selecione --</option>
                {empresas.map((emp) => (
                  <option key={emp.id} value={emp.id}>
                    {emp.nomeFantasia || emp.razaoSocial}
                  </option>
                ))}
              </select>
            </FormField>
            <FormField label="Tipo de Laudo" required>
              <select
                className="form-control"
                value={laudoForm.tipoLaudoId}
                onChange={(e) => setLaudoForm({ ...laudoForm, tipoLaudoId: e.target.value })}
                required
              >
                <option value="">-- Selecione --</option>
                {tiposLaudo.map((t) => (
                  <option key={t.id} value={t.id}>
                    {t.nome}
                    {t.sigiloMedico ? ' [Sigilo Médico]' : ''}
                  </option>
                ))}
              </select>
            </FormField>
          </div>

          <FormField label="Título do Laudo" required>
            <input
              type="text"
              className="form-control"
              value={laudoForm.titulo}
              onChange={(e) => setLaudoForm({ ...laudoForm, titulo: e.target.value })}
              required
            />
          </FormField>

          <FormField label="Descrição Técnica">
            <textarea
              rows={2}
              className="form-control"
              value={laudoForm.descricao}
              onChange={(e) => setLaudoForm({ ...laudoForm, descricao: e.target.value })}
            />
          </FormField>

          <div className="form-row-2">
            <FormField label="Data de Emissão" required>
              <input
                type="date"
                className="form-control"
                value={laudoForm.dataEmissao}
                onChange={(e) => setLaudoForm({ ...laudoForm, dataEmissao: e.target.value })}
                required
              />
            </FormField>
            <FormField label="Data de Validade (opcional)">
              <input
                type="date"
                className="form-control"
                value={laudoForm.dataValidade}
                onChange={(e) => setLaudoForm({ ...laudoForm, dataValidade: e.target.value })}
              />
            </FormField>
          </div>

          <div className="form-row-2">
            <FormField label="Colaborador (opcional)">
              <select
                className="form-control"
                value={laudoForm.colaboradorId}
                onChange={(e) => setLaudoForm({ ...laudoForm, colaboradorId: e.target.value })}
              >
                <option value="">-- Geral da Empresa --</option>
                {colaboradores.map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.nome}
                  </option>
                ))}
              </select>
            </FormField>
            <FormField
              label="Médico Responsável (opcional)"
              hint={
                selectedTipoLaudo?.sigiloMedico
                  ? 'Laudo com sigilo médico.'
                  : 'Opcional para direcionamento na fila médica.'
              }
            >
              <select
                className="form-control"
                value={laudoForm.medicoId}
                onChange={(e) => setLaudoForm({ ...laudoForm, medicoId: e.target.value })}
              >
                <option value="">-- Fila geral dos Médicos SST --</option>
                {medicos.map((m) => (
                  <option key={m.id} value={m.id}>
                    {m.nome} (CRM {m.crm}/{m.crmUf})
                  </option>
                ))}
              </select>
            </FormField>
          </div>

          <FormField label="Arquivo PDF do Laudo" required>
            <input
              type="file"
              accept="application/pdf,.pdf"
              className="form-control"
              onChange={(e) => setLaudoForm({ ...laudoForm, arquivo: e.target.files?.[0] || null })}
              required
            />
          </FormField>
        </form>
      </Modal>

      {/* Modal Reenviar Laudo */}
      <Modal
        isOpen={reenviarModal.open}
        onClose={() => setReenviarModal({ open: false, laudo: null })}
        title="Reenviar Laudo Revisado"
        footer={
          <>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => setReenviarModal({ open: false, laudo: null })}
            >
              Cancelar
            </button>
            <button type="submit" form="esp-reenviar-form" className="btn btn-primary" disabled={saving}>
              {saving ? 'Reenviando...' : 'Reenviar para Médico'}
            </button>
          </>
        }
      >
        {modalError && (
          <div className="alert alert-danger" style={{ marginBottom: '1rem' }}>
            <AlertCircle size={18} />
            <span>{modalError}</span>
          </div>
        )}
        <form id="esp-reenviar-form" onSubmit={handleReenviarSubmit}>
          <p style={{ marginBottom: '1rem' }}>
            Laudo: <strong>{reenviarModal.laudo?.titulo}</strong>
          </p>
          <FormField label="Novo PDF corrigido" required>
            <input
              type="file"
              accept="application/pdf,.pdf"
              className="form-control"
              onChange={(e) => setReenviarFile(e.target.files?.[0] || null)}
              required
            />
          </FormField>
        </form>
      </Modal>

      {/* Modal Registrar Resultado de Exame */}
      <Modal
        isOpen={resModal.open}
        onClose={() => setResModal({ open: false, exame: null })}
        title="Registrar Resultado do Exame"
        footer={
          <>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => setResModal({ open: false, exame: null })}
            >
              Cancelar
            </button>
            <button type="submit" form="esp-res-form" className="btn btn-primary" disabled={saving}>
              {saving ? 'Enviando...' : 'Enviar para Assinatura'}
            </button>
          </>
        }
      >
        {modalError && (
          <div className="alert alert-danger" style={{ marginBottom: '1rem' }}>
            <AlertCircle size={18} />
            <span>{modalError}</span>
          </div>
        )}
        <form id="esp-res-form" onSubmit={handleResultadoSubmit}>
          <p style={{ marginBottom: '1rem' }}>
            <strong>{resModal.exame?.colaboradorNome}</strong> — {resModal.exame?.tipoExameNome}
          </p>
          <FormField label="Data de Realização" required>
            <input
              type="date"
              className="form-control"
              value={resData}
              onChange={(e) => setResData(e.target.value)}
              required
            />
          </FormField>
          <FormField label="Resultado em PDF" required>
            <input
              type="file"
              accept="application/pdf,.pdf"
              className="form-control"
              onChange={(e) => setResFile(e.target.files?.[0] || null)}
              required
            />
          </FormField>
        </form>
      </Modal>
    </div>
  );
}
