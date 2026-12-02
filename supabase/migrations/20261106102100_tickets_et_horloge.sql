-- Relève IA : plateforme de ticketing « 24 h, zéro ticket orphelin » (docs/12-plateforme-ticketing.md, jalon P1).
-- MIGRATION À APPLIQUER PAR LE FONDATEUR, après 20261106102000_notifications_de_suppleance.sql.
--
-- Contenu :
--   1. calendrier français (Pâques, jours fériés, Alsace-Moselle) et jours ouvrés ;
--   2. politique d'horloge par client (24 h, jours ouvrés ou 7 jours sur 7, fuseau, calendrier) ;
--   3. annuaire des services vers lesquels un ticket est redirigé (équipes internes, infrastructure, parc, éditeurs, constructeurs),
--      écrit par le service seulement, chaque changement notifié aux administrateurs du client (menace M43) ;
--   4. ticket natif : voie, responsable (technicien nommé OU service), plan, dossier transmis, résolution vérifiée ;
--      ÉCHÉANCE et ENGAGEMENT TENU calculés par la base, jamais saisis (menace M44) ;
--   5. pauses de l'horloge : raison d'une liste fermée, auteur, heure ; une seule ouverte ; jamais effacées.
-- Le navigateur ne lit qu'avec second facteur (SEC-33) et n'écrit rien ; les écritures passent par les fonctions du service.

-- ---------------------------------------------------------------------------------------------------------------
-- 1. Calendrier
-- ---------------------------------------------------------------------------------------------------------------
-- Dimanche de Pâques (algorithme grégorien anonyme, dit de Meeus, Jones et Butcher).
create function private.easter_sunday(p_year int) returns date
language plpgsql immutable parallel safe set search_path = '' as
$$
declare a int; b int; c int; d int; e int; f int; g int; h int; i int; k int; l int; m int;
begin
  if p_year is null or p_year < 1900 or p_year > 2200 then raise exception 'Année hors calendrier : %', p_year; end if;
  a := p_year % 19; b := p_year / 100; c := p_year % 100; d := b / 4; e := b % 4;
  f := (b + 8) / 25; g := (b - f + 1) / 3; h := (19 * a + b - d - g + 15) % 30;
  i := c / 4; k := c % 4; l := (32 + 2 * e + 2 * i - h - k) % 7; m := (a + 11 * h + 22 * l) / 451;
  return make_date(p_year, (h + l - 7 * m + 114) / 31, ((h + l - 7 * m + 114) % 31) + 1);
end $$;

-- Jours fériés légaux en France (Code du travail, art. L3133-1), plus Vendredi saint et 26 décembre en Alsace-Moselle (art. L3134-13).
create function private.french_holiday(p_day date, p_region text default 'metropole') returns boolean
language plpgsql immutable parallel safe set search_path = '' as
$$
declare e date; mo int := extract(month from p_day)::int; dy int := extract(day from p_day)::int;
begin
  if (mo, dy) in ((1, 1), (5, 1), (5, 8), (7, 14), (8, 15), (11, 1), (11, 11), (12, 25)) then return true; end if;
  e := private.easter_sunday(extract(year from p_day)::int);
  if p_day in (e + 1, e + 39, e + 50) then return true; end if;             -- lundi de Pâques, Ascension, lundi de Pentecôte
  if p_region = 'alsace_moselle' and (p_day = e - 2 or (mo, dy) = (12, 26)) then return true; end if;
  return false;
end $$;

create function private.is_business_day(p_day date, p_region text default 'metropole') returns boolean
language sql immutable parallel safe set search_path = '' as
$$ select extract(isodow from p_day) < 6 and not private.french_holiday(p_day, p_region) $$;

