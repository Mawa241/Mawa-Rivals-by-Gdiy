import React, { useState } from 'react';
import {
  Activity,
  Crown,
  Eye,
  EyeOff,
  FlaskConical,
  Lock,
  LogOut,
  ShieldAlert,
  ShieldCheck,
} from 'lucide-react';
import { supabase, SUPABASE_URL } from '../lib/supabase';
import { claimFirstOwner } from '../services/adminApi';
import type { AuthGateState } from '../types/telemetry';

interface AuthGateProps {
  authState: AuthGateState;
  onRefreshAuth: () => Promise<void>;
  onEnterSandbox: () => void;
}

export function AuthGate({
  authState,
  onRefreshAuth,
  onEnterSandbox,
}: AuthGateProps): React.JSX.Element {
  const [mode, setMode] = useState<'login' | 'signup'>('login');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [ownerName, setOwnerName] = useState('Propriétaire MAWA');
  const [showPwd, setShowPwd] = useState(false);
  const [busy, setBusy] = useState(false);
  const [localError, setLocalError] = useState<string | null>(null);
  const [infoMsg, setInfoMsg] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent<HTMLFormElement>): Promise<void> => {
    e.preventDefault();
    setLocalError(null);
    setInfoMsg(null);
    const cleanEmail = email.trim();
    if (!cleanEmail || !cleanEmail.includes('@')) {
      setLocalError('Saisis une adresse email administrateur valide.');
      return;
    }
    if (password.length < 6) {
      setLocalError('Le mot de passe doit contenir au moins 6 caractères.');
      return;
    }
    setBusy(true);
    try {
      if (mode === 'login') {
        const { error } = await supabase.auth.signInWithPassword({
          email: cleanEmail,
          password,
        });
        if (error) {
          setLocalError(error.message);
          return;
        }
        await onRefreshAuth();
      } else {
        const { data, error } = await supabase.auth.signUp({
          email: cleanEmail,
          password,
        });
        if (error) {
          setLocalError(error.message);
          return;
        }
        if (data.session) {
          await onRefreshAuth();
        } else {
          setInfoMsg(
            'Compte créé ! Vérifie ton email de confirmation Supabase puis connecte-toi ci-dessus.',
          );
          setMode('login');
        }
      }
    } finally {
      setBusy(false);
    }
  };

  const handleClaimOwner = async (): Promise<void> => {
    setBusy(true);
    setLocalError(null);
    try {
      const res = await claimFirstOwner(ownerName);
      if (!res.ok) {
        setLocalError(res.error ?? 'Échec initialisation Propriétaire.');
        return;
      }
      await onRefreshAuth();
    } finally {
      setBusy(false);
    }
  };

  const handleSignOut = async (): Promise<void> => {
    setBusy(true);
    await supabase.auth.signOut();
    await onRefreshAuth();
    setBusy(false);
  };

  return (
    <div className="flex min-h-screen flex-col items-center justify-center bg-[#070B13] px-4 py-10">
      <div className="w-full max-w-md rounded-2xl border border-[#1F2D45] bg-[#0E1422] p-6 shadow-2xl">
        <div className="flex items-center gap-3">
          <div className="flex h-11 w-11 items-center justify-center rounded-xl border border-cyan-500/35 bg-cyan-500/12 text-cyan-300">
            <Activity className="h-5 w-5" aria-hidden="true" />
          </div>
          <div>
            <h1 className="text-base font-semibold tracking-tight text-slate-50">
              MAWA RIVALS — Command Center
            </h1>
            <p className="font-mono text-xs text-slate-400">
              Observabilité Temps Réel • Sentry • Mixpanel • Hotjar • Grafana
            </p>
          </div>
        </div>

        <div className="mt-4 rounded-lg border border-[#1F2D45] bg-[#090E18] px-3 py-2 text-[11px] text-slate-400">
          Cluster Supabase :{' '}
          <span className="font-mono text-slate-200">{SUPABASE_URL.replace('https://', '')}</span>
        </div>

        {authState.status === 'loading' && (
          <div className="mt-6 flex items-center justify-center py-8 text-sm text-slate-300">
            Vérification de la session administrateur…
          </div>
        )}

        {authState.status === 'needs_bootstrap' && (
          <div className="mt-6 space-y-4">
            <div className="rounded-xl border border-amber-500/35 bg-amber-500/10 p-3.5 text-xs text-amber-100">
              <div className="flex items-center gap-2 font-semibold text-amber-200">
                <Crown className="h-4 w-4" aria-hidden="true" />
                Initialisation unique du Propriétaire
              </div>
              <p className="mt-1.5 leading-relaxed text-amber-100/90">
                Aucun administrateur n&apos;est encore enregistré sur{' '}
                <code className="font-mono">public.mawa_admins</code>. En tant que premier compte
                connecté (<span className="font-mono">{authState.email}</span>), tu peux revendiquer
                le rôle <strong>Propriétaire</strong>. Ce bouton se verrouillera définitivement
                après activation.
              </p>
            </div>
            <div>
              <label
                htmlFor="owner-display-name"
                className="block text-xs font-medium text-slate-300"
              >
                Nom d&apos;affichage administrateur
              </label>
              <input
                id="owner-display-name"
                type="text"
                value={ownerName}
                onChange={(e) => setOwnerName(e.target.value)}
                className="mt-1.5 w-full rounded-lg border border-[#2D4060] bg-[#090E18] px-3 py-2.5 text-sm text-slate-100"
              />
            </div>
            {localError && (
              <p role="alert" className="text-xs text-rose-300">
                {localError}
              </p>
            )}
            <button
              type="button"
              disabled={busy}
              onClick={handleClaimOwner}
              className="flex min-h-[44px] w-full items-center justify-center gap-2 rounded-lg bg-cyan-600 px-4 py-2.5 text-sm font-semibold text-white hover:bg-cyan-500 disabled:opacity-50"
            >
              <ShieldCheck className="h-4 w-4" aria-hidden="true" />
              {busy ? 'Activation…' : 'Revendiquer le rôle Propriétaire'}
            </button>
            <button
              type="button"
              onClick={handleSignOut}
              className="flex min-h-[40px] w-full items-center justify-center gap-2 rounded-lg border border-[#2D4060] text-xs font-medium text-slate-300 hover:bg-[#141D2E]"
            >
              <LogOut className="h-3.5 w-3.5" />
              Se déconnecter
            </button>
          </div>
        )}

        {authState.status === 'forbidden' && (
          <div className="mt-6 space-y-4">
            <div
              role="alert"
              className="rounded-xl border border-rose-500/35 bg-rose-950/40 p-4 text-xs text-rose-100"
            >
              <div className="flex items-center gap-2 font-semibold text-rose-200">
                <ShieldAlert className="h-4 w-4" aria-hidden="true" />
                Accès administrateur refusé
              </div>
              <p className="mt-1.5 leading-relaxed">
                Le compte <span className="font-mono">{authState.email}</span> est authentifié mais
                ne figure pas dans <code className="font-mono">public.mawa_admins</code>. Les
                politiques RLS bloquent strictement l&apos;accès aux métriques internes.
              </p>
            </div>
            <button
              type="button"
              onClick={handleSignOut}
              className="flex min-h-[44px] w-full items-center justify-center gap-2 rounded-lg border border-[#2D4060] bg-[#141D2E] text-sm font-medium text-slate-200 hover:bg-[#1B2740]"
            >
              <LogOut className="h-4 w-4" />
              Changer de compte
            </button>
          </div>
        )}

        {authState.status === 'unauthenticated' && (
          <form onSubmit={handleSubmit} className="mt-5 space-y-4" noValidate>
            <div className="grid grid-cols-2 gap-1 rounded-lg border border-[#1F2D45] bg-[#090E18] p-1">
              <button
                type="button"
                onClick={() => {
                  setMode('login');
                  setLocalError(null);
                }}
                className={`min-h-[36px] rounded-md text-xs font-medium transition-colors ${
                  mode === 'login'
                    ? 'bg-[#19253B] text-slate-50'
                    : 'text-slate-400 hover:text-slate-200'
                }`}
              >
                Connexion Admin
              </button>
              <button
                type="button"
                onClick={() => {
                  setMode('signup');
                  setLocalError(null);
                }}
                className={`min-h-[36px] rounded-md text-xs font-medium transition-colors ${
                  mode === 'signup'
                    ? 'bg-[#19253B] text-slate-50'
                    : 'text-slate-400 hover:text-slate-200'
                }`}
              >
                Créer compte Admin
              </button>
            </div>

            <div>
              <label htmlFor="admin-email" className="block text-xs font-medium text-slate-300">
                Email administrateur
              </label>
              <input
                id="admin-email"
                type="email"
                autoComplete="email"
                required
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder="proprietaire@mawarivals.app"
                className="mt-1.5 w-full rounded-lg border border-[#2D4060] bg-[#090E18] px-3 py-2.5 text-sm text-slate-100 placeholder:text-slate-500"
              />
            </div>

            <div>
              <label htmlFor="admin-password" className="block text-xs font-medium text-slate-300">
                Mot de passe
              </label>
              <div className="relative mt-1.5">
                <input
                  id="admin-password"
                  type={showPwd ? 'text' : 'password'}
                  autoComplete={mode === 'login' ? 'current-password' : 'new-password'}
                  required
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="••••••••"
                  className="w-full rounded-lg border border-[#2D4060] bg-[#090E18] py-2.5 pl-3 pr-10 text-sm text-slate-100 placeholder:text-slate-500"
                />
                <button
                  type="button"
                  onClick={() => setShowPwd((v) => !v)}
                  aria-label={showPwd ? 'Masquer le mot de passe' : 'Afficher le mot de passe'}
                  className="absolute right-2 top-1/2 -translate-y-1/2 rounded p-1.5 text-slate-400 hover:text-slate-200"
                >
                  {showPwd ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                </button>
              </div>
            </div>

            {(localError || authState.error) && (
              <div
                role="alert"
                className="rounded-lg border border-rose-500/35 bg-rose-950/40 px-3 py-2 text-xs text-rose-200"
              >
                {localError ?? authState.error}
              </div>
            )}

            {infoMsg && (
              <div
                role="status"
                className="rounded-lg border border-emerald-500/35 bg-emerald-950/40 px-3 py-2 text-xs text-emerald-200"
              >
                {infoMsg}
              </div>
            )}

            <button
              type="submit"
              disabled={busy}
              className="flex min-h-[44px] w-full items-center justify-center gap-2 rounded-lg bg-cyan-600 px-4 py-2.5 text-sm font-semibold text-white hover:bg-cyan-500 disabled:opacity-50"
            >
              <Lock className="h-4 w-4" aria-hidden="true" />
              {busy
                ? 'Authentification…'
                : mode === 'login'
                  ? 'Accéder aux données Production'
                  : 'Créer et initialiser le compte'}
            </button>
          </form>
        )}

        <div className="mt-5 border-t border-[#1F2D45] pt-4">
          <button
            type="button"
            onClick={onEnterSandbox}
            className="flex min-h-[44px] w-full items-center justify-center gap-2 rounded-lg border border-[#2D4060] bg-[#141D2E] px-4 py-2 text-xs font-medium text-slate-200 hover:border-cyan-500/40 hover:bg-[#19253B]"
          >
            <FlaskConical className="h-4 w-4 text-amber-300" aria-hidden="true" />
            Explorer en Mode Bac à Sable (données simulées)
          </button>
          <p className="mt-2 text-center text-[11px] text-slate-500">
            Le mode Bac à Sable reste strictement isolé et ne modifie jamais la base Supabase.
          </p>
        </div>
      </div>
    </div>
  );
}
