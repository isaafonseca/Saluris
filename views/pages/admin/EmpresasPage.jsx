import React, { useState, useEffect, useCallback } from 'react';
import {
  Building2,
  Plus,
  Edit3,
  Power,
  AlertCircle,
  KeyRound,
  Copy,
  Check,
  Info,
  ShieldCheck,
} from 'lucide-react';
import { api } from '../../api/client';
import { useAuth } from '../../context/AuthContext';
import { useToast } from '../../context/ToastContext';
import { useEmpresa } from '../../context/EmpresaContext';
import {
  formatCNPJ,
  formatPhone,
  isValidCNPJ,
  PORTE_LABELS,
} from '../../utils/formatters';
import { Table } from '../../components/ui/Table';
import { Modal } from '../../components/ui/Modal';
import { Badge } from '../../components/ui/Badge';
import { FormField } from '../../components/ui/Common';

export function EmpresasPage() {
  const { isAdminEmpresa } = useAuth();
  const toast = useToast();
  const { reloadEmpresas } = useEmpresa();

  const [empresas, setEmpresas] = useState([]);
  const [loading, setLoading] = useState(true);

  const [modalOpen, setModalOpen] = useState(false);
  const [editing, setEditing] = useState(null);
  const [form, setForm] = useState({
    cnpj: '',
    razaoSocial: '',
    nomeFantasia: '',
    setorAtuacao: '',
    porte: 'ME',
    contatoNome: '',
    emailContato: '',
    telefone: '',
    adminEmail: '',
    adminNome: '',
    adminAtivo: true,
    redefinirSenhaAdmin: false,
  });
  const [fieldErrors, setFieldErrors] = useState({});
  const [errorMsg, setErrorMsg] = useState('');
  const [saving, setSaving] = useState(false);
  const [createdAdminInfo, setCreatedAdminInfo] = useState(null);
  const [copied, setCopied] = useState(false);

  const loadList = useCallback(async () => {
    setLoading(true);
    try {
      const data = await api.get('/empresas');
      setEmpresas(Array.isArray(data) ? data : []);
    } catch (err) {
      toast.error(err.detail || 'Erro ao carregar empresas.');
    } finally {
      setLoading(false);
    }
  }, [toast]);

  useEffect(() => {
    loadList();
  }, [loadList]);

  const openCreate = () => {
    setEditing(null);
    setForm({
      cnpj: '',
      razaoSocial: '',
      nomeFantasia: '',
      setorAtuacao: '',
      porte: 'ME',
      contatoNome: '',
      emailContato: '',
      telefone: '',
      adminEmail: '',
      adminNome: '',
      adminAtivo: true,
      redefinirSenhaAdmin: false,
    });
    setFieldErrors({});
    setErrorMsg('');
    setModalOpen(true);
  };

  const openEdit = (emp) => {
    setEditing(emp);
    setForm({
      cnpj: formatCNPJ(emp.cnpj || ''),
      razaoSocial: emp.razaoSocial || '',
      nomeFantasia: emp.nomeFantasia || '',
      setorAtuacao: emp.setorAtuacao || '',
      porte: emp.porte || 'ME',
      contatoNome: emp.contatoNome || '',
      emailContato: emp.emailContato || '',
      telefone: formatPhone(emp.telefone || ''),
      adminEmail: emp.adminEmail || '',
      adminNome: emp.adminNome || '',
      adminAtivo: emp.adminAtivo !== false,
      redefinirSenhaAdmin: false,
    });
    setFieldErrors({});
    setErrorMsg('');
    setModalOpen(true);
  };

  const copyTempPassword = () => {
    if (createdAdminInfo?.senhaTemporaria) {
      navigator.clipboard?.writeText(createdAdminInfo.senhaTemporaria);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    }
  };

  const handleSave = async (e) => {
    e.preventDefault();
    setFieldErrors({});
    setErrorMsg('');

    const errs = {};
    if (!isValidCNPJ(form.cnpj)) {
      errs.cnpj = 'Informe um CNPJ válido com 14 dígitos.';
    }
    if ((!editing || editing.adminEmail || form.adminNome.trim()) && !form.adminEmail.trim()) {
      errs.adminEmail = isAdminEmpresa
        ? 'Informe o e-mail de login do representante de RH.'
        : 'Informe o e-mail do Admin Empresa SST.';
    }
    if (Object.keys(errs).length > 0) {
      setFieldErrors(errs);
      return;
    }

    setSaving(true);
    try {
      const payload = {
        cnpj: form.cnpj,
        razaoSocial: form.razaoSocial.trim(),
        nomeFantasia: form.nomeFantasia.trim() || null,
        setorAtuacao: form.setorAtuacao.trim(),
        porte: form.porte,
        contatoNome: form.contatoNome.trim() || null,
        emailContato: form.emailContato.trim(),
        telefone: form.telefone.trim() || null,
        adminEmail: form.adminEmail.trim() || null,
        adminNome: form.adminNome.trim() || null,
        adminAtivo: form.adminAtivo,
        redefinirSenhaAdmin: form.redefinirSenhaAdmin,
      };

      const res = editing
        ? await api.put(`/empresas/${editing.id}`, payload)
        : await api.post('/empresas', payload);

      toast.success(
        editing
          ? isAdminEmpresa
            ? 'Empresa cliente e acesso do RH atualizados com sucesso.'
            : 'Empresa SST e administrador atualizados com sucesso.'
          : isAdminEmpresa
            ? 'Empresa cliente cadastrada e credencial do RH criada com sucesso.'
            : 'Empresa SST cadastrada e administrador vinculado com sucesso.'
      );
      if (res?.adminSenhaTemporaria) {
        setCreatedAdminInfo({
          acao: editing
            ? isAdminEmpresa
              ? 'Acesso do RH Atualizado'
              : 'Admin Empresa SST Atualizado'
            : isAdminEmpresa
              ? 'Representante de RH Criado'
              : 'Admin Empresa SST Criado',
          empresa: res.nomeFantasia || res.razaoSocial || payload.razaoSocial,
          nome:
            res.adminNome ||
            form.adminNome.trim() ||
            (isAdminEmpresa ? 'Representante de RH' : 'Admin Empresa SST'),
          email: res.adminEmail || form.adminEmail.trim(),
          senhaTemporaria: res.adminSenhaTemporaria,
        });
        setCopied(false);
      }
      setModalOpen(false);
      loadList();
      reloadEmpresas();
    } catch (err) {
      setErrorMsg(err.detail || 'Erro ao salvar empresa.');
      if (err.erros) setFieldErrors(err.erros);
    } finally {
      setSaving(false);
    }
  };

  const handleToggleAtiva = async (emp) => {
    try {
      await api.patch(`/empresas/${emp.id}/ativa`, { ativa: !emp.ativa });
      toast.success(`Empresa ${!emp.ativa ? 'ativada' : 'desativada'} com sucesso.`);
      loadList();
      reloadEmpresas();
    } catch (err) {
      toast.error(err.detail || 'Não foi possível alterar o status da empresa.');
    }
  };

  const columns = [
    {
      header: 'Razão Social / Nome Fantasia',
      render: (e) => (
        <div>
          <div className="font-semibold">{e.razaoSocial}</div>
          {e.nomeFantasia && <div className="text-muted text-xs">{e.nomeFantasia}</div>}
        </div>
      ),
    },
    {
      header: 'CNPJ',
      render: (e) => <span className="mono">{formatCNPJ(e.cnpj)}</span>,
    },
    {
      header: 'Porte / Setor',
      render: (e) => (
        <div>
          <Badge variant="info">{PORTE_LABELS[e.porte] || e.porte}</Badge>
          <div className="text-xs text-muted" style={{ marginTop: 4 }}>
            {e.setorAtuacao}
          </div>
        </div>
      ),
    },
    {
      header: 'Contato',
      render: (e) => (
        <div>
          <div>{e.contatoNome || '—'}</div>
          <div className="text-xs text-muted">{e.emailContato}</div>
          {e.telefone && <div className="text-xs text-muted">{formatPhone(e.telefone)}</div>}
        </div>
      ),
    },
    {
      header: isAdminEmpresa ? 'Representante RH (Cliente)' : 'Admin Empresa SST',
      render: (e) =>
        e.adminEmail ? (
          <div>
            <div style={{ fontWeight: 500 }}>
              {e.adminNome || (isAdminEmpresa ? 'RH Empresa Cliente' : 'Admin Empresa SST')}
            </div>
            <div className="text-xs text-muted">{e.adminEmail}</div>
            {e.adminAtivo === false && (
              <div style={{ marginTop: 4 }}>
                <Badge variant="danger">Acesso inativo</Badge>
              </div>
            )}
          </div>
        ) : (
          <Badge variant="warning">Sem vínculo</Badge>
        ),
    },
    {
      header: 'Status',
      render: (e) => (
        <Badge variant={e.ativa ? 'success' : 'danger'}>
          {e.ativa ? 'Ativa' : 'Inativa'}
        </Badge>
      ),
    },
    {
      header: 'Ações',
      render: (e) => (
        <div className="table-actions">
          <button type="button" className="btn btn-secondary btn-sm" onClick={() => openEdit(e)}>
            <Edit3 size={15} /> Editar
          </button>
          <button
            type="button"
            className={`btn btn-sm ${e.ativa ? 'btn-outline-danger' : 'btn-outline-success'}`}
            onClick={() => handleToggleAtiva(e)}
          >
            <Power size={15} /> {e.ativa ? 'Desativar' : 'Ativar'}
          </button>
        </div>
      ),
    },
  ];

  return (
    <div className="page-container">
      <div className="page-header">
        <div>
          <h2>{isAdminEmpresa ? 'Empresas Clientes' : 'Empresas de SST'}</h2>
          <p className="page-subtitle">
            {isAdminEmpresa
              ? 'Cadastre e gerencie as empresas clientes vinculadas à sua empresa de SST e crie o login de acesso do representante de RH.'
              : 'Cadastre as empresas de SST na plataforma vinculando o respectivo Administrador da Empresa SST.'}
          </p>
        </div>
        <button type="button" className="btn btn-primary" onClick={openCreate}>
          <Plus size={18} /> {isAdminEmpresa ? 'Nova Empresa Cliente' : 'Nova Empresa SST'}
        </button>
      </div>

      <div className="alert alert-info" style={{ marginBottom: '1rem' }}>
        <Info size={18} style={{ flexShrink: 0, marginTop: 2 }} />
        {isAdminEmpresa ? (
          <div>
            <strong>Vínculo Cliente ↔ SST:</strong> ao cadastrar uma <strong>Empresa Cliente</strong>, o sistema gera automaticamente o login e a senha temporária do representante de <strong>RH</strong>, responsável pelos dados dos colaboradores, estrutura da empresa e agendamentos de exames.
          </div>
        ) : (
          <div>
            <strong>Separação de responsabilidades:</strong> a T.I. cadastra apenas empresas de <strong>SST</strong> com seu Administrador principal. Cada empresa de SST cadastra sua equipe (Especialistas SST e Médicos) e suas Empresas Clientes com os respectivos representantes de RH.
          </div>
        )}
      </div>

      {createdAdminInfo && (
        <div className="temp-password-banner">
          <div className="temp-password-content">
            <div className="temp-password-header">
              <KeyRound size={20} />
              <strong>{createdAdminInfo.acao || 'Conta Principal da Empresa'} — Credencial Temporária</strong>
            </div>
            <p>
              Empresa: <strong>{createdAdminInfo.empresa}</strong> ({createdAdminInfo.nome} &mdash;{' '}
              <code>{createdAdminInfo.email}</code>). Compartilhe a senha temporária com o responsável; ela também foi enfileirada por e-mail e deverá ser alterada no primeiro login.
            </p>
            <div className="temp-password-box">
              <code>{createdAdminInfo.senhaTemporaria}</code>
              <button type="button" className="btn btn-primary btn-sm" onClick={copyTempPassword}>
                {copied ? <Check size={16} /> : <Copy size={16} />}
                {copied ? 'Copiado!' : 'Copiar Senha'}
              </button>
            </div>
          </div>
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            onClick={() => setCreatedAdminInfo(null)}
          >
            Fechar aviso
          </button>
        </div>
      )}

      <div className="card">
        <Table
          columns={columns}
          data={empresas}
          loading={loading}
          emptyTitle="Nenhuma empresa cadastrada"
        />
      </div>

      <Modal
        isOpen={modalOpen}
        onClose={() => setModalOpen(false)}
        title={
          editing
            ? isAdminEmpresa
              ? 'Editar Empresa Cliente'
              : 'Editar Empresa SST'
            : isAdminEmpresa
              ? 'Nova Empresa Cliente'
              : 'Nova Empresa SST'
        }
        size="lg"
        footer={
          <>
            <button
              type="button"
              className="btn btn-secondary"
              onClick={() => setModalOpen(false)}
              disabled={saving}
            >
              Cancelar
            </button>
            <button type="submit" form="empresa-form" className="btn btn-primary" disabled={saving}>
              {saving ? 'Salvando...' : 'Salvar Empresa'}
            </button>
          </>
        }
      >
        {errorMsg && (
          <div className="alert alert-danger" style={{ marginBottom: '1rem' }}>
            <AlertCircle size={18} />
            <span>{errorMsg}</span>
          </div>
        )}

        <form id="empresa-form" onSubmit={handleSave}>
          <div className="form-row-2">
            <FormField label="CNPJ" required error={fieldErrors.cnpj}>
              <input
                type="text"
                className="form-control"
                placeholder="00.000.000/0000-00"
                value={form.cnpj}
                onChange={(e) => setForm({ ...form, cnpj: formatCNPJ(e.target.value) })}
                required
              />
            </FormField>

            <FormField label="Porte da Empresa" required error={fieldErrors.porte}>
              <select
                className="form-control"
                value={form.porte}
                onChange={(e) => setForm({ ...form, porte: e.target.value })}
              >
                {Object.entries(PORTE_LABELS).map(([k, label]) => (
                  <option key={k} value={k}>
                    {label}
                  </option>
                ))}
              </select>
            </FormField>
          </div>

          <FormField label="Razão Social" required error={fieldErrors.razaoSocial}>
            <input
              type="text"
              className="form-control"
              value={form.razaoSocial}
              onChange={(e) => setForm({ ...form, razaoSocial: e.target.value })}
              required
            />
          </FormField>

          <div className="form-row-2">
            <FormField label="Nome Fantasia" error={fieldErrors.nomeFantasia}>
              <input
                type="text"
                className="form-control"
                value={form.nomeFantasia}
                onChange={(e) => setForm({ ...form, nomeFantasia: e.target.value })}
              />
            </FormField>

            <FormField label="Setor de Atuação (CNAE / Ramo)" required error={fieldErrors.setorAtuacao}>
              <input
                type="text"
                className="form-control"
                placeholder="Ex: Indústria Metalúrgica, Construção Civil..."
                value={form.setorAtuacao}
                onChange={(e) => setForm({ ...form, setorAtuacao: e.target.value })}
                required
              />
            </FormField>
          </div>

          <div className="form-row-3">
            <FormField label="Responsável / Contato" error={fieldErrors.contatoNome}>
              <input
                type="text"
                className="form-control"
                value={form.contatoNome}
                onChange={(e) => setForm({ ...form, contatoNome: e.target.value })}
              />
            </FormField>

            <FormField label="E-mail de Contato" required error={fieldErrors.emailContato}>
              <input
                type="email"
                className="form-control"
                value={form.emailContato}
                onChange={(e) => setForm({ ...form, emailContato: e.target.value })}
                required
              />
            </FormField>

            <FormField label="Telefone" error={fieldErrors.telefone}>
              <input
                type="text"
                className="form-control"
                placeholder="(11) 99999-9999"
                value={form.telefone}
                onChange={(e) => setForm({ ...form, telefone: formatPhone(e.target.value) })}
              />
            </FormField>
          </div>

          <div
            style={{
              marginTop: '1.25rem',
              paddingTop: '1rem',
              borderTop: '1px solid var(--border-color, #e2e8f0)',
            }}
          >
            <div
              style={{
                display: 'flex',
                alignItems: 'center',
                gap: '0.5rem',
                fontWeight: 600,
                marginBottom: '0.5rem',
              }}
            >
              <ShieldCheck size={18} />
              <span>
                {isAdminEmpresa
                  ? 'Representante de RH (Empresa Cliente)'
                  : 'Administrador da Empresa SST'}
              </span>
            </div>

            <p className="text-xs text-muted" style={{ marginBottom: '0.75rem' }}>
              {editing
                ? isAdminEmpresa
                  ? 'Edite o e-mail e o nome do representante de RH desta empresa cliente, ative/inative o acesso ou gere uma nova senha temporária.'
                  : 'Edite o e-mail e o nome do Administrador da Empresa SST, controle se está ativo ou gere uma nova senha temporária.'
                : isAdminEmpresa
                  ? 'Ao cadastrar a empresa cliente, será criada automaticamente a conta do representante de RH com senha temporária para gestão de colaboradores, estrutura e agendamentos.'
                  : 'Ao cadastrar a empresa de SST, será criada automaticamente a conta de Administrador da Empresa SST vinculada a este e-mail.'}
            </p>

            <div className="form-row">
              <FormField
                label={isAdminEmpresa ? 'E-mail de login do RH' : 'E-mail do Admin Empresa SST'}
                required={!editing || !!editing?.adminEmail}
                error={fieldErrors.adminEmail}
                hint={
                  editing
                    ? 'Alterar o e-mail gera automaticamente nova senha temporária para o novo endereço.'
                    : 'Receberá a senha temporária de acesso.'
                }
              >
                <input
                  type="email"
                  className="form-control"
                  placeholder={isAdminEmpresa ? 'rh@clientee.com.br' : 'admin@empresasst.com.br'}
                  value={form.adminEmail}
                  onChange={(e) => setForm({ ...form, adminEmail: e.target.value })}
                  required={!editing || !!editing?.adminEmail}
                />
              </FormField>

              <FormField
                label={isAdminEmpresa ? 'Nome do representante de RH' : 'Nome do Admin Empresa SST'}
                error={fieldErrors.adminNome}
              >
                <input
                  type="text"
                  className="form-control"
                  placeholder="Ex: Maria Oliveira"
                  value={form.adminNome}
                  onChange={(e) => setForm({ ...form, adminNome: e.target.value })}
                />
              </FormField>
            </div>

            {editing && form.adminEmail.trim() && (
              <div
                style={{
                  display: 'flex',
                  flexDirection: 'column',
                  gap: '0.5rem',
                  marginTop: '0.75rem',
                  padding: '0.75rem',
                  borderRadius: 8,
                  backgroundColor: 'var(--bg-muted, #f8fafc)',
                }}
              >
                <label style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', cursor: 'pointer' }}>
                  <input
                    type="checkbox"
                    checked={form.adminAtivo}
                    onChange={(e) => setForm({ ...form, adminAtivo: e.target.checked })}
                  />
                  <span>
                    {isAdminEmpresa
                      ? 'Representante de RH ativo (permitir acesso ao sistema)'
                      : 'Admin Empresa SST ativo (permitir acesso ao sistema)'}
                  </span>
                </label>
                <label style={{ display: 'flex', alignItems: 'center', gap: '0.5rem', cursor: 'pointer' }}>
                  <input
                    type="checkbox"
                    checked={form.redefinirSenhaAdmin}
                    onChange={(e) => setForm({ ...form, redefinirSenhaAdmin: e.target.checked })}
                  />
                  <span>
                    {isAdminEmpresa
                      ? 'Gerar nova senha temporária para o RH ao salvar'
                      : 'Gerar nova senha temporária ao salvar'}
                  </span>
                </label>
              </div>
            )}
          </div>
        </form>
      </Modal>
    </div>
  );
}
