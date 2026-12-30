import React, { useEffect, useMemo, useState } from 'react';
import {
  CheckCircle2,
  Cpu,
  EyeOff,
  RotateCcw,
  Search,
  Terminal,
  Wrench,
  X,
} from 'lucide-react';
import {
  formatDateTime,
  formatInt,
  formatRelativeAge,
  groupErrorsByFingerprint,
} from '../lib/formatters';
import type {
  ErrorSeverity,
  ErrorStatus,
  GroupedErrorIssue,
  TelemetryError,
} from '../types/telemetry';
import {
  EmptyState,
  ErrorStatusBadge,
  PlatformBadge,
  SectionCard,
  SeverityBadge,
} from './ui/Primitives';

export function ErrorsSentryView({
  errors,
  onChangeStatus,
}: {
  errors: TelemetryError[];
  onChangeStatus: (fingerprint: string, status: ErrorStatus) => Promise<void>;
}): React.JSX.Element {
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState<'all' | ErrorStatus>('all');
  const [severityFilter, setSeverityFilter] = useState<'all' | ErrorSeverity>('all');
  const [selectedFp, setSelectedFp] = useState<string | null>(null);
  const [updatingFp, setUpdatingFp] = useState<string | null>(null);

  const grouped = useMemo(() => groupErrorsByFingerprint(errors), [errors]);

  const filtered = useMemo(() => {
    const q = search.trim().toLowerCase();
    return grouped.filter((issue) => {
      if (statusFilter !== 'all' && issue.status !== statusFilter) return false;
      if (severityFilter !== 'all' && issue.severity !== severityFilter) return false;
      if (
        q &&
        !issue.message.toLowerCase().includes(q) &&
        !issue.error_type.toLowerCase().includes(q) &&
        !issue.fingerprint.toLowerCase().includes(q)
      ) {
        return false;
      }
      return true;
    });
  }, [grouped, search, statusFilter, severityFilter]);

  const selectedIssue: GroupedErrorIssue | null = useMemo(
    () => grouped.find((g) => g.fingerprint === selectedFp) ?? null,
    [grouped, selectedFp],
  );

  useEffect(() => {
    if (!selectedIssue) return;
    const onKey = (e: KeyboardEvent): void => {
      if (e.key === 'Escape') setSelectedFp(null);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [selectedIssue]);

  const handleAction = async (fp: string, status: ErrorStatus): Promise<void> => {
    setUpdatingFp(fp);
    try {
      await onChangeStatus(fp, status);
    } finally {
      setUpdatingFp(null);
    }
  };

  return (
    <div className="space-y-4">
      <SectionCard
        title="Console Santé & Erreurs (Équivalent Sentry)"
        subtitle="Regroupement automatique par empreinte SHA-256, stack traces, breadcrumbs et cycle de résolution"
        action={
          <span className="font-mono text-xs text-slate-400">
            {formatInt(filtered.length)} groupe(s) / {formatInt(errors.length)} occurrence(s)
          </span>
        }
      >
        {/* Filters Toolbar */}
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
              aria-label="Rechercher une erreur ou un type"
              placeholder="Filtrer par message, type (gpu_fallback, network_error…) ou fingerprint"
              className="min-h-[40px] w-full rounded-lg border border-[#24344F] bg-[#090E18] pl-9 pr-3 text-xs text-slate-100 placeholder:text-slate-500"
            />
          </div>

          <select
            aria-label="Filtrer par statut"
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value as 'all' | ErrorStatus)}
            className="min-h-[40px] rounded-lg border border-[#24344F] bg-[#090E18] px-3 text-xs text-slate-200"
          >
            <option value="all">Tous les statuts</option>
            <option value="open">Ouvert</option>
            <option value="investigating">En cours</option>
            <option value="resolved">Résolu</option>
            <option value="ignored">Ignoré</option>
          </select>

          <select
            aria-label="Filtrer par sévérité"
            value={severityFilter}
            onChange={(e) => setSeverityFilter(e.target.value as 'all' | ErrorSeverity)}
            className="min-h-[40px] rounded-lg border border-[#24344F] bg-[#090E18] px-3 text-xs text-slate-200"
          >
            <option value="all">Toutes sévérités</option>
            <option value="fatal">Fatal</option>
            <option value="error">Erreur</option>
            <option value="warning">Alerte</option>
            <option value="info">Info</option>
          </select>
        </div>

        {filtered.length === 0 ? (
          <EmptyState
            title="Aucune erreur correspondante"
            description="Aucun incident ne correspond aux filtres actuels, ou le jeu tourne sans anomalie."
            action={
              (search || statusFilter !== 'all' || severityFilter !== 'all') && (
                <button
                  type="button"
                  onClick={() => {
                    setSearch('');
                    setStatusFilter('all');
                    setSeverityFilter('all');
                  }}
                  className="min-h-[38px] rounded-lg border border-[#2D4060] bg-[#141D2E] px-3.5 py-1.5 text-xs font-medium text-slate-200 hover:bg-[#1B2740]"
                >
                  Réinitialiser les filtres
                </button>
              )
            }
          />
        ) : (
          <div className="space-y-2.5">
            {filtered.map((issue) => (
              <div
                key={issue.fingerprint}
                className={`rounded-xl border p-3.5 transition-colors ${
                  selectedFp === issue.fingerprint
                    ? 'border-cyan-500/60 bg-[#121D31]'
                    : 'border-[#1F2D45] bg-[#0A101C] hover:border-[#2E4366]'
                }`}
              >
                <div className="flex flex-wrap items-start justify-between gap-3">
                  <button
                    type="button"
                    onClick={() => setSelectedFp(issue.fingerprint)}
                    className="min-w-0 flex-1 text-left"
                  >
                    <div className="flex flex-wrap items-center gap-2">
                      <SeverityBadge severity={issue.severity} />
                      <ErrorStatusBadge status={issue.status} />
                      <span className="font-mono text-xs font-semibold text-cyan-300">
                        {issue.error_type}
                      </span>
                      <span className="font-mono text-[11px] text-slate-500">
                        #{issue.fingerprint.slice(0, 12)}
                      </span>
                    </div>
                    <p className="mt-1.5 text-sm font-medium text-slate-100">{issue.message}</p>
                    <div className="mt-2 flex flex-wrap items-center gap-3 text-[11px] text-slate-400">
                      <span className="font-mono tabular-nums">
                        {formatInt(issue.occurrences)} occurrence(s)
                      </span>
                      <span>•</span>
                      <span className="font-mono tabular-nums">
                        {formatInt(issue.affected_users)} joueur(s) impacté(s)
                      </span>
                      <span>•</span>
                      <span>Vu {formatRelativeAge(issue.last_seen)}</span>
                      <span className="flex items-center gap-1">
                        {issue.platforms.map((p) => (
                          <PlatformBadge key={p} platform={p} />
                        ))}
                      </span>
                    </div>
                  </button>

                  <div className="flex shrink-0 flex-wrap items-center gap-1.5">
                    {issue.status !== 'resolved' ? (
                      <button
                        type="button"
                        disabled={updatingFp === issue.fingerprint}
                        onClick={() => handleAction(issue.fingerprint, 'resolved')}
                        className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg border border-emerald-500/40 bg-emerald-500/15 px-3 py-1.5 text-xs font-medium text-emerald-200 hover:bg-emerald-500/25 disabled:opacity-50"
                      >
                        <CheckCircle2 className="h-3.5 w-3.5" aria-hidden="true" />
                        Résoudre
                      </button>
                    ) : (
                      <button
                        type="button"
                        disabled={updatingFp === issue.fingerprint}
                        onClick={() => handleAction(issue.fingerprint, 'open')}
                        className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg border border-[#2D4060] bg-[#141D2E] px-3 py-1.5 text-xs font-medium text-slate-200 hover:bg-[#1C2942] disabled:opacity-50"
                      >
                        <RotateCcw className="h-3.5 w-3.5" aria-hidden="true" />
                        Rouvrir
                      </button>
                    )}
                    <button
                      type="button"
                      onClick={() => setSelectedFp(issue.fingerprint)}
                      className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg border border-[#2D4060] bg-[#141D2E] px-3 py-1.5 text-xs font-medium text-cyan-200 hover:bg-[#1B2740]"
                    >
                      Inspecter
                    </button>
                  </div>
                </div>
              </div>
            ))}
          </div>
        )}
      </SectionCard>

      {/* Issue Detail Drawer */}
      {selectedIssue && (
        <div
          className="fixed inset-0 z-50 flex justify-end bg-black/70"
          role="dialog"
          aria-modal="true"
          aria-label="Inspecteur d'incident Sentry"
        >
          <div className="flex h-full w-full max-w-2xl flex-col border-l border-[#2D4060] bg-[#0B101C] shadow-2xl">
            <div className="flex items-start justify-between gap-3 border-b border-[#1F2D45] px-5 py-4">
              <div className="min-w-0">
                <div className="flex flex-wrap items-center gap-2">
                  <SeverityBadge severity={selectedIssue.severity} />
                  <ErrorStatusBadge status={selectedIssue.status} />
                  <span className="font-mono text-xs text-cyan-300">{selectedIssue.error_type}</span>
                </div>
                <h3 className="mt-2 text-sm font-semibold text-slate-50">
                  {selectedIssue.message}
                </h3>
                <p className="mt-1 font-mono text-[11px] text-slate-400">
                  Fingerprint: {selectedIssue.fingerprint} • Dernier incident:{' '}
                  {formatDateTime(selectedIssue.last_seen)}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setSelectedFp(null)}
                aria-label="Fermer l'inspecteur"
                className="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-lg text-slate-400 hover:bg-slate-800 hover:text-slate-100"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="flex-1 space-y-5 overflow-y-auto p-5">
              {/* Workflow Actions */}
              <div className="flex flex-wrap gap-2">
                <button
                  type="button"
                  disabled={updatingFp === selectedIssue.fingerprint}
                  onClick={() => handleAction(selectedIssue.fingerprint, 'investigating')}
                  className="inline-flex min-h-[38px] items-center gap-1.5 rounded-lg border border-amber-500/40 bg-amber-500/15 px-3 py-1.5 text-xs font-medium text-amber-200 hover:bg-amber-500/25"
                >
                  <Wrench className="h-3.5 w-3.5" />
                  En cours
                </button>
                <button
                  type="button"
                  disabled={updatingFp === selectedIssue.fingerprint}
                  onClick={() => handleAction(selectedIssue.fingerprint, 'resolved')}
                  className="inline-flex min-h-[38px] items-center gap-1.5 rounded-lg border border-emerald-500/40 bg-emerald-500/15 px-3 py-1.5 text-xs font-medium text-emerald-200 hover:bg-emerald-500/25"
                >
                  <CheckCircle2 className="h-3.5 w-3.5" />
                  Marquer Résolu
                </button>
                <button
                  type="button"
                  disabled={updatingFp === selectedIssue.fingerprint}
                  onClick={() => handleAction(selectedIssue.fingerprint, 'ignored')}
                  className="inline-flex min-h-[38px] items-center gap-1.5 rounded-lg border border-slate-600/60 bg-slate-800/70 px-3 py-1.5 text-xs font-medium text-slate-300 hover:bg-slate-700"
                >
                  <EyeOff className="h-3.5 w-3.5" />
                  Ignorer
                </button>
              </div>

              {/* Environment Tags */}
              <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4">
                <div className="rounded-lg border border-[#1F2D45] bg-[#0E1422] p-2.5">
                  <div className="text-[10px] uppercase text-slate-500">Joueur</div>
                  <div className="mt-0.5 text-xs font-medium text-slate-100 truncate">
                    {selectedIssue.latest_sample.pseudo}
                  </div>
                </div>
                <div className="rounded-lg border border-[#1F2D45] bg-[#0E1422] p-2.5">
                  <div className="text-[10px] uppercase text-slate-500">Plateforme</div>
                  <div className="mt-0.5 font-mono text-xs text-slate-100">
                    {selectedIssue.latest_sample.platform}
                  </div>
                </div>
                <div className="rounded-lg border border-[#1F2D45] bg-[#0E1422] p-2.5">
                  <div className="text-[10px] uppercase text-slate-500">Écran</div>
                  <div className="mt-0.5 font-mono text-xs text-slate-100 truncate">
                    {selectedIssue.latest_sample.screen || '—'}
                  </div>
                </div>
                <div className="rounded-lg border border-[#1F2D45] bg-[#0E1422] p-2.5">
                  <div className="text-[10px] uppercase text-slate-500">Version</div>
                  <div className="mt-0.5 font-mono text-xs text-slate-100">
                    {selectedIssue.latest_sample.app_version}
                  </div>
                </div>
              </div>

              {selectedIssue.latest_sample.gpu_adapter && (
                <div className="flex items-center gap-2 rounded-lg border border-[#1F2D45] bg-[#0E1422] px-3 py-2 text-xs text-slate-300">
                  <Cpu className="h-4 w-4 text-cyan-400 shrink-0" />
                  <span className="font-mono">{selectedIssue.latest_sample.gpu_adapter}</span>
                </div>
              )}

              {/* Stack Trace */}
              <div>
                <h4 className="mb-1.5 flex items-center gap-1.5 text-xs font-semibold text-slate-200">
                  <Terminal className="h-3.5 w-3.5 text-rose-400" />
                  Stack Trace
                </h4>
                <pre className="overflow-x-auto rounded-lg border border-[#1F2D45] bg-[#070B13] p-3 font-mono text-[11px] leading-relaxed text-rose-200">
                  {selectedIssue.latest_sample.stack_trace || 'Aucune stack trace capturée.'}
                </pre>
              </div>

              {/* Breadcrumbs */}
              <div>
                <h4 className="mb-1.5 text-xs font-semibold text-slate-200">
                  Fil d&apos;Ariane avant incident (Breadcrumbs)
                </h4>
                {selectedIssue.latest_sample.breadcrumbs.length === 0 ? (
                  <p className="text-xs text-slate-500">Aucun breadcrumb enregistré.</p>
                ) : (
                  <ol className="space-y-1.5">
                    {selectedIssue.latest_sample.breadcrumbs.map((b, i) => (
                      <li
                        key={i}
                        className="flex items-center justify-between gap-2 rounded-lg border border-[#1A253B] bg-[#0E1422] px-3 py-1.5 text-xs"
                      >
                        <div className="flex items-center gap-2 min-w-0">
                          <span className="rounded bg-[#18243A] px-1.5 py-0.5 font-mono text-[10px] text-cyan-300">
                            {b.cat}
                          </span>
                          <span className="truncate text-slate-200">{b.msg}</span>
                        </div>
                      </li>
                    ))}
                  </ol>
                )}
              </div>

              {/* Raw Context JSON */}
              <div>
                <h4 className="mb-1.5 text-xs font-semibold text-slate-200">Contexte JSON</h4>
                <pre className="overflow-x-auto rounded-lg border border-[#1F2D45] bg-[#070B13] p-3 font-mono text-[11px] text-slate-300">
                  {JSON.stringify(selectedIssue.latest_sample.context, null, 2)}
                </pre>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