-- Échéance : l'instant où p_hours heures ont été COMPTÉES depuis p_start. En jours ouvrés, le compteur tourne en continu les
-- jours ouvrés (heure locale p_tz) et s'arrête le week-end et les jours fériés ; en mode « always », il ne s'arrête jamais.
-- Les pauses (p_pauses) ne comptent pas. Une pause ouverte (sans fin) déjà commencée rend l'échéance indéterminée : null.
-- Les durées sont calculées en secondes réelles : un changement d'heure ne fausse rien.
create function private.ticket_deadline(p_start timestamptz, p_hours int, p_mode text, p_tz text, p_region text,
                                        p_pauses tstzmultirange default '{}'::tstzmultirange) returns timestamptz
language plpgsql stable set search_path = '' as
$$
declare
  v_left numeric;
  v_day date;
  v_n int := 0;
  v_day_start timestamptz;
  v_day_end timestamptz;
  v_active tstzmultirange;
  v_len numeric;
  r tstzrange;
begin
  if p_start is null or p_hours is null or p_hours <= 0 or p_tz is null then return null; end if;
  if p_mode not in ('business_days', 'always') then raise exception 'Mode d''horloge inconnu : %', p_mode; end if;
  v_left := p_hours * 3600;
  v_day := (p_start at time zone p_tz)::date;
  while v_n < 400 loop
    v_day_start := v_day::timestamp at time zone p_tz;
    v_day_end := (v_day + 1)::timestamp at time zone p_tz;
    if p_mode = 'always' or private.is_business_day(v_day, p_region) then
      v_active := tstzmultirange(tstzrange(greatest(v_day_start, p_start), v_day_end, '[)'))
                  - coalesce(p_pauses, '{}'::tstzmultirange);
      for r in select x from unnest(v_active) x loop
        v_len := extract(epoch from upper(r)) - extract(epoch from lower(r));
        if v_len >= v_left then return lower(r) + make_interval(secs => v_left); end if;
        v_left := v_left - v_len;
      end loop;
    end if;
    if exists (select 1 from unnest(coalesce(p_pauses, '{}'::tstzmultirange)) x where upper_inf(x) and lower(x) < v_day_end) then
      return null;
    end if;
    v_day := v_day + 1;
    v_n := v_n + 1;
  end loop;
  return null;
end $$;

-- ---------------------------------------------------------------------------------------------------------------
-- 2. Politique d'horloge par client
-- ---------------------------------------------------------------------------------------------------------------
create table public.ticket_policies (
  org_id uuid primary key references public.organizations (id) on delete cascade,
  promise_hours smallint not null default 24 check (promise_hours between 1 and 72),
  clock_mode text not null default 'business_days' check (clock_mode in ('business_days', 'always')),
  timezone text not null default 'Europe/Paris' check (timezone in ('Europe/Paris', 'Europe/Brussels', 'Europe/Luxembourg',
    'Europe/Zurich', 'Europe/Monaco', 'Indian/Reunion', 'Indian/Mayotte', 'America/Martinique', 'America/Guadeloupe',
    'America/Cayenne', 'Pacific/Noumea', 'Pacific/Tahiti')),
  holiday_region text not null default 'metropole' check (holiday_region in ('metropole', 'alsace_moselle')),
  updated_by uuid references auth.users (id),
  updated_at timestamptz not null default now()
);

create function private.ticket_policies_guard() returns trigger
language plpgsql set search_path = '' as
$$
begin
  if not exists (select 1 from public.organizations o where o.id = new.org_id and o.type = 'client') then
    raise exception 'Une politique d''horloge appartient à un client'; end if;
  new.updated_at := now();
  return new;
end $$;
create trigger ticket_policies_guard before insert or update on public.ticket_policies
  for each row execute function private.ticket_policies_guard();

