import { createClient, type SupabaseClient } from '@supabase/supabase-js';

const DEFAULT_URL = 'https://duznxgjzpveqtdhshqoe.supabase.co';
const DEFAULT_PUBLISHABLE_KEY = 'sb_publishable_wFYJzvh1iXnjq_b-ZVrh0A_4vJvniFl';

export const SUPABASE_URL: string =
  (import.meta.env.VITE_SUPABASE_URL as string | undefined)?.trim() || DEFAULT_URL;

export const SUPABASE_PUBLISHABLE_KEY: string =
  (import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY as string | undefined)?.trim() ||
  DEFAULT_PUBLISHABLE_KEY;

// Hard security invariant: NEVER permit secret or service_role keys in browser bundles!
if (
  SUPABASE_PUBLISHABLE_KEY.startsWith('sb_secret_') ||
  SUPABASE_PUBLISHABLE_KEY.includes('service_role')
) {
  throw new Error(
    'SECURITY_VIOLATION: Refusing to initialize browser client with a secret or service_role key.',
  );
}

export const supabase: SupabaseClient = createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: true,
  },
  realtime: {
    params: {
      eventsPerSecond: 10,
    },
  },
});
