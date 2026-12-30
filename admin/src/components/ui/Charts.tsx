import React, { useState } from 'react';
import { formatInt } from '../../lib/formatters';
import type { FunnelStep, TimeseriesBucket } from '../../types/telemetry';

export function ActivityTimelineChart({
  data,
}: {
  data: TimeseriesBucket[];
}): React.JSX.Element {
  const [hoveredIdx, setHoveredIdx] = useState<number | null>(null);

  if (data.length === 0) {
    return (
      <div className="flex h-[220px] items-center justify-center text-xs text-slate-400">
        Aucune série temporelle sur cette période.
      </div>
    );
  }

  const width = 640;
  const height = 210;
  const padL = 40;
  const padR = 16;
  const padT = 16;
  const padB = 30;
  const plotW = width - padL - padR;
  const plotH = height - padT - padB;

  const maxEvents = Math.max(10, ...data.map((d) => d.events));
  const maxErrors = Math.max(3, ...data.map((d) => d.errors));

  const xFor = (i: number): number =>
    data.length <= 1 ? padL + plotW / 2 : padL + (i / (data.length - 1)) * plotW;
  const yEvFor = (v: number): number => padT + plotH - (v / maxEvents) * plotH;
  const yErrFor = (v: number): number => padT + plotH - (v / maxErrors) * (plotH * 0.6);

  const linePath = data
    .map((d, i) => `${i === 0 ? 'M' : 'L'} ${xFor(i).toFixed(1)} ${yEvFor(d.events).toFixed(1)}`)
    .join(' ');
  const areaPath = `${linePath} L ${xFor(data.length - 1).toFixed(1)} ${(padT + plotH).toFixed(1)} L ${xFor(0).toFixed(1)} ${(padT + plotH).toFixed(1)} Z`;

  const errPath = data
    .map((d, i) => `${i === 0 ? 'M' : 'L'} ${xFor(i).toFixed(1)} ${yErrFor(d.errors).toFixed(1)}`)
    .join(' ');

  const hovered = hoveredIdx !== null ? data[hoveredIdx] ?? null : null;

  return (
    <div className="relative">
      <div className="mb-2 flex flex-wrap items-center justify-between gap-2 text-[11px] text-slate-400">
        <div className="flex items-center gap-4">
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2 w-2 rounded-full bg-cyan-400" />
            Événements / h
          </span>
          <span className="inline-flex items-center gap-1.5">
            <span className="h-2 w-2 rounded-full bg-rose-400" />
            Erreurs / h
          </span>
        </div>
        {hovered ? (
          <div className="font-mono text-slate-200 tabular-nums">
            {hovered.bucket} — <span className="text-cyan-300">{formatInt(hovered.events)} évts</span>
            {' • '}
            <span className="text-emerald-300">{formatInt(hovered.sessions)} sess.</span>
            {' • '}
            <span className="text-rose-300">{formatInt(hovered.errors)} err.</span>
          </div>
        ) : (
          <span className="text-slate-500">Survole un point pour le détail horaire</span>
        )}
      </div>

      <svg
        viewBox={`0 0 ${width} ${height}`}
        className="h-[210px] w-full overflow-visible"
        role="img"
        aria-label="Graphique temporel des événements et erreurs par heure"
      >
        <defs>
          <linearGradient id="mawaAreaCyan" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor="#06B6D4" stopOpacity="0.34" />
            <stop offset="100%" stopColor="#06B6D4" stopOpacity="0.02" />
          </linearGradient>
        </defs>

        {[0, 0.25, 0.5, 0.75, 1].map((t) => {
          const y = padT + plotH * (1 - t);
          return (
            <g key={t}>
              <line
                x1={padL}
                y1={y}
                x2={width - padR}
                y2={y}
                stroke="#1F2D45"
                strokeDasharray="3 3"
              />
              <text
                x={padL - 6}
                y={y + 3.5}
                textAnchor="end"
                className="fill-slate-500 font-mono text-[10px]"
              >
                {Math.round(maxEvents * t)}
              </text>
            </g>
          );
        })}

        <path d={areaPath} fill="url(#mawaAreaCyan)" />
        <path d={linePath} fill="none" stroke="#22D3EE" strokeWidth="2.2" />
        <path d={errPath} fill="none" stroke="#FB7185" strokeWidth="1.6" strokeDasharray="4 3" />

        {data.map((d, i) => {
          const cx = xFor(i);
          const cy = yEvFor(d.events);
          const isHov = hoveredIdx === i;
          return (
            <g
              key={d.bucket + i}
              onMouseEnter={() => setHoveredIdx(i)}
              onMouseLeave={() => setHoveredIdx(null)}
              className="cursor-pointer"
            >
              <rect
                x={cx - plotW / Math.max(1, data.length) / 2}
                y={padT}
                width={plotW / Math.max(1, data.length)}
                height={plotH + padB}
                fill="transparent"
              />
              {isHov && (
                <line
                  x1={cx}
                  y1={padT}
                  x2={cx}
                  y2={padT + plotH}
                  stroke="#33486E"
                  strokeWidth="1"
                />
              )}
              <circle
                cx={cx}
                cy={cy}
                r={isHov ? 4.5 : 2.8}
                fill={isHov ? '#67E8F9' : '#06B6D4'}
                stroke="#070B13"
                strokeWidth="1.5"
              />
              {d.errors > 0 && (
                <circle
                  cx={cx}
                  cy={yErrFor(d.errors)}
                  r={isHov ? 4 : 2.6}
                  fill="#F43F5E"
                  stroke="#070B13"
                  strokeWidth="1.2"
                />
              )}
              {(i % 2 === 0 || i === data.length - 1) && (
                <text
                  x={cx}
                  y={height - 8}
                  textAnchor="middle"
                  className="fill-slate-400 font-mono text-[10px]"
                >
                  {d.bucket}
                </text>
              )}
            </g>
          );
        })}
      </svg>
    </div>
  );
}

