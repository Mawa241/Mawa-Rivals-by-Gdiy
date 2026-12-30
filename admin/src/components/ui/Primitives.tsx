import React, { useEffect, useRef } from 'react';
import {
  AlertTriangle,
  CheckCircle2,
  Info,
  RefreshCw,
  X,
  XCircle,
} from 'lucide-react';
import type { ErrorSeverity, ErrorStatus, ToastNotice } from '../../types/telemetry';

export interface KpiCardProps {
  label: string;
  value: string;
  sublabel?: string;
  icon: React.ReactNode;
  tone?: 'default' | 'emerald' | 'cyan' | 'amber' | 'rose' | 'violet';
  pulseLive?: boolean;
}

const TONE_RING: Record<NonNullable<KpiCardProps['tone']>, string> = {
  default: 'text-slate-300 bg-slate-800/70 border-slate-700/70',
  emerald: 'text-emerald-300 bg-emerald-500/12 border-emerald-500/30',
  cyan: 'text-cyan-300 bg-cyan-500/12 border-cyan-500/30',
  amber: 'text-amber-300 bg-amber-500/12 border-amber-500/30',
  rose: 'text-rose-300 bg-rose-500/12 border-rose-500/30',
  violet: 'text-violet-300 bg-violet-500/12 border-violet-500/30',
};

export function KpiCard({
  label,
  value,
  sublabel,
  icon,
  tone = 'default',
  pulseLive = false,
}: KpiCardProps): React.JSX.Element {
  return (
    <div className="rounded-xl border border-[#1F2D45] bg-[#0E1422] px-4 py-3.5 transition-colors hover:border-[#2D4060]">
      <div className="flex items-start justify-between gap-2">
        <span className="text-xs font-medium text-slate-400">{label}</span>
        <span
          className={`inline-flex h-8 w-8 shrink-0 items-center justify-center rounded-lg border ${TONE_RING[tone]}`}
          aria-hidden="true"
        >
          {icon}
        </span>
      </div>
      <div className="mt-2 flex items-baseline gap-2">
        <span className="font-mono text-2xl font-semibold tracking-tight text-slate-50 tabular-nums">
          {value}
        </span>
        {pulseLive && (
          <span className="inline-flex items-center gap-1 rounded-full bg-emerald-500/15 px-2 py-0.5 text-[11px] font-medium text-emerald-300">
            <span className="h-1.5 w-1.5 rounded-full bg-emerald-400" />
            Live
          </span>
        )}
      </div>
      {sublabel && <p className="mt-1 text-xs text-slate-400 truncate">{sublabel}</p>}
    </div>
  );
}

export function SectionCard({
  title,
  subtitle,
  action,
  children,
  className = '',
}: {
  title: string;
  subtitle?: string;
  action?: React.ReactNode;
  children: React.ReactNode;
  className?: string;
}): React.JSX.Element {
  return (
    <section
      className={`rounded-xl border border-[#1F2D45] bg-[#0E1422] overflow-hidden ${className}`}
    >
      <div className="flex flex-wrap items-center justify-between gap-3 border-b border-[#1F2D45] px-4 py-3">
        <div className="min-w-0">
          <h2 className="text-sm font-semibold text-slate-100">{title}</h2>
          {subtitle && <p className="text-xs text-slate-400 mt-0.5">{subtitle}</p>}
        </div>
        {action && <div className="flex items-center gap-2">{action}</div>}
      </div>
      <div className="p-4">{children}</div>
    </section>
  );
}

export function SeverityBadge({ severity }: { severity: ErrorSeverity }): React.JSX.Element {
  const cfg: Record<ErrorSeverity, { cls: string; label: string }> = {
    fatal: { cls: 'bg-rose-500/18 text-rose-200 border-rose-500/40', label: 'Fatal' },
    error: { cls: 'bg-orange-500/18 text-orange-200 border-orange-500/40', label: 'Erreur' },
    warning: { cls: 'bg-amber-500/18 text-amber-200 border-amber-500/40', label: 'Alerte' },
    info: { cls: 'bg-cyan-500/18 text-cyan-200 border-cyan-500/40', label: 'Info' },
  };
  const item = cfg[severity];
  return (
    <span
      className={`inline-flex items-center rounded-md border px-2 py-0.5 text-[11px] font-medium ${item.cls}`}
    >
      {item.label}
    </span>
  );
}

