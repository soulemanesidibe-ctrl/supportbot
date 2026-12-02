-- Plateforme de ticketing « 24 h, zéro ticket orphelin » (migration 21, docs/12) : calendrier, échéance, engagement, pauses,
-- annuaire des services ; menaces M42, M43, M44.
begin;

create table test.ids (k text primary key, id uuid not null default gen_random_uuid());
insert into test.ids (k) select unnest(array['esn','cli','cli2','tech','tint','admin','admin_b','admin2','sal','stranger']);
create function test.id(p text) returns uuid language sql stable as $$ select id from test.ids where k = p $$;
insert into auth.users (id, email) select id, k || '@horloge.test' from test.ids where k not in ('esn','cli','cli2');

insert into public.organizations (id, type, name, slug, plan, activated_at, created_via_partner_id) values
  (test.id('esn'), 'partner', 'ESN Horloge', 'esn-horloge', 'partner', null, null),
  (test.id('cli'), 'client', 'Client Horloge', 'client-horloge', 'pilot', now(), test.id('esn')),
  (test.id('cli2'), 'client', 'Autre Client', 'autre-client-horloge', 'pilot', now(), test.id('esn'));
insert into public.memberships (user_id, org_id, role) values
  (test.id('tech'), test.id('esn'), 'partner_technician'),
  (test.id('tint'), test.id('cli'), 'org_technician'),
  (test.id('admin'), test.id('cli'), 'org_admin'), (test.id('admin_b'), test.id('cli'), 'org_admin'),
  (test.id('admin2'), test.id('cli2'), 'org_admin'),
  (test.id('sal'), test.id('cli'), 'end_user');
insert into public.partner_relationships (id, partner_org_id, client_org_id, status, approved_roles, expires_at)
  values ('00000000-0000-0000-0000-0000000f0001', test.id('esn'), test.id('cli'), 'active', array['partner_admin','partner_technician'], now() + interval '11 months');
insert into public.partner_assignments (relationship_id, user_id, ends_at)
  values ('00000000-0000-0000-0000-0000000f0001', test.id('tech'), now() + interval '30 days');

-- ------------------------------------------------------------------ calendrier
select test.expect('calendrier : Pâques 2024, 2025, 2026 et 2027',
  private.easter_sunday(2024) = '2024-03-31' and private.easter_sunday(2025) = '2025-04-20'
  and private.easter_sunday(2026) = '2026-04-05' and private.easter_sunday(2027) = '2027-03-28');
select test.expect('calendrier : fériés mobiles 2026 (lundi de Pâques, Ascension, lundi de Pentecôte) et fixes',
  private.french_holiday('2026-04-06') and private.french_holiday('2026-05-14') and private.french_holiday('2026-05-25')
  and private.french_holiday('2026-07-14') and private.french_holiday('2026-11-11') and not private.french_holiday('2026-12-24'));
select test.expect('calendrier : Vendredi saint et 26 décembre seulement en Alsace-Moselle',
  not private.french_holiday('2026-04-03') and private.french_holiday('2026-04-03', 'alsace_moselle')
  and not private.french_holiday('2026-12-26') and private.french_holiday('2026-12-26', 'alsace_moselle'));
select test.expect('calendrier : samedi et Noël ne sont pas ouvrés, un lundi ordinaire l''est',
  not private.is_business_day('2026-12-05') and not private.is_business_day('2026-12-25') and private.is_business_day('2026-12-07'));

-- ------------------------------------------------------------------ échéance (fonction pure)
create function test.dl(p_start text, p_mode text default 'business_days', p_pauses tstzmultirange default '{}', p_region text default 'metropole')
returns text language sql stable as $$
  select to_char(private.ticket_deadline(p_start::timestamptz, 24, p_mode, 'Europe/Paris', p_region, p_pauses) at time zone 'Europe/Paris', 'YYYY-MM-DD HH24:MI') $$;
select test.expect('échéance : lundi 10 h, mardi 10 h',
  test.dl('2026-12-07 10:00 Europe/Paris') = '2026-12-08 10:00');
select test.expect('échéance : vendredi 17 h, lundi 17 h (le week-end ne compte pas)',
  test.dl('2026-12-04 17:00 Europe/Paris') = '2026-12-07 17:00');