-- ---------------------------------------------------------------------------------------------------------------
-- 3. Annuaire des services (redirection directe vers le bon service)
-- ---------------------------------------------------------------------------------------------------------------
create table public.service_directory (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id) on delete cascade,
  kind text not null check (kind in ('internal_team', 'infrastructure', 'fleet', 'vendor', 'manufacturer', 'other')),
  name text not null check (char_length(name) between 2 and 120),
  covers text[] not null default '{}' check (cardinality(covers) <= 50),
  contact_email text check (char_length(contact_email) <= 254 and contact_email ~* '^[a-z0-9._%+-]+@[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$'),
  portal_url text check (char_length(portal_url) <= 500 and portal_url ~ '^https://[a-zA-Z0-9.-]+(:[0-9]+)?(/[^\s"<>]*)?$'),
  phone text check (phone ~ '^\+?[0-9][0-9 .()-]{5,29}$'),
  contract_ref text check (char_length(contract_ref) <= 120),
  support_hours text check (char_length(support_hours) <= 200),
  required_fields text[] not null default '{}' check (cardinality(required_fields) <= 30),
  active boolean not null default true,
  created_by uuid references auth.users (id),
  updated_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (contact_email is not null or portal_url is not null or phone is not null),
  unique (org_id, name)
);
create index service_directory_org_idx on public.service_directory (org_id, kind) where active;

create function private.service_directory_guard() returns trigger
language plpgsql set search_path = '' as
$$
declare x text;
begin
  if not exists (select 1 from public.organizations o where o.id = new.org_id and o.type = 'client') then
    raise exception 'Un service de l''annuaire appartient à un client'; end if;
  if tg_op = 'UPDATE' and new.org_id <> old.org_id then raise exception 'Un service ne change pas d''organisation'; end if;
  foreach x in array new.covers || new.required_fields loop
    if x is null or char_length(btrim(x)) not between 1 and 120 or x ~ '[[:cntrl:]]' then
      raise exception 'Élément invalide dans « covers » ou « required_fields »'; end if;
  end loop;
  new.updated_at := now();
  return new;
end $$;
create trigger service_directory_guard before insert or update on public.service_directory
  for each row execute function private.service_directory_guard();

-- M43 : tout changement de l'annuaire est notifié aux administrateurs actifs du client (sauf à son auteur). Une notification
-- non lue du même service est réarmée avec le dernier changement plutôt que multipliée.
alter table public.notifications drop constraint notifications_kind_check;
alter table public.notifications add constraint notifications_kind_check check (kind in (
  'incident_opened', 'incident_resolved', 'source_silent', 'delegation_created', 'delegation_revoked', 'delegation_used',
  'service_directory_changed'));
alter table public.notifications drop constraint notifications_subject_type_check;
alter table public.notifications add constraint notifications_subject_type_check check (subject_type in (
  'incident', 'alert', 'delegation', 'action_request', 'service'));

create function private.notify_service_directory_change() returns trigger
language plpgsql security definer set search_path = '' as
$$
declare v_actor uuid := coalesce(new.updated_by, new.created_by);
begin
  insert into public.notifications (org_id, recipient_user_id, kind, subject_type, subject_id, payload)
  select new.org_id, m.user_id, 'service_directory_changed', 'service', new.id,
         jsonb_build_object('service_id', new.id, 'name', new.name, 'kind', new.kind, 'operation', lower(tg_op),
                            'active', new.active, 'by', v_actor)
    from public.memberships m
   where m.org_id = new.org_id and m.role = 'org_admin' and m.status = 'active' and (m.ends_at is null or m.ends_at > now())
     and m.user_id is distinct from v_actor
  on conflict (recipient_user_id, kind, subject_id) do update
    set payload = excluded.payload, created_at = now(), read_at = null;
  return new;
end $$;
revoke all on function private.notify_service_directory_change() from public, anon, authenticated;
create trigger notify_service_directory after insert or update on public.service_directory
  for each row execute function private.notify_service_directory_change();

