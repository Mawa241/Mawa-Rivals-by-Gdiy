import React, { useMemo, useState } from 'react';
import { Radio, Swords } from 'lucide-react';
import { formatArenaName, formatDateTime, formatInt, formatRelativeAge } from '../lib/formatters';
import type { LiveMatchRow } from '../types/telemetry';
import { EmptyState, SectionCard } from './ui/Primitives';

export function LiveMatchesView({ matches }: { matches: LiveMatchRow[] }): React.JSX.Element {
  const [statusFilter, setStatusFilter] = useState<'all' | LiveMatchRow['status']>('all');

  const filtered = useMemo(
    () => matches.filter((m) => statusFilter === 'all' || m.status === statusFilter),
    [matches, statusFilter],
  );

  const badgeFor = (st: LiveMatchRow['status']): React.JSX.Element => {
    const map: Record<LiveMatchRow['status'], { cls: string; lbl: string }> = {
      playing: { cls: 'border-emerald-500/40 bg-emerald-500/15 text-emerald-200', lbl: 'En cours' },
      waiting: { cls: 'border-amber-500/40 bg-amber-500/15 text-amber-200', lbl: 'En attente' },
      finished: { cls: 'border-cyan-500/35 bg-cyan-500/12 text-cyan-200', lbl: 'Terminé' },
      abandoned: { cls: 'border-slate-600/50 bg-slate-700/40 text-slate-300', lbl: 'Abandonné' },
    };
    const item = map[st];
    return (
      <span
        className={`inline-flex items-center gap-1 rounded-md border px-2 py-0.5 text-[11px] font-medium ${item.cls}`}
      >
        {st === 'playing' && <Radio className="h-3 w-3" />}
        {item.lbl}
      </span>
    );
  };

  return (
    <SectionCard
      title="Salons & Matchs Cross-Play Autoritaires (Live)"
      subtitle="Surveillance temps réel de public.matches • Protocole v2 & validation serveur 9×9"
      action={
        <div className="flex flex-wrap gap-1">
          {(['all', 'playing', 'waiting', 'finished'] as const).map((st) => (
            <button
              key={st}
              type="button"
              onClick={() => setStatusFilter(st)}
              className={`min-h-[34px] rounded-lg border px-2.5 text-xs font-medium ${
                statusFilter === st
                  ? 'border-cyan-500/60 bg-cyan-500/18 text-cyan-100'
                  : 'border-[#24344F] bg-[#0A101C] text-slate-400'
              }`}
            >
              {st === 'all'
                ? 'Tous'
                : st === 'playing'
                  ? 'En cours'
                  : st === 'waiting'
                    ? 'En attente'
                    : 'Terminés'}
            </button>
          ))}
        </div>
      }
    >
      {filtered.length === 0 ? (
        <EmptyState
          title="Aucun salon ou match dans cet état"
          description="Les salons créés depuis PC, Android, iOS ou Web PWA apparaissent ici automatiquement."
        />
      ) : (
        <div className="overflow-x-auto">
          <table className="w-full min-w-[680px] border-collapse text-left text-xs">
            <thead>
              <tr className="border-b border-[#1F2D45] text-[11px] uppercase tracking-wider text-slate-400">
                <th className="py-2 pr-3">Code Salon</th>
                <th className="py-2 px-2">Statut</th>
                <th className="py-2 px-2">Mode / Règles</th>
                <th className="py-2 px-2">Arène</th>
                <th className="py-2 px-2 text-right">Coups</th>
                <th className="py-2 px-2 text-right">Proto</th>
                <th className="py-2 pl-2 text-right">Dernière activité</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-[#162033]">
              {filtered.map((m) => (
                <tr key={m.id} className="hover:bg-[#131C2E]/70">
                  <td className="py-2.5 pr-3">
                    <span className="inline-flex items-center gap-1.5 font-mono text-sm font-semibold text-cyan-200">
                      <Swords className="h-3.5 w-3.5 text-cyan-400" aria-hidden="true" />
                      {m.room_code}
                    </span>
                  </td>
                  <td className="py-2.5 px-2">{badgeFor(m.status)}</td>
                  <td className="py-2.5 px-2">
                    <span className="font-mono text-slate-100">{m.mode}</span>
                    <span className="ml-1.5 text-slate-500">({m.player_count}J)</span>
                    <div className="text-[10px] text-slate-500">{m.rules_preset}</div>
                  </td>
                  <td className="py-2.5 px-2 text-slate-200">{formatArenaName(m.theme_id)}</td>
                  <td className="py-2.5 px-2 text-right font-mono text-slate-200 tabular-nums">
                    {formatInt(m.move_count)}
                  </td>
                  <td className="py-2.5 px-2 text-right font-mono text-emerald-300">
                    v{m.protocol_version}
                  </td>
                  <td className="py-2.5 pl-2 text-right font-mono text-[11px] text-slate-400">
                    <div>{formatRelativeAge(m.updated_at)}</div>
                    <div className="text-[10px] text-slate-500">{formatDateTime(m.created_at)}</div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </SectionCard>
  );
}
