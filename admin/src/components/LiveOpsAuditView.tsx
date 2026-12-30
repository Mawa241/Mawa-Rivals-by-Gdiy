import React, { useState } from 'react';
import { History, Save, Shield, Sliders } from 'lucide-react';
import { formatDateTime } from '../lib/formatters';
import type { AdminMemberRow, AuditLogRow, LiveConfigRow } from '../types/telemetry';
import { SectionCard } from './ui/Primitives';

export function LiveOpsAuditView({
  configs,
  auditLogs,
  admins,
  onSaveConfig,
}: {
  configs: LiveConfigRow[];
  auditLogs: AuditLogRow[];
  admins: AdminMemberRow[];
  onSaveConfig: (key: string, value: Record<string, unknown>, description?: string) => Promise<void>;
}): React.JSX.Element {
  const [drafts, setDrafts] = useState<Record<string, string>>({});
  const [savingKey, setSavingKey] = useState<string | null>(null);
  const [jsonErrors, setJsonErrors] = useState<Record<string, string>>({});

  const getDraft = (row: LiveConfigRow): string =>
    drafts[row.key] ?? JSON.stringify(row.value, null, 2);

  const handleSave = async (row: LiveConfigRow): Promise<void> => {
    const raw = getDraft(row);
    let parsed: unknown;
    try {
      parsed = JSON.parse(raw);
    } catch {
      setJsonErrors((prev) => ({ ...prev, [row.key]: 'JSON invalide : vérifie la syntaxe.' }));
      return;
    }
    if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) {
      setJsonErrors((prev) => ({ ...prev, [row.key]: 'La valeur doit être un objet JSON.' }));
      return;
    }
    setJsonErrors((prev) => {
      const next = { ...prev };
      delete next[row.key];
      return next;
    });
    setSavingKey(row.key);
    try {
      await onSaveConfig(row.key, parsed as Record<string, unknown>, row.description);
    } finally {
      setSavingKey(null);
    }
  };

  const handleQuickToggle = async (row: LiveConfigRow): Promise<void> => {
    const curEnabled = Boolean(row.value.enabled);
    const updated = { ...row.value, enabled: !curEnabled };
    setDrafts((prev) => ({ ...prev, [row.key]: JSON.stringify(updated, null, 2) }));
    setSavingKey(row.key);
    try {
      await onSaveConfig(row.key, updated, row.description);
    } finally {
      setSavingKey(null);
    }
  };

  return (
    <div className="space-y-4">
      <SectionCard
        title="Configuration Live-Ops Temps Réel (Feature Flags & Kill Switches)"
        subtitle="Modifications propagées aux clients Godot sans redéploiement — chaque écriture est auditée"
      >
        <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
          {configs.map((cfg) => {
            const hasEnabled = 'enabled' in cfg.value;
            const isEnabled = Boolean(cfg.value.enabled);
            return (
              <div
                key={cfg.key}
                className="flex flex-col rounded-xl border border-[#1F2D45] bg-[#0A101C] p-4"
              >
                <div className="flex items-start justify-between gap-3">
                  <div>
                    <div className="flex items-center gap-2">
                      <Sliders className="h-4 w-4 text-cyan-400" aria-hidden="true" />
                      <h3 className="font-mono text-xs font-semibold text-slate-100">{cfg.key}</h3>
                    </div>
                    <p className="mt-1 text-xs text-slate-400">{cfg.description}</p>
                  </div>
                  {hasEnabled && (
                    <button
                      type="button"
                      disabled={savingKey === cfg.key}
                      onClick={() => handleQuickToggle(cfg)}
                      aria-pressed={isEnabled}
                      className={`min-h-[34px] shrink-0 rounded-lg border px-3 text-xs font-semibold transition-colors ${
                        isEnabled
                          ? 'border-emerald-500/50 bg-emerald-500/18 text-emerald-200'
                          : 'border-slate-600/60 bg-slate-800/70 text-slate-300'
                      }`}
                    >
                      {isEnabled ? 'ACTIF' : 'INACTIF'}
                    </button>
                  )}
                </div>

                <label htmlFor={`cfg-${cfg.key}`} className="sr-only">
                  JSON de configuration pour {cfg.key}
                </label>
                <textarea
                  id={`cfg-${cfg.key}`}
                  rows={4}
                  value={getDraft(cfg)}
                  onChange={(e) =>
                    setDrafts((prev) => ({
                      ...prev,
                      [cfg.key]: e.target.value,
                    }))
                  }
                  className="mt-3 w-full rounded-lg border border-[#24344F] bg-[#070B13] p-2.5 font-mono text-[11px] text-slate-200"
                />
                {jsonErrors[cfg.key] && (
                  <p role="alert" className="mt-1 text-[11px] text-rose-300">
                    {jsonErrors[cfg.key]}
                  </p>
                )}

                <div className="mt-3 flex items-center justify-between gap-2">
                  <span className="font-mono text-[10px] text-slate-500">
                    Maj : {formatDateTime(cfg.updated_at)}
                  </span>
                  <button
                    type="button"
                    disabled={savingKey === cfg.key}
                    onClick={() => handleSave(cfg)}
                    className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg bg-cyan-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-cyan-500 disabled:opacity-50"
                  >
                    <Save className="h-3.5 w-3.5" />
                    {savingKey === cfg.key ? 'Enregistrement…' : 'Appliquer'}
                  </button>
                </div>
              </div>
            );
          })}
        </div>
      </SectionCard>

      <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        <SectionCard
          title="Administrateurs Autorisés (RBAC)"
          subtitle="Comptes listés dans public.mawa_admins"
        >
          <ul className="space-y-2">
            {admins.map((a) => (
              <li
                key={a.user_id}
                className="flex items-center justify-between gap-2 rounded-lg border border-[#1F2D45] bg-[#0A101C] px-3 py-2.5 text-xs"
              >
                <div className="min-w-0">
                  <div className="flex items-center gap-1.5 font-medium text-slate-100">
                    <Shield className="h-3.5 w-3.5 text-cyan-400 shrink-0" />
                    <span className="truncate">{a.display_name}</span>
                  </div>
                  <div className="font-mono text-[11px] text-slate-400 truncate">{a.email}</div>
                </div>
                <span className="rounded-md border border-violet-500/40 bg-violet-500/15 px-2 py-0.5 font-mono text-[10px] uppercase text-violet-200">
                  {a.role}
                </span>
              </li>
            ))}
          </ul>
        </SectionCard>

        <SectionCard
          title="Journal d'Audit Immuable"
          subtitle="Traçabilité complète des opérations sensibles"
          className="lg:col-span-2"
        >
          <div className="space-y-2 max-h-[320px] overflow-y-auto pr-1">
            {auditLogs.map((log) => (
              <div
                key={log.id}
                className="flex flex-wrap items-start justify-between gap-2 rounded-lg border border-[#1B273D] bg-[#0A101C] px-3 py-2 text-xs"
              >
                <div className="min-w-0">
                  <div className="flex items-center gap-2">
                    <History className="h-3.5 w-3.5 text-slate-400 shrink-0" />
                    <span className="font-mono font-semibold text-cyan-200">{log.action}</span>
                    <span className="font-mono text-[11px] text-slate-400">
                      {log.target_type}:{log.target_id.slice(0, 18)}
                    </span>
                  </div>
                  <div className="mt-0.5 text-[11px] text-slate-400">
                    Par <span className="text-slate-200">{log.admin_email || 'Admin'}</span> •{' '}
                    <span className="font-mono text-[10px] text-slate-500">
                      {JSON.stringify(log.details)}
                    </span>
                  </div>
                </div>
                <span className="font-mono text-[10px] text-slate-500">
                  {formatDateTime(log.created_at)}
                </span>
              </div>
            ))}
            {auditLogs.length === 0 && (
              <p className="py-6 text-center text-xs text-slate-500">
                Aucune action enregistrée dans le journal d&apos;audit.
              </p>
            )}
          </div>
        </SectionCard>
      </div>
    </div>
  );
}
