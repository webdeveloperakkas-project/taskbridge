-- PaidWorkers job title catalogue and minimum reward enforcement.
create table if not exists public.job_templates (
 id uuid primary key default gen_random_uuid(),
 category_id uuid not null references public.job_categories(id) on delete restrict,
 title text not null check(char_length(trim(title)) between 2 and 100),
 minimum_reward_usd numeric(12,2) not null check(minimum_reward_usd>0),
 minimum_reward_bdt numeric(12,2) not null check(minimum_reward_bdt>0),
 duration_minutes integer not null default 5 check(duration_minutes>0),
 is_active boolean not null default true,
 display_order integer not null default 0,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(category_id,title)
);
alter table public.jobs add column if not exists minimum_reward_snapshot numeric(12,2);
create or replace function public.enforce_job_template_minimum_reward()
returns trigger language plpgsql security definer set search_path=public as $$
declare t public.job_templates%rowtype; minimum numeric(12,2);
begin
 select * into t from public.job_templates where category_id=new.category_id and lower(title)=lower(new.title) and is_active=true limit 1;
 if not found then raise exception 'This job title is not currently available. Refresh the job form.'; end if;
 if upper(coalesce(new.currency,'USD'))='BDT' then minimum:=t.minimum_reward_bdt; else minimum:=t.minimum_reward_usd; end if;
 if new.reward_per_worker<minimum then raise exception 'Minimum reward is % % per worker.',minimum,upper(coalesce(new.currency,'USD')); end if;
 new.minimum_reward_snapshot:=minimum; return new;
end; $$;
drop trigger if exists trg_enforce_job_template_minimum_reward on public.jobs;
create trigger trg_enforce_job_template_minimum_reward before insert on public.jobs for each row execute function public.enforce_job_template_minimum_reward();
alter table public.job_templates enable row level security;
drop policy if exists "Active job templates are readable" on public.job_templates;
create policy "Active job templates are readable" on public.job_templates for select to authenticated using(is_active=true or public.is_admin());
drop policy if exists "Admins manage job templates" on public.job_templates;
create policy "Admins manage job templates" on public.job_templates for all to authenticated using(public.is_admin()) with check(public.is_admin());
grant select,insert,update,delete on public.job_templates to authenticated;
