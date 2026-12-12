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
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null,
  amount double precision not null check (amount > 0),
  category text not null,
  note text not null default '',
  type text not null check (type in ('income', 'expense')),
  date timestamptz not null,
  updated_at timestamptz not null default now()
);

create index if not exists idx_transactions_user_date
  on public.transactions (user_id, date desc);

-- 3. جدول التصنيفات (Categories)
create table if not exists public.categories (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  icon_key text not null default 'more_horiz',
  color_value bigint not null,
  description text not null default '',
  type text not null check (type in ('income', 'expense')),
  is_custom boolean not null default true,
  updated_at timestamptz not null default now()
);

create index if not exists idx_categories_user
  on public.categories (user_id);

-- 4. جدول الميزانية الشهرية (Budgets)
create table if not exists public.budgets (
  user_id uuid primary key references auth.users (id) on delete cascade,
  overall_limit double precision not null default 0 check (overall_limit >= 0),
  category_limits jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- ============================================================================
-- تفعيل Row Level Security (RLS) لضمان عزل بيانات كل مستخدم بالكامل
-- ============================================================================

alter table public.profiles enable row level security;
alter table public.transactions enable row level security;
alter table public.categories enable row level security;
alter table public.budgets enable row level security;

-- سياسات profiles
drop policy if exists "Users can manage own profile" on public.profiles;
create policy "Users can manage own profile"
  on public.profiles
  for all
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- سياسات transactions
drop policy if exists "Users can manage own transactions" on public.transactions;
create policy "Users can manage own transactions"
  on public.transactions
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- سياسات categories
drop policy if exists "Users can manage own categories" on public.categories;
create policy "Users can manage own categories"
  on public.categories
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- سياسات budgets
drop policy if exists "Users can manage own budget" on public.budgets;
create policy "Users can manage own budget"
  on public.budgets
  for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- ============================================================================
-- Trigger لإنشاء ملف شخصي تلقائياً عند تسجيل مستخدم جديد
-- ============================================================================

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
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

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();
