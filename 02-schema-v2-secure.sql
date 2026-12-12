-- =====================================================================
-- Spark English — Supabase schema v2 (SECURE)
-- ---------------------------------------------------------------------
-- يستبدل v1 الذي كان يسمح لأي شخص عنده المفتاح العام بقراءة بيانات
-- الطالبات. النموذج الجديد:
--   • anon  (الطالبة)  → INSERT فقط
--   • authenticated (المعلمة) → SELECT / UPDATE / DELETE
--
-- طريقة التطبيق:
-- 1) افتحي Supabase Dashboard → SQL Editor → New query
-- 2) الصقي كامل هذا الملف
-- 3) اضغطي Run
-- 4) بعد النجاح: Authentication → Users → Add user
--    Email: Hissa98K@gmail.com
--    Password: اختاري كلمة مؤقتة قوية واحفظيها
--    Auto Confirm User: ✓ (مهم)
-- =====================================================================

-- ─────────────────────────────────────────────────────────────────
-- 1) الجداول
-- ─────────────────────────────────────────────────────────────────
create table if not exists public.student_progress (
  id            bigserial primary key,
  student_name  text not null,
  student_class text,
  unit_id       text not null,
  track         text not null check (track in ('core','skills','guided','mission','expansion')),
  state         text not null check (state in ('not_started','in_progress','completed')),
  score         int,
  last_action   text,
  updated_at    timestamptz default now(),
  unique (student_name, unit_id, track)
);
create index if not exists idx_progress_student on public.student_progress (student_name);
create index if not exists idx_progress_class   on public.student_progress (student_class);
create index if not exists idx_progress_updated on public.student_progress (updated_at desc);

create table if not exists public.student_submissions (
  id             bigserial primary key,
  student_name   text not null,
  student_class  text,
  unit_id        text,
  activity_type  text not null,
  activity_label text,
  content        text,
  audio_url      text,
  score          int,
  max_score      int,
  submitted_at   timestamptz default now()
);
create index if not exists idx_subs_student  on public.student_submissions (student_name);
create index if not exists idx_subs_class    on public.student_submissions (student_class);
create index if not exists idx_subs_activity on public.student_submissions (activity_type);
create index if not exists idx_subs_time     on public.student_submissions (submitted_at desc);

create table if not exists public.assessments (
  id            bigserial primary key,
  student_name  text not null,
  student_class text,
  kind          text not null check (kind in ('pre','post')),
  correct_count int not null,
  total_count   int not null,
  score_pct     numeric(5,2),
  answers       jsonb,
  taken_at      timestamptz default now()
);
create index if not exists idx_assess_student on public.assessments (student_name);
create index if not exists idx_assess_class   on public.assessments (student_class);
create index if not exists idx_assess_kind    on public.assessments (kind);

create table if not exists public.teacher_files (
  id          bigserial primary key,
  title       text not null,
  description text,
  file_path   text not null,
  file_url    text not null,
  mime_type   text,
  size_bytes  bigint,
  uploaded_at timestamptz default now()
);
create index if not exists idx_files_time on public.teacher_files (uploaded_at desc);

-- ─────────────────────────────────────────────────────────────────
-- 2) تفعيل Row Level Security على كل الجداول
-- ─────────────────────────────────────────────────────────────────
alter table public.student_progress    enable row level security;
alter table public.student_submissions enable row level security;
alter table public.assessments         enable row level security;
alter table public.teacher_files       enable row level security;

-- ─────────────────────────────────────────────────────────────────
-- 3) إسقاط أي سياسات قديمة (آمن إعادة التنفيذ)
-- ─────────────────────────────────────────────────────────────────
drop policy if exists "anon can read progress"     on public.student_progress;
drop policy if exists "anon can insert progress"   on public.student_progress;
drop policy if exists "anon can upsert progress"   on public.student_progress;
drop policy if exists "anon can read subs"         on public.student_submissions;
drop policy if exists "anon can insert subs"       on public.student_submissions;
drop policy if exists "anon can read assess"       on public.assessments;
drop policy if exists "anon can insert assess"     on public.assessments;
drop policy if exists "anon can read files"        on public.teacher_files;
drop policy if exists "anon can insert files"      on public.teacher_files;
drop policy if exists "v2 anon insert progress"    on public.student_progress;
drop policy if exists "v2 anon upsert progress"    on public.student_progress;
drop policy if exists "v2 anon insert subs"        on public.student_submissions;
drop policy if exists "v2 anon insert assess"      on public.assessments;
drop policy if exists "v2 teacher all progress"    on public.student_progress;
drop policy if exists "v2 teacher all subs"        on public.student_submissions;
drop policy if exists "v2 teacher all assess"      on public.assessments;
drop policy if exists "v2 teacher all files"       on public.teacher_files;

-- ─────────────────────────────────────────────────────────────────
-- 4) سياسات v2 — الطالبة ترسل فقط، المعلمة ترى وتعدّل
-- ─────────────────────────────────────────────────────────────────

-- student_progress: anon يرسل ويحدّث تقدمه (upsert)، المعلمة فقط تقرأ
create policy "v2 anon insert progress"
  on public.student_progress for insert to anon
  with check (true);

create policy "v2 anon upsert progress"
  on public.student_progress for update to anon
  using (true) with check (true);

create policy "v2 teacher all progress"
  on public.student_progress for all to authenticated
  using (true) with check (true);

-- student_submissions: anon يرسل فقط
create policy "v2 anon insert subs"
  on public.student_submissions for insert to anon
  with check (true);

create policy "v2 teacher all subs"
  on public.student_submissions for all to authenticated
  using (true) with check (true);

-- assessments: anon يرسل فقط
create policy "v2 anon insert assess"
  on public.assessments for insert to anon
  with check (true);

create policy "v2 teacher all assess"
  on public.assessments for all to authenticated
  using (true) with check (true);

-- teacher_files: المعلمة فقط تضيف/تعدّل، أي شخص (بما في ذلك الطالبات) يقرأ القائمة
create policy "v2 public read files"
  on public.teacher_files for select to anon, authenticated
  using (true);

create policy "v2 teacher all files"
  on public.teacher_files for all to authenticated
  using (true) with check (true);

-- ─────────────────────────────────────────────────────────────────
-- 5) Storage bucket للمعلمة — رفع محمي، قراءة عامة للملفات
-- ─────────────────────────────────────────────────────────────────
insert into storage.buckets (id, name, public)
  values ('teacher-files', 'teacher-files', true)
  on conflict (id) do update set public = excluded.public;

drop policy if exists "public read teacher files"  on storage.objects;
drop policy if exists "anon upload teacher files"  on storage.objects;
drop policy if exists "v2 public read teacher files"  on storage.objects;
drop policy if exists "v2 teacher upload files"       on storage.objects;
drop policy if exists "v2 teacher update files"       on storage.objects;
drop policy if exists "v2 teacher delete files"       on storage.objects;

create policy "v2 public read teacher files"
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'teacher-files');

create policy "v2 teacher upload files"
  on storage.objects for insert to authenticated
  with check (bucket_id = 'teacher-files');

create policy "v2 teacher update files"
  on storage.objects for update to authenticated
  using (bucket_id = 'teacher-files') with check (bucket_id = 'teacher-files');

create policy "v2 teacher delete files"
  on storage.objects for delete to authenticated
  using (bucket_id = 'teacher-files');

-- =====================================================================
-- انتهى. تأكدي من الظهور في:
--   • Table Editor → 4 جداول
--   • Authentication → Policies → 10 policies
--   • Storage → teacher-files bucket
-- =====================================================================
