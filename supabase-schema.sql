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
  app_revision bigint not null default 1,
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

create table if not exists public.laundry_app_control (
  singleton boolean primary key default true check (singleton),
  is_enabled boolean not null default true,
  off_reason text,
  off_started_at timestamptz,
  data_revision bigint not null default 1,
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

insert into public.laundry_app_control (singleton)
values (true)
on conflict (singleton) do nothing;

create table if not exists public.laundry_app_pause_periods (
  id uuid primary key default gen_random_uuid(),
  off_started_at timestamptz not null default now(),
  on_resumed_at timestamptz,
  reason text not null,
  turned_off_by uuid not null references auth.users(id),
  turned_on_by uuid references auth.users(id)
);

alter table public.laundry_history
  add column if not exists created_at timestamptz not null default now(),
  add column if not exists record_id text,
  add column if not exists action text,
  add column if not exists actor_email text,
  add column if not exists actor_id uuid references auth.users(id),
  add column if not exists details jsonb not null default '{}'::jsonb;

alter table public.laundry_app_control
  add column if not exists is_enabled boolean not null default true,
  add column if not exists off_reason text,
  add column if not exists off_started_at timestamptz,
  add column if not exists data_revision bigint not null default 1,
  add column if not exists updated_at timestamptz not null default now(),
  add column if not exists updated_by uuid references auth.users(id);

alter table public.laundry_app_data
  add column if not exists app_revision bigint not null default 1;

alter table public.laundry_app_pause_periods
  add column if not exists off_started_at timestamptz not null default now(),
  add column if not exists on_resumed_at timestamptz,
  add column if not exists reason text,
  add column if not exists turned_off_by uuid references auth.users(id),
  add column if not exists turned_on_by uuid references auth.users(id);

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

create or replace function public.laundry_app_is_enabled()
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select coalesce((
    select c.is_enabled
    from public.laundry_app_control c
    where c.singleton = true
  ), false)
$$;

create or replace function public.laundry_app_date_is_active(target_date date)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select target_date is not null and not exists (
    select 1
    from public.laundry_app_pause_periods p
    where target_date >= (p.off_started_at at time zone 'UTC')::date
      and (
        p.on_resumed_at is null
        or target_date < (p.on_resumed_at at time zone 'UTC')::date
      )
  )
$$;

create or replace function public.laundry_app_entity_date_is_active(
  target_type text,
  target_payload jsonb
)
returns boolean
language sql
stable
security definer
set search_path = public, auth, pg_temp
as $$
  select case
    when target_type in ('record_collection', 'record_pickup', 'record_late')
      and coalesce(target_payload ->> 'date', '') ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
      then public.laundry_app_date_is_active((target_payload ->> 'date')::date)
    when target_type = 'late_queue'
      and coalesce(target_payload ->> 'dueDate', '') ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
      then public.laundry_app_date_is_active((target_payload ->> 'dueDate')::date)
    when target_type in ('record_collection', 'record_pickup', 'record_late', 'late_queue')
      then false
    else true
  end
$$;

create or replace function public.set_laundry_app_mode(
  p_enabled boolean,
  p_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor_id uuid := auth.uid();
  v_actor_email text;
  v_current public.laundry_app_control%rowtype;
  v_now timestamptz := clock_timestamp();
begin
  if v_actor_id is null or public.current_laundry_role() <> 'admin' then
    raise exception 'Hanya Admin Penegak yang dapat mengubah status aplikasi.';
  end if;
  select p.email into v_actor_email from public.profiles p where p.id = v_actor_id;
  select c.* into v_current
    from public.laundry_app_control c
    where c.singleton = true
    for update;
  if not found then
    raise exception 'Konfigurasi status aplikasi belum tersedia.';
  end if;
  if p_enabled is null then
    raise exception 'Status aplikasi tidak valid.';
  end if;
  if p_enabled = v_current.is_enabled then
    return jsonb_build_object(
      'is_enabled', v_current.is_enabled,
      'off_reason', v_current.off_reason,
      'off_started_at', v_current.off_started_at,
      'data_revision', v_current.data_revision
    );
  end if;

  if p_enabled then
    update public.laundry_app_pause_periods
      set on_resumed_at = v_now, turned_on_by = v_actor_id
      where id = (
        select p.id from public.laundry_app_pause_periods p
        where p.on_resumed_at is null
        order by p.off_started_at desc
        limit 1
      );
    if not found then
      raise exception 'Catatan waktu OFF tidak ditemukan; status tidak diubah.';
    end if;
    update public.laundry_app_control
      set is_enabled = true,
          off_reason = null,
          off_started_at = null,
          updated_at = v_now,
          updated_by = v_actor_id
      where singleton = true;
  else
    if length(trim(coalesce(p_reason, ''))) < 5 or length(trim(p_reason)) > 500 then
      raise exception 'Alasan OFF wajib diisi (5–500 karakter).';
    end if;
    update public.laundry_app_control
      set is_enabled = false,
          off_reason = trim(p_reason),
          off_started_at = v_now,
          updated_at = v_now,
          updated_by = v_actor_id
      where singleton = true;
    insert into public.laundry_app_pause_periods (
      off_started_at, reason, turned_off_by
    ) values (v_now, trim(p_reason), v_actor_id);
  end if;

  insert into public.laundry_history (
    action, actor_email, actor_id, details
  ) values (
    'database', coalesce(v_actor_email, ''), v_actor_id,
    jsonb_build_object(
      'operation', 'application_mode_change',
      'is_enabled', p_enabled,
      'reason', case when p_enabled then null else trim(p_reason) end,
      'changed_at', v_now
    )
  );

  select c.* into v_current
    from public.laundry_app_control c
    where c.singleton = true;
  return jsonb_build_object(
    'is_enabled', v_current.is_enabled,
    'off_reason', v_current.off_reason,
    'off_started_at', v_current.off_started_at,
    'data_revision', v_current.data_revision
  );
end
$$;

create or replace function public.reset_laundry_operational_data()
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor_id uuid := auth.uid();
  v_actor_email text;
  v_deleted_app_rows integer;
  v_deleted_legacy_rows integer;
begin
  if v_actor_id is null or public.current_laundry_role() <> 'admin' then
    raise exception 'Hanya Admin Penegak yang dapat mereset data operasional.';
  end if;
  if not public.laundry_app_is_enabled() then
    raise exception 'Nyalakan aplikasi sebelum mereset data operasional.';
  end if;
  select p.email into v_actor_email from public.profiles p where p.id = v_actor_id;

  delete from public.laundry_app_data
  where entity_type in (
    'santri', 'record_collection', 'record_pickup', 'record_late',
    'pickup_delegate', 'late_queue', 'mutations', 'berita_acara'
  );
  get diagnostics v_deleted_app_rows = row_count;

  delete from public.laundry_records
  where id is not null;
  get diagnostics v_deleted_legacy_rows = row_count;

  update public.laundry_app_data
    set app_revision = (
      select c.data_revision + 1
      from public.laundry_app_control c
      where c.singleton = true
    )
    where entity_type not in (
      'santri', 'record_collection', 'record_pickup', 'record_late',
      'pickup_delegate', 'late_queue', 'mutations', 'berita_acara'
    );

  update public.laundry_app_control
    set data_revision = data_revision + 1,
        updated_at = now(),
        updated_by = v_actor_id
    where singleton = true;

  insert into public.laundry_history (
    action, actor_email, actor_id, details
  ) values (
    'delete_data', coalesce(v_actor_email, ''), v_actor_id,
    jsonb_build_object(
      'operation', 'operational_data_reset',
      'deleted_app_rows', v_deleted_app_rows,
      'deleted_legacy_rows', v_deleted_legacy_rows
    )
  );

  return jsonb_build_object(
    'deleted_app_rows', v_deleted_app_rows,
    'deleted_legacy_rows', v_deleted_legacy_rows
  );
end
$$;

create or replace function public.restore_laundry_app_backup(p_backup jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public, auth, pg_temp
as $$
declare
  v_actor_id uuid := auth.uid();
  v_actor_email text;
  v_row jsonb;
  v_legacy jsonb;
  v_period jsonb;
  v_history jsonb;
  v_type text;
  v_key text;
  v_gender text;
  v_count integer := 0;
  v_legacy_count integer := 0;
  v_pause_count integer := 0;
  v_history_count integer := 0;
begin
  if v_actor_id is null or public.current_laundry_role() <> 'admin' then
    raise exception 'Hanya Admin Penegak yang dapat memulihkan backup.';
  end if;
  if not public.laundry_app_is_enabled() then
    raise exception 'Nyalakan aplikasi sebelum memulihkan backup.';
  end if;
  if p_backup ->> 'format' is distinct from 'e-laundry-pondok-backup'
     or p_backup ->> 'version' is distinct from '1'
     or jsonb_typeof(p_backup -> 'app_data') is distinct from 'array'
     or jsonb_typeof(p_backup -> 'legacy_records') is distinct from 'array'
     or jsonb_typeof(p_backup -> 'pause_periods') is distinct from 'array'
     or jsonb_typeof(p_backup -> 'history') is distinct from 'array' then
    raise exception 'Format backup tidak didukung atau isinya tidak lengkap.';
  end if;
  if jsonb_array_length(p_backup -> 'app_data') > 10000
     or jsonb_array_length(p_backup -> 'legacy_records') > 10000
     or jsonb_array_length(p_backup -> 'pause_periods') > 10000
     or jsonb_array_length(p_backup -> 'history') > 10000 then
    raise exception 'Jumlah baris backup melebihi batas yang didukung.';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(p_backup -> 'app_data') as backup_row(item)
    group by item ->> 'entity_type', item ->> 'entity_key'
    having count(*) > 1
  ) then
    raise exception 'Backup berisi kunci data ganda.';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(p_backup -> 'legacy_records') as backup_row(item)
    group by item ->> 'record_key'
    having count(*) > 1
  ) then
    raise exception 'Backup berisi kunci catatan lama ganda.';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(p_backup -> 'pause_periods') as backup_row(item)
    group by item ->> 'id'
    having count(*) > 1
  ) then
    raise exception 'Backup berisi ID masa OFF ganda.';
  end if;
  if exists (
    select 1 from public.laundry_app_data
    where entity_type in (
      'santri', 'record_collection', 'record_pickup', 'record_late',
      'pickup_delegate', 'late_queue', 'mutations', 'berita_acara'
    )
  ) or exists (select 1 from public.laundry_records) then
    raise exception 'Impor dibatalkan: data operasional cloud belum kosong.';
  end if;

  select p.email into v_actor_email from public.profiles p where p.id = v_actor_id;
  for v_row in select value from jsonb_array_elements(p_backup -> 'app_data')
  loop
    v_type := v_row ->> 'entity_type';
    v_key := v_row ->> 'entity_key';
    v_gender := nullif(v_row ->> 'gender', '');
    if v_type is null or v_type not in (
      'app_settings', 'schedule', 'uniforms', 'asrama_list', 'santri',
      'record_collection', 'record_pickup', 'record_late', 'pickup_delegate',
      'late_queue', 'mutations', 'berita_acara', 'officer_profile'
    ) or coalesce(v_key, '') = ''
       or jsonb_typeof(v_row -> 'payload') is null
       or jsonb_typeof(v_row -> 'payload') not in ('object', 'array') then
      raise exception 'Baris backup tidak valid atau memiliki jenis data terlarang.';
    end if;
    if v_gender is not null and v_gender not in ('putra', 'putri') then
      raise exception 'Gender pada backup tidak valid.';
    end if;
    insert into public.laundry_app_data (
      entity_type, entity_key, gender, payload, app_revision, updated_by, updated_at
    ) values (
      v_type, v_key, v_gender, v_row -> 'payload',
      (select c.data_revision + 1 from public.laundry_app_control c where c.singleton = true),
      v_actor_id, now()
    )
    on conflict (entity_type, entity_key) do update
      set gender = excluded.gender,
          payload = excluded.payload,
          app_revision = excluded.app_revision,
          updated_by = excluded.updated_by,
          updated_at = excluded.updated_at;
    v_count := v_count + 1;
  end loop;

  for v_legacy in select value from jsonb_array_elements(p_backup -> 'legacy_records')
  loop
    if coalesce(v_legacy ->> 'record_key', '') = ''
       or coalesce(v_legacy ->> 'record_date', '') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
       or coalesce(v_legacy ->> 'record_type', '') not in ('collection', 'pickup', 'late')
       or coalesce(v_legacy ->> 'santri_name', '') = ''
       or coalesce(v_legacy ->> 'gender', '') not in ('putra', 'putri')
       or jsonb_typeof(v_legacy -> 'payload') is distinct from 'object' then
      raise exception 'Catatan lama di dalam backup tidak valid.';
    end if;
    insert into public.laundry_records (
      record_key, record_date, record_type, uniform_type, santri_id,
      santri_name, gender, asrama, payload, created_by, updated_by,
      created_at, updated_at
    ) values (
      v_legacy ->> 'record_key',
      (v_legacy ->> 'record_date')::date,
      v_legacy ->> 'record_type',
      v_legacy ->> 'uniform_type',
      v_legacy ->> 'santri_id',
      v_legacy ->> 'santri_name',
      v_legacy ->> 'gender',
      v_legacy ->> 'asrama',
      v_legacy -> 'payload',
      v_actor_id,
      v_actor_id,
      coalesce(nullif(v_legacy ->> 'created_at', '')::timestamptz, now()),
      coalesce(nullif(v_legacy ->> 'updated_at', '')::timestamptz, now())
    );
    v_legacy_count := v_legacy_count + 1;
  end loop;

  for v_period in select value from jsonb_array_elements(p_backup -> 'pause_periods')
  loop
    if coalesce(v_period ->> 'id', '') !~* '^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$'
       or coalesce(v_period ->> 'off_started_at', '') = ''
       or length(coalesce(v_period ->> 'reason', '')) not between 5 and 500
       or coalesce(v_period ->> 'turned_off_by', '') !~* '^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$' then
      raise exception 'Riwayat masa OFF di dalam backup tidak valid.';
    end if;
    if coalesce(nullif(v_period ->> 'on_resumed_at', '')::timestamptz, now())
       < (v_period ->> 'off_started_at')::timestamptz then
      raise exception 'Urutan waktu masa OFF dalam backup tidak valid.';
    end if;
    if not exists (
      select 1 from auth.users u where u.id = (v_period ->> 'turned_off_by')::uuid
    ) then
      raise exception 'Riwayat masa OFF merujuk akun Admin yang tidak ada di project ini.';
    end if;
    if v_period ->> 'turned_on_by' is not null
       and not exists (
         select 1 from auth.users u where u.id = (v_period ->> 'turned_on_by')::uuid
       ) then
      raise exception 'Riwayat ON merujuk akun Admin yang tidak ada di project ini.';
    end if;
    insert into public.laundry_app_pause_periods (
      id, off_started_at, on_resumed_at, reason, turned_off_by, turned_on_by
    ) values (
      (v_period ->> 'id')::uuid,
      (v_period ->> 'off_started_at')::timestamptz,
      coalesce(nullif(v_period ->> 'on_resumed_at', '')::timestamptz, now()),
      v_period ->> 'reason',
      (v_period ->> 'turned_off_by')::uuid,
      coalesce(nullif(v_period ->> 'turned_on_by', '')::uuid, v_actor_id)
    ) on conflict (id) do nothing;
    v_pause_count := v_pause_count + 1;
  end loop;

  for v_history in select value from jsonb_array_elements(p_backup -> 'history')
  loop
    if coalesce(v_history ->> 'id', '') !~* '^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$'
       or coalesce(v_history ->> 'actor_id', '') !~* '^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$'
       or coalesce(v_history ->> 'created_at', '') = ''
       or coalesce(v_history ->> 'action', '') not in (
         'login', 'print_report', 'delete_data', 'mutation',
         'database', 'berita_acara', 'schedule'
       ) then
      raise exception 'Baris riwayat backup tidak valid.';
    end if;
    if not exists (
      select 1 from auth.users u where u.id = nullif(v_history ->> 'actor_id', '')::uuid
    ) then
      raise exception 'Riwayat backup berisi akun petugas yang tidak ada di project ini.';
    end if;
    insert into public.laundry_history (
      id, created_at, record_id, action, actor_email, actor_id, details
    ) values (
      (v_history ->> 'id')::uuid,
      (v_history ->> 'created_at')::timestamptz,
      v_history ->> 'record_id',
      v_history ->> 'action',
      v_history ->> 'actor_email',
      (v_history ->> 'actor_id')::uuid,
      coalesce(v_history -> 'details', '{}'::jsonb)
    ) on conflict (id) do nothing;
    v_history_count := v_history_count + 1;
  end loop;

  update public.laundry_app_control
    set data_revision = data_revision + 1,
        updated_at = now(),
        updated_by = v_actor_id
    where singleton = true;
  insert into public.laundry_history (
    action, actor_email, actor_id, details
  ) values (
    'database', coalesce(v_actor_email, ''), v_actor_id,
    jsonb_build_object(
      'operation', 'backup_restore',
      'backup_created_at', p_backup ->> 'created_at',
      'restored_app_rows', v_count,
      'restored_legacy_rows', v_legacy_count,
      'restored_pause_periods', v_pause_count,
      'restored_history_rows', v_history_count
    )
  );
  return jsonb_build_object(
    'restored_app_rows', v_count,
    'restored_legacy_rows', v_legacy_count,
    'restored_pause_periods', v_pause_count,
    'restored_history_rows', v_history_count
  );
