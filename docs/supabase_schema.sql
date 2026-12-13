-- ============================================================================
-- Rasidy (رصيدي) — Supabase PostgreSQL Schema & Row Level Security (RLS)
-- ============================================================================
-- انسخ هذا الملف والصقه في Supabase Dashboard -> SQL Editor ثم اضغط Run.
-- Copy and run this script inside Supabase Dashboard -> SQL Editor.
-- ============================================================================

-- 1. جدول الملف الشخصي (Profiles)
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null default 'مستخدم رصيدي',
  email text not null default '',
  role text not null default 'طالب جامعي',
  currency text not null default 'YER',
  updated_at timestamptz not null default now()
);

-- 2. جدول العمليات المالية (Transactions)
create table if not exists public.transactions (
  id text not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  amount double precision not null check (amount > 0),
  category text not null,
  note text not null default '',
  type text not null check (type in ('income', 'expense')),
  date timestamptz not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

create index if not exists idx_transactions_user_date
  on public.transactions (user_id, date desc);

-- 3. جدول التصنيفات (Categories)
create table if not exists public.categories (
  id text not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  icon_key text not null default 'more_horiz',
  color_value bigint not null,
  description text not null default '',
  type text not null check (type in ('income', 'expense')),
  is_custom boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

-- 4. جدول الميزانية الشهرية (Budgets)
create table if not exists public.budgets (
  user_id uuid primary key references auth.users (id) on delete cascade,
  overall_limit double precision not null default 0 check (overall_limit >= 0),
  category_limits jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- 5. جدول الديون والسلف (Debts)
create table if not exists public.debts (
  id text not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  person_name text not null,
  total_amount double precision not null check (total_amount > 0),
  paid_amount double precision not null default 0 check (paid_amount >= 0),
  direction text not null check (direction in ('owedToMe', 'owedByMe')),
  note text not null default '',
  created_at timestamptz not null default now(),
  due_date timestamptz,
  is_settled boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

-- 6. جدول العمليات المتكررة (Recurring Rules)
create table if not exists public.recurring_rules (
  id text not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  amount double precision not null check (amount > 0),
  category text not null,
  note text not null default '',
  type text not null check (type in ('income', 'expense')),
  frequency text not null check (frequency in ('daily', 'weekly', 'monthly')),
  next_due_date timestamptz not null,
  is_active boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

-- ============================================================================
-- صلاحيات Data API (حصر الوصول على المستخدمين المسجلين فقط + تفعيل RLS)
-- ============================================================================

revoke all on table public.profiles from anon;
revoke all on table public.transactions from anon;
revoke all on table public.categories from anon;
revoke all on table public.budgets from anon;
revoke all on table public.debts from anon;
revoke all on table public.recurring_rules from anon;

grant select, insert, update, delete on table public.profiles to authenticated;
grant select, insert, update, delete on table public.transactions to authenticated;
grant select, insert, update, delete on table public.categories to authenticated;
grant select, insert, update, delete on table public.budgets to authenticated;
grant select, insert, update, delete on table public.debts to authenticated;
grant select, insert, update, delete on table public.recurring_rules to authenticated;

alter table public.profiles enable row level security;
alter table public.transactions enable row level security;
alter table public.categories enable row level security;
alter table public.budgets enable row level security;
alter table public.debts enable row level security;
alter table public.recurring_rules enable row level security;

-- سياسات profiles
drop policy if exists "Users can manage own profile" on public.profiles;
create policy "Users can manage own profile"
  on public.profiles
  for all
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- سياسات transactions
drop policy if exists "Users can manage own transactions" on public.transactions;
create policy "Users can manage own transactions"
  on public.transactions
  for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- سياسات categories
drop policy if exists "Users can manage own categories" on public.categories;
create policy "Users can manage own categories"
  on public.categories
  for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- سياسات budgets
drop policy if exists "Users can manage own budget" on public.budgets;
create policy "Users can manage own budget"
  on public.budgets
  for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- سياسات debts
drop policy if exists "Users can manage own debts" on public.debts;
create policy "Users can manage own debts"
  on public.debts
  for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- سياسات recurring_rules
drop policy if exists "Users can manage own recurring rules" on public.recurring_rules;
create policy "Users can manage own recurring rules"
  on public.recurring_rules
  for all
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- ============================================================================
-- Trigger في مخطط private لإنشاء ملف شخصي تلقائياً عند تسجيل مستخدم جديد
-- ============================================================================

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, name, email, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'name', 'مستخدم رصيدي'),
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'role', 'طالب جامعي')
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

revoke all on function private.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure private.handle_new_user();
