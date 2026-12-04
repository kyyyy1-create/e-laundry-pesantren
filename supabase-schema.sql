create extension if not exists pgcrypto with schema extensions;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  full_name text not null,
  role text not null check (role in ('admin', 'amrun', 'nisa')),
  allowed_gender text not null check (allowed_gender in ('all', 'putra', 'putri')),
  permissions jsonb not null default '{
    "menus": {
      "dashboard": true, "jadwal": true, "pengumpulan": true, "pengambilan": true,
      "keterlambatan": true, "monitoring": true, "beritaacara": true, "juara": true,
      "database": true, "laporan": true, "petugas": true
    },
    "actions": {
      "collection.edit": true, "pickup.edit": true, "late.manage": true,
      "schedule.manage": false, "database.manage": true, "database.mutation": true,
      "database.import": false, "database.export": true, "berita_acara.manage": true,
      "berita_acara.print": true, "laporan.print": true, "laporan.export": true,
      "profile.manage": false, "backup.download": false, "history.view": false
    }
  }'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles
  add column if not exists permissions jsonb not null default '{
    "menus": {
      "dashboard": true, "jadwal": true, "pengumpulan": true, "pengambilan": true,
      "keterlambatan": true, "monitoring": true, "beritaacara": true, "juara": true,
      "database": true, "laporan": true, "petugas": true
    },
    "actions": {
      "collection.edit": true, "pickup.edit": true, "late.manage": true,
      "schedule.manage": false, "database.manage": true, "database.mutation": true,
      "database.import": false, "database.export": true, "berita_acara.manage": true,
      "berita_acara.print": true, "laporan.print": true, "laporan.export": true,
      "profile.manage": false, "backup.download": false, "history.view": false
    }
  }'::jsonb;

alter table public.profiles
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

