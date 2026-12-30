import React, { useCallback, useEffect, useRef, useState } from 'react';
import {
  Activity,
  AlertOctagon,
  BarChart3,
  Flame,
  FlaskConical,
  Gauge,
  LayoutDashboard,
  LogOut,
  Menu,
  Radio,
  RefreshCw,
  Sliders,
  Swords,
  Users,
  X,
} from 'lucide-react';
import { AnalyticsMixpanelView } from './components/AnalyticsMixpanelView';
import { AuthGate } from './components/AuthGate';
import { ErrorsSentryView } from './components/ErrorsSentryView';
import { HeatmapsHotjarView } from './components/HeatmapsHotjarView';
import { LiveMatchesView } from './components/LiveMatchesView';
import { LiveOpsAuditView } from './components/LiveOpsAuditView';
import { OverviewView } from './components/OverviewView';
import { PerformanceGrafanaView } from './components/PerformanceGrafanaView';
import { PlayersDirectoryView } from './components/PlayersDirectoryView';
import { DashboardSkeleton, ErrorBanner, ToastStack } from './components/ui/Primitives';
import { createSandboxSnapshot } from './fixtures/demoData';
import { formatTime } from './lib/formatters';
import { supabase } from './lib/supabase';
import {
  checkAdminStatus,
  fetchLiveAdminBundle,
  moderatePlayerBan,
  saveLiveConfig,
  subscribeRealtimeTelemetry,
  updateErrorGroupStatus,
} from './services/adminApi';
import type {
  AdminSnapshotBundle,
  AuthGateState,
  ErrorStatus,
  NavSection,
  TimeWindowHours,
  ToastNotice,
} from './types/telemetry';

const NAV_ITEMS: Array<{
  id: NavSection;
  label: string;
  sub: string;
  icon: React.ReactNode;
}> = [
  { id: 'overview', label: "Vue d'Ensemble", sub: 'Mission Control', icon: <LayoutDashboard className="h-4 w-4" /> },
  { id: 'errors', label: 'Erreurs & Crashs', sub: 'Sentry', icon: <AlertOctagon className="h-4 w-4" /> },
  { id: 'analytics', label: 'Analytics & Funnels', sub: 'Mixpanel', icon: <BarChart3 className="h-4 w-4" /> },
  { id: 'heatmaps', label: 'Heatmaps 9×9 & UX', sub: 'Hotjar', icon: <Flame className="h-4 w-4" /> },
  { id: 'performance', label: 'Perf & GPU', sub: 'Grafana', icon: <Gauge className="h-4 w-4" /> },
  { id: 'players', label: 'Joueurs & Ligues', sub: 'Ascension ∞', icon: <Users className="h-4 w-4" /> },
  { id: 'matches', label: 'Matchs Live', sub: 'Cross-Play', icon: <Swords className="h-4 w-4" /> },
  { id: 'liveops', label: 'Live-Ops & Audit', sub: 'Gouvernance', icon: <Sliders className="h-4 w-4" /> },
];

type LoadState =
  | { status: 'loading' }
  | { status: 'error'; error: string }
  | { status: 'ready'; bundle: AdminSnapshotBundle };

