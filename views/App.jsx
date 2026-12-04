import React from 'react';
import { BrowserRouter, Routes, Route, Navigate, useLocation } from 'react-router-dom';
import { useAuth } from './context/AuthContext';
import { getHomeRouteForPerfil } from './utils/formatters';
import { Loading } from './components/ui/Common';
import { AppLayout } from './components/AppLayout';

import { LoginPage } from './pages/LoginPage';
import { TrocarSenhaPage } from './pages/TrocarSenhaPage';
import { UsuariosPage } from './pages/admin/UsuariosPage';
import { EmpresasPage } from './pages/admin/EmpresasPage';
import { CatalogosPage } from './pages/admin/CatalogosPage';
import { EstruturaPage } from './pages/EstruturaPage';
import { MatrizExamesPage } from './pages/MatrizExamesPage';
import { ColaboradoresPage } from './pages/ColaboradoresPage';
import { ColaboradorDetalhePage } from './pages/ColaboradorDetalhePage';
import { ExamesPage } from './pages/ExamesPage';
import { DashboardPage } from './pages/DashboardPage';
import { VolumetriaPage } from './pages/VolumetriaPage';
import { FilasAtendimentoPage } from './pages/FilasAtendimentoPage';
import { RelatoriosPage } from './pages/RelatoriosPage';
import { FilaEspecialistaPage } from './pages/FilaEspecialistaPage';
import { ConsultaRhPage } from './pages/ConsultaRhPage';
import { FilaExamesMedicoPage } from './pages/FilaExamesMedicoPage';
import { FilaLaudosMedicoPage } from './pages/FilaLaudosMedicoPage';
import { HistoricoMedicoPage } from './pages/HistoricoMedicoPage';
import { AgenteIAPage } from './pages/AgenteIAPage';
import { NotificacoesPage } from './pages/NotificacoesPage';

function ProtectedRoute({ children, allowedRoles, allowDuringPasswordChange = false }) {
  const { user, loading } = useAuth();
  const location = useLocation();

  if (loading) {
    return (
      <div className="full-page-loading">
        <Loading text="Verificando sessão..." />
      </div>
    );
  }

  if (!user) {
    return <Navigate to="/login" state={{ from: location }} replace />;
  }

  if (user.deveTrocarSenha && !allowDuringPasswordChange) {
    return <Navigate to="/trocar-senha" replace />;
  }

  if (allowedRoles && !allowedRoles.includes(user.perfil)) {
    return <Navigate to={getHomeRouteForPerfil(user.perfil)} replace />;
  }

  return children;
}

function HomeRedirect() {
  const { user } = useAuth();
  if (!user) {
    return <Navigate to="/login" replace />;
  }
  return <Navigate to={getHomeRouteForPerfil(user.perfil)} replace />;
}