create table if not exists public.laundry_records (
  id uuid primary key default gen_random_uuid(),
  record_key text not null unique,
  record_date date not null,
  record_type text not null check (record_type in ('collection', 'pickup', 'late')),
  uniform_type text,
  santri_id text,
  santri_name text not null,
  gender text not null check (gender in ('putra', 'putri')),
  asrama text,
  payload jsonb not null default '{}'::jsonb,
  created_by uuid references auth.users(id),
  updated_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.laundry_records
  add column if not exists record_key text,
  add column if not exists record_date date,
  add column if not exists record_type text,
  add column if not exists uniform_type text,
  add column if not exists santri_id text,
  add column if not exists santri_name text,
  add column if not exists gender text,
  add column if not exists asrama text,
  add column if not exists payload jsonb not null default '{}'::jsonb,
  add column if not exists created_by uuid references auth.users(id),
  add column if not exists updated_by uuid references auth.users(id),
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists updated_at timestamptz not null default now();

create unique index if not exists laundry_records_record_key_uidx
  on public.laundry_records(record_key) where record_key is not null;

create table if not exists public.laundry_app_data (
  id uuid primary key default gen_random_uuid(),
  entity_type text not null,
  entity_key text not null,
  gender text check (gender in ('putra', 'putri')),
  payload jsonb not null default '{}'::jsonb,
  updated_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (entity_type, entity_key)
);

create table if not exists public.laundry_history (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  record_id text,
  action text not null check (action in (
    'login', 'print_report', 'delete_data', 'mutation',
    'database', 'berita_acara', 'schedule'
  )),
  actor_email text not null,
  actor_id uuid not null references auth.users(id),
  details jsonb not null default '{}'::jsonb
);

alter table public.laundry_history
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists record_id text,
  add column if not exists action text,
  add column if not exists actor_email text,
  add column if not exists actor_id uuid references auth.users(id),
  add column if not exists details jsonb not null default '{}'::jsonb;

alter table public.laundry_history
  alter column record_id type text using record_id::text;

create or replace function public.current_laundry_role()
returns text
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select p.role from public.profiles p where p.id = auth.uid()
$$;

create or replace function public.current_laundry_gender()
returns text
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select p.allowed_gender from public.profiles p where p.id = auth.uid()
$$;

create or replace function public.has_laundry_menu_permission(menu_key text)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select coalesce((
    select p.role = 'admin'
      or coalesce((p.permissions #>> array['menus', menu_key]) <> 'false', true)
    from public.profiles p
    where p.id = auth.uid()
  ), false)
$$;

create or replace function public.has_laundry_permission(permission_key text)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select case
    when public.current_laundry_role() = 'admin' then true
    when (select (p.permissions #>> array['actions', permission_key]) = 'true'
      from public.profiles p where p.id = auth.uid()) is not true then false
    else public.has_laundry_menu_permission(case permission_key
      when 'collection.edit' then 'pengumpulan'
      when 'pickup.edit' then 'pengambilan'
      when 'late.manage' then 'keterlambatan'
      when 'schedule.manage' then 'jadwal'
      when 'database.manage' then 'database'
      when 'database.mutation' then 'database'
      when 'database.import' then 'database'
      when 'database.export' then 'database'
      when 'berita_acara.manage' then 'beritaacara'
      when 'berita_acara.print' then 'beritaacara'
      when 'laporan.print' then 'laporan'
      when 'laporan.export' then 'laporan'
      when 'backup.download' then 'petugas'
      when 'profile.manage' then 'petugas'
      when 'history.view' then 'petugas'
      else 'dashboard'
    end)
  end
$$;

create or replace function public.can_manage_laundry_gender(
  target_gender text,
  permission_key text
)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select coalesce((
    select p.role = 'admin'
      or (
        public.has_laundry_permission(permission_key)
        and (p.allowed_gender = 'all' or p.allowed_gender = target_gender)
      )
    from public.profiles p
    where p.id = auth.uid()
  ), false)
$$;

create or replace function public.can_manage_laundry_app_data(
  target_type text,
  target_gender text
)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select case
    when public.current_laundry_role() = 'admin' then true
    when target_type in ('schedule', 'uniforms')
      then public.has_laundry_permission('schedule.manage')
        and public.current_laundry_gender() = 'all'
    when target_type = 'app_settings'
      then public.has_laundry_permission('profile.manage')
        and public.current_laundry_gender() = 'all'
    when target_type = 'asrama_list'
      then public.has_laundry_permission('database.manage')
        and public.current_laundry_gender() = 'all'
    when target_type = 'mutations'
      then public.can_manage_laundry_gender(target_gender, 'database.mutation')
        or public.can_manage_laundry_gender(target_gender, 'database.manage')
    when target_type in ('santri', 'database')
      then public.can_manage_laundry_gender(target_gender, 'database.manage')
    when target_type = 'record_collection'
      then public.can_manage_laundry_gender(target_gender, 'collection.edit')
        or (
          public.has_laundry_permission('schedule.manage')
          and public.current_laundry_gender() = 'all'
        )
    when target_type = 'record_pickup'
      then public.can_manage_laundry_gender(target_gender, 'pickup.edit')
        or (
          public.has_laundry_permission('schedule.manage')
          and public.current_laundry_gender() = 'all'
        )
    when target_type = 'record_late'
      then public.can_manage_laundry_gender(target_gender, 'late.manage')
        or (
          public.has_laundry_permission('schedule.manage')
          and public.current_laundry_gender() = 'all'
        )
    when target_type = 'pickup_delegate'
      then public.has_laundry_permission('pickup.edit')
        and (
          (target_gender is not null and (
            public.current_laundry_gender() = 'all'
            or public.current_laundry_gender() = target_gender
          ))
          or (target_gender is null and public.current_laundry_gender() = 'all')
        )
        or (
          public.has_laundry_permission('schedule.manage')
          and public.current_laundry_gender() = 'all'
        )
    when target_type = 'late_queue'
      then public.can_manage_laundry_gender(target_gender, 'late.manage')
        or public.can_manage_laundry_gender(target_gender, 'database.manage')
        or (
          public.has_laundry_permission('schedule.manage')
          and public.current_laundry_gender() = 'all'
        )
    when target_type = 'berita_acara'
      then public.has_laundry_permission('berita_acara.manage')
        and (
          public.current_laundry_gender() = 'all'
          or (target_gender is not null and public.current_laundry_gender() = target_gender)
        )
    else false
  end
$$;

alter table public.profiles enable row level security;
alter table public.laundry_records enable row level security;
alter table public.laundry_app_data enable row level security;
alter table public.laundry_history enable row level security;

do $$
declare
  existing_policy record;
begin
  for existing_policy in
    select policyname, tablename
    from pg_policies
    where schemaname = 'public'
      and tablename in ('profiles', 'laundry_records', 'laundry_app_data', 'laundry_history')
  loop
    execute format('drop policy %I on public.%I', existing_policy.policyname, existing_policy.tablename);
  end loop;
end
$$;

drop policy if exists profiles_read_self_or_admin on public.profiles;
create policy profiles_read_self_or_admin
  on public.profiles for select to authenticated
  using (id = auth.uid() or public.current_laundry_role() = 'admin');

drop policy if exists profiles_admin_insert on public.profiles;
create policy profiles_admin_insert
  on public.profiles for insert to authenticated
  with check (public.current_laundry_role() = 'admin');

drop policy if exists profiles_admin_update on public.profiles;
create policy profiles_admin_update
  on public.profiles for update to authenticated
  using (public.current_laundry_role() = 'admin')
  with check (public.current_laundry_role() = 'admin');

drop policy if exists laundry_records_read_authenticated on public.laundry_records;
create policy laundry_records_read_authenticated
  on public.laundry_records for select to authenticated
  using (public.current_laundry_role() is not null);

drop policy if exists laundry_records_insert_scoped on public.laundry_records;
create policy laundry_records_insert_scoped
  on public.laundry_records for insert to authenticated
  with check (
    public.can_manage_laundry_gender(
      gender,
      case record_type
        when 'collection' then 'collection.edit'
        when 'pickup' then 'pickup.edit'
        else 'late.manage'
      end
    )
  );

drop policy if exists laundry_records_update_scoped on public.laundry_records;
create policy laundry_records_update_scoped
  on public.laundry_records for update to authenticated
  using (
    public.can_manage_laundry_gender(
      gender,
      case record_type
        when 'collection' then 'collection.edit'
        when 'pickup' then 'pickup.edit'
        else 'late.manage'
      end
    )
  )
  with check (
    public.can_manage_laundry_gender(
      gender,
      case record_type
        when 'collection' then 'collection.edit'
        when 'pickup' then 'pickup.edit'
        else 'late.manage'
      end
    )
  );

drop policy if exists laundry_records_delete_scoped on public.laundry_records;
create policy laundry_records_delete_scoped
  on public.laundry_records for delete to authenticated
  using (
    public.can_manage_laundry_gender(
      gender,
      case record_type
        when 'collection' then 'collection.edit'
        when 'pickup' then 'pickup.edit'
        else 'late.manage'
      end
    )
  );

drop policy if exists laundry_app_data_read_authenticated on public.laundry_app_data;
create policy laundry_app_data_read_authenticated
  on public.laundry_app_data for select to authenticated
  using (
    public.current_laundry_role() is not null
    and (
      entity_type <> 'officer_profile'
      or entity_key = auth.uid()::text
      or public.has_laundry_permission('profile.manage')
    )
  );

drop policy if exists laundry_app_data_insert_scoped on public.laundry_app_data;
create policy laundry_app_data_insert_scoped
  on public.laundry_app_data for insert to authenticated
  with check (
    case entity_type
      when 'officer_profile' then
        entity_key = auth.uid()::text
        or public.has_laundry_permission('profile.manage')
      when 'sync_metadata' then public.current_laundry_role() = 'admin'
      else public.can_manage_laundry_app_data(entity_type, gender)
    end
  );

drop policy if exists laundry_app_data_update_scoped on public.laundry_app_data;
create policy laundry_app_data_update_scoped
  on public.laundry_app_data for update to authenticated
  using (
    case entity_type
      when 'officer_profile' then
        entity_key = auth.uid()::text
        or public.has_laundry_permission('profile.manage')
      when 'sync_metadata' then public.current_laundry_role() = 'admin'
      else public.can_manage_laundry_app_data(entity_type, gender)
    end
  )
  with check (
    case entity_type
      when 'officer_profile' then
        entity_key = auth.uid()::text
        or public.has_laundry_permission('profile.manage')
      when 'sync_metadata' then public.current_laundry_role() = 'admin'
      else public.can_manage_laundry_app_data(entity_type, gender)
    end
  );

drop policy if exists laundry_app_data_delete_scoped on public.laundry_app_data;
create policy laundry_app_data_delete_scoped
  on public.laundry_app_data for delete to authenticated
  using (
    case entity_type
      when 'officer_profile' then public.has_laundry_permission('profile.manage')
      when 'sync_metadata' then public.current_laundry_role() = 'admin'
      else public.can_manage_laundry_app_data(entity_type, gender)
    end
  );

insert into storage.buckets (id, name, public)
values ('laundry-pondok-branding', 'laundry-pondok-branding', true)
on conflict (id) do nothing;

drop policy if exists laundry_assets_admin_upload on storage.objects;
create policy laundry_assets_admin_upload
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'laundry-pondok-branding'
    and public.current_laundry_role() is not null
    and public.has_laundry_permission('profile.manage')
  );

drop policy if exists laundry_assets_admin_update on storage.objects;
create policy laundry_assets_admin_update
  on storage.objects for update to authenticated
  using (
    bucket_id = 'laundry-pondok-branding'
    and public.current_laundry_role() is not null
    and public.has_laundry_permission('profile.manage')
  )
  with check (
    bucket_id = 'laundry-pondok-branding'
    and public.current_laundry_role() is not null
    and public.has_laundry_permission('profile.manage')
  );

drop policy if exists laundry_assets_admin_delete on storage.objects;
create policy laundry_assets_admin_delete
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'laundry-pondok-branding'
    and public.current_laundry_role() is not null
    and public.has_laundry_permission('profile.manage')
  );

do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
    and not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = 'laundry_app_data'
    ) then
    alter publication supabase_realtime add table public.laundry_app_data;
  end if;
end $$;

drop policy if exists laundry_history_read_admin on public.laundry_history;
create policy laundry_history_read_admin
  on public.laundry_history for select to authenticated
  using (public.current_laundry_role() = 'admin');

drop policy if exists laundry_history_insert_authenticated on public.laundry_history;
create policy laundry_history_insert_authenticated
  on public.laundry_history for insert to authenticated
  with check (
    actor_id = auth.uid()
    and lower(actor_email) = lower(coalesce(auth.jwt() ->> 'email', ''))
    and public.current_laundry_role() is not null
    and action in (
      'login', 'print_report', 'delete_data', 'mutation',
      'database', 'berita_acara', 'schedule'
    )
  );

revoke all on public.profiles, public.laundry_records, public.laundry_app_data, public.laundry_history
  from anon, public;
revoke update, delete on public.laundry_history from authenticated;
grant select, insert on public.laundry_history to authenticated;
grant select, insert, update, delete on public.laundry_records to authenticated;
grant select, insert, update, delete on public.laundry_app_data to authenticated;
grant select, insert, update on public.profiles to authenticated;



-- Provision profiles only after creating the users in Supabase Auth.
-- Find their IDs with: select id, email from auth.users;
-- Then run an upsert using the actual Auth IDs/emails, for example:
-- insert into public.profiles (id, email, full_name, role, allowed_gender)
-- values
--   ('AUTH-USER-UUID-1', 'admin@example.com', 'Muhammad R Banurea', 'admin', 'all'),
--   ('AUTH-USER-UUID-2', 'amrun@example.com', 'Ust. Amrun', 'amrun', 'putra'),
--   ('AUTH-USER-UUID-3', 'nisa@example.com', 'Mlmh. Nisa', 'nisa', 'putri')
-- on conflict (id) do update set
--   email = excluded.email,
--   full_name = excluded.full_name,
--   role = excluded.role,
--   allowed_gender = excluded.allowed_gender;

revoke all on function public.current_laundry_role() from public, anon;
revoke all on function public.current_laundry_gender() from public, anon;
revoke all on function public.has_laundry_menu_permission(text) from public, anon;
revoke all on function public.has_laundry_permission(text) from public, anon;
revoke all on function public.can_manage_laundry_gender(text, text) from public, anon;
revoke all on function public.can_manage_laundry_app_data(text, text) from public, anon;
grant execute on function public.current_laundry_role() to authenticated;
grant execute on function public.current_laundry_gender() to authenticated;
grant execute on function public.has_laundry_menu_permission(text) to authenticated;
grant execute on function public.has_laundry_permission(text) to authenticated;
grant execute on function public.can_manage_laundry_gender(text, text) to authenticated;
grant execute on function public.can_manage_laundry_app_data(text, text) to authenticated;
