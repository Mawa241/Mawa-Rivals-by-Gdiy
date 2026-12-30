import React, { useMemo, useState } from 'react';
import { Download, Search } from 'lucide-react';
import {
  exportRowsToCsv,
  formatArenaName,
  formatDateTime,
  formatInt,
} from '../lib/formatters';
import type {
  AdminSnapshotBundle,
  EventCategory,
} from '../types/telemetry';
import { ConversionFunnelChart, HorizontalBarList } from './ui/Charts';
import { EmptyState, PlatformBadge, SectionCard } from './ui/Primitives';

export function AnalyticsMixpanelView({
  bundle,
  onToast,
}: {
  bundle: AdminSnapshotBundle;
  onToast: (msg: string, tone: 'success' | 'info') => void;
}): React.JSX.Element {
  const [search, setSearch] = useState('');
  const [category, setCategory] = useState<'all' | EventCategory>('all');

  const filteredEvents = useMemo(() => {
    const q = search.trim().toLowerCase();
    return bundle.events.filter((ev) => {
      if (category !== 'all' && ev.category !== category) return false;
      if (
        q &&
        !ev.event_name.toLowerCase().includes(q) &&
        !ev.pseudo.toLowerCase().includes(q) &&
        !ev.arena_id.toLowerCase().includes(q)
      ) {
        return false;
      }
      return true;
    });
  }, [bundle.events, search, category]);

  const ascentDistribution = useMemo(() => {
    const buckets: Array<{ label: string; min: number; max: number }> = [
      { label: '🥉 Bronze (10→1)', min: 0, max: 9 },
      { label: '🥈 Argent (10→1)', min: 10, max: 19 },
      { label: '🥇 Or & Platine', min: 20, max: 39 },
      { label: '💎 Émeraude & Diamant', min: 40, max: 59 },
      { label: '🔥 Obsidienne & Maître', min: 60, max: 79 },
      { label: '👑 Grand Maître & Légende', min: 80, max: 99 },
      { label: '☀️ Mythique & GOD', min: 100, max: 119 },
      { label: '✨ Ascension Infinie ★∞', min: 120, max: 99999 },
    ];
    return buckets.map((b) => ({
      label: b.label,
      value: bundle.players.filter((p) => p.global_step >= b.min && p.global_step <= b.max).length,
      meta: 'joueurs',
    }));
  }, [bundle.players]);

  const categoryBreakdown = useMemo(() => {
    const counts = new Map<string, number>();
    for (const ev of bundle.events) {
      counts.set(ev.category, (counts.get(ev.category) ?? 0) + 1);
    }
    return Array.from(counts.entries())
      .map(([label, value]) => ({ label, value }))
      .sort((a, b) => b.value - a.value);
  }, [bundle.events]);

  const handleExportCsv = (): void => {
    exportRowsToCsv(
      `mawa-events-${new Date().toISOString().slice(0, 10)}.csv`,
      filteredEvents.map((e) => ({
        id: e.id,
        created_at: e.created_at,
        event_name: e.event_name,
        category: e.category,
        pseudo: e.pseudo,
        platform: e.platform,
        arena_id: e.arena_id,
        mode: e.mode,
        league_step: e.league_step,
        value_num: e.value_num,
        properties: e.properties,
      })),
    );
    onToast(`Export CSV généré (${filteredEvents.length} événements).`, 'success');
  };

  return (
    <div className="space-y-4">
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        <SectionCard
          title="Entonnoir de Conversion & Rétention (Mixpanel Funnel)"
          subtitle="Parcours joueur du lancement jusqu'à la promotion de Ligue et au cross-play"
        >
          <ConversionFunnelChart steps={bundle.overview.funnel} />
        </SectionCard>

        <SectionCard
          title="Répartition dans L'Ascension Infinie"
          subtitle="Positionnement des joueurs de Bronze 10 jusqu'aux étoiles ★∞"
        >
          <HorizontalBarList items={ascentDistribution} barColor="bg-violet-500" />
        </SectionCard>
      </div>

      <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        <SectionCard title="Volume par Catégorie" subtitle="Mixpanel Event Taxonomy">
          <HorizontalBarList items={categoryBreakdown} barColor="bg-emerald-500" />
        </SectionCard>

        <SectionCard
          title="Explorateur d'Événements Bruts"
          subtitle={`${formatInt(filteredEvents.length)} événement(s) filtrés`}
          className="lg:col-span-2"
          action={
            <button
              type="button"
              disabled={filteredEvents.length === 0}
              onClick={handleExportCsv}
              className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg border border-cyan-500/40 bg-cyan-500/15 px-3 py-1.5 text-xs font-medium text-cyan-200 hover:bg-cyan-500/25 disabled:opacity-40"
            >
              <Download className="h-3.5 w-3.5" />
              Exporter CSV
            </button>
          }
        >
          <div className="mb-3 flex flex-wrap gap-2">
            <div className="relative flex-1 min-w-[200px]">
              <Search
                className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-500"
                aria-hidden="true"
              />
              <input
                type="search"
                value={search}
                onChange={(e) => setSearch(e.target.value)}
                aria-label="Rechercher un événement"
                placeholder="Rechercher événement, pseudo ou arène…"
                className="min-h-[38px] w-full rounded-lg border border-[#24344F] bg-[#090E18] pl-9 pr-3 text-xs text-slate-100 placeholder:text-slate-500"
              />
            </div>
            <select
              aria-label="Filtrer par catégorie d'événement"
              value={category}
              onChange={(e) => setCategory(e.target.value as 'all' | EventCategory)}
              className="min-h-[38px] rounded-lg border border-[#24344F] bg-[#090E18] px-3 text-xs text-slate-200"
            >
              <option value="all">Toutes catégories</option>
              <option value="gameplay">Gameplay</option>
              <option value="progression">Progression</option>
              <option value="multiplayer">Multijoueur</option>
              <option value="economy">Économie</option>
              <option value="ui">Interface UX</option>
              <option value="lifecycle">Cycle de vie</option>
              <option value="performance">Performance</option>
              <option value="security">Sécurité</option>
            </select>
          </div>

          {filteredEvents.length === 0 ? (
            <EmptyState
              title="Aucun événement"
              description="Essaie une période plus large ou réinitialise la recherche."
            />
          ) : (
            <div className="overflow-x-auto max-h-[360px]">
              <table className="w-full min-w-[620px] border-collapse text-left text-xs">
                <thead className="sticky top-0 bg-[#0E1422]">
                  <tr className="border-b border-[#1F2D45] text-[11px] uppercase tracking-wider text-slate-400">
                    <th className="py-2 pr-3">Événement</th>
                    <th className="py-2 px-2">Joueur</th>
                    <th className="py-2 px-2">Plateforme</th>
                    <th className="py-2 px-2">Arène / Détails</th>
                    <th className="py-2 pl-2 text-right">Horodatage</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#162033]">
                  {filteredEvents.slice(0, 60).map((ev) => (
                    <tr key={ev.id} className="hover:bg-[#131C2E]/70">
                      <td className="py-2 pr-3">
                        <div className="font-mono font-medium text-cyan-200">{ev.event_name}</div>
                        <div className="text-[10px] uppercase text-slate-500">{ev.category}</div>
                      </td>
                      <td className="py-2 px-2 text-slate-200">{ev.pseudo}</td>
                      <td className="py-2 px-2">
                        <PlatformBadge platform={ev.platform} />
                      </td>
                      <td className="py-2 px-2 text-slate-400 max-w-[240px]">
                        <div className="truncate">
                          {ev.arena_id ? formatArenaName(ev.arena_id) : ev.screen || '—'}
                        </div>
                        <div className="font-mono text-[10px] text-slate-500 truncate">
                          {JSON.stringify(ev.properties)}
                        </div>
                      </td>
                      <td className="py-2 pl-2 text-right font-mono text-[11px] text-slate-400">
                        {formatDateTime(ev.created_at)}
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
