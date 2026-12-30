import React, { useMemo, useState } from 'react';
import { Ban, CheckCircle2, Crown, Download, Search, ShieldOff } from 'lucide-react';
import { exportRowsToCsv, formatInt, formatRelativeAge } from '../lib/formatters';
import type { PlayerProfileRow } from '../types/telemetry';
import { ConfirmModal, EmptyState, PlatformBadge, SectionCard } from './ui/Primitives';

type SortKey = 'global_step' | 'trophies' | 'elo' | 'wins' | 'last_seen_at';

export function PlayersDirectoryView({
  players,
  onModerateBan,
  onToast,
}: {
  players: PlayerProfileRow[];
  onModerateBan: (playerId: string, banned: boolean, reason: string) => Promise<void>;
  onToast: (msg: string, tone: 'success' | 'info') => void;
}): React.JSX.Element {
  const [search, setSearch] = useState('');
  const [sortKey, setSortKey] = useState<SortKey>('global_step');
  const [onlyBanned, setOnlyBanned] = useState(false);
  const [banTarget, setBanTarget] = useState<PlayerProfileRow | null>(null);
  const [banReason, setBanReason] = useState('');
  const [busy, setBusy] = useState(false);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    const list = players.filter((p) => {
      if (onlyBanned && !p.is_banned) return false;
      if (
        q &&
        !p.pseudo.toLowerCase().includes(q) &&
        !p.league_label.toLowerCase().includes(q) &&
        !p.id.toLowerCase().includes(q)
      ) {
        return false;
      }
      return true;
    });
    return [...list].sort((a, b) => {
      if (sortKey === 'last_seen_at') {
        return new Date(b.last_seen_at).getTime() - new Date(a.last_seen_at).getTime();
      }
      return b[sortKey] - a[sortKey];
    });
  }, [players, search, sortKey, onlyBanned]);

  const handleConfirmModeration = async (): Promise<void> => {
    if (!banTarget) return;
    setBusy(true);
    try {
      await onModerateBan(banTarget.id, !banTarget.is_banned, banReason.trim());
      setBanTarget(null);
      setBanReason('');
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="space-y-4">
      <SectionCard
        title="Annuaire Joueurs & Ascension Infinie"
        subtitle={`${formatInt(filtered.length)} profil(s) sur ${formatInt(players.length)} • Modération auditée`}
        action={
          <button
            type="button"
            disabled={filtered.length === 0}
            onClick={() => {
              exportRowsToCsv(
                `mawa-players-${new Date().toISOString().slice(0, 10)}.csv`,
                filtered.map((p) => ({
                  id: p.id,
                  pseudo: p.pseudo,
                  league_label: p.league_label,
                  global_step: p.global_step,
                  trophies: p.trophies,
                  elo: p.elo,
                  wins: p.wins,
                  games_played: p.games_played,
                  mawa_coins: p.mawa_coins,
                  xp: p.xp,
                  is_banned: p.is_banned,
                })),
              );
              onToast(`Export CSV généré (${filtered.length} joueurs).`, 'success');
            }}
            className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg border border-cyan-500/40 bg-cyan-500/15 px-3 py-1.5 text-xs font-medium text-cyan-200 hover:bg-cyan-500/25 disabled:opacity-40"
          >
            <Download className="h-3.5 w-3.5" />
            Exporter CSV
          </button>
        }
      >
        <div className="mb-4 flex flex-wrap items-center gap-2.5">
          <div className="relative flex-1 min-w-[220px]">
            <Search
              className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-500"
              aria-hidden="true"
            />
            <input
              type="search"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              aria-label="Rechercher un joueur"
              placeholder="Pseudo, rang (GOD 1, Obsidienne…), ou UUID"
              className="min-h-[40px] w-full rounded-lg border border-[#24344F] bg-[#090E18] pl-9 pr-3 text-xs text-slate-100 placeholder:text-slate-500"
            />
          </div>

          <select
            aria-label="Trier les joueurs par"
            value={sortKey}
            onChange={(e) => setSortKey(e.target.value as SortKey)}
            className="min-h-[40px] rounded-lg border border-[#24344F] bg-[#090E18] px-3 text-xs text-slate-200"
          >
            <option value="global_step">Trier : Rang Ascension</option>
            <option value="trophies">Trier : Trophées</option>
            <option value="elo">Trier : ELO</option>
            <option value="wins">Trier : Victoires</option>
            <option value="last_seen_at">Trier : Activité récente</option>
          </select>

          <button
            type="button"
            onClick={() => setOnlyBanned((v) => !v)}
            className={`min-h-[40px] rounded-lg border px-3 text-xs font-medium ${
              onlyBanned
                ? 'border-rose-500/50 bg-rose-500/18 text-rose-200'
                : 'border-[#24344F] bg-[#090E18] text-slate-300'
            }`}
          >
            Bannis uniquement
          </button>
        </div>

        {filtered.length === 0 ? (
          <EmptyState
            title="Aucun joueur trouvé"
            description="Modifie la recherche ou désactive le filtre bannis."
          />
        ) : (
          <>
            {/* Desktop Table */}
            <div className="hidden overflow-x-auto md:block">
              <table className="w-full min-w-[780px] border-collapse text-left text-xs">
                <thead>
                  <tr className="border-b border-[#1F2D45] text-[11px] uppercase tracking-wider text-slate-400">
                    <th className="py-2 pr-3">Joueur</th>
                    <th className="py-2 px-2">Ascension</th>
                    <th className="py-2 px-2">Tournée 10c</th>
                    <th className="py-2 px-2 text-right">Trophées / ELO</th>
                    <th className="py-2 px-2 text-right">Bilan</th>
                    <th className="py-2 px-2 text-right">Coins / XP</th>
                    <th className="py-2 px-2">Statut</th>
                    <th className="py-2 pl-2 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#162033]">
                  {filtered.map((p) => {
                    const wr =
                      p.games_played > 0 ? Math.round((p.wins / p.games_played) * 100) : 0;
                    return (
                      <tr key={p.id} className="hover:bg-[#131C2E]/70">
                        <td className="py-2.5 pr-3">
                          <div className="flex items-center gap-2">
                            <span className="font-medium text-slate-100">{p.pseudo}</span>
                            <PlatformBadge platform={p.platform || 'desktop'} />
                          </div>
                          <div className="font-mono text-[10px] text-slate-500">
                            Vu {formatRelativeAge(p.last_seen_at)}
                          </div>
                        </td>
                        <td className="py-2.5 px-2">
                          <span className="inline-flex items-center gap-1 font-mono font-semibold text-violet-200">
                            {p.global_step >= 120 && <Crown className="h-3.5 w-3.5 text-amber-300" />}
                            {p.league_label}
                          </span>
                          <div className="font-mono text-[10px] text-slate-500">
                            Step #{p.global_step}
                          </div>
                        </td>
                        <td className="py-2.5 px-2 font-mono text-slate-300 tabular-nums">
                          C{p.season_races}/10 • {p.season_points} pts
                        </td>
                        <td className="py-2.5 px-2 text-right font-mono tabular-nums">
                          <div className="text-amber-300">{formatInt(p.trophies)} tr.</div>
                          <div className="text-[10px] text-slate-400">ELO {formatInt(p.elo)}</div>
                        </td>
                        <td className="py-2.5 px-2 text-right font-mono tabular-nums">
                          <div className="text-slate-100">
                            {formatInt(p.wins)}V / {formatInt(p.games_played)}M
                          </div>
                          <div className="text-[10px] text-emerald-300">{wr}% WR</div>
                        </td>
                        <td className="py-2.5 px-2 text-right font-mono tabular-nums">
                          <div className="text-slate-200">{formatInt(p.mawa_coins)} c</div>
                          <div className="text-[10px] text-cyan-300">{formatInt(p.xp)} XP</div>
                        </td>
                        <td className="py-2.5 px-2">
                          {p.is_banned ? (
                            <span className="inline-flex items-center gap-1 rounded-md border border-rose-500/40 bg-rose-500/15 px-2 py-0.5 text-[11px] font-medium text-rose-200">
                              <Ban className="h-3 w-3" />
                              Banni
                            </span>
                          ) : (
                            <span className="inline-flex items-center gap-1 rounded-md border border-emerald-500/35 bg-emerald-500/12 px-2 py-0.5 text-[11px] font-medium text-emerald-300">
                              <CheckCircle2 className="h-3 w-3" />
                              Actif
                            </span>
                          )}
                        </td>
                        <td className="py-2.5 pl-2 text-right">
                          <button
                            type="button"
                            onClick={() => {
                              setBanTarget(p);
                              setBanReason(p.ban_reason || '');
                            }}
                            className={`inline-flex min-h-[34px] items-center gap-1 rounded-lg border px-2.5 text-xs font-medium ${
                              p.is_banned
                                ? 'border-emerald-500/40 bg-emerald-500/15 text-emerald-200 hover:bg-emerald-500/25'
                                : 'border-rose-500/40 bg-rose-500/12 text-rose-200 hover:bg-rose-500/22'
                            }`}
                          >
                            {p.is_banned ? (
                              <>
                                <ShieldOff className="h-3.5 w-3.5" />
                                Débannir
                              </>
                            ) : (
                              <>
                                <Ban className="h-3.5 w-3.5" />
                                Suspendre
                              </>
                            )}
                          </button>
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>

            {/* Mobile Card Layout (No critical info lost!) */}
            <div className="space-y-2.5 md:hidden">
              {filtered.map((p) => (
                <div
                  key={p.id}
                  className="rounded-xl border border-[#1F2D45] bg-[#0A101C] p-3.5 text-xs"
                >
                  <div className="flex items-start justify-between gap-2">
                    <div>
                      <p className="font-semibold text-slate-100">{p.pseudo}</p>
                      <p className="font-mono text-violet-300">{p.league_label}</p>
                    </div>
                    <PlatformBadge platform={p.platform || 'desktop'} />
                  </div>
                  <div className="mt-2 grid grid-cols-3 gap-2 rounded-lg bg-[#0E1422] p-2 font-mono text-[11px] tabular-nums">
                    <div>
                      <span className="text-slate-500 block">Trophées</span>
                      <span className="text-amber-300">{formatInt(p.trophies)}</span>
                    </div>
                    <div>
                      <span className="text-slate-500 block">Tournée</span>
                      <span className="text-slate-200">
                        C{p.season_races}/10 ({p.season_points})
                      </span>
                    </div>
                    <div>
                      <span className="text-slate-500 block">Victoires</span>
                      <span className="text-emerald-300">{formatInt(p.wins)}</span>
                    </div>
                  </div>
                  <div className="mt-2.5 flex items-center justify-between">
                    <span className="text-[11px] text-slate-400">
                      Vu {formatRelativeAge(p.last_seen_at)}
                    </span>
                    <button
                      type="button"
                      onClick={() => {
                        setBanTarget(p);
                        setBanReason(p.ban_reason || '');
                      }}
                      className="min-h-[38px] rounded-lg border border-rose-500/40 bg-rose-500/15 px-3 text-xs font-medium text-rose-200"
                    >
                      {p.is_banned ? 'Débannir' : 'Suspendre'}
                    </button>
                  </div>
                </div>
              ))}
            </div>
          </>
        )}
      </SectionCard>

      <ConfirmModal
        open={banTarget !== null}
        title={
          banTarget?.is_banned
            ? `Réactiver le compte ${banTarget.pseudo} ?`
            : `Suspendre le joueur ${banTarget?.pseudo ?? ''} ?`
        }
        description={
          banTarget?.is_banned
            ? 'Cette action retire immédiatement la suspension et sera enregistrée dans le journal d’audit.'
            : 'Cette action marque le profil comme suspendu sur Supabase et est tracée de façon immuable.'
        }
        confirmLabel={banTarget?.is_banned ? 'Confirmer réactivation' : 'Confirmer suspension'}
        destructive={!banTarget?.is_banned}
        busy={busy}
        onCancel={() => setBanTarget(null)}
        onConfirm={handleConfirmModeration}
      >
        {banTarget && !banTarget.is_banned && (
          <div>
            <label htmlFor="ban-reason-input" className="block text-xs font-medium text-slate-300">
              Motif de modération (audit)
            </label>
            <input
              id="ban-reason-input"
              type="text"
              value={banReason}
              onChange={(e) => setBanReason(e.target.value)}
              placeholder="Ex : Falsification de sauvegarde / Anti-jeu répété"
              className="mt-1.5 w-full rounded-lg border border-[#2D4060] bg-[#090E18] px-3 py-2 text-xs text-slate-100"
            />
          </div>
        )}
      </ConfirmModal>
    </div>
  );
}