end
$$;

alter table public.profiles enable row level security;
alter table public.laundry_records enable row level security;
alter table public.laundry_app_data enable row level security;
alter table public.laundry_history enable row level security;
alter table public.laundry_app_control enable row level security;
alter table public.laundry_app_pause_periods enable row level security;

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

drop policy if exists laundry_app_control_read_authenticated on public.laundry_app_control;
create policy laundry_app_control_read_authenticated
  on public.laundry_app_control for select to authenticated
  using (public.current_laundry_role() is not null);

drop policy if exists laundry_app_pause_periods_read_authenticated on public.laundry_app_pause_periods;
create policy laundry_app_pause_periods_read_authenticated
  on public.laundry_app_pause_periods for select to authenticated
  using (public.current_laundry_role() is not null);

drop policy if exists profiles_read_self_or_admin on public.profiles;
create policy profiles_read_self_or_admin
  on public.profiles for select to authenticated
  using (id = auth.uid() or public.current_laundry_role() = 'admin');

drop policy if exists profiles_admin_insert on public.profiles;
create policy profiles_admin_insert
  on public.profiles for insert to authenticated
  with check (
    public.current_laundry_role() = 'admin'
    and public.laundry_app_is_enabled()
  );

drop policy if exists profiles_admin_update on public.profiles;
create policy profiles_admin_update
  on public.profiles for update to authenticated
  using (
    public.current_laundry_role() = 'admin'
    and public.laundry_app_is_enabled()
  )
  with check (
    public.current_laundry_role() = 'admin'
    and public.laundry_app_is_enabled()
  );