select test.expect('échéance : jeudi 30 avril 17 h, lundi 4 mai 17 h (1er mai férié puis week-end)',
  test.dl('2026-04-30 17:00 Europe/Paris') = '2026-05-04 17:00');
select test.expect('échéance : veille de Noël 15 h, lundi 28 décembre 15 h',
  test.dl('2026-12-24 15:00 Europe/Paris') = '2026-12-28 15:00');
select test.expect('échéance : option 7 jours sur 7, vendredi 17 h, samedi 17 h',
  test.dl('2026-12-04 17:00 Europe/Paris', 'always') = '2026-12-05 17:00');
select test.expect('échéance : 24 h réelles à travers le passage à l''heure d''été (samedi 12 h, dimanche 13 h)',
  test.dl('2026-03-28 12:00 Europe/Paris', 'always') = '2026-03-29 13:00');
select test.expect('échéance : une pause de 2 h décale de 2 h',
  test.dl('2026-12-07 10:00 Europe/Paris', 'business_days',
          tstzmultirange(tstzrange('2026-12-07 12:00 Europe/Paris', '2026-12-07 14:00 Europe/Paris'))) = '2026-12-08 12:00');
select test.expect('échéance : une pause ouverte rend l''échéance indéterminée',
  test.dl('2026-12-07 10:00 Europe/Paris', 'business_days', tstzmultirange(tstzrange('2026-12-07 12:00 Europe/Paris', null))) is null);
select test.expect('échéance : en Alsace-Moselle, le Vendredi saint et le lundi de Pâques ne comptent pas',
  test.dl('2026-04-02 10:00 Europe/Paris', 'business_days', '{}', 'alsace_moselle') = '2026-04-07 10:00'
  and test.dl('2026-04-02 10:00 Europe/Paris') = '2026-04-03 10:00');

-- ------------------------------------------------------------------ ticket sans politique : pas d'horloge
create function test.ticket(p_org text, p_created timestamptz default now()) returns uuid language plpgsql as $$
declare v uuid;
begin
  insert into public.tickets (org_id, title, created_at) values (test.id(p_org), 'Imprimante hors ligne', p_created) returning id into v;
  return v;
end $$;
create table test.t (k text primary key, id uuid);
insert into test.t values ('sans', test.ticket('cli'));
select test.expect('sans politique, un ticket n''a pas d''horloge (aucune promesse affichée)',
  (select clock_started_at is null and due_at is null and private.ticket_engagement(t) = 'no_clock' from public.tickets t where id = (select id from test.t where k = 'sans')));

-- ------------------------------------------------------------------ politique et échéance du ticket
insert into public.ticket_policies (org_id) values (test.id('cli'));
select test.expect('politique : réservée à un client (pas à une ESN)',
  test.err_admin(format('insert into public.ticket_policies (org_id) values (%L)', test.id('esn'))) is not null);
insert into test.t values ('lun', test.ticket('cli', '2026-11-23 10:00 Europe/Paris'));
select test.expect('ticket : l''horloge copie la politique et la base calcule l''échéance (lundi 10 h, mardi 10 h)',
  (select clock_mode = 'business_days' and promise_hours = 24 and clock_tz = 'Europe/Paris'
          and due_at = '2026-11-24 10:00 Europe/Paris'::timestamptz from public.tickets where id = (select id from test.t where k = 'lun')));
select test.expect('M44 un ticket sans responsable après l''échéance est orphelin',
  (select private.ticket_engagement(t) = 'orphan' from public.tickets t where id = (select id from test.t where k = 'lun')));
select test.expect('M44 l''échéance ne se saisit pas à la création',
  test.err_admin(format('insert into public.tickets (org_id, title, due_at) values (%L, ''Écran noir'', now() + interval ''30 days'')', test.id('cli'))) is not null);
select test.expect('M44 l''échéance ne se modifie pas',
  test.err_admin(format('update public.tickets set due_at = now() + interval ''30 days'' where id = %L', (select id from test.t where k = 'lun'))) is not null);
