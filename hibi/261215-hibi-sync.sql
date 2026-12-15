-- Run once as the database owner in a dedicated Supabase project.
begin;
create table if not exists public.hibi_vault (
  owner_id uuid primary key references auth.users(id) on delete cascade,
  revision bigint not null check(revision > 0),
  envelope jsonb not null,
  updated_at timestamptz not null default now()
);
create table if not exists public.hibi_vault_history (
  owner_id uuid not null references auth.users(id) on delete cascade,
  revision bigint not null check(revision > 0),
  envelope jsonb not null,
  updated_at timestamptz not null,
  primary key(owner_id, revision)
);
alter table public.hibi_vault enable row level security;
alter table public.hibi_vault_history enable row level security;
drop policy if exists hibi_own on public.hibi_vault;
drop policy if exists hibi_history_own on public.hibi_vault_history;
create policy hibi_own on public.hibi_vault for select to authenticated using (owner_id = (select auth.uid()));
create policy hibi_history_own on public.hibi_vault_history for select to authenticated using (owner_id = (select auth.uid()));
revoke all on public.hibi_vault, public.hibi_vault_history from public, anon, authenticated;
grant select on public.hibi_vault, public.hibi_vault_history to authenticated;
-- A private, transactionally serialized compare-and-swap. No caller-supplied owner.
create or replace function public.hibi_cas(expected_revision bigint, next_envelope jsonb)
returns bigint language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid(); oldrow public.hibi_vault%rowtype; nextrev bigint;
begin
  if uid is null then raise exception 'authentication required' using errcode='42501'; end if;
  if expected_revision is null or expected_revision < 0 or next_envelope is null
     or jsonb_typeof(next_envelope) <> 'object'
     or next_envelope->>'format' is distinct from 'hibi-sync-2'
     or coalesce(length(next_envelope->>'iv'),0) <> 16
     or coalesce(length(next_envelope->>'box'),0) not between 24 and 1780000
     or octet_length(next_envelope::text) > 1800000 then
    raise exception 'invalid envelope' using errcode='22023';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(uid::text,0));
  select * into oldrow from public.hibi_vault where owner_id=uid for update;
  if not found then
    if expected_revision<>0 then return null; end if;
    insert into public.hibi_vault(owner_id,revision,envelope) values(uid,1,next_envelope);
    return 1;
  end if;
  if oldrow.revision<>expected_revision then return null; end if;
  insert into public.hibi_vault_history(owner_id,revision,envelope,updated_at)
    values(uid,oldrow.revision,oldrow.envelope,oldrow.updated_at);
  nextrev:=oldrow.revision+1;
  update public.hibi_vault set revision=nextrev,envelope=next_envelope,updated_at=now() where owner_id=uid;
  delete from public.hibi_vault_history where owner_id=uid and revision<=nextrev-21;
  return nextrev;
end $$;
revoke all on function public.hibi_cas(bigint,jsonb) from public,anon,authenticated;
grant execute on function public.hibi_cas(bigint,jsonb) to authenticated;
commit;
