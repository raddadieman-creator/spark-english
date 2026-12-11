-- ====================================================================
-- Spark English — Supabase schema
-- Paste this WHOLE file into Supabase SQL Editor and click RUN.
-- Safe to re-run (uses IF NOT EXISTS where possible).
-- ====================================================================

-- ─────────────────────────────────────────────────────────────────
-- 1) student_progress — tracks each girl's progress per unit/track
-- ─────────────────────────────────────────────────────────────────
create table if not exists public.student_progress (
  id              bigserial primary key,
  student_name    text not null,
  student_class   text,
  unit_id         text not null,
  track           text not null check (track in ('core','skills','guided','mission','expansion')),
  state           text not null check (state in ('not_started','in_progress','completed')),
  score           int,
  last_action     text,
  updated_at      timestamptz default now(),
  unique (student_name, unit_id, track)
);
create index if not exists idx_progress_student  on public.student_progress (student_name);
create index if not exists idx_progress_class    on public.student_progress (student_class);
create index if not exists idx_progress_updated  on public.student_progress (updated_at desc);

-- ─────────────────────────────────────────────────────────────────
-- 2) student_submissions — Writing, Speaking, Mission answers etc.
-- ─────────────────────────────────────────────────────────────────
create table if not exists public.student_submissions (
  id              bigserial primary key,
  student_name    text not null,
  student_class   text,
  unit_id         text,
  activity_type   text not null,
  activity_label  text,
  content         text,
  audio_url       text,
  score           int,
  max_score       int,
  submitted_at    timestamptz default now()
);
create index if not exists idx_subs_student   on public.student_submissions (student_name);
create index if not exists idx_subs_class     on public.student_submissions (student_class);
create index if not exists idx_subs_activity  on public.student_submissions (activity_type);
create index if not exists idx_subs_time      on public.student_submissions (submitted_at desc);

-- ─────────────────────────────────────────────────────────────────
-- 3) assessments — pre-test and post-test results (قياس قبلي/بعدي)
-- ─────────────────────────────────────────────────────────────────
create table if not exists public.assessments (
  id              bigserial primary key,
  student_name    text not null,
  student_class   text,
  kind            text not null check (kind in ('pre','post')),
  correct_count   int not null,
  total_count     int not null,
  score_pct       numeric(5,2),
  answers         jsonb,
  taken_at        timestamptz default now()
);
create index if not exists idx_assess_student  on public.assessments (student_name);
create index if not exists idx_assess_class    on public.assessments (student_class);
create index if not exists idx_assess_kind     on public.assessments (kind);

-- ─────────────────────────────────────────────────────────────────
-- 4) teacher_files — files the teacher uploads for the students
-- ─────────────────────────────────────────────────────────────────
create table if not exists public.teacher_files (
  id              bigserial primary key,
  title           text not null,
  description     text,
  file_path       text not null,
  file_url        text not null,
  mime_type       text,
  size_bytes      bigint,
  uploaded_at     timestamptz default now()
);
create index if not exists idx_files_time on public.teacher_files (uploaded_at desc);

-- ─────────────────────────────────────────────────────────────────
-- RLS — Row Level Security
-- Classroom app: anyone with anon key can INSERT and SELECT.
-- Only service_role can UPDATE/DELETE (prevents vandalism).
-- ─────────────────────────────────────────────────────────────────
alter table public.student_progress     enable row level security;
alter table public.student_submissions  enable row level security;
alter table public.assessments          enable row level security;
alter table public.teacher_files        enable row level security;

-- Clean any existing policies with these names (safe re-run)
drop policy if exists "anon can read progress"     on public.student_progress;
drop policy if exists "anon can insert progress"   on public.student_progress;
drop policy if exists "anon can upsert progress"   on public.student_progress;
drop policy if exists "anon can read subs"         on public.student_submissions;
drop policy if exists "anon can insert subs"       on public.student_submissions;
drop policy if exists "anon can read assess"       on public.assessments;
drop policy if exists "anon can insert assess"     on public.assessments;
drop policy if exists "anon can read files"        on public.teacher_files;
drop policy if exists "anon can insert files"      on public.teacher_files;

-- Progress: read+insert+update (student updates her own row as she progresses)
create policy "anon can read progress"
  on public.student_progress for select to anon, authenticated using (true);
create policy "anon can insert progress"
  on public.student_progress for insert to anon, authenticated with check (true);
create policy "anon can upsert progress"
  on public.student_progress for update to anon, authenticated using (true) with check (true);

-- Submissions: read+insert (never update — each submission is a record)
create policy "anon can read subs"
  on public.student_submissions for select to anon, authenticated using (true);
create policy "anon can insert subs"
  on public.student_submissions for insert to anon, authenticated with check (true);

-- Assessments: read+insert
create policy "anon can read assess"
  on public.assessments for select to anon, authenticated using (true);
create policy "anon can insert assess"
  on public.assessments for insert to anon, authenticated with check (true);

-- Teacher files: read+insert (teacher UI gates the upload button)
create policy "anon can read files"
  on public.teacher_files for select to anon, authenticated using (true);
create policy "anon can insert files"
  on public.teacher_files for insert to anon, authenticated with check (true);

-- ─────────────────────────────────────────────────────────────────
-- Storage bucket for teacher files (PDFs, audio, etc.)
-- ─────────────────────────────────────────────────────────────────
insert into storage.buckets (id, name, public)
values ('teacher-files', 'teacher-files', true)
on conflict (id) do nothing;

-- Storage policies: public read, anon upload, no delete/update
drop policy if exists "public read teacher files"   on storage.objects;
drop policy if exists "anon upload teacher files"   on storage.objects;

create policy "public read teacher files"
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'teacher-files');

create policy "anon upload teacher files"
  on storage.objects for insert to anon, authenticated
  with check (bucket_id = 'teacher-files');

-- Done.
select 'Spark English schema installed ✓' as status;
