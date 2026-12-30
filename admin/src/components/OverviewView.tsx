import React from 'react';
import {
  Activity,
  AlertOctagon,
  Cpu,
  Gamepad2,
  Gauge,
  Radio,
  ShieldCheck,
  Users,
} from 'lucide-react';
import {
  formatArenaName,
  formatDecimal,
  formatInt,
  formatRelativeAge,
} from '../lib/formatters';
import type { AdminSnapshotBundle, NavSection } from '../types/telemetry';
import { ActivityTimelineChart, HorizontalBarList } from './ui/Charts';
import { KpiCard, PlatformBadge, SectionCard, SeverityBadge } from './ui/Primitives';

export function OverviewView({
  bundle,
  onNavigate,
}: {
  bundle: AdminSnapshotBundle;
  onNavigate: (sec: NavSection) => void;
}): React.JSX.Element {
  const { kpis, platforms, top_arenas, timeseries } = bundle.overview;
  const activeSessions = bundle.sessions.filter((s) => s.is_active);
  const recentOpenErrors = bundle.errors
    .filter((e) => e.status === 'open' || e.status === 'investigating')
    .slice(0, 5);

  return (
    <div className="space-y-5">
      {/* Primary KPI Strip */}
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-4">
        <KpiCard
          label="Joueurs en ligne (CCU)"
          value={formatInt(kpis.ccu)}
          sublabel={`${formatInt(kpis.dau)} actifs sur la fenêtre • ${formatInt(kpis.total_players)} inscrits`}
          icon={<Radio className="h-4 w-4" />}
          tone="emerald"
          pulseLive
        />
        <KpiCard
          label="Matchs & Salons Live"
          value={`${formatInt(kpis.live_matches)} live`}
          sublabel={`${formatInt(kpis.matches_window)} événements de match sur ${bundle.overview.window_hours}h`}
          icon={<Gamepad2 className="h-4 w-4" />}
          tone="cyan"
        />
        <KpiCard
          label="Stabilité (Crash-Free)"
          value={`${formatDecimal(kpis.crash_free_pct)}%`}
          sublabel={`${formatInt(kpis.open_errors)} erreur(s) ouverte(s) • ${formatInt(kpis.fatal_errors)} fatale(s)`}
          icon={kpis.fatal_errors > 0 ? <AlertOctagon className="h-4 w-4" /> : <ShieldCheck className="h-4 w-4" />}
          tone={kpis.fatal_errors > 0 ? 'rose' : kpis.open_errors > 0 ? 'amber' : 'emerald'}
        />
        <KpiCard
          label="Performance GPU & IA"
          value={`${formatDecimal(kpis.avg_fps)} FPS`}
          sublabel={`Latence IA Grand Maître p95 : ${formatDecimal(kpis.p95_ai_ms)} ms`}
          icon={<Gauge className="h-4 w-4" />}
          tone={kpis.avg_fps >= 55 ? 'violet' : 'amber'}
        />
      </div>

      {/* Main Telemetry Grid */}
      <div className="grid grid-cols-1 gap-4 xl:grid-cols-3">
        <SectionCard
          title="Activité & Erreurs en Temps Réel (12 dernières heures)"
          subtitle="Flux agrégé Supabase • Mise à jour automatique par WebSocket"
          className="xl:col-span-2"
        >
          <ActivityTimelineChart data={timeseries} />
        </SectionCard>

        <SectionCard
          title="Répartition Plateformes"
          subtitle="Sessions et FPS moyen par cible"
          action={
            <button
              type="button"
              onClick={() => onNavigate('performance')}
              className="text-xs font-medium text-cyan-300 hover:text-cyan-200"
            >
              Détail GPU →
            </button>
          }
        >
          <HorizontalBarList
            items={platforms.map((p) => ({
              label:
                p.platform === 'desktop'
                  ? 'Desktop (Win/Mac)'
                  : p.platform === 'android'
                    ? 'Android'
                    : p.platform === 'ios'
                      ? 'iOS'
                      : p.platform === 'web'
                        ? 'Web PWA'
                        : 'Autre',
              value: p.sessions,
              meta: `${formatDecimal(p.avg_fps)} FPS`,
            }))}
            barColor="bg-cyan-500"
          />
        </SectionCard>
      </div>

      {/* Second Row: Live Stream + Top Arenas + Urgent Alerts */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        <SectionCard
          title="Flux Temps Réel (Mixpanel Stream)"
          subtitle={`${bundle.events.length} événements récents`}
          action={
            <button
              type="button"
              onClick={() => onNavigate('analytics')}
              className="text-xs font-medium text-cyan-300 hover:text-cyan-200"
            >
              Explorateur →
            </button>
          }
        >
          <div className="space-y-2 max-h-[290px] overflow-y-auto pr-1">
            {bundle.events.slice(0, 10).map((ev) => (
              <div
                key={ev.id}
                className="flex items-start justify-between gap-2 rounded-lg border border-[#19253B] bg-[#0A101C] px-3 py-2 text-xs"
              >
                <div className="min-w-0">
                  <div className="flex items-center gap-1.5">
                    <Activity className="h-3.5 w-3.5 shrink-0 text-cyan-400" aria-hidden="true" />
                    <span className="font-mono font-medium text-slate-100 truncate">
                      {ev.event_name}
                    </span>
                  </div>
                  <p className="mt-0.5 text-[11px] text-slate-400 truncate">
                    {ev.pseudo}
                    {ev.arena_id ? ` • ${formatArenaName(ev.arena_id)}` : ''}
                  </p>
                </div>
                <span className="shrink-0 font-mono text-[11px] text-slate-500">
                  {formatRelativeAge(ev.created_at)}
                </span>
              </div>
            ))}
            {bundle.events.length === 0 && (
              <p className="py-8 text-center text-xs text-slate-500">
                Aucun événement reçu sur la fenêtre sélectionnée.
              </p>
            )}
          </div>
        </SectionCard>

        <SectionCard
          title="Top Arènes Jouées"
          subtitle="Popularité sur les 40 mondes MAWA"
        >
          <HorizontalBarList
            items={top_arenas.slice(0, 7).map((a) => ({
              label: formatArenaName(a.arena_id),
              value: a.matches,
              meta: 'matchs',
            }))}
            barColor="bg-violet-500"
          />
        </SectionCard>

        <SectionCard
          title="Alertes Sentry Ouvertes"
          subtitle="Anomalies critiques et chutes FPS à traiter"
          action={
            <button
              type="button"
              onClick={() => onNavigate('errors')}
              className="text-xs font-medium text-rose-300 hover:text-rose-200"
            >
              Console Sentry →
            </button>
          }
        >
          <div className="space-y-2 max-h-[290px] overflow-y-auto pr-1">
            {recentOpenErrors.map((err) => (
              <button
                key={err.id}
                type="button"
                onClick={() => onNavigate('errors')}
                className="w-full rounded-lg border border-[#242F46] bg-[#0B101D] p-2.5 text-left transition-colors hover:border-rose-500/40"
              >
                <div className="flex items-center justify-between gap-2">
                  <SeverityBadge severity={err.severity} />
                  <span className="font-mono text-[11px] text-slate-500">
                    {formatRelativeAge(err.created_at)}
                  </span>
                </div>
                <p className="mt-1.5 line-clamp-2 text-xs font-medium text-slate-200">
                  {err.message}
                </p>
                <div className="mt-1 flex items-center gap-2 text-[11px] text-slate-400">
                  <span>{err.pseudo}</span>
                  <span>•</span>
                  <span className="font-mono">{err.platform}</span>
                </div>
              </button>
            ))}
            {recentOpenErrors.length === 0 && (
              <div className="flex flex-col items-center justify-center py-8 text-center">
                <ShieldCheck className="h-7 w-7 text-emerald-400" aria-hidden="true" />
                <p className="mt-2 text-xs font-medium text-emerald-200">
                  Aucune erreur ouverte
                </p>
                <p className="mt-0.5 text-[11px] text-slate-400">
                  Tous les clients signalent une exécution saine.
                </p>
              </div>
            )}
          </div>
        </SectionCard>
      </div>

      {/* Active Sessions Strip */}
      <SectionCard
        title={`Sessions Actives en Direct (${activeSessions.length})`}
        subtitle="Heartbeats reçus — FPS, adaptateur GPU, ligue Ascension et écran actuel"
        action={
          <button
            type="button"
            onClick={() => onNavigate('players')}
            className="inline-flex items-center gap-1.5 text-xs font-medium text-cyan-300 hover:text-cyan-200"
          >
            <Users className="h-3.5 w-3.5" />
            Tous les joueurs
          </button>
        }
      >
        {activeSessions.length === 0 ? (
          <p className="py-6 text-center text-xs text-slate-500">
            Aucun joueur connecté à cet instant. Lance le jeu pour voir ta session apparaître en
            direct.
          </p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[680px] border-collapse text-left text-xs">
              <thead>
                <tr className="border-b border-[#1F2D45] text-[11px] font-medium uppercase tracking-wider text-slate-400">
                  <th className="py-2 pr-3">Joueur</th>
                  <th className="py-2 px-3">Plateforme</th>
                  <th className="py-2 px-3">Ligue</th>
                  <th className="py-2 px-3">Écran / Arène</th>
                  <th className="py-2 px-3">GPU</th>
                  <th className="py-2 px-3 text-right">FPS</th>
                  <th className="py-2 pl-3 text-right">IA (ms)</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#162033]">
                {activeSessions.slice(0, 8).map((s) => (
                  <tr key={s.session_id} className="hover:bg-[#131C2E]/70">
                    <td className="py-2.5 pr-3 font-medium text-slate-100">{s.pseudo}</td>
                    <td className="py-2.5 px-3">
                      <PlatformBadge platform={s.platform} />
                    </td>
                    <td className="py-2.5 px-3 font-mono text-violet-300">{s.league_label}</td>
                    <td className="py-2.5 px-3 text-slate-300">
                      {s.current_screen}
                      {s.current_arena ? (
                        <span className="text-slate-500"> • {formatArenaName(s.current_arena)}</span>
                      ) : null}
                    </td>
                    <td className="py-2.5 px-3 text-slate-400 max-w-[210px] truncate">
                      <span className="inline-flex items-center gap-1.5">
                        <Cpu className="h-3.5 w-3.5 shrink-0 text-slate-500" aria-hidden="true" />
                        <span className="truncate">{s.gpu_adapter}</span>
                      </span>
                    </td>
                    <td className="py-2.5 px-3 text-right font-mono tabular-nums">
                      <span
                        className={
                          s.fps_avg >= 55
                            ? 'text-emerald-300'
                            : s.fps_avg >= 35
                              ? 'text-amber-300'
                              : 'text-rose-300'
                        }
                      >
                        {formatDecimal(s.fps_avg)}
                      </span>
                    </td>
                    <td className="py-2.5 pl-3 text-right font-mono text-cyan-300 tabular-nums">
                      {s.ai_turn_ms > 0 ? `${formatDecimal(s.ai_turn_ms)} ms` : '—'}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </SectionCard>
    </div>
  );
}