-- ---------------------------------------------------------------------------------------------------------------
-- 4. Ticket natif : colonnes de la promesse
-- ---------------------------------------------------------------------------------------------------------------
alter table public.tickets
  add column path text check (path in ('identity', 'workstation_software', 'hardware', 'business_app', 'vendor',
                                       'infrastructure', 'request')),
  add column owner_user_id uuid references auth.users (id),
  add column owner_service_id uuid references public.service_directory (id) on delete restrict,
  add column plan text check (char_length(plan) between 10 and 2000),
  add column dossier_sent_at timestamptz,
  add column resolved_at timestamptz,
  add column verified_at timestamptz,
  add column verification text check (verification in ('detection_script', 'requester_confirmed', 'technician_check')),
  add column clock_started_at timestamptz,
  add column promise_hours smallint,
  add column clock_mode text check (clock_mode in ('business_days', 'always')),
  add column clock_tz text,
  add column holiday_region text check (holiday_region in ('metropole', 'alsace_moselle')),
  add column due_at timestamptz,
  add column engagement_met_at timestamptz,
  add constraint tickets_one_owner check (owner_user_id is null or owner_service_id is null),
  add constraint tickets_verification_pair check ((verified_at is null) = (verification is null)),
  add constraint tickets_verified_after_resolved check (verified_at is null or (resolved_at is not null and verified_at >= resolved_at)),
  add constraint tickets_dossier_needs_service check (dossier_sent_at is null or owner_service_id is not null),
  add constraint tickets_clock_complete check ((clock_started_at is null) = (promise_hours is null)
    and (clock_started_at is null) = (clock_mode is null) and (clock_started_at is null) = (clock_tz is null)
    and (clock_started_at is null) = (holiday_region is null));
create index tickets_org_due_idx on public.tickets (org_id, due_at) where engagement_met_at is null and due_at is not null;

create function private.tickets_promise_guard() returns trigger
language plpgsql set search_path = '' as
$$
declare v_policy public.ticket_policies%rowtype;
begin
  if tg_op = 'INSERT' then
    -- M44 : l'échéance et l'engagement ne se saisissent pas.
    if new.due_at is not null or new.engagement_met_at is not null or new.clock_started_at is not null then
      raise exception 'L''échéance, l''horloge et l''engagement sont calculés par la base (M44)'; end if;
    if new.created_at > now() + interval '1 minute' then raise exception 'Un ticket ne peut pas être créé dans le futur'; end if;
    select * into v_policy from public.ticket_policies p where p.org_id = new.org_id;
    if found then
      new.clock_started_at := new.created_at;
      new.promise_hours := v_policy.promise_hours;
      new.clock_mode := v_policy.clock_mode;
      new.clock_tz := v_policy.timezone;
      new.holiday_region := v_policy.holiday_region;
    end if;
  else
    if new.org_id <> old.org_id then raise exception 'Un ticket ne change pas d''organisation'; end if;
    if (new.due_at, new.engagement_met_at) is distinct from (old.due_at, old.engagement_met_at) then
      raise exception 'L''échéance et l''engagement sont calculés par la base (M44)'; end if;
    if (new.clock_started_at, new.promise_hours, new.clock_mode, new.clock_tz, new.holiday_region, new.created_at)
       is distinct from (old.clock_started_at, old.promise_hours, old.clock_mode, old.clock_tz, old.holiday_region, old.created_at) then
      raise exception 'L''horloge d''un ticket ne se modifie pas après sa création (M44)'; end if;
  end if;

  -- Responsable : un technicien habilité dans CETTE organisation, ou un service actif de son annuaire.
  if new.owner_user_id is not null and (tg_op = 'INSERT' or new.owner_user_id is distinct from old.owner_user_id)
     and not private.can_act_in_org(new.owner_user_id, new.org_id) then
    raise exception 'Le responsable doit être un technicien habilité dans cette organisation'; end if;
  if new.owner_service_id is not null and (tg_op = 'INSERT' or new.owner_service_id is distinct from old.owner_service_id)
     and not exists (select 1 from public.service_directory s where s.id = new.owner_service_id and s.org_id = new.org_id and s.active) then
    raise exception 'Le service responsable doit être un service actif de l''annuaire de cette organisation'; end if;
  if new.dossier_sent_at is not null and new.dossier_sent_at > now() + interval '1 minute' then
    raise exception 'Un dossier ne peut pas être transmis dans le futur'; end if;
  if new.verified_at is not null and new.verified_at > now() + interval '1 minute' then
    raise exception 'Une vérification ne peut pas être datée du futur'; end if;

  -- Échéance (null sans politique ou pendant une pause ouverte) et engagement tenu (première fois seulement).
  if new.clock_started_at is not null then
    new.due_at := private.ticket_deadline(new.clock_started_at, new.promise_hours, new.clock_mode, new.clock_tz,
                                          new.holiday_region, case when tg_op = 'INSERT' then '{}'::tstzmultirange
                                                                   else private.ticket_pauses(new.id) end);
    if (tg_op = 'INSERT' or old.engagement_met_at is null)
       and (new.verified_at is not null
            or (new.plan is not null and (new.owner_user_id is not null
                                          or (new.owner_service_id is not null and new.dossier_sent_at is not null)))) then
      new.engagement_met_at := now();
    end if;
  end if;
  return new;
