-- Extend job categories with parent/child hierarchy.
alter table public.job_categories add column if not exists parent_id uuid references public.job_categories(id) on delete restrict;
create index if not exists job_categories_parent_idx on public.job_categories(parent_id, display_order);
