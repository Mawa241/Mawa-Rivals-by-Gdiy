-- =============================================================================
-- MAWA RIVALS — ALTERNATING STARTING CAMPS & COLOR ROTATION (SERVER-AUTHORITATIVE)
-- Migration: 20261231000000_camp_rotation.sql
--
-- Upgrades public.start_authoritative_match() so online matches deterministically
-- rotate starting camps & colored goal borders across all 4 cardinal edges
-- (0=N->S, 1=E->W, 2=S->N, 3=W->E) from p_rng_seed, matching BoardLogic.gd.
-- =============================================================================

begin;

create or replace function public.start_authoritative_match(
  p_match_id uuid,
  p_theme_id text,
  p_rng_seed bigint,
  p_roster jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_match public.matches%rowtype;
  v_seed bigint;
  v_rot int;
  v_i int;
  v_slot jsonb;
  v_bx int;
  v_by int;
  v_bgaxis text;
  v_bgval int;
  v_gx int;
  v_gy int;
  v_rgx int;
  v_rgy int;
  v_sx int;
  v_sy int;
  v_gaxis text;
  v_gval int;
  v_players_state jsonb := '[]'::jsonb;
  v_board jsonb;
  v_ci smallint;
  v_is_bot boolean;
  v_slot_uid uuid;
  v_pseudo text;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'Non authentifié.');
  end if;

  select * into v_match from public.matches where id = p_match_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'Salon introuvable.');
  end if;
  if v_match.host_id <> v_uid then
    return jsonb_build_object('ok', false, 'error', 'Seul l''hôte peut lancer la partie.');
  end if;
  if v_match.status <> 'waiting' then
    return jsonb_build_object('ok', false, 'error', 'La partie a déjà démarré.');
  end if;

  v_seed := coalesce(p_rng_seed, floor(random() * 2147483647)::bigint);
  v_rot := (abs(v_seed) % 4)::int;

  for v_i in 0..(v_match.player_count - 1) loop
    if v_match.mode = '2v2_camp' then
      v_bx := case when v_i in (0, 1) then 2 else 6 end;
      v_by := case when (v_i % 2) = 0 then 0 else 8 end;
      v_bgaxis := 'y';
      v_bgval := case when (v_i % 2) = 0 then 8 else 0 end;
    else
      case v_i
        when 0 then v_bx := 4; v_by := 0; v_bgaxis := 'y'; v_bgval := 8;
        when 1 then v_bx := 4; v_by := 8; v_bgaxis := 'y'; v_bgval := 0;
        when 2 then v_bx := 0; v_by := 4; v_bgaxis := 'x'; v_bgval := 8;
        else        v_bx := 8; v_by := 4; v_bgaxis := 'x'; v_bgval := 0;
      end case;
    end if;

    if v_bgaxis = 'y' then
      v_gx := 4; v_gy := v_bgval;
    else
      v_gx := v_bgval; v_gy := 4;
    end if;

    case v_rot
      when 1 then
        v_sx := 8 - v_by; v_sy := v_bx;
        v_rgx := 8 - v_gy; v_rgy := v_gx;
      when 2 then
        v_sx := 8 - v_bx; v_sy := 8 - v_by;
        v_rgx := 8 - v_gx; v_rgy := 8 - v_gy;
      when 3 then
        v_sx := v_by; v_sy := 8 - v_bx;
        v_rgx := v_gy; v_rgy := 8 - v_gx;
      else
        v_sx := v_bx; v_sy := v_by;
        v_rgx := v_gx; v_rgy := v_gy;
    end case;

    v_gaxis := case
      when (v_rot % 2) = 0 then v_bgaxis
      when v_bgaxis = 'y' then 'x'
      else 'y'
    end;
    v_gval := case when v_gaxis = 'y' then v_rgy else v_rgx end;

    v_slot := coalesce(p_roster->v_i, '{}'::jsonb);
    v_ci := greatest(0, least(15, coalesce((v_slot->>'char_index')::int, v_i)))::smallint;
    v_is_bot := coalesce((v_slot->>'is_bot')::boolean, true);
    v_pseudo := left(coalesce(nullif(btrim(v_slot->>'pseudo'), ''), format('Bot %s', v_i + 1)), 24);
    v_slot_uid := null;
    if not v_is_bot and coalesce(v_slot->>'user_id', '') ~ '^[0-9a-fA-F-]{36}$' then
      v_slot_uid := (v_slot->>'user_id')::uuid;
    end if;

    insert into public.match_players (
      match_id, seat_index, user_id, pseudo, color, char_index, cosmetics,
      team_id, walls_remaining, is_ready, is_bot, connected, last_seen_at
    )
    values (
      p_match_id, v_i::smallint, v_slot_uid, v_pseudo,
      mawa_internal.char_index_to_color(v_ci), v_ci,
      coalesce(v_slot->'cosmetics', '{}'::jsonb),
      case when v_match.mode in ('2v2_cross', '2v2_camp') then (v_i % 2) else -1 end,
      v_match.walls_per_player, true, v_is_bot, true, now()
    )
    on conflict (match_id, seat_index) do update set
      pseudo = excluded.pseudo,
      color = excluded.color,
      char_index = excluded.char_index,
      cosmetics = excluded.cosmetics,
      walls_remaining = excluded.walls_remaining,
      is_ready = true,
      is_bot = excluded.is_bot;

    v_players_state := v_players_state || jsonb_build_array(jsonb_build_object(
      'seat', v_i,
      'x', v_sx,
      'y', v_sy,
      'start_x', v_sx,
      'start_y', v_sy,
      'goal_axis', v_gaxis,
      'goal_val', v_gval,
      'walls_left', v_match.walls_per_player,
      'team_id', case when v_match.mode in ('2v2_cross', '2v2_camp') then (v_i % 2) else -1 end,
      'stealth_turns', 0,
      'frozen_turns', 0,
      'finished', false,
      'finish_rank', 0
    ));
  end loop;

  v_board := jsonb_build_object(
    'grid_size', 9,
    'wall_grid', 8,
    'camp_rotation', v_rot,
    'players', v_players_state,
    'h_walls', '{}'::jsonb,
    'v_walls', '{}'::jsonb,
    'laser_walls', '{}'::jsonb,
    'traps', '{}'::jsonb,
    'turrets', '{}'::jsonb,
    'finish_order', '[]'::jsonb
  );

  delete from mawa_internal.match_stealth_positions where match_id = p_match_id;

  update public.matches
  set
    status = 'playing',
    theme_id = coalesce(nullif(btrim(p_theme_id), ''), theme_id),
    rng_seed = v_seed,
    current_turn = 0,
    move_count = 0,
    board_state = v_board,
    updated_at = now()
  where id = p_match_id;

  return jsonb_build_object('ok', true, 'board_state', v_board);
end;
$$;

revoke execute on function public.start_authoritative_match(uuid, text, bigint, jsonb) from public, anon;
grant execute on function public.start_authoritative_match(uuid, text, bigint, jsonb) to authenticated;

commit;
