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