end $$;
create trigger tickets_promise_guard before insert or update on public.tickets
  for each row execute function private.tickets_promise_guard();
create trigger audit_tickets after insert or update or delete on public.tickets
  for each row execute function private.audit_change();

-- État de l'engagement d'un ticket : no_clock, met_on_time, met_late, paused, pending ou orphan.
create function private.ticket_engagement(p_ticket public.tickets) returns text
language sql stable set search_path = '' as
$$
  select case
    when p_ticket.clock_started_at is null then 'no_clock'
    when p_ticket.engagement_met_at is not null then
      case when p_ticket.due_at is null or p_ticket.engagement_met_at <= p_ticket.due_at then 'met_on_time' else 'met_late' end
    when p_ticket.due_at is null then 'paused'
    when now() > p_ticket.due_at then 'orphan'
    else 'pending'
  end
$$;

-- ---------------------------------------------------------------------------------------------------------------
-- 5. Pauses de l'horloge
-- ---------------------------------------------------------------------------------------------------------------
create table public.ticket_clock_pauses (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id) on delete cascade,
  ticket_id uuid not null references public.tickets (id) on delete cascade,
  reason text not null check (reason in ('awaiting_requester', 'third_party', 'global_outage')),
  service_id uuid references public.service_directory (id) on delete restrict,
  incident_id uuid references public.incidents (id) on delete restrict,
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  started_by uuid references auth.users (id),
  ended_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  check (ended_at is null or ended_at > started_at),
  check ((reason = 'third_party') = (service_id is not null)),
  check ((reason = 'global_outage') = (incident_id is not null))
);
create unique index ticket_clock_pauses_one_open on public.ticket_clock_pauses (ticket_id) where ended_at is null;
create index ticket_clock_pauses_ticket_idx on public.ticket_clock_pauses (ticket_id, started_at);

-- Pauses de l'horloge d'un ticket, sous forme d'ensemble d'intervalles (une pause ouverte va jusqu'à l'infini).
create function private.ticket_pauses(p_ticket uuid) returns tstzmultirange
language sql stable security definer set search_path = '' as
$$ select coalesce(range_agg(tstzrange(p.started_at, p.ended_at, '[)')), '{}'::tstzmultirange)
     from public.ticket_clock_pauses p where p.ticket_id = p_ticket $$;
revoke all on function private.ticket_pauses(uuid) from public, anon, authenticated;