export function App(): React.JSX.Element {
  const [authState, setAuthState] = useState<AuthGateState>({ status: 'loading' });
  const [activeSection, setActiveSection] = useState<NavSection>('overview');
  const [windowHours, setWindowHours] = useState<TimeWindowHours>(24);
  const [loadState, setLoadState] = useState<LoadState>({ status: 'loading' });
  const [refreshing, setRefreshing] = useState(false);
  const [realtimeLive, setRealtimeLive] = useState(false);
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [toasts, setToasts] = useState<ToastNotice[]>([]);

  const realtimeDebounceRef = useRef<number | null>(null);

  const pushToast = useCallback((message: string, tone: ToastNotice['tone'] = 'info') => {
    const id = `${Date.now()}_${Math.random().toString(36).slice(2, 7)}`;
    setToasts((prev) => [...prev.slice(-3), { id, tone, message }]);
    window.setTimeout(() => {
      setToasts((prev) => prev.filter((t) => t.id !== id));
    }, 4500);
  }, []);

  const refreshAuth = useCallback(async () => {
    setAuthState({ status: 'loading' });
    const {
      data: { session },
    } = await supabase.auth.getSession();
    if (!session) {
      setAuthState({ status: 'unauthenticated', error: null });
      return;
    }
    try {
      const st = await checkAdminStatus();
      if (st.is_admin) {
        setAuthState({ status: 'authenticated', admin: st, mode: 'live' });
      } else if (st.needs_bootstrap) {
        setAuthState({ status: 'needs_bootstrap', email: st.email || session.user.email || '' });
      } else {
        setAuthState({ status: 'forbidden', email: st.email || session.user.email || '' });
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message : 'Erreur vérification admin.';
      setAuthState({ status: 'unauthenticated', error: msg });
    }
  }, []);

  useEffect(() => {
    void refreshAuth();
  }, [refreshAuth]);

  const loadData = useCallback(
    async (silent: boolean = false) => {
      if (authState.status !== 'authenticated') return;
      if (!silent) {
        setRefreshing(true);
      }
      if (authState.mode === 'sandbox') {
        setLoadState({ status: 'ready', bundle: createSandboxSnapshot(windowHours) });
        setRefreshing(false);
        return;
      }
      try {
        const bundle = await fetchLiveAdminBundle(windowHours);
        setLoadState({ status: 'ready', bundle });
      } catch (err) {
        const msg = err instanceof Error ? err.message : 'Impossible de charger la télémétrie.';
        setLoadState((prev) =>
          prev.status === 'ready' ? prev : { status: 'error', error: msg },
        );
        pushToast(msg, 'error');
      } finally {
        setRefreshing(false);
      }
    },
    [authState, windowHours, pushToast],
  );

  useEffect(() => {
    if (authState.status !== 'authenticated') return;
    setLoadState({ status: 'loading' });
    void loadData(false);
  }, [authState, windowHours, loadData]);

  // Live Supabase Realtime WebSocket stream in Production mode
  useEffect(() => {
    if (authState.status !== 'authenticated' || authState.mode !== 'live') {
      setRealtimeLive(false);
      return;
    }
    const ch = subscribeRealtimeTelemetry(() => {
      if (realtimeDebounceRef.current !== null) {
        window.clearTimeout(realtimeDebounceRef.current);
      }
      realtimeDebounceRef.current = window.setTimeout(() => {
        void loadData(true);
      }, 900);
    });
    setRealtimeLive(true);
    return () => {
      if (realtimeDebounceRef.current !== null) {
        window.clearTimeout(realtimeDebounceRef.current);
      }
      void supabase.removeChannel(ch);
      setRealtimeLive(false);
    };
  }, [authState, loadData]);

  // Mutations (work cleanly in BOTH Production Supabase & isolated Sandbox!)
  const handleChangeErrorStatus = async (
    fingerprint: string,
    status: ErrorStatus,
  ): Promise<void> => {
    if (authState.status !== 'authenticated') return;
    if (authState.mode === 'sandbox') {
      setLoadState((prev) => {
        if (prev.status !== 'ready') return prev;
        const nextErrors = prev.bundle.errors.map((e) =>
          e.fingerprint === fingerprint ? { ...e, status } : e,
        );
        const openCnt = nextErrors.filter(
          (e) => e.status === 'open' || e.status === 'investigating',
        ).length;
        return {
          status: 'ready',
          bundle: {
            ...prev.bundle,
            errors: nextErrors,
            overview: {
              ...prev.bundle.overview,
              kpis: { ...prev.bundle.overview.kpis, open_errors: openCnt },
            },
            auditLogs: [
              {
                id: Date.now(),
                admin_id: 'sandbox',
                admin_email: 'sandbox@mawarivals.app',
                action: 'error_status_changed',
                target_type: 'error_group',
                target_id: fingerprint,
                details: { status, mode: 'sandbox' },
                created_at: new Date().toISOString(),
              },
              ...prev.bundle.auditLogs,
            ],
          },
        };
      });
      pushToast(`Incident mis à jour (${status}) en mode Bac à Sable.`, 'success');
      return;
    }

    const res = await updateErrorGroupStatus(fingerprint, status);
    if (!res.ok) {
      pushToast(res.error ?? 'Échec mise à jour statut.', 'error');
      return;
    }
    pushToast(`Groupe d'erreurs passé en statut « ${status} ».`, 'success');
    await loadData(true);
  };

  const handleModerateBan = async (
    playerId: string,
    banned: boolean,
    reason: string,
  ): Promise<void> => {
    if (authState.status !== 'authenticated') return;
    if (authState.mode === 'sandbox') {
      setLoadState((prev) => {
        if (prev.status !== 'ready') return prev;
        return {
          status: 'ready',
          bundle: {
            ...prev.bundle,
            players: prev.bundle.players.map((p) =>
              p.id === playerId ? { ...p, is_banned: banned, ban_reason: banned ? reason : '' } : p,
            ),
            auditLogs: [
              {
                id: Date.now(),
                admin_id: 'sandbox',
                admin_email: 'sandbox@mawarivals.app',
                action: banned ? 'player_banned' : 'player_unbanned',
                target_type: 'player',
                target_id: playerId,
                details: { reason, mode: 'sandbox' },
                created_at: new Date().toISOString(),
              },
              ...prev.bundle.auditLogs,
            ],
          },
        };
      });
      pushToast(
        banned ? 'Joueur suspendu (Bac à Sable).' : 'Suspension levée (Bac à Sable).',
        'success',
      );
      return;
    }

    const res = await moderatePlayerBan(playerId, banned, reason);
    if (!res.ok) {
      pushToast(res.error ?? 'Échec action de modération.', 'error');
      return;
    }
    pushToast(banned ? 'Compte joueur suspendu.' : 'Compte joueur réactivé.', 'success');
    await loadData(true);
  };

  const handleSaveLiveConfig = async (
    key: string,
    value: Record<string, unknown>,
    description?: string,
  ): Promise<void> => {
    if (authState.status !== 'authenticated') return;
    if (authState.mode === 'sandbox') {
      setLoadState((prev) => {
        if (prev.status !== 'ready') return prev;
        return {
          status: 'ready',
          bundle: {
            ...prev.bundle,
            liveConfig: prev.bundle.liveConfig.map((c) =>
              c.key === key ? { ...c, value, updated_at: new Date().toISOString() } : c,
            ),
            auditLogs: [
              {
                id: Date.now(),
                admin_id: 'sandbox',
                admin_email: 'sandbox@mawarivals.app',
                action: 'live_config_updated',
                target_type: 'live_config',
                target_id: key,
                details: { value, mode: 'sandbox' },
                created_at: new Date().toISOString(),
              },
              ...prev.bundle.auditLogs,
            ],
          },
        };
      });
      pushToast(`Config « ${key} » appliquée (Bac à Sable).`, 'success');
      return;
    }

    const res = await saveLiveConfig(key, value, description);
    if (!res.ok) {
      pushToast(res.error ?? 'Échec sauvegarde config.', 'error');
      return;
    }
    pushToast(`Configuration Live-Ops « ${key} » publiée en production.`, 'success');
    await loadData(true);
  };

  const handleSignOut = async (): Promise<void> => {
    if (authState.status === 'authenticated' && authState.mode === 'live') {
      await supabase.auth.signOut();
    }
    await refreshAuth();
  };

  if (authState.status !== 'authenticated') {
    return (
      <AuthGate
        authState={authState}
        onRefreshAuth={refreshAuth}
        onEnterSandbox={() =>
          setAuthState({
            status: 'authenticated',
            mode: 'sandbox',
            admin: {
              is_admin: true,
              role: 'owner',
              email: 'sandbox@mawarivals.app',
              display_name: 'Propriétaire (Bac à Sable)',
              needs_bootstrap: false,
            },
          })
        }
      />
    );
  }

  const openErrorsBadge =
    loadState.status === 'ready' ? loadState.bundle.overview.kpis.open_errors : 0;

  const sidebarContent = (
    <div className="flex h-full flex-col">
      <div className="flex items-center justify-between gap-2 border-b border-[#1F2D45] px-4 py-4">
        <div className="flex items-center gap-2.5 min-w-0">
          <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border border-cyan-500/40 bg-cyan-500/15 text-cyan-300">
            <Activity className="h-4 w-4" aria-hidden="true" />
          </div>
          <div className="min-w-0">
            <div className="truncate text-sm font-semibold text-slate-50">MAWA Admin</div>
            <div className="truncate font-mono text-[10px] text-slate-400">Command Center v2.1</div>
          </div>
        </div>
        <button
          type="button"
          onClick={() => setMobileMenuOpen(false)}
          aria-label="Fermer le menu"
          className="inline-flex h-8 w-8 items-center justify-center rounded-lg text-slate-400 hover:bg-slate-800 lg:hidden"
        >
          <X className="h-4 w-4" />
        </button>
      </div>

      <nav className="flex-1 space-y-1 overflow-y-auto px-3 py-3" aria-label="Navigation principale">
        {NAV_ITEMS.map((item) => {
          const isActive = activeSection === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => {
                setActiveSection(item.id);
                setMobileMenuOpen(false);
              }}
              aria-current={isActive ? 'page' : undefined}
              className={`flex min-h-[44px] w-full items-center justify-between gap-2 rounded-lg px-3 py-2 text-left text-xs transition-colors ${
                isActive
                  ? 'border border-cyan-500/40 bg-cyan-500/14 text-cyan-100 font-semibold'
                  : 'border border-transparent text-slate-300 hover:bg-[#141D2E] hover:text-slate-50'
              }`}
            >
              <span className="flex items-center gap-2.5 min-w-0">
                <span className={isActive ? 'text-cyan-300' : 'text-slate-400'}>{item.icon}</span>
                <span className="min-w-0">
                  <span className="block truncate">{item.label}</span>
                  <span className="block font-mono text-[10px] font-normal text-slate-500">
                    {item.sub}
                  </span>
                </span>
              </span>
              {item.id === 'errors' && openErrorsBadge > 0 && (
                <span className="rounded-full bg-rose-500/20 px-2 py-0.5 font-mono text-[10px] font-semibold text-rose-200 tabular-nums">
                  {openErrorsBadge}
                </span>
              )}
            </button>
          );
        })}
      </nav>

      <div className="border-t border-[#1F2D45] p-3 text-xs">
        <div className="rounded-lg border border-[#1F2D45] bg-[#0A101C] px-3 py-2">
          <div className="truncate font-medium text-slate-100">{authState.admin.display_name}</div>
          <div className="truncate font-mono text-[10px] text-slate-400">
            {authState.admin.email} • {authState.admin.role.toUpperCase()}
          </div>
        </div>
        <button
          type="button"
          onClick={handleSignOut}
          className="mt-2 flex min-h-[40px] w-full items-center justify-center gap-2 rounded-lg border border-[#24344F] bg-[#101829] text-xs font-medium text-slate-300 hover:bg-[#18243A] hover:text-slate-100"
        >
          <LogOut className="h-3.5 w-3.5" />
          {authState.mode === 'sandbox' ? 'Quitter le Bac à Sable' : 'Déconnexion'}
        </button>
      </div>
    </div>
  );

  return (
    <div className="flex min-h-screen bg-[#070B13] text-slate-100">
      {/* Desktop Sidebar */}
      <aside className="hidden w-64 shrink-0 border-r border-[#1F2D45] bg-[#0B101C] lg:block">
        <div className="sticky top-0 h-screen">{sidebarContent}</div>
      </aside>

      {/* Mobile Drawer */}
      {mobileMenuOpen && (
        <div className="fixed inset-0 z-50 flex lg:hidden" role="dialog" aria-modal="true">
          <div className="w-72 max-w-[82vw] border-r border-[#1F2D45] bg-[#0B101C] shadow-2xl">
            {sidebarContent}
          </div>
          <button
            type="button"
            aria-label="Fermer le tiroir de navigation"
            className="flex-1 bg-black/70"
            onClick={() => setMobileMenuOpen(false)}
          />
        </div>
      )}

      {/* Main Content */}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-30 flex flex-wrap items-center justify-between gap-3 border-b border-[#1F2D45] bg-[#070B13]/95 px-4 py-3 backdrop-blur">
          <div className="flex items-center gap-3 min-w-0">
            <button
              type="button"
              onClick={() => setMobileMenuOpen(true)}
              aria-label="Ouvrir le menu de navigation"
              className="inline-flex h-10 w-10 items-center justify-center rounded-lg border border-[#24344F] bg-[#0E1422] text-slate-200 lg:hidden"
            >
              <Menu className="h-5 w-5" />
            </button>
            <div className="min-w-0">
              <h1 className="truncate text-base font-semibold text-slate-50">
                {NAV_ITEMS.find((n) => n.id === activeSection)?.label}
              </h1>
              <p className="font-mono text-[11px] text-slate-400">
                {loadState.status === 'ready'
                  ? `Dernière synchro : ${formatTime(loadState.bundle.fetchedAt)}`
                  : 'Synchronisation…'}
              </p>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            {authState.mode === 'sandbox' ? (
              <span className="inline-flex items-center gap-1.5 rounded-full border border-amber-500/45 bg-amber-500/15 px-3 py-1 font-mono text-[11px] font-medium text-amber-200">
                <FlaskConical className="h-3.5 w-3.5" />
                BAC À SABLE • DONNÉES SIMULÉES
              </span>
            ) : (
              <span className="inline-flex items-center gap-1.5 rounded-full border border-emerald-500/40 bg-emerald-500/15 px-3 py-1 font-mono text-[11px] font-medium text-emerald-200">
                <Radio className="h-3.5 w-3.5" />
                {realtimeLive ? 'PRODUCTION LIVE • WS ACTIF' : 'PRODUCTION SUPABASE'}
              </span>
            )}

            <select
              aria-label="Fenêtre temporelle d'analyse"
              value={windowHours}
              onChange={(e) => setWindowHours(Number(e.target.value) as TimeWindowHours)}
              className="min-h-[38px] rounded-lg border border-[#24344F] bg-[#0E1422] px-2.5 text-xs text-slate-200"
            >
              <option value={1}>Dernière heure</option>
              <option value={6}>6 dernières heures</option>
              <option value={24}>24 heures</option>
              <option value={168}>7 jours</option>
              <option value={720}>30 jours</option>
            </select>

            <button
              type="button"
              disabled={refreshing}
              onClick={() => void loadData(false)}
              aria-label="Actualiser les métriques"
              className="inline-flex min-h-[38px] items-center gap-1.5 rounded-lg border border-[#24344F] bg-[#0E1422] px-3 text-xs font-medium text-slate-200 hover:border-cyan-500/40 hover:bg-[#141D2E] disabled:opacity-50"
            >
              <RefreshCw className={`h-3.5 w-3.5 ${refreshing ? 'animate-spin' : ''}`} />
              Actualiser
            </button>
          </div>
        </header>

        <main className="flex-1 p-4 sm:p-6">
          {loadState.status === 'loading' && <DashboardSkeleton />}
          {loadState.status === 'error' && (
            <ErrorBanner message={loadState.error} onRetry={() => void loadData(false)} />
          )}
          {loadState.status === 'ready' && (
            <>
              {activeSection === 'overview' && (
                <OverviewView bundle={loadState.bundle} onNavigate={setActiveSection} />
              )}
              {activeSection === 'errors' && (
                <ErrorsSentryView
                  errors={loadState.bundle.errors}
                  onChangeStatus={handleChangeErrorStatus}
                />
              )}
              {activeSection === 'analytics' && (
                <AnalyticsMixpanelView
                  bundle={loadState.bundle}
                  onToast={(m, t) => pushToast(m, t)}
                />
              )}
              {activeSection === 'heatmaps' && (
                <HeatmapsHotjarView heatmaps={loadState.bundle.heatmaps} />
              )}
              {activeSection === 'performance' && (
                <PerformanceGrafanaView sessions={loadState.bundle.sessions} />
              )}
              {activeSection === 'players' && (
                <PlayersDirectoryView
                  players={loadState.bundle.players}
                  onModerateBan={handleModerateBan}
                  onToast={(m, t) => pushToast(m, t)}
                />
              )}
              {activeSection === 'matches' && (
                <LiveMatchesView matches={loadState.bundle.matches} />
              )}
              {activeSection === 'liveops' && (
                <LiveOpsAuditView
                  configs={loadState.bundle.liveConfig}
                  auditLogs={loadState.bundle.auditLogs}
                  admins={loadState.bundle.admins}
                  onSaveConfig={handleSaveLiveConfig}
                />
              )}
            </>
          )}
        </main>
      </div>

      <ToastStack
        toasts={toasts}
        onDismiss={(id) => setToasts((prev) => prev.filter((t) => t.id !== id))}
      />
    </div>
  );
}
