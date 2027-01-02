-- Session-local and invoker-only so tests exercise the selected role and RLS.
create function pg_temp.check_true(ok boolean, test text) returns void language plpgsql as $$
begin
  if ok is not true then raise exception 'Failed: %', test; end if;
end $$;

create function pg_temp.refused(statement text, expected_state text, reason text default null)
returns void language plpgsql as $$
begin
  begin
    execute statement;
  exception when others then
    if sqlstate <> expected_state or (reason is not null and sqlerrm <> reason) then
      raise;
    end if;
    return;
  end;
  raise exception 'Expected refusal: %', statement;
end $$;