create function private.ticket_clock_pauses_guard() returns trigger
language plpgsql set search_path = '' as
$$
declare t public.tickets%rowtype;
begin
  if tg_op = 'DELETE' then raise exception 'Une pause ne s''efface pas : elle se termine (M44)'; end if;
  select * into t from public.tickets where id = new.ticket_id;
  if tg_op = 'INSERT' then
    if t.id is null or t.org_id <> new.org_id then raise exception 'Ticket inconnu pour cette organisation'; end if;
    if t.clock_started_at is null then raise exception 'Ce ticket n''a pas d''horloge'; end if;
    if new.started_at < t.clock_started_at or new.started_at > now() + interval '1 minute' then
      raise exception 'Une pause commence après la réception du ticket et pas dans le futur'; end if;
    if exists (select 1 from public.ticket_clock_pauses p where p.ticket_id = new.ticket_id and p.ended_at > new.started_at) then
      raise exception 'Une pause ne chevauche pas la précédente'; end if;
    if new.service_id is not null and not exists (select 1 from public.service_directory s where s.id = new.service_id and s.org_id = new.org_id) then
      raise exception 'Le service de la pause doit appartenir à l''annuaire de cette organisation'; end if;
    if new.incident_id is not null and not exists (select 1 from public.incidents i where i.id = new.incident_id and i.org_id = new.org_id) then
      raise exception 'L''incident de la pause doit appartenir à cette organisation'; end if;
    if new.ended_at is not null and new.ended_at > now() + interval '1 minute' then
      raise exception 'Une pause ne se termine pas dans le futur'; end if;
  else
    if (new.org_id, new.ticket_id, new.reason, new.service_id, new.incident_id, new.started_at, new.started_by, new.created_at)
       is distinct from (old.org_id, old.ticket_id, old.reason, old.service_id, old.incident_id, old.started_at, old.started_by, old.created_at) then
      raise exception 'Une pause ne se modifie pas : seule sa fin s''ajoute (M44)'; end if;
    if old.ended_at is not null and (new.ended_at, new.ended_by) is distinct from (old.ended_at, old.ended_by) then
      raise exception 'Une pause terminée ne change plus (M44)'; end if;
    if new.ended_at is not null and new.ended_at > now() + interval '1 minute' then
      raise exception 'Une pause ne se termine pas dans le futur'; end if;
  end if;
  return new;
end $$;
create trigger ticket_clock_pauses_guard before insert or update or delete on public.ticket_clock_pauses
  for each row execute function private.ticket_clock_pauses_guard();

-- Toute pause qui commence ou se termine recalcule l'échéance du ticket (par son déclencheur, jamais par une saisie).
create function private.ticket_clock_pauses_recompute() returns trigger
language plpgsql security definer set search_path = '' as
$$
begin
  update public.tickets set updated_at = now() where id = new.ticket_id;
  return new;
end $$;
revoke all on function private.ticket_clock_pauses_recompute() from public, anon, authenticated;
create trigger ticket_clock_pauses_recompute after insert or update on public.ticket_clock_pauses
  for each row execute function private.ticket_clock_pauses_recompute();

-- ---------------------------------------------------------------------------------------------------------------
-- Audit, droits, RLS (lecture seule pour le navigateur, avec second facteur ; écriture par le service)
-- ---------------------------------------------------------------------------------------------------------------
create trigger audit_ticket_policies after insert or update or delete on public.ticket_policies
  for each row execute function private.audit_change();
create trigger audit_service_directory after insert or update or delete on public.service_directory
  for each row execute function private.audit_change();
create trigger audit_ticket_clock_pauses after insert or update or delete on public.ticket_clock_pauses
  for each row execute function private.audit_change();

do $$
declare t text;
begin
  foreach t in array array['ticket_policies', 'service_directory', 'ticket_clock_pauses'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format('grant select, insert, update, delete on public.%I to service_role', t);
    -- SEC-33 (migration 16) : toute lecture directe exige le second facteur.
    execute format(
      'create policy %I on public.%I as restrictive for all to authenticated '
      'using ((select private.session_has_second_factor())) with check ((select private.session_has_second_factor()))',
      t || '_second_facteur', t);
  end loop;
end $$;

create policy ticket_policies_read on public.ticket_policies for select to authenticated using (private.can_read_org_config(org_id));
create policy service_directory_read on public.service_directory for select to authenticated using (private.can_read_org_config(org_id));
create policy ticket_clock_pauses_read on public.ticket_clock_pauses for select to authenticated using (private.can_read_support_data(org_id));

revoke all on function private.easter_sunday(int), private.french_holiday(date, text), private.is_business_day(date, text),
  private.ticket_deadline(timestamptz, int, text, text, text, tstzmultirange), private.ticket_engagement(public.tickets)
  from anon;