select test.expect('M44 l''engagement tenu ne se saisit pas',
  test.err_admin(format('update public.tickets set engagement_met_at = now() - interval ''10 days'' where id = %L', (select id from test.t where k = 'lun'))) is not null);
select test.expect('M44 l''horloge d''un ticket ne se change pas après coup (mode, date de réception)',
  test.err_admin(format('update public.tickets set clock_mode = ''always'' where id = %L', (select id from test.t where k = 'lun'))) is not null
  and test.err_admin(format('update public.tickets set created_at = now() where id = %L', (select id from test.t where k = 'lun'))) is not null);
select test.expect('un ticket ne peut pas être créé dans le futur',
  test.err_admin(format('insert into public.tickets (org_id, title, created_at) values (%L, ''Écran noir'', now() + interval ''2 days'')', test.id('cli'))) is not null);

-- ------------------------------------------------------------------ responsable et engagement
select test.expect('responsable : un salarié n''est pas un responsable possible',
  test.err_admin(format('update public.tickets set owner_user_id = %L where id = %L', test.id('sal'), (select id from test.t where k = 'lun'))) is not null);
select test.expect('responsable : un étranger à l''organisation non plus',
  test.err_admin(format('update public.tickets set owner_user_id = %L where id = %L', test.id('stranger'), (select id from test.t where k = 'lun'))) is not null);
select test.expect('responsable : un technicien assigné de l''ESN est accepté',
  test.err_admin(format('update public.tickets set owner_user_id = %L where id = %L', test.id('tech'), (select id from test.t where k = 'lun'))) is null);
select test.expect('un responsable sans plan ne tient pas l''engagement',
  (select owner_user_id = test.id('tech') and engagement_met_at is null from public.tickets where id = (select id from test.t where k = 'lun')));
update public.tickets set plan = 'Remplacer le pilote de l''imprimante puis vérifier' where id = (select id from test.t where k = 'lun');
select test.expect('responsable et plan : engagement tenu, mais en retard sur l''échéance passée',
  (select private.ticket_engagement(t) = 'met_late' and engagement_met_at is not null from public.tickets t where id = (select id from test.t where k = 'lun')));
create table test.v (k text primary key, v timestamptz);
insert into test.v values ('met', (select engagement_met_at from public.tickets where id = (select id from test.t where k = 'lun')));
update public.tickets set owner_user_id = null, plan = null where id = (select id from test.t where k = 'lun');
update public.tickets set owner_user_id = test.id('tint'), plan = 'Un technicien interne reprend le ticket' where id = (select id from test.t where k = 'lun');
select test.expect('M44 l''engagement retient la PREMIÈRE heure où il a été tenu',
  (select engagement_met_at = (select v from test.v where k = 'met') from public.tickets where id = (select id from test.t where k = 'lun')));
select test.expect('un technicien interne du client peut être responsable',
  (select owner_user_id = test.id('tint') from public.tickets where id = (select id from test.t where k = 'lun')));

insert into test.t values ('frais', test.ticket('cli', now() - interval '1 hour'));
select test.expect('ticket récent sans responsable : en attente, pas orphelin',
  (select private.ticket_engagement(t) = 'pending' from public.tickets t where id = (select id from test.t where k = 'frais')));
update public.tickets set owner_user_id = test.id('tech'), plan = 'Diagnostic à distance puis correction du pilote' where id = (select id from test.t where k = 'frais');
select test.expect('engagement tenu avant l''échéance : à l''heure',
  (select private.ticket_engagement(t) = 'met_on_time' from public.tickets t where id = (select id from test.t where k = 'frais')));

-- ------------------------------------------------------------------ annuaire des services (M42, M43)
insert into public.service_directory (id, org_id, kind, name, covers, contact_email, required_fields, created_by) values
  ('00000000-0000-0000-0000-0000000f0101', test.id('cli'), 'vendor', 'Support Logiciel Paie', array['logiciel de paie'],
   'support@editeur-paie.test', array['version', 'numéro de client'], test.id('admin')),
  ('00000000-0000-0000-0000-0000000f0102', test.id('cli2'), 'infrastructure', 'Équipe infra Autre', array['serveurs'],
   'infra@autre.test', '{}', test.id('admin2'));