export function ErrorStatusBadge({ status }: { status: ErrorStatus }): React.JSX.Element {
  const cfg: Record<ErrorStatus, { cls: string; label: string }> = {
    open: { cls: 'bg-rose-500/15 text-rose-300 border-rose-500/35', label: 'Ouvert' },
    investigating: { cls: 'bg-amber-500/15 text-amber-300 border-amber-500/35', label: 'En cours' },
    resolved: { cls: 'bg-emerald-500/15 text-emerald-300 border-emerald-500/35', label: 'Résolu' },
    ignored: { cls: 'bg-slate-700/40 text-slate-300 border-slate-600/50', label: 'Ignoré' },
  };
  const item = cfg[status];
  return (
    <span
      className={`inline-flex items-center rounded-md border px-2 py-0.5 text-[11px] font-medium ${item.cls}`}
    >
      {item.label}
    </span>
  );
}

export function PlatformBadge({ platform }: { platform: string }): React.JSX.Element {
  const labels: Record<string, string> = {
    desktop: 'Desktop',
    android: 'Android',
    ios: 'iOS',
    web: 'Web PWA',
    unknown: 'Autre',
  };
  return (
    <span className="inline-flex items-center rounded-md border border-[#273854] bg-[#141D2E] px-2 py-0.5 font-mono text-[11px] text-slate-300">
      {labels[platform] ?? platform}
    </span>
  );
}

export function EmptyState({
  title,
  description,
  action,
}: {
  title: string;
  description: string;
  action?: React.ReactNode;
}): React.JSX.Element {
  return (
    <div className="flex flex-col items-center justify-center rounded-xl border border-dashed border-[#263754] bg-[#0B101C] px-6 py-10 text-center">
      <p className="text-sm font-semibold text-slate-200">{title}</p>
      <p className="mt-1 max-w-md text-xs text-slate-400">{description}</p>
      {action && <div className="mt-4">{action}</div>}
    </div>
  );
}

export function ErrorBanner({
  message,
  onRetry,
}: {
  message: string;
  onRetry?: () => void;
}): React.JSX.Element {
  return (
    <div
      role="alert"
      className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-rose-500/40 bg-rose-950/40 px-4 py-3 text-sm text-rose-100"
    >
      <div className="flex items-center gap-2.5">
        <AlertTriangle className="h-4 w-4 shrink-0 text-rose-400" aria-hidden="true" />
        <span>{message}</span>
      </div>
      {onRetry && (
        <button
          type="button"
          onClick={onRetry}
          className="inline-flex min-h-[36px] items-center gap-1.5 rounded-lg border border-rose-400/40 bg-rose-500/20 px-3 py-1.5 text-xs font-medium text-rose-100 hover:bg-rose-500/30"
        >
          <RefreshCw className="h-3.5 w-3.5" aria-hidden="true" />
          Réessayer
        </button>
      )}
    </div>
  );
}

export function DashboardSkeleton(): React.JSX.Element {
  return (
    <div className="space-y-4 animate-pulse" aria-label="Chargement des métriques">
      <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {Array.from({ length: 4 }).map((_, i) => (
          <div
            key={i}
            className="h-[106px] rounded-xl border border-[#1F2D45] bg-[#0E1422] p-4"
          />
        ))}
      </div>
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-3">
        <div className="h-[290px] rounded-xl border border-[#1F2D45] bg-[#0E1422] lg:col-span-2" />
        <div className="h-[290px] rounded-xl border border-[#1F2D45] bg-[#0E1422]" />
      </div>
    </div>
  );
}

