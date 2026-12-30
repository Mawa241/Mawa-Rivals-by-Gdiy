import type { GroupedErrorIssue, TelemetryError } from '../types/telemetry';

const numFmt = new Intl.NumberFormat('fr-FR');
const decFmt = new Intl.NumberFormat('fr-FR', { maximumFractionDigits: 1 });
const timeFmt = new Intl.DateTimeFormat('fr-FR', {
  hour: '2-digit',
  minute: '2-digit',
  second: '2-digit',
});
const dateTimeFmt = new Intl.DateTimeFormat('fr-FR', {
  day: '2-digit',
  month: 'short',
  hour: '2-digit',
  minute: '2-digit',
});

export function formatInt(v: number): string {
  return numFmt.format(Math.round(v));
}

export function formatDecimal(v: number): string {
  return decFmt.format(v);
}

export function formatTime(iso: string): string {
  const d = new Date(iso);
  return Number.isNaN(d.getTime()) ? '—' : timeFmt.format(d);
}

export function formatDateTime(iso: string): string {
  const d = new Date(iso);
  return Number.isNaN(d.getTime()) ? '—' : dateTimeFmt.format(d);
}

export function formatRelativeAge(iso: string): string {
  const ms = Date.now() - new Date(iso).getTime();
  if (Number.isNaN(ms) || ms < 0) return "à l'instant";
  const sec = Math.floor(ms / 1000);
  if (sec < 10) return "à l'instant";
  if (sec < 60) return `il y a ${sec}s`;
  const min = Math.floor(sec / 60);
  if (min < 60) return `il y a ${min} min`;
  const hr = Math.floor(min / 60);
  if (hr < 24) return `il y a ${hr} h`;
  const days = Math.floor(hr / 24);
  return `il y a ${days} j`;
}

export function formatArenaName(id: string): string {
  if (!id) return 'Menu / Hors arène';
  return id
    .split('_')
    .map((part) => (part.length > 0 ? part.charAt(0).toUpperCase() + part.slice(1) : part))
    .join(' ');
}

export function groupErrorsByFingerprint(errors: TelemetryError[]): GroupedErrorIssue[] {
  const map = new Map<
    string,
    {
      rows: TelemetryError[];
      users: Set<string>;
      platforms: Set<TelemetryError['platform']>;
    }
  >();

  for (const row of errors) {
    const bucket = map.get(row.fingerprint) ?? {
      rows: [],
      users: new Set<string>(),
      platforms: new Set<TelemetryError['platform']>(),
    };
    bucket.rows.push(row);
    bucket.users.add(row.user_id ?? row.pseudo);
    bucket.platforms.add(row.platform);
    map.set(row.fingerprint, bucket);
  }

  const issues: GroupedErrorIssue[] = [];
  for (const [fingerprint, bucket] of map.entries()) {
    const sorted = [...bucket.rows].sort(
      (a, b) => new Date(b.created_at).getTime() - new Date(a.created_at).getTime(),
    );
    const latest = sorted[0];
    const earliest = sorted[sorted.length - 1];
    if (!latest || !earliest) continue;
    issues.push({
      fingerprint,
      severity: latest.severity,
      error_type: latest.error_type,
      message: latest.message,
      status: latest.status,
      occurrences: sorted.length,
      affected_users: bucket.users.size,
      platforms: Array.from(bucket.platforms),
      first_seen: earliest.created_at,
      last_seen: latest.created_at,
      latest_sample: latest,
    });
  }

  const sevOrder: Record<GroupedErrorIssue['severity'], number> = {
    fatal: 0,
    error: 1,
    warning: 2,
    info: 3,
  };
  return issues.sort((a, b) => {
    if (a.status === 'open' && b.status !== 'open') return -1;
    if (a.status !== 'open' && b.status === 'open') return 1;
    const sd = sevOrder[a.severity] - sevOrder[b.severity];
    if (sd !== 0) return sd;
    return new Date(b.last_seen).getTime() - new Date(a.last_seen).getTime();
  });
}

export function exportRowsToCsv(filename: string, rows: Record<string, unknown>[]): void {
  if (rows.length === 0) return;
  const first = rows[0];
  if (!first) return;
  const headers = Object.keys(first);
  const escape = (val: unknown): string => {
    const raw =
      val === null || val === undefined
        ? ''
        : typeof val === 'object'
          ? JSON.stringify(val)
          : String(val);
    return `"${raw.replace(/"/g, '""')}"`;
  };
  const lines = [
    headers.join(','),
    ...rows.map((r) => headers.map((h) => escape(r[h])).join(',')),
  ];
  const blob = new Blob([lines.join('\n')], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  document.body.appendChild(link);
  link.click();
  document.body.removeChild(link);
  URL.revokeObjectURL(url);
}
