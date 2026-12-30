import React, { useMemo, useState } from 'react';
import { Flame, MousePointerClick, ShieldAlert } from 'lucide-react';
import { formatArenaName, formatInt } from '../lib/formatters';
import type { HeatmapInteractionType, HeatmapPoint } from '../types/telemetry';
import { EmptyState, SectionCard } from './ui/Primitives';

const BOARD_LAYERS: Array<{ id: HeatmapInteractionType | 'all'; label: string }> = [
  { id: 'all', label: 'Toutes actions' },
  { id: 'move', label: 'Déplacements' },
  { id: 'wall_place', label: 'Pose de Murs' },
  { id: 'trap_place', label: 'Pièges & Cadeaux' },
  { id: 'power_target', label: 'Pouvoirs / Armes' },
];

function heatColor(ratio: number): string {
  if (ratio <= 0.01) return 'rgba(15, 23, 42, 0.72)';
  if (ratio < 0.25) return 'rgba(6, 182, 212, 0.28)';
  if (ratio < 0.5) return 'rgba(16, 185, 129, 0.44)';
  if (ratio < 0.75) return 'rgba(245, 158, 11, 0.62)';
  return 'rgba(244, 63, 94, 0.78)';
}

export function HeatmapsHotjarView({
  heatmaps,
}: {
  heatmaps: HeatmapPoint[];
}): React.JSX.Element {
  const [boardLayer, setBoardLayer] = useState<HeatmapInteractionType | 'all'>('all');
  const [arenaFilter, setArenaFilter] = useState<string>('all');
  const [uiSurface, setUiSurface] = useState<'main_menu' | 'hud_arena'>('main_menu');
  const [hoveredCell, setHoveredCell] = useState<{ x: number; y: number; count: number } | null>(
    null,
  );

  const availableArenas = useMemo(() => {
    const set = new Set<string>();
    for (const h of heatmaps) {
      if (h.surface === 'board_9x9' && h.arena_id) set.add(h.arena_id);
    }
    return Array.from(set).sort();
  }, [heatmaps]);

  const { grid, maxCount, totalBoardPts } = useMemo(() => {
    const g: number[][] = Array.from({ length: 9 }, () => Array.from({ length: 9 }, () => 0));
    let maxC = 0;
    let total = 0;
    for (const p of heatmaps) {
      if (p.surface !== 'board_9x9') continue;
      if (boardLayer !== 'all' && p.interaction_type !== boardLayer) continue;
      if (arenaFilter !== 'all' && p.arena_id !== arenaFilter) continue;
      const gx = p.grid_x !== null ? p.grid_x : Math.min(8, Math.max(0, Math.floor(p.nx * 9)));
      const gy = p.grid_y !== null ? p.grid_y : Math.min(8, Math.max(0, Math.floor(p.ny * 9)));
      const row = g[gy];
      if (row && gx >= 0 && gx <= 8) {
        const next = (row[gx] ?? 0) + 1;
        row[gx] = next;
        if (next > maxC) maxC = next;
        total += 1;
      }
    }
    return { grid: g, maxCount: maxC, totalBoardPts: total };
  }, [heatmaps, boardLayer, arenaFilter]);

  const uiPoints = useMemo(
    () => heatmaps.filter((h) => h.surface === uiSurface),
    [heatmaps, uiSurface],
  );
  const rageClickCount = useMemo(
    () => uiPoints.filter((p) => p.interaction_type === 'rage_click').length,
    [uiPoints],
  );

  return (
    <div className="space-y-4">
      <div className="grid grid-cols-1 gap-4 xl:grid-cols-2">
        {/* 9x9 Tactical Board Heatmap */}
        <SectionCard
          title="Heatmap Tactique du Plateau 9×9 (Hotjar Gameplay)"
          subtitle="Zones chaudes de déplacements, murs, pièges sous cadeaux et cibles de pouvoirs"
          action={
            <span className="inline-flex items-center gap-1.5 font-mono text-xs text-cyan-300">
              <Flame className="h-3.5 w-3.5" />
              {formatInt(totalBoardPts)} pts
            </span>
          }
        >
          <div className="mb-3 flex flex-wrap items-center gap-2">
            <div className="flex flex-wrap gap-1">
              {BOARD_LAYERS.map((layer) => (
                <button
                  key={layer.id}
                  type="button"
                  onClick={() => setBoardLayer(layer.id)}
                  className={`min-h-[34px] rounded-lg border px-2.5 py-1 text-xs font-medium transition-colors ${
                    boardLayer === layer.id
                      ? 'border-cyan-500/60 bg-cyan-500/18 text-cyan-100'
                      : 'border-[#24344F] bg-[#0A101C] text-slate-400 hover:text-slate-200'
                  }`}
                >
                  {layer.label}
                </button>
              ))}
            </div>

            <select
              aria-label="Filtrer la heatmap par arène"
              value={arenaFilter}
              onChange={(e) => setArenaFilter(e.target.value)}
              className="ml-auto min-h-[34px] rounded-lg border border-[#24344F] bg-[#090E18] px-2.5 text-xs text-slate-200"
            >
              <option value="all">Toutes les arènes</option>
              {availableArenas.map((aid) => (
                <option key={aid} value={aid}>
                  {formatArenaName(aid)}
                </option>
              ))}
            </select>
          </div>

          <div className="flex flex-col items-center">
            <div className="mb-1.5 flex w-full max-w-[400px] items-center justify-between font-mono text-[11px] text-slate-400">
              <span>Nord (y=0 • Rouge)</span>
              {hoveredCell ? (
                <span className="text-cyan-200">
                  Case ({hoveredCell.x}, {hoveredCell.y}) :{' '}
                  <strong>{formatInt(hoveredCell.count)}</strong>
                </span>
              ) : (
                <span>Survole une case 9×9</span>
              )}
            </div>

            <div
              className="grid w-full max-w-[400px] aspect-square grid-cols-9 gap-1 rounded-xl border border-[#24344F] bg-[#070B13] p-2"
              role="grid"
              aria-label="Carte de chaleur du plateau tactique 9 par 9"
            >
              {grid.map((row, y) =>
                row.map((count, x) => {
                  const ratio = maxCount > 0 ? count / maxCount : 0;
                  const isCenter = x === 4 && y === 4;
                  return (
                    <button
                      key={`${x}_${y}`}
                      type="button"
                      onMouseEnter={() => setHoveredCell({ x, y, count })}
                      onFocus={() => setHoveredCell({ x, y, count })}
                      onMouseLeave={() => setHoveredCell(null)}
                      aria-label={`Case ${x},${y} : ${count} interactions`}
                      style={{ backgroundColor: heatColor(ratio) }}
                      className={`flex flex-col items-center justify-center rounded-md border text-[10px] font-mono tabular-nums transition-transform hover:scale-105 ${
                        isCenter ? 'border-amber-400/70' : 'border-white/10'
                      }`}
                    >
                      <span className={count > 0 ? 'font-semibold text-white' : 'text-slate-600'}>
                        {count > 0 ? count : ''}
                      </span>
                    </button>
                  );
                }),
              )}
            </div>

            <div className="mt-2.5 flex w-full max-w-[400px] items-center justify-between text-[11px] text-slate-400">
              <span>Sud (y=8 • Bleu)</span>
              <div className="flex items-center gap-1.5">
                <span>Froid</span>
                <span className="h-2.5 w-4 rounded-sm bg-cyan-500/35" />
                <span className="h-2.5 w-4 rounded-sm bg-emerald-500/50" />
                <span className="h-2.5 w-4 rounded-sm bg-amber-500/65" />
                <span className="h-2.5 w-4 rounded-sm bg-rose-500/80" />
                <span>Brûlant</span>
              </div>
            </div>
          </div>
        </SectionCard>

        {/* UI Click & Rage-Click Heatmap */}
        <SectionCard
          title="Heatmap Clics & Rage-Clicks UI (Hotjar UX)"
          subtitle="Détection automatique des zones de friction (3+ clics rapides < 850ms)"
          action={
            <div className="flex items-center gap-1">
              <button
                type="button"
                onClick={() => setUiSurface('main_menu')}
                className={`min-h-[34px] rounded-lg border px-2.5 text-xs font-medium ${
                  uiSurface === 'main_menu'
                    ? 'border-cyan-500/60 bg-cyan-500/18 text-cyan-100'
                    : 'border-[#24344F] bg-[#0A101C] text-slate-400'
                }`}
              >
                Menu Principal
              </button>
              <button
                type="button"
                onClick={() => setUiSurface('hud_arena')}
                className={`min-h-[34px] rounded-lg border px-2.5 text-xs font-medium ${
                  uiSurface === 'hud_arena'
                    ? 'border-cyan-500/60 bg-cyan-500/18 text-cyan-100'
                    : 'border-[#24344F] bg-[#0A101C] text-slate-400'
                }`}
              >
                HUD Arène
              </button>
            </div>
          }
        >
          <div className="mb-3 flex flex-wrap items-center justify-between gap-2 text-xs">
            <span className="inline-flex items-center gap-1.5 text-slate-300">
              <MousePointerClick className="h-3.5 w-3.5 text-cyan-400" />
              {formatInt(uiPoints.length)} interaction(s) capturées
            </span>
            <span
              className={`inline-flex items-center gap-1.5 rounded-md border px-2 py-0.5 font-mono text-[11px] ${
                rageClickCount > 0
                  ? 'border-rose-500/40 bg-rose-500/15 text-rose-200'
                  : 'border-emerald-500/35 bg-emerald-500/10 text-emerald-300'
              }`}
            >
              <ShieldAlert className="h-3.5 w-3.5" />
              {formatInt(rageClickCount)} Rage-Click(s)
            </span>
          </div>

          {uiPoints.length === 0 ? (
            <EmptyState
              title="Aucun clic UI capturé sur cet écran"
              description="Les interactions UI normalisées (0..1) remontent automatiquement dès qu'un joueur navigue."
            />
          ) : (
            <div className="relative aspect-video w-full overflow-hidden rounded-xl border border-[#24344F] bg-[#070B13]">
              {/* Wireframe outline of 16:9 MAWA viewport for spatial clarity */}
              <div className="pointer-events-none absolute inset-3 rounded-lg border border-dashed border-[#1E2C45]">
                <div className="absolute left-3 top-2 rounded bg-[#11192B] px-2 py-0.5 font-mono text-[10px] text-slate-500">
                  {uiSurface === 'main_menu' ? 'HUD Accueil (16:9)' : 'HUD Arène 3D (16:9)'}
                </div>
                {uiSurface === 'main_menu' ? (
                  <>
                    <div className="absolute right-3 top-2 h-6 w-32 rounded border border-[#24344F] bg-[#0E1422]/60" />
                    <div className="absolute bottom-3 left-1/2 h-9 w-36 -translate-x-1/2 rounded-full border border-cyan-500/30 bg-cyan-500/10" />
                  </>
                ) : (
                  <>
                    <div className="absolute left-3 top-2 h-7 w-72 rounded border border-[#24344F] bg-[#0E1422]/60" />
                    <div className="absolute bottom-3 left-1/2 h-10 w-44 -translate-x-1/2 rounded-xl border border-[#24344F] bg-[#0E1422]/70" />
                  </>
                )}
              </div>

              {uiPoints.map((pt) => {
                const isRage = pt.interaction_type === 'rage_click';
                return (
                  <div
                    key={pt.id}
                    title={`${pt.interaction_type} • ${pt.element_id || 'zone'} (${Math.round(pt.nx * 100)}%, ${Math.round(pt.ny * 100)}%)`}
                    style={{
                      left: `${pt.nx * 100}%`,
                      top: `${pt.ny * 100}%`,
                    }}
                    className={`absolute -translate-x-1/2 -translate-y-1/2 rounded-full ${
                      isRage
                        ? 'h-6 w-6 border border-rose-400 bg-rose-500/45'
                        : 'h-4 w-4 bg-cyan-400/25'
                    }`}
                  />
                );
              })}
            </div>
          )}

          <p className="mt-2.5 text-[11px] text-slate-400">
            Les points <span className="text-rose-300 font-medium">rouge vif cerclés</span>{' '}
            signalent un <strong>Rage-Click</strong> : un bouton qui ne réagit pas assez vite ou qui
            porte à confusion pour le joueur.
          </p>
        </SectionCard>
      </div>
    </div>
  );
}
