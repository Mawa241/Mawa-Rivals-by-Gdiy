// =============================================================================
// MAWA RIVALS — SUPABASE EDGE FUNCTION: `submit-move`
// Cross-platform (Web PWA / iOS / Android / Desktop) CORS-ready authoritative
// move gateway. Authenticates caller strictly via their Supabase User JWT
// (ZERO service_role exposed to clients) and delegates atomic execution with
// `SELECT ... FOR UPDATE` row locking to `public.submit_authoritative_move`.
// =============================================================================

import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { PROTOCOL_VERSION } from "../_shared/board_validator.ts";

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

interface SubmitMoveRequest {
  match_id: string;
  expected_move_number: number;
  actor_seat: number;
  move_type: string;
  payload?: Record<string, unknown>;
  protocol_version?: number;
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }
  if (req.method !== "POST") {
    return new Response(
      JSON.stringify({ ok: false, code: "ERR_METHOD", error: "POST requis." }),
      { status: 405, headers: CORS_HEADERS },
    );
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return new Response(
      JSON.stringify({ ok: false, code: "ERR_UNAUTHENTICATED", error: "Jeton JWT manquant." }),
      { status: 401, headers: CORS_HEADERS },
    );
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  if (!supabaseUrl || !supabaseAnonKey) {
    return new Response(
      JSON.stringify({ ok: false, code: "ERR_SERVER_ENV", error: "Configuration Supabase Edge incomplète." }),
      { status: 500, headers: CORS_HEADERS },
    );
  }

  let body: SubmitMoveRequest;
  try {
    body = await req.json();
  } catch {
    return new Response(
      JSON.stringify({ ok: false, code: "ERR_BAD_JSON", error: "Corps JSON invalide." }),
      { status: 400, headers: CORS_HEADERS },
    );
  }

  if (body.protocol_version !== undefined && body.protocol_version !== PROTOCOL_VERSION) {
    return new Response(
      JSON.stringify({
        ok: false,
        code: "ERR_PROTOCOL_MISMATCH",
        server_protocol: PROTOCOL_VERSION,
        error: "Version du protocole incompatible. Mets à jour MAWA RIVALS.",
      }),
      { status: 409, headers: CORS_HEADERS },
    );
  }

  if (!body.match_id || typeof body.move_type !== "string" || typeof body.actor_seat !== "number") {
    return new Response(
      JSON.stringify({ ok: false, code: "ERR_MISSING_FIELDS", error: "Paramètres du coup incomplets." }),
      { status: 400, headers: CORS_HEADERS },
    );
  }

  // Scoped strictly to caller's JWT (RLS + auth.uid() enforced end-to-end!)
  const supabase = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data, error } = await supabase.rpc("submit_authoritative_move", {
    p_match_id: body.match_id,
    p_expected_move_number: body.expected_move_number ?? null,
    p_actor_seat: body.actor_seat,
    p_move_type: body.move_type,
    p_payload: body.payload ?? {},
  });

  if (error) {
    return new Response(
      JSON.stringify({ ok: false, code: "ERR_RPC", error: error.message }),
      { status: 400, headers: CORS_HEADERS },
    );
  }

  const statusHttp = (data && typeof data === "object" && "ok" in data && !data.ok) ? 422 : 200;
  return new Response(JSON.stringify(data), { status: statusHttp, headers: CORS_HEADERS });
});