export default function App() {
  const { user } = useAuth();

  return (
    <BrowserRouter>
      <Routes>
        <Route path="/login" element={<LoginPage />} />

        {/* Se deveTrocarSenha for true, renderiza TrocarSenhaPage isolada sem sidebar; caso contrário, dentro do layout */}
        <Route
          path="/trocar-senha"
          element={
            <ProtectedRoute allowDuringPasswordChange>
              {user?.deveTrocarSenha ? <TrocarSenhaPage /> : <AppLayout />}
            </ProtectedRoute>
          }
        >
          {!user?.deveTrocarSenha && <Route index element={<TrocarSenhaPage />} />}
        </Route>

        {/* Rotas autenticadas dentro do AppLayout */}
        <Route
          element={
            <ProtectedRoute>
              <AppLayout />
            </ProtectedRoute>
          }
        >
          <Route path="/" element={<HomeRedirect />} />

          {/* Gestão de Usuários e Empresas */}
          <Route
            path="/usuarios"
            element={
              <ProtectedRoute allowedRoles={['ADMINISTRADOR', 'ADMIN_EMPRESA']}>
                <UsuariosPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/empresas"
            element={
              <ProtectedRoute allowedRoles={['ADMINISTRADOR', 'ADMIN_EMPRESA']}>
                <EmpresasPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/catalogos"
            element={
              <ProtectedRoute allowedRoles={['ADMINISTRADOR']}>
                <CatalogosPage />
              </ProtectedRoute>
            }
          />

          {/* Dashboard Geral (Admin SST, Especialista SST, RH Cliente) */}
          <Route
            path="/dashboard"
            element={
              <ProtectedRoute allowedRoles={['ADMIN_EMPRESA', 'ESPECIALISTA_SST', 'RH_EMPRESA']}>
                <DashboardPage />
              </ProtectedRoute>
            }
          />

          {/* Páginas exclusivas do Administrador da Empresa SST */}
          <Route
            path="/volumetria"
            element={
              <ProtectedRoute allowedRoles={['ADMIN_EMPRESA']}>
                <VolumetriaPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/filas-atendimento"
            element={
              <ProtectedRoute allowedRoles={['ADMIN_EMPRESA']}>
                <FilasAtendimentoPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/relatorios"
            element={
              <ProtectedRoute allowedRoles={['ADMIN_EMPRESA']}>
                <RelatoriosPage />
              </ProtectedRoute>
            }
          />

          {/* Páginas exclusivas do Especialista SST */}
          <Route
            path="/matriz-exames"
            element={
              <ProtectedRoute allowedRoles={['ESPECIALISTA_SST']}>
                <MatrizExamesPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/fila-especialista"
            element={
              <ProtectedRoute allowedRoles={['ESPECIALISTA_SST']}>
                <FilaEspecialistaPage />
              </ProtectedRoute>
            }
          />

          {/* Páginas exclusivas do RH da Empresa Cliente */}
          <Route
            path="/estrutura"
            element={
              <ProtectedRoute allowedRoles={['RH_EMPRESA']}>
                <EstruturaPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/colaboradores"
            element={
              <ProtectedRoute allowedRoles={['RH_EMPRESA']}>
                <ColaboradoresPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/colaboradores/:id"
            element={
              <ProtectedRoute allowedRoles={['RH_EMPRESA']}>
                <ColaboradorDetalhePage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/consulta-documentos"
            element={
              <ProtectedRoute allowedRoles={['RH_EMPRESA']}>
                <ConsultaRhPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/agendamentos"
            element={
              <ProtectedRoute allowedRoles={['RH_EMPRESA']}>
                <ExamesPage />
              </ProtectedRoute>
            }
          />

          {/* Páginas exclusivas do Médico do Trabalho */}
          <Route
            path="/assinaturas-exames"
            element={
              <ProtectedRoute allowedRoles={['MEDICO_TRABALHO']}>
                <FilaExamesMedicoPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/assinaturas-laudos"
            element={
              <ProtectedRoute allowedRoles={['MEDICO_TRABALHO']}>
                <FilaLaudosMedicoPage />
              </ProtectedRoute>
            }
          />
          <Route
            path="/historico-medico"
            element={
              <ProtectedRoute allowedRoles={['MEDICO_TRABALHO']}>
                <HistoricoMedicoPage />
              </ProtectedRoute>
            }
          />

          {/* Assistente IA (Especialista SST e RH Empresa Cliente) */}
          <Route
            path="/ia"
            element={
              <ProtectedRoute allowedRoles={['ESPECIALISTA_SST', 'RH_EMPRESA']}>
                <AgenteIAPage />
              </ProtectedRoute>
            }
          />

          {/* Conta e Notificações (todos os usuários) */}
          <Route path="/notificacoes" element={<NotificacoesPage />} />
          <Route path="/minha-conta" element={<TrocarSenhaPage />} />

          <Route path="*" element={<HomeRedirect />} />
        </Route>
      </Routes>
    </BrowserRouter>
  );
}