insert into public.service_directory (id, org_id, kind, name, portal_url, active) values
  ('00000000-0000-0000-0000-0000000f0103', test.id('cli'), 'internal_team', 'Équipe intranet (archivée)', 'https://intranet.client.test/support', false);
select test.expect('annuaire : un contact au moins (e-mail, portail ou téléphone)',
  test.err_admin(format('insert into public.service_directory (org_id, kind, name) values (%L, ''vendor'', ''Sans contact'')', test.id('cli'))) = '23514');
select test.expect('annuaire : portail en https seulement, e-mail valide',
  test.err_admin(format('insert into public.service_directory (org_id, kind, name, portal_url) values (%L, ''vendor'', ''Portail http'', ''http://support.test'')', test.id('cli'))) = '23514'
  and test.err_admin(format('insert into public.service_directory (org_id, kind, name, contact_email) values (%L, ''vendor'', ''Mail faux'', ''pas-une-adresse'')', test.id('cli'))) = '23514');
select test.expect('annuaire : un élément de « covers » démesuré est refusé',
  test.err_admin(format('insert into public.service_directory (org_id, kind, name, phone, covers) values (%L, ''vendor'', ''Trop long'', ''0102030405'', array[repeat(''x'', 200)])', test.id('cli'))) is not null);
select test.expect('annuaire : réservé à un client (pas à une ESN)',
  test.err_admin(format('insert into public.service_directory (org_id, kind, name, phone) values (%L, ''vendor'', ''Service ESN'', ''0102030405'')', test.id('esn'))) is not null);
select test.expect('M43 l''annuaire ne s''écrit pas depuis le navigateur, même par l''administrateur du client',
  test.err(test.id('admin'), format('update public.service_directory set contact_email = ''pirate@exemple.test'' where org_id = %L', test.id('cli'))) = '42501'
  and test.err(test.id('admin'), format('insert into public.service_directory (org_id, kind, name, phone) values (%L, ''vendor'', ''X'', ''0102030405'')', test.id('cli'))) = '42501');
select test.expect('M43 un ajout à l''annuaire prévient les AUTRES administrateurs du client, pas son auteur',
  exists (select 1 from public.notifications where kind = 'service_directory_changed' and recipient_user_id = test.id('admin_b')
            and subject_id = '00000000-0000-0000-0000-0000000f0101')
  and not exists (select 1 from public.notifications where kind = 'service_directory_changed' and recipient_user_id = test.id('admin')
            and subject_id = '00000000-0000-0000-0000-0000000f0101'));
update public.notifications set read_at = now() where kind = 'service_directory_changed' and recipient_user_id = test.id('admin_b');
update public.service_directory set contact_email = 'nouveau@editeur-paie.test', updated_by = test.id('admin2')
  where id = '00000000-0000-0000-0000-0000000f0101';
select test.expect('M43 un changement d''adresse réarme la notification (non lue) avec le dernier changement',
  (select count(*) from public.notifications where kind = 'service_directory_changed' and recipient_user_id = test.id('admin_b')
     and subject_id = '00000000-0000-0000-0000-0000000f0101' and read_at is null and payload ->> 'operation' = 'update') = 1);
select test.expect('annuaire : le technicien assigné lit l''annuaire de son client, pas celui d''un autre',
  test.q(test.id('tech'), 'select count(*) from public.service_directory') = 2);
select test.expect('annuaire : le salarié ne le lit pas ; l''autre client ne voit que le sien',
  test.q(test.id('sal'), 'select count(*) from public.service_directory') = 0
  and test.q(test.id('admin2'), 'select count(*) from public.service_directory') = 1);
select test.expect('SEC-33 annuaire : rien sans second facteur, même pour l''administrateur',
  test.q(test.id('admin'), 'select count(*) from public.service_directory', -1) = 0);

-- ------------------------------------------------------------------ confié à un service
insert into test.t values ('ed', test.ticket('cli', now() - interval '2 hours'));
select test.expect('M42 le service responsable doit être dans l''annuaire DE CE client',
  test.err_admin(format('update public.tickets set owner_service_id = %L where id = %L', '00000000-0000-0000-0000-0000000f0102', (select id from test.t where k = 'ed'))) is not null);