export function HorizontalBarList({
  items,
  unit = '',
  barColor = 'bg-cyan-500',
}: {
  items: Array<{ label: string; value: number; meta?: string }>;
  unit?: string;
  barColor?: string;
}): React.JSX.Element {
  if (items.length === 0) {
    return <p className="py-6 text-center text-xs text-slate-500">Aucune donnée disponible.</p>;
  }
  const maxVal = Math.max(1, ...items.map((it) => it.value));

  return (
    <ul className="space-y-2.5">
      {items.map((it) => {
        const pct = Math.max(3, (it.value / maxVal) * 100);
        return (
          <li key={it.label} className="space-y-1">
            <div className="flex items-center justify-between gap-2 text-xs">
              <span className="truncate font-medium text-slate-200">{it.label}</span>
              <span className="shrink-0 font-mono text-slate-300 tabular-nums">
                {formatInt(it.value)}
                {unit}
                {it.meta ? <span className="ml-1.5 text-slate-500">({it.meta})</span> : null}
              </span>
            </div>
            <div className="h-2 w-full overflow-hidden rounded-full bg-[#152033]">
              <div
                className={`h-full rounded-full ${barColor}`}
                style={{ width: `${pct.toFixed(1)}%` }}
              />
            </div>
          </li>
        );
      })}
    </ul>
  );
}

export function ConversionFunnelChart({ steps }: { steps: FunnelStep[] }): React.JSX.Element {
  const firstUsers = Math.max(1, steps[0]?.users ?? 1);
  return (
    <div className="space-y-3">
      {steps.map((s, idx) => {
        const pctTotal = Math.min(100, (s.users / firstUsers) * 100);
        const prevUsers = idx > 0 ? steps[idx - 1]?.users ?? s.users : s.users;
        const stepDrop =
          idx > 0 && prevUsers > 0 ? Math.round(((s.users - prevUsers) / prevUsers) * 100) : null;
        return (
          <div key={s.step} className="space-y-1">
            <div className="flex items-center justify-between gap-2 text-xs">
              <div className="flex items-center gap-2 min-w-0">
                <span className="inline-flex h-5 w-5 shrink-0 items-center justify-center rounded-md bg-[#162238] font-mono text-[11px] font-semibold text-cyan-300">
                  {idx + 1}
                </span>
                <span className="truncate font-medium text-slate-100">{s.step}</span>
              </div>
              <div className="flex items-center gap-2 font-mono text-xs tabular-nums">
                <span className="text-slate-100">{formatInt(s.users)}</span>
                <span className="text-cyan-300">({pctTotal.toFixed(0)}%)</span>
                {stepDrop !== null && (
                  <span className="text-[11px] text-rose-300/90">{stepDrop}%</span>
                )}
              </div>
            </div>
            <div className="h-2.5 w-full overflow-hidden rounded-full bg-[#131D2E]">
              <div
                className="h-full rounded-full bg-gradient-to-r from-cyan-500 to-emerald-400"
                style={{ width: `${Math.max(2, pctTotal)}%` }}
              />
            </div>
          </div>
        );
      })}
    </div>
  );
}
