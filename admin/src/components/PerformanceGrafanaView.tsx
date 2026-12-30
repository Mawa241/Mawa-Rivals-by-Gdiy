import React, { useMemo } from 'react';
import { AlertTriangle, Cpu, Gauge, HardDrive, Wifi } from 'lucide-react';
import { formatDecimal, formatInt } from '../lib/formatters';
import type { TelemetrySession } from '../types/telemetry';
import { HorizontalBarList } from './ui/Charts';
import { EmptyState, KpiCard, PlatformBadge, SectionCard } from './ui/Primitives';

export function PerformanceGrafanaView({
  sessions,
}: {
  sessions: TelemetrySession[];
}): React.JSX.Element {
  const stats = useMemo(() => {
    if (sessions.length === 0) {
      return {
        avgFps: 60,
        minFps: 60,
        avgAiMs: 0,
        avgMemMb: 0,
        avgPing: 0,
        fallbackCount: 0,
        gpus: [] as Array<{ label: string; value: number; meta: string }>,
      };
    }
    let fpsSum = 0;
    let minFps = 999;
    let aiSum = 0;
    let aiCnt = 0;
    let memSum = 0;
    let pingSum = 0;
    let pingCnt = 0;
    let fallbackCount = 0;
    const gpuMap = new Map<string, { count: number; fpsSum: number }>();

    for (const s of sessions) {
      fpsSum += s.fps_avg;
      if (s.fps_min > 0 && s.fps_min < minFps) minFps = s.fps_min;
      if (s.ai_turn_ms > 0) {
        aiSum += s.ai_turn_ms;
        aiCnt += 1;
      }
      memSum += s.memory_mb;
      if (s.ping_ms > 0) {
        pingSum += s.ping_ms;
        pingCnt += 1;
      }
      if (s.gpu_status === 'SOFTWARE_FALLBACK') fallbackCount += 1;
      const g = gpuMap.get(s.gpu_adapter) ?? { count: 0, fpsSum: 0 };
      g.count += 1;
      g.fpsSum += s.fps_avg;
      gpuMap.set(s.gpu_adapter, g);
    }

    const gpus = Array.from(gpuMap.entries())
      .map(([label, v]) => ({
        label,
        value: v.count,
        meta: `${formatDecimal(v.fpsSum / v.count)} FPS`,
      }))
      .sort((a, b) => b.value - a.value);

    return {
      avgFps: fpsSum / sessions.length,
      minFps: minFps < 900 ? minFps : 60,
      avgAiMs: aiCnt > 0 ? aiSum / aiCnt : 0,
      avgMemMb: memSum / sessions.length,
      avgPing: pingCnt > 0 ? pingSum / pingCnt : 0,
      fallbackCount,
      gpus,
    };
  }, [sessions]);

  return (
    <div className="space-y-4">
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-4">
        <KpiCard
          label="FPS Moyen Flotte"
          value={`${formatDecimal(stats.avgFps)} FPS`}
          sublabel={`Minimum observé : ${formatDecimal(stats.minFps)} FPS`}
          icon={<Gauge className="h-4 w-4" />}
          tone={stats.avgFps >= 55 ? 'emerald' : 'amber'}
        />
        <KpiCard
          label="Latence IA Grand Maître"
          value={`${formatDecimal(stats.avgAiMs)} ms`}
          sublabel="Budget 60 FPS : < 16,6 ms / tour"
          icon={<Cpu className="h-4 w-4" />}
          tone={stats.avgAiMs <= 10 ? 'cyan' : 'amber'}
        />
        <KpiCard
          label="Mémoire RAM Moyenne"
          value={`${formatInt(stats.avgMemMb)} Mo`}
          sublabel="Empreinte Godot Forward+ / GL"
          icon={<HardDrive className="h-4 w-4" />}
          tone="violet"
        />
        <KpiCard
          label="Fallback Logiciel GPU"
          value={formatInt(stats.fallbackCount)}
          sublabel={
            stats.avgPing > 0
              ? `Ping réseau moyen : ${formatInt(stats.avgPing)} ms`
              : 'SwiftShader / llvmpipe détectés'
          }
          icon={stats.fallbackCount > 0 ? <AlertTriangle className="h-4 w-4" /> : <Wifi className="h-4 w-4" />}
          tone={stats.fallbackCount > 0 ? 'rose' : 'emerald'}
        />
      </div>

      <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        <SectionCard
          title="Parc GPU des Joueurs (Grafana Hardware)"
          subtitle="Adaptateurs matériels et FPS moyen constaté"
        >
          <HorizontalBarList items={stats.gpus} barColor="bg-cyan-500" />
        </SectionCard>

        <SectionCard
          title="Télémétrie Détaillée par Session"
          subtitle="Inspection FPS, temps de frame, latence IA Depth-3, profil qualité et RAM"
          className="lg:col-span-2"
        >
          {sessions.length === 0 ? (
            <EmptyState
              title="Aucune métrique matérielle enregistrée"
              description="Les heartbeats Godot TelemetryClient remontent toutes les 20 secondes."
            />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full min-w-[660px] border-collapse text-left text-xs">
                <thead>
                  <tr className="border-b border-[#1F2D45] text-[11px] uppercase tracking-wider text-slate-400">
                    <th className="py-2 pr-3">Joueur</th>
                    <th className="py-2 px-2">Plateforme</th>
                    <th className="py-2 px-2">GPU &amp; Statut</th>
                    <th className="py-2 px-2">Qualité</th>
                    <th className="py-2 px-2 text-right">FPS (min)</th>
                    <th className="py-2 px-2 text-right">IA ms</th>
                    <th className="py-2 pl-2 text-right">RAM</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#162033]">
                  {sessions.slice(0, 40).map((s) => (
                    <tr key={s.session_id} className="hover:bg-[#131C2E]/70">
                      <td className="py-2.5 pr-3 font-medium text-slate-100">{s.pseudo}</td>
                      <td className="py-2.5 px-2">
                        <PlatformBadge platform={s.platform} />
                      </td>
                      <td className="py-2.5 px-2 max-w-[230px]">
                        <div className="truncate text-slate-200">{s.gpu_adapter}</div>
                        <div
                          className={`font-mono text-[10px] ${
                            s.gpu_status === 'SOFTWARE_FALLBACK'
                              ? 'text-rose-300'
                              : s.gpu_status === 'LOW_END_ECO'
                                ? 'text-amber-300'
                                : 'text-emerald-300'
                          }`}
                        >
                          {s.gpu_status} • {s.gpu_driver || 'auto'}
                        </div>
                      </td>
                      <td className="py-2.5 px-2 font-mono uppercase text-[11px] text-slate-300">
                        {s.quality_tier}
                      </td>
                      <td className="py-2.5 px-2 text-right font-mono tabular-nums">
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
                        <span className="text-slate-500"> ({formatDecimal(s.fps_min)})</span>
                      </td>
                      <td className="py-2.5 px-2 text-right font-mono text-cyan-300 tabular-nums">
                        {s.ai_turn_ms > 0 ? `${formatDecimal(s.ai_turn_ms)}` : '—'}
                      </td>
                      <td className="py-2.5 pl-2 text-right font-mono text-slate-300 tabular-nums">
                        {formatInt(s.memory_mb)} Mo
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </SectionCard>
      </div>
    </div>
  );
}