select test.expect('un service désactivé ne reçoit plus de ticket',
  test.err_admin(format('update public.tickets set owner_service_id = %L where id = %L', '00000000-0000-0000-0000-0000000f0103', (select id from test.t where k = 'ed'))) is not null);
select test.expect('un ticket n''a qu''un responsable : technicien OU service',
  test.err_admin(format('update public.tickets set owner_service_id = %L, owner_user_id = %L where id = %L', '00000000-0000-0000-0000-0000000f0101', test.id('tech'), (select id from test.t where k = 'ed'))) = '23514');
select test.expect('un dossier transmis exige un service responsable',
  test.err_admin(format('update public.tickets set dossier_sent_at = now() where id = %L', (select id from test.t where k = 'ed'))) = '23514');
update public.tickets set owner_service_id = '00000000-0000-0000-0000-0000000f0101', plan = 'Anomalie du logiciel de paie : dossier pour l''éditeur'
  where id = (select id from test.t where k = 'ed');
select test.expect('confié à un service, plan écrit, dossier PAS encore transmis : engagement non tenu',
  (select engagement_met_at is null from public.tickets where id = (select id from test.t where k = 'ed')));
update public.tickets set dossier_sent_at = now() where id = (select id from test.t where k = 'ed');
select test.expect('dossier transmis au service de l''annuaire : engagement tenu à l''heure',
  (select private.ticket_engagement(t) = 'met_on_time' from public.tickets t where id = (select id from test.t where k = 'ed')));
select test.expect('une vérification exige une résolution, avant elle',
  test.err_admin(format('update public.tickets set verified_at = now(), verification = ''detection_script'' where id = %L', (select id from test.t where k = 'ed'))) = '23514');
select test.expect('une vérification ne vient pas sans sa méthode',
  test.err_admin(format('update public.tickets set resolved_at = now() - interval ''1 minute'', verified_at = now() where id = %L', (select id from test.t where k = 'ed'))) = '23514');

-- ------------------------------------------------------------------ pauses (M44)
insert into public.incidents (id, org_id, title, severity) values ('00000000-0000-0000-0000-0000000f0201', test.id('cli'), 'Panne de messagerie', 'major');
select test.expect('pause : impossible sur un ticket sans horloge',
  test.err_admin(format('insert into public.ticket_clock_pauses (org_id, ticket_id, reason) values (%L, %L, ''awaiting_requester'')', test.id('cli'), (select id from test.t where k = 'sans'))) is not null);
select test.expect('pause « tiers » : exige un service ; « panne globale » : exige un incident',
  test.err_admin(format('insert into public.ticket_clock_pauses (org_id, ticket_id, reason) values (%L, %L, ''third_party'')', test.id('cli'), (select id from test.t where k = 'lun'))) = '23514'
  and test.err_admin(format('insert into public.ticket_clock_pauses (org_id, ticket_id, reason) values (%L, %L, ''global_outage'')', test.id('cli'), (select id from test.t where k = 'lun'))) = '23514');
select test.expect('pause « tiers » : le service doit être celui de ce client',
  test.err_admin(format('insert into public.ticket_clock_pauses (org_id, ticket_id, reason, service_id, started_at) values (%L, %L, ''third_party'', %L, %L)',
    test.id('cli'), (select id from test.t where k = 'lun'), '00000000-0000-0000-0000-0000000f0102', '2026-11-23 11:00 Europe/Paris')) is not null);
select test.expect('pause : pas avant la réception du ticket',
  test.err_admin(format('insert into public.ticket_clock_pauses (org_id, ticket_id, reason, started_at) values (%L, %L, ''awaiting_requester'', %L)',
    test.id('cli'), (select id from test.t where k = 'lun'), '2026-11-23 09:00 Europe/Paris')) is not null);
insert into public.ticket_clock_pauses (id, org_id, ticket_id, reason, started_at, ended_at)
  values ('00000000-0000-0000-0000-0000000f0301', test.id('cli'), (select id from test.t where k = 'lun'), 'awaiting_requester',
          '2026-11-23 12:00 Europe/Paris', '2026-11-23 14:00 Europe/Paris');
