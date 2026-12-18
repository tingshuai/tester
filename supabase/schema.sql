-- Optional hosted persistence for opt-in, anonymous aggregate result counts.
-- The quiz, questions, and answers work without Supabase; individual answers are never uploaded.
create table if not exists public.quiz_results (
  id bigint generated always as identity primary key,
  quiz_slug text not null,
  result_person_id text not null,
  dimension_scores jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.quiz_results enable row level security;
revoke all on public.quiz_results from anon, authenticated;
grant insert (quiz_slug, result_person_id, dimension_scores) on public.quiz_results to anon, authenticated;
create policy "allow anonymous opt-in quiz result inserts"
  on public.quiz_results for insert to anon, authenticated
  with check (quiz_slug = 'jianghu-character');

create table if not exists public.quiz_catalog (
  slug text primary key,
  title text not null,
  description text not null default '',
  status text not null default 'draft' check (status in ('draft','published','archived')),
  config jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.quiz_catalog enable row level security;
create policy "published quizzes are readable"
  on public.quiz_catalog for select to anon, authenticated using (status = 'published');
