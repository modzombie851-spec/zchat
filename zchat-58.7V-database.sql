create or replace function public.zchat_restore_hidden(p_remove text[], p_keep text[])
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  me uuid := auth.uid();
  n_removed int := 0;
  n_kept int := 0;
begin
  if me is null then
    return jsonb_build_object('ok', false, 'reason', 'Sign in again');
  end if;
  if coalesce(array_length(p_remove, 1), 0) > 1000 or coalesce(array_length(p_keep, 1), 0) > 1000 then
    return jsonb_build_object('ok', false, 'reason', 'Too many at once');
  end if;
  if coalesce(array_length(p_remove, 1), 0) > 0 then
    delete from public.hidden_messages h
    where h.user_id = me
      and h.message_id = any (p_remove)
      and (h.message_id ~ '^[0-9]+$' or h.message_id like 'chat:%');
    get diagnostics n_removed = row_count;
  end if;
  if coalesce(array_length(p_keep, 1), 0) > 0 then
    insert into public.hidden_messages (user_id, message_id)
    select me, k
    from unnest(p_keep) as k
    where k ~ '^keep:(dm|g):[0-9a-fA-F-]{36}:[0-9]{1,19}:[0-9]{1,15}$'
    on conflict (user_id, message_id) do nothing;
    get diagnostics n_kept = row_count;
  end if;
  return jsonb_build_object('ok', true, 'removed', n_removed, 'kept', n_kept);
end;
$$;

revoke all on function public.zchat_restore_hidden(text[], text[]) from public, anon;
grant execute on function public.zchat_restore_hidden(text[], text[]) to authenticated;