drop policy if exists laundry_records_read_authenticated on public.laundry_records;
create policy laundry_records_read_authenticated
  on public.laundry_records for select to authenticated
  using (public.current_laundry_role() is not null);

drop policy if exists laundry_records_insert_scoped on public.laundry_records;
create policy laundry_records_insert_scoped
  on public.laundry_records for insert to authenticated
  with check (
    public.laundry_app_is_enabled()
    and public.laundry_app_date_is_active(record_date)
    and public.can_manage_laundry_gender(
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
    public.laundry_app_is_enabled()
    and public.laundry_app_date_is_active(record_date)
    and public.can_manage_laundry_gender(
        gender,
        case record_type
          when 'collection' then 'collection.edit'
          when 'pickup' then 'pickup.edit'
          else 'late.manage'
        end
    )
  )
  with check (
    public.laundry_app_is_enabled()
    and public.laundry_app_date_is_active(record_date)
    and public.can_manage_laundry_gender(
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
    public.laundry_app_is_enabled()
    and public.laundry_app_date_is_active(record_date)
    and public.can_manage_laundry_gender(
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
    public.laundry_app_is_enabled()
    and app_revision = (
      select c.data_revision from public.laundry_app_control c where c.singleton = true
    )
    and case entity_type
        when 'officer_profile' then
          entity_key = auth.uid()::text
          or public.has_laundry_permission('profile.manage')
        when 'sync_metadata' then public.current_laundry_role() = 'admin'
        else public.can_manage_laundry_app_data(entity_type, gender)
      end
    and public.laundry_app_entity_date_is_active(entity_type, payload)
  );

drop policy if exists laundry_app_data_update_scoped on public.laundry_app_data;
create policy laundry_app_data_update_scoped
  on public.laundry_app_data for update to authenticated
  using (
    public.laundry_app_is_enabled()
    and case entity_type
        when 'officer_profile' then
          entity_key = auth.uid()::text
          or public.has_laundry_permission('profile.manage')
        when 'sync_metadata' then public.current_laundry_role() = 'admin'
        else public.can_manage_laundry_app_data(entity_type, gender)
      end
  )
  with check (
    public.laundry_app_is_enabled()
    and app_revision = (
      select c.data_revision from public.laundry_app_control c where c.singleton = true
    )
    and case entity_type
        when 'officer_profile' then
          entity_key = auth.uid()::text
          or public.has_laundry_permission('profile.manage')
        when 'sync_metadata' then public.current_laundry_role() = 'admin'
        else public.can_manage_laundry_app_data(entity_type, gender)
      end
    and public.laundry_app_entity_date_is_active(entity_type, payload)
  );

drop policy if exists laundry_app_data_delete_scoped on public.laundry_app_data;
create policy laundry_app_data_delete_scoped
  on public.laundry_app_data for delete to authenticated
  using (
    public.laundry_app_is_enabled()
    and app_revision = (
      select c.data_revision from public.laundry_app_control c where c.singleton = true
    )
    and case entity_type
        when 'officer_profile' then public.has_laundry_permission('profile.manage')
        when 'sync_metadata' then public.current_laundry_role() = 'admin'
        else public.can_manage_laundry_app_data(entity_type, gender)
      end
    and public.laundry_app_entity_date_is_active(entity_type, payload)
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
    and public.laundry_app_is_enabled()
  );

drop policy if exists laundry_assets_admin_update on storage.objects;
create policy laundry_assets_admin_update
  on storage.objects for update to authenticated
  using (
    bucket_id = 'laundry-pondok-branding'
    and public.current_laundry_role() is not null
    and public.has_laundry_permission('profile.manage')
    and public.laundry_app_is_enabled()
  )
  with check (
    bucket_id = 'laundry-pondok-branding'
    and public.current_laundry_role() is not null
    and public.has_laundry_permission('profile.manage')
    and public.laundry_app_is_enabled()
  );

drop policy if exists laundry_assets_admin_delete on storage.objects;
create policy laundry_assets_admin_delete
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'laundry-pondok-branding'
    and public.current_laundry_role() is not null
    and public.has_laundry_permission('profile.manage')
    and public.laundry_app_is_enabled()
  );

do $$
declare
  table_name text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
  then
    foreach table_name in array array['laundry_app_data', 'laundry_app_control', 'laundry_app_pause_periods']
    loop
      if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime'
          and schemaname = 'public'
          and tablename = table_name
      ) then
        execute format('alter publication supabase_realtime add table public.%I', table_name);
      end if;
    end loop;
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
    and public.laundry_app_is_enabled()
    and action in (
      'login', 'print_report', 'delete_data', 'mutation',
      'database', 'berita_acara', 'schedule'
    )
  );

