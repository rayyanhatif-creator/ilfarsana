-- دليل الفرسان: مخطط أولي لاستقبال استبيانات الطلاب
-- راجع الملف قبل تشغيله في مشروع Supabase الخاص بالموقع.
-- لا تضع service_role key في الموقع أو في GitHub.

create table if not exists public.student_interest_surveys (
  id uuid primary key default gen_random_uuid(),
  student_name text not null check (char_length(trim(student_name)) between 1 and 100),
  grade text not null check (grade in ('أول ثانوي', 'ثاني ثانوي', 'ثالث ثانوي')),
  class_name text not null check (char_length(trim(class_name)) between 1 and 30),
  interests text not null check (char_length(trim(interests)) between 1 and 3000),
  discovery text not null default '' check (char_length(discovery) <= 3000),
  created_at timestamptz not null default now()
);

alter table public.student_interest_surveys enable row level security;

-- يسمح للزوار بإرسال استبيان فقط؛ لا يسمح لهم بقراءة البيانات أو تعديلها أو حذفها.
revoke all on table public.student_interest_surveys from anon, authenticated;
grant insert on table public.student_interest_surveys to anon;

drop policy if exists "Public can submit interest survey" on public.student_interest_surveys;
create policy "Public can submit interest survey"
on public.student_interest_surveys
for insert
to anon
with check (
  char_length(trim(student_name)) between 1 and 100
  and grade in ('أول ثانوي', 'ثاني ثانوي', 'ثالث ثانوي')
  and char_length(trim(class_name)) between 1 and 30
  and char_length(trim(interests)) between 1 and 3000
  and char_length(discovery) <= 3000
);

-- لا تضف سياسة SELECT عامة. لوحة الإدارة تحتاج تسجيل دخول وصلاحيات منفصلة.


-- جداول دليل التخصصات والجامعات والقبول وسوق العمل.
-- تشغيل هذا الملف لا يربط الواجهة تلقائيًا؛ يلزم إعداد Supabase URL والمفتاح العام في الواجهة.
-- صلاحية الإدارة تعتمد على app_metadata.role = 'admin' التي يضبطها مسؤول المشروع من جهة موثوقة.

create table if not exists public.career_majors (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  field text not null,
  description text not null default '',
  study_duration text not null default '',
  study_overview text not null default '',
  career_paths text not null default '',
  labor_market_summary text not null default '',
  is_published boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.universities (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  city text not null default '',
  official_url text not null,
  admissions_url text not null default '',
  is_published boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.major_universities (
  id uuid primary key default gen_random_uuid(),
  major_id uuid not null references public.career_majors(id) on delete cascade,
  university_id uuid not null references public.universities(id) on delete cascade,
  program_name text not null default '',
  program_url text not null default '',
  duration_note text not null default '',
  is_published boolean not null default false,
  unique (major_id, university_id, program_name)
);

create table if not exists public.admission_records (
  id uuid primary key default gen_random_uuid(),
  major_id uuid not null references public.career_majors(id) on delete cascade,
  university_id uuid not null references public.universities(id) on delete cascade,
  admission_year text not null,
  rate numeric(5,2) check (rate >= 0 and rate <= 100),
  rate_type text not null check (rate_type in ('minimum_application', 'competitive_cutoff', 'weighted_formula')),
  notes text not null default '',
  source_url text not null,
  source_label text not null default '',
  is_published boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.labor_market_indicators (
  id uuid primary key default gen_random_uuid(),
  major_id uuid not null references public.career_majors(id) on delete cascade,
  occupation_name text not null default '',
  indicator text not null check (indicator in ('high', 'medium', 'varies', 'insufficient_data')),
  summary text not null default '',
  data_year text not null default '',
  source_url text not null,
  source_label text not null default '',
  is_published boolean not null default false,
  updated_at timestamptz not null default now()
);

alter table public.career_majors enable row level security;
alter table public.universities enable row level security;
alter table public.major_universities enable row level security;
alter table public.admission_records enable row level security;
alter table public.labor_market_indicators enable row level security;

grant select on public.career_majors, public.universities, public.major_universities, public.admission_records, public.labor_market_indicators to anon, authenticated;
grant insert, update, delete on public.career_majors, public.universities, public.major_universities, public.admission_records, public.labor_market_indicators to authenticated;

drop policy if exists "Public reads published majors" on public.career_majors;
create policy "Public reads published majors" on public.career_majors for select to anon, authenticated using (is_published = true);
drop policy if exists "Admins manage majors" on public.career_majors;
create policy "Admins manage majors" on public.career_majors for all to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((select auth.jwt()->'app_metadata'->>'role') = 'admin');

drop policy if exists "Public reads published universities" on public.universities;
create policy "Public reads published universities" on public.universities for select to anon, authenticated using (is_published = true);
drop policy if exists "Admins manage universities" on public.universities;
create policy "Admins manage universities" on public.universities for all to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((select auth.jwt()->'app_metadata'->>'role') = 'admin');

drop policy if exists "Public reads published major university links" on public.major_universities;
create policy "Public reads published major university links" on public.major_universities for select to anon, authenticated using (
  is_published = true
  and exists (select 1 from public.career_majors m where m.id = major_id and m.is_published = true)
  and exists (select 1 from public.universities u where u.id = university_id and u.is_published = true)
);
drop policy if exists "Admins manage major university links" on public.major_universities;
create policy "Admins manage major university links" on public.major_universities for all to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((select auth.jwt()->'app_metadata'->>'role') = 'admin');

drop policy if exists "Public reads published admission records" on public.admission_records;
create policy "Public reads published admission records" on public.admission_records for select to anon, authenticated using (
  is_published = true
  and exists (select 1 from public.career_majors m where m.id = major_id and m.is_published = true)
  and exists (select 1 from public.universities u where u.id = university_id and u.is_published = true)
);
drop policy if exists "Admins manage admission records" on public.admission_records;
create policy "Admins manage admission records" on public.admission_records for all to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((select auth.jwt()->'app_metadata'->>'role') = 'admin');

drop policy if exists "Public reads published labor indicators" on public.labor_market_indicators;
create policy "Public reads published labor indicators" on public.labor_market_indicators for select to anon, authenticated using (
  is_published = true
  and exists (select 1 from public.career_majors m where m.id = major_id and m.is_published = true)
);
drop policy if exists "Admins manage labor indicators" on public.labor_market_indicators;
create policy "Admins manage labor indicators" on public.labor_market_indicators for all to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin')
with check ((select auth.jwt()->'app_metadata'->>'role') = 'admin');

-- قراءة الاستبيانات مسموحة فقط للمسؤول المسجل بدور admin.
grant select on public.student_interest_surveys to authenticated;
drop policy if exists "Admins read student surveys" on public.student_interest_surveys;
create policy "Admins read student surveys" on public.student_interest_surveys
for select to authenticated
using ((select auth.jwt()->'app_metadata'->>'role') = 'admin');
