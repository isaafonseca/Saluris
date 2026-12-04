import React, { useState, useEffect, useCallback } from 'react';
import {
  Download,
  FileText,
  FileCheck2,
  Info,
} from 'lucide-react';
import { api } from '../api/client';
import { useEmpresa } from '../context/EmpresaContext';
import { useToast } from '../context/ToastContext';
import {
  formatDate,
  STATUS_VALIDADE_LABELS,
  STATUS_FLUXO_EXAME_LABELS,
} from '../utils/formatters';
import { AdminEmpresaSelector } from '../components/ui/AdminEmpresaSelector';
import { Table } from '../components/ui/Table';
import { Badge, ValidadeBadge, LaudoStatusBadge } from '../components/ui/Badge';
import { Loading } from '../components/ui/Common';

export function RelatoriosPage() {
  const { activeEmpresaId } = useEmpresa();
  const toast = useToast();

  const [tab, setTab] = useState('documentos');
  const [documentos, setDocumentos] = useState([]);
  const [laudos, setLaudos] = useState([]);
  const [tiposExame, setTiposExame] = useState([]);
  const [tiposDoc, setTiposDoc] = useState([]);
  const [loadingList, setLoadingList] = useState(true);

  const [relFormato, setRelFormato] = useState('PDF');
  const [relTipo, setRelTipo] = useState('AMBOS');
  const [dataInicio, setDataInicio] = useState('');
  const [dataFim, setDataFim] = useState('');
  const [tipoExameId, setTipoExameId] = useState('');
  const [tipoDocumentoId, setTipoDocumentoId] = useState('');
  const [statusValidade, setStatusValidade] = useState('');
  const [statusFluxo, setStatusFluxo] = useState('');
  const [downloading, setDownloading] = useState(false);

  useEffect(() => {
    api
      .get('/tipos-exame', { ativos: true })
      .then((res) => setTiposExame(Array.isArray(res) ? res : []))
      .catch(() => {});
    api
      .get('/tipos-documento', { ativos: true })
      .then((res) => setTiposDoc(Array.isArray(res) ? res : []))
      .catch(() => {});
  }, []);

  const loadAcervo = useCallback(async () => {
    setLoadingList(true);
    try {
      const [docsRes, laudosRes] = await Promise.all([
        api.get('/documentos', { empresaId: activeEmpresaId || undefined }),
        api.get('/laudos', { empresaId: activeEmpresaId || undefined }),
      ]);
      setDocumentos((Array.isArray(docsRes) ? docsRes : []).filter((d) => !d.sigiloMedico));
      setLaudos((Array.isArray(laudosRes) ? laudosRes : []).filter((l) => !l.sigiloMedico));
    } catch (err) {
      toast.error(err.detail || 'Erro ao carregar documentos e laudos não sigilosos.');
    } finally {
      setLoadingList(false);
    }
  }, [activeEmpresaId, toast]);

  useEffect(() => {
    loadAcervo();
  }, [loadAcervo]);

  const handleGerarRelatorio = async (e) => {
    e.preventDefault();
    setDownloading(true);
    try {
      const ext = relFormato.toLowerCase();
      await api.downloadFile(
        '/relatorios/conformidade',
        {
          formato: relFormato,
          tipo: relTipo,
          empresaId: activeEmpresaId || undefined,
          dataInicio: dataInicio || undefined,
          dataFim: dataFim || undefined,
          tipoExameId: tipoExameId || undefined,
          tipoDocumentoId: tipoDocumentoId || undefined,
          statusValidade: statusValidade || undefined,
          statusFluxo: statusFluxo || undefined,
        },
        `relatorio-conformidade.${ext}`
      );
      toast.success(`Relatório (${relFormato}) exportado com sucesso!`);
    } catch (err) {
      toast.error(err.detail || 'Não há registros para os filtros selecionados.');
    } finally {
      setDownloading(false);
    }
  };

  const docColumns = [
    {
      header: 'Programa / Versão',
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
      header: 'Validade',
      render: (d) => <ValidadeBadge status={d.statusValidade} />,
    },
    {
      header: 'Exportar',
      render: (d) => (
        <button
          type="button"
          className="btn btn-secondary btn-sm"
          onClick={() =>
            api
              .openPdfInNewTab(`/documentos/${d.id}/arquivo`)
              .catch((err) => toast.error(err.detail || 'Erro ao exportar documento.'))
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
      header: 'Emissão / Validade',
      render: (l) =>
        `${formatDate(l.dataEmissao)}${l.dataValidade ? ` até ${formatDate(l.dataValidade)}` : ''}`,
    },
    {
      header: 'Status',
      render: (l) => <LaudoStatusBadge status={l.status} />,
    },
    {
      header: 'Exportar',
      render: (l) => (
        <button
          type="button"
          className="btn btn-secondary btn-sm"
          onClick={() =>
            api
              .openPdfInNewTab(`/laudos/${l.id}/arquivo`)
              .catch((err) => toast.error(err.detail || 'Erro ao exportar laudo.'))
          }
        >
          <FileText size={14} /> Abrir PDF
        </button>
      ),
    },
  ];

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>Relatórios Gerais e Exportação de Documentos</h2>
          <p className="page-subtitle">
            Exporte relatórios consolidados de conformidade em PDF/CSV e baixe documentos técnicos não protegidos por sigilo médico.
          </p>
        </div>
      </div>

      <AdminEmpresaSelector />

      <div className="alert alert-info" style={{ marginBottom: '1rem' }}>
        <Info size={18} style={{ flexShrink: 0, marginTop: 2 }} />
        <span>
          <strong>Restrição de Sigilo Médico:</strong> prontuários, documentos e laudos protegidos por sigilo médico não são listados nem exportados por este perfil.
        </span>
      </div>

      <div className="card" style={{ marginBottom: '1.25rem' }}>
        <div className="card-header">
          <div className="card-title-group">
            <Download size={20} className="text-primary" />
            <div>
              <h3>Exportar Relatório Geral de Conformidade</h3>
              <p className="text-muted text-xs">
                Selecione o escopo, formato e filtros desejados para download.
              </p>
            </div>
          </div>
        </div>
        <div className="card-body">
          <form onSubmit={handleGerarRelatorio} className="filter-row">
            <div className="filter-item">
              <label className="form-label">Formato</label>
              <select
                className="form-control"
                value={relFormato}
                onChange={(e) => setRelFormato(e.target.value)}
              >
                <option value="PDF">PDF (Documento formatado)</option>
                <option value="CSV">CSV (Planilha de dados)</option>
              </select>
            </div>

            <div className="filter-item">
              <label className="form-label">Escopo</label>
              <select
                className="form-control"
                value={relTipo}
                onChange={(e) => setRelTipo(e.target.value)}
              >
                <option value="AMBOS">Exames e Documentos SST</option>
                <option value="EXAMES">Somente Exames</option>
                <option value="DOCUMENTOS">Somente Documentos SST</option>
              </select>
            </div>

            <div className="filter-item">
              <label className="form-label">Tipo de Exame</label>
              <select
                className="form-control"
                value={tipoExameId}
                onChange={(e) => setTipoExameId(e.target.value)}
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
              <label className="form-label">Tipo de Documento</label>
              <select
                className="form-control"
                value={tipoDocumentoId}
                onChange={(e) => setTipoDocumentoId(e.target.value)}
              >
                <option value="">Todos</option>
                {tiposDoc
                  .filter((d) => !d.sigiloMedico)
                  .map((d) => (
                    <option key={d.id} value={d.id}>
                      {d.sigla ? `${d.sigla} - ${d.nome}` : d.nome}
                    </option>
                  ))}
              </select>
            </div>

            <div className="filter-item">
              <label className="form-label">Validade</label>
              <select
                className="form-control"
                value={statusValidade}
                onChange={(e) => setStatusValidade(e.target.value)}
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
              <label className="form-label">Situação Exame</label>
              <select
                className="form-control"
                value={statusFluxo}
                onChange={(e) => setStatusFluxo(e.target.value)}
              >
                <option value="">Em aberto (padrão)</option>
                {Object.entries(STATUS_FLUXO_EXAME_LABELS).map(([k, label]) => (
                  <option key={k} value={k}>
                    {label}
                  </option>
                ))}
              </select>
            </div>

            <div className="filter-item">
              <label className="form-label">Início (opcional)</label>
              <input
                type="date"
                className="form-control"
                value={dataInicio}
                onChange={(e) => setDataInicio(e.target.value)}
              />
            </div>

            <div className="filter-item">
              <label className="form-label">Fim (opcional)</label>
              <input
                type="date"
                className="form-control"
                value={dataFim}
                onChange={(e) => setDataFim(e.target.value)}
              />
            </div>

            <div className="filter-actions">
              <button type="submit" className="btn btn-primary" disabled={downloading}>
                <Download size={16} /> {downloading ? 'Gerando...' : `Exportar ${relFormato}`}
              </button>
            </div>
          </form>
        </div>
      </div>

      <div className="tabs-bar">
        <button
          type="button"
          className={`tab-btn ${tab === 'documentos' ? 'active' : ''}`}
          onClick={() => setTab('documentos')}
        >
          <FileText size={16} /> Documentos SST ({documentos.length})
        </button>
        <button
          type="button"
          className={`tab-btn ${tab === 'laudos' ? 'active' : ''}`}
          onClick={() => setTab('laudos')}
        >
          <FileCheck2 size={16} /> Laudos Técnicos sem Sigilo ({laudos.length})
        </button>
      </div>

      <div className="card">
        {loadingList ? (
          <Loading />
        ) : tab === 'documentos' ? (
          <Table
            columns={docColumns}
            data={documentos}
            emptyTitle="Nenhum documento não sigiloso encontrado"
          />
        ) : (
          <Table
            columns={laudoColumns}
            data={laudos}
            emptyTitle="Nenhum laudo não sigiloso encontrado"
          />
        )}
      </div>
    </div>
  );
}