revoke all on public.profiles, public.laundry_records, public.laundry_app_data, public.laundry_history
  from anon, public;
revoke all on public.laundry_app_control, public.laundry_app_pause_periods from anon, public, authenticated;
revoke update, delete on public.laundry_history from authenticated;
grant select, insert on public.laundry_history to authenticated;
grant select, insert, update, delete on public.laundry_records to authenticated;
grant select, insert, update, delete on public.laundry_app_data to authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select on public.laundry_app_control, public.laundry_app_pause_periods to authenticated;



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
revoke all on function public.laundry_app_is_enabled() from public, anon;
revoke all on function public.laundry_app_date_is_active(date) from public, anon;
revoke all on function public.laundry_app_entity_date_is_active(text, jsonb) from public, anon;
revoke all on function public.set_laundry_app_mode(boolean, text) from public, anon;
revoke all on function public.reset_laundry_operational_data() from public, anon;
revoke all on function public.restore_laundry_app_backup(jsonb) from public, anon;
grant execute on function public.current_laundry_role() to authenticated;
grant execute on function public.current_laundry_gender() to authenticated;
grant execute on function public.has_laundry_menu_permission(text) to authenticated;
grant execute on function public.has_laundry_permission(text) to authenticated;
grant execute on function public.can_manage_laundry_gender(text, text) to authenticated;
grant execute on function public.can_manage_laundry_app_data(text, text) to authenticated;
grant execute on function public.laundry_app_is_enabled() to authenticated;
grant execute on function public.laundry_app_date_is_active(date) to authenticated;
grant execute on function public.laundry_app_entity_date_is_active(text, jsonb) to authenticated;
grant execute on function public.set_laundry_app_mode(boolean, text) to authenticated;
grant execute on function public.reset_laundry_operational_data() to authenticated;
grant execute on function public.restore_laundry_app_backup(jsonb) to authenticated;