export function ConfirmModal({
  open,
  title,
  description,
  confirmLabel,
  destructive = false,
  busy = false,
  onCancel,
  onConfirm,
  children,
}: {
  open: boolean;
  title: string;
  description: string;
  confirmLabel: string;
  destructive?: boolean;
  busy?: boolean;
  onCancel: () => void;
  onConfirm: () => void;
  children?: React.ReactNode;
}): React.JSX.Element | null {
  const cancelRef = useRef<HTMLButtonElement | null>(null);

  useEffect(() => {
    if (!open) return;
    cancelRef.current?.focus();
    const onKey = (e: KeyboardEvent): void => {
      if (e.key === 'Escape' && !busy) onCancel();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, busy, onCancel]);

  if (!open) return null;

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4"
      role="dialog"
      aria-modal="true"
      aria-labelledby="confirm-modal-title"
    >
      <div className="w-full max-w-md rounded-2xl border border-[#2D4060] bg-[#0E1422] p-5 shadow-2xl">
        <div className="flex items-start justify-between gap-3">
          <h3 id="confirm-modal-title" className="text-base font-semibold text-slate-50">
            {title}
          </h3>
          <button
            type="button"
            onClick={onCancel}
            disabled={busy}
            aria-label="Fermer la fenêtre de confirmation"
            className="inline-flex h-8 w-8 items-center justify-center rounded-lg text-slate-400 hover:bg-slate-800 hover:text-slate-100"
          >
            <X className="h-4 w-4" />
          </button>
        </div>
        <p className="mt-2 text-sm text-slate-300">{description}</p>
        {children && <div className="mt-3">{children}</div>}
        <div className="mt-5 flex justify-end gap-2">
          <button
            ref={cancelRef}
            type="button"
            disabled={busy}
            onClick={onCancel}
            className="min-h-[40px] rounded-lg border border-[#2D4060] bg-[#141D2E] px-4 py-2 text-xs font-medium text-slate-200 hover:bg-[#1B2740]"
          >
            Annuler
          </button>
          <button
            type="button"
            disabled={busy}
            onClick={onConfirm}
            className={`min-h-[40px] rounded-lg px-4 py-2 text-xs font-semibold text-white disabled:opacity-50 ${
              destructive
                ? 'bg-rose-600 hover:bg-rose-500'
                : 'bg-cyan-600 hover:bg-cyan-500'
            }`}
          >
            {busy ? 'Traitement…' : confirmLabel}
          </button>
        </div>
      </div>
    </div>
  );
}

export function ToastStack({
  toasts,
  onDismiss,
}: {
  toasts: ToastNotice[];
  onDismiss: (id: string) => void;
}): React.JSX.Element {
  return (
    <div
      className="fixed bottom-4 right-4 z-50 flex max-w-sm flex-col gap-2"
      aria-live="polite"
      aria-atomic="false"
    >
      {toasts.map((t) => {
        const icon =
          t.tone === 'success' ? (
            <CheckCircle2 className="h-4 w-4 text-emerald-400 shrink-0" />
          ) : t.tone === 'error' ? (
            <XCircle className="h-4 w-4 text-rose-400 shrink-0" />
          ) : t.tone === 'warning' ? (
            <AlertTriangle className="h-4 w-4 text-amber-400 shrink-0" />
          ) : (
            <Info className="h-4 w-4 text-cyan-400 shrink-0" />
          );
        return (
          <div
            key={t.id}
            role={t.tone === 'error' ? 'alert' : 'status'}
            className="flex items-center gap-2.5 rounded-xl border border-[#2D4060] bg-[#0E1422] px-3.5 py-2.5 text-xs text-slate-100 shadow-xl"
          >
            {icon}
            <span className="flex-1">{t.message}</span>
            <button
              type="button"
              onClick={() => onDismiss(t.id)}
              aria-label="Fermer la notification"
              className="rounded p-1 text-slate-400 hover:bg-slate-800 hover:text-slate-100"
            >
              <X className="h-3.5 w-3.5" />
            </button>
          </div>
        );
      })}
    </div>
  );
}
