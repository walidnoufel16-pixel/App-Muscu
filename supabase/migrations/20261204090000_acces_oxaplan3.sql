-- Nouvel Oxa Plan (v3, docs/oxa-plan-v3/plan.md §8) : l'admin l'ouvre compte par compte, comme le
-- programme sur 8 semaines et le mode Guidé. Un compte sans l'option garde la v2. Les admins ne l'ont
-- PAS d'office : l'admin s'ouvre la v3 sur sa propre fiche, comme pour n'importe quel compte.
-- La table n'est accessible ni en lecture ni en écriture depuis l'app : on passe par
-- oxaplan3_autorise() (pour soi), admin_acces_oxaplan3() et admin_comptes_oxaplan3() (admin seulement).

create table public.acces_oxaplan3 (
  user_id uuid primary key references auth.users (id) on delete cascade,
  accorde timestamptz not null default now(),
  par     uuid
);
alter table public.acces_oxaplan3 enable row level security;
revoke all on public.acces_oxaplan3 from anon, authenticated;

-- Le compte connecté a-t-il le nouvel Oxa Plan ?
create function public.oxaplan3_autorise()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.acces_oxaplan3 where user_id = (select auth.uid()));
$$;

-- Ouvrir ou fermer le nouvel Oxa Plan d'un compte (admin seulement). Noté dans admin_journal.
create function public.admin_acces_oxaplan3(p_user uuid, p_acces boolean)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_mail text;
  v_pseudo text;
begin
  perform public.exiger_admin();
  if p_acces then
    insert into public.acces_oxaplan3 (user_id, par) values (p_user, (select auth.uid()))
    on conflict (user_id) do nothing;
  else
    delete from public.acces_oxaplan3 where user_id = p_user;
  end if;
  select u.email, e.pseudo into v_mail, v_pseudo
  from auth.users u left join public.etats e on e.user_id = u.id where u.id = p_user;
  insert into public.admin_journal (admin, action, compte, pseudo, email)
  values ((select auth.uid()), case when p_acces then 'oxaplan3_ouvert' else 'oxaplan3_ferme' end, p_user, v_pseudo, v_mail);
  return p_acces;
end;
$$;

-- Les comptes qui ont le nouvel Oxa Plan (fiche admin).
create function public.admin_comptes_oxaplan3()
returns uuid[]
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.exiger_admin();
  return coalesce((select array_agg(user_id) from public.acces_oxaplan3), '{}');
end;
$$;

revoke all on function public.oxaplan3_autorise(), public.admin_acces_oxaplan3(uuid, boolean), public.admin_comptes_oxaplan3() from public, anon;
grant execute on function public.oxaplan3_autorise(), public.admin_acces_oxaplan3(uuid, boolean), public.admin_comptes_oxaplan3() to authenticated;