select test.expect('pause de 2 h (attente du salarié) : l''échéance recule de 2 h, recalculée par la base',
  (select due_at = '2026-11-24 12:00 Europe/Paris'::timestamptz from public.tickets where id = (select id from test.t where k = 'lun')));
select test.expect('pause : pas de chevauchement avec la précédente',
  test.err_admin(format('insert into public.ticket_clock_pauses (org_id, ticket_id, reason, started_at) values (%L, %L, ''awaiting_requester'', %L)',
    test.id('cli'), (select id from test.t where k = 'lun'), '2026-11-23 13:00 Europe/Paris')) is not null);
insert into public.ticket_clock_pauses (org_id, ticket_id, reason, incident_id, started_at)
  values (test.id('cli'), (select id from test.t where k = 'lun'), 'global_outage', '00000000-0000-0000-0000-0000000f0201', '2026-11-23 15:00 Europe/Paris');
select test.expect('pause ouverte (panne globale) : échéance indéterminée, ticket « en pause »',
  (select due_at is null from public.tickets where id = (select id from test.t where k = 'lun'))
  and (select private.ticket_engagement(t) in ('paused', 'met_on_time', 'met_late') from public.tickets t where id = (select id from test.t where k = 'lun')));
select test.expect('pause : une seule ouverte à la fois',
  test.err_admin(format('insert into public.ticket_clock_pauses (org_id, ticket_id, reason, started_at) values (%L, %L, ''awaiting_requester'', now())',
    test.id('cli'), (select id from test.t where k = 'lun'))) is not null);
update public.ticket_clock_pauses set ended_at = '2026-11-23 16:00 Europe/Paris', ended_by = test.id('tech')
  where ticket_id = (select id from test.t where k = 'lun') and ended_at is null;
select test.expect('fin de la pause « panne globale » : 1 h de plus, échéance mardi 13 h',
  (select due_at = '2026-11-24 13:00 Europe/Paris'::timestamptz from public.tickets where id = (select id from test.t where k = 'lun')));
select test.expect('M44 une pause ne s''efface pas, ne change pas de raison, et une pause terminée ne change plus',
  test.err_admin('delete from public.ticket_clock_pauses where id = ''00000000-0000-0000-0000-0000000f0301''') is not null
  and test.err_admin('update public.ticket_clock_pauses set reason = ''third_party'', service_id = ''00000000-0000-0000-0000-0000000f0101'' where id = ''00000000-0000-0000-0000-0000000f0301''') is not null
  and test.err_admin('update public.ticket_clock_pauses set ended_at = ''2026-11-23 18:00 Europe/Paris'' where id = ''00000000-0000-0000-0000-0000000f0301''') is not null);
select test.expect('M44 chaque pause est journalisée',
  (select count(*) from public.audit_logs where event like 'ticket_clock_pauses.%') >= 3);
select test.expect('M44 chaque changement de ticket est journalisé',
  exists (select 1 from public.audit_logs where event = 'tickets.update' and subject_id = (select id from test.t where k = 'lun')::text));

-- ------------------------------------------------------------------ isolation et droits
select test.expect('pauses : lues par le technicien assigné, pas par l''autre client ni par le salarié',
  test.q(test.id('tech'), 'select count(*) from public.ticket_clock_pauses') = 2
  and test.q(test.id('admin2'), 'select count(*) from public.ticket_clock_pauses') = 0
  and test.q(test.id('sal'), 'select count(*) from public.ticket_clock_pauses') = 0);
select test.expect('pauses et politique : aucune écriture depuis le navigateur',
  test.err(test.id('tech'), format('insert into public.ticket_clock_pauses (org_id, ticket_id, reason) values (%L, %L, ''awaiting_requester'')', test.id('cli'), (select id from test.t where k = 'frais'))) = '42501'
  and test.err(test.id('admin'), format('update public.ticket_policies set clock_mode = ''always'' where org_id = %L', test.id('cli'))) = '42501');
select test.expect('politique d''horloge : lue par l''administrateur du client, pas par un autre client',
  test.q(test.id('admin'), 'select count(*) from public.ticket_policies') = 1
  and test.q(test.id('admin2'), 'select count(*) from public.ticket_policies') = 0);

rollback;
