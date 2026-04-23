-- ═══════════════════════════════════════════════════════════
--  FLAVOR HOUSE — Supabase SQL Schema (FINAL FIX)
--  Run ALL of this in: Supabase Dashboard → SQL Editor → New Query
-- ═══════════════════════════════════════════════════════════

create extension if not exists "uuid-ossp";

-- ── TABLES ────────────────────────────────────────────────
create table if not exists categories (
  id uuid primary key default uuid_generate_v4(),
  name text not null, name_ar text, icon text default '🍽️',
  sort_order int default 0, created_at timestamptz default now()
);

create table if not exists menu_items (
  id uuid primary key default uuid_generate_v4(),
  category_id uuid references categories(id) on delete set null,
  name text not null, name_ar text, description text, description_ar text,
  price numeric(10,2) not null default 0, image_url text,
  available boolean default true, featured boolean default false,
  calories int, prep_time_min int default 15,
  tags text[] default '{}', sort_order int default 0,
  created_at timestamptz default now(), updated_at timestamptz default now()
);

create table if not exists restaurant_tables (
  id uuid primary key default uuid_generate_v4(),
  table_number int unique not null, capacity int default 4, active boolean default true
);

create table if not exists orders (
  id uuid primary key default uuid_generate_v4(),
  order_number serial,
  table_number int not null,
  status text not null default 'pending'
    check (status in ('pending','confirmed','preparing','ready','done','cancelled')),
  items jsonb not null default '[]',
  subtotal numeric(10,2) default 0,
  tax numeric(10,2) default 0,
  service_charge numeric(10,2) default 0,
  discount numeric(10,2) default 0,
  total numeric(10,2) not null default 0,
  notes text, coupon_code text, customer_name text,
  created_at timestamptz default now(), updated_at timestamptz default now()
);

create table if not exists restaurant_settings (
  id uuid primary key default uuid_generate_v4(),
  key text unique not null, value text, updated_at timestamptz default now()
);

create table if not exists coupons (
  id uuid primary key default uuid_generate_v4(),
  code text unique not null, discount_pct numeric(5,2) not null,
  max_uses int default 100, uses int default 0, active boolean default true,
  expires_at timestamptz, created_at timestamptz default now()
);

-- ── TRIGGERS ──────────────────────────────────────────────
create or replace function update_updated_at()
returns trigger as $$ begin new.updated_at = now(); return new; end; $$ language plpgsql;

drop trigger if exists menu_items_updated_at on menu_items;
drop trigger if exists orders_updated_at on orders;
create trigger menu_items_updated_at before update on menu_items for each row execute function update_updated_at();
create trigger orders_updated_at before update on orders for each row execute function update_updated_at();

-- ── RLS — DROP ALL OLD POLICIES FIRST, THEN RECREATE CLEAN ──
alter table categories enable row level security;
alter table menu_items enable row level security;
alter table orders enable row level security;
alter table restaurant_settings enable row level security;
alter table coupons enable row level security;
alter table restaurant_tables enable row level security;

-- Drop everything old to avoid conflicts
drop policy if exists "public_read_categories" on categories;
drop policy if exists "public_read_menu" on menu_items;
drop policy if exists "public_read_settings" on restaurant_settings;
drop policy if exists "public_read_tables" on restaurant_tables;
drop policy if exists "public_read_coupons" on coupons;
drop policy if exists "public_insert_orders" on orders;
drop policy if exists "public_read_orders" on orders;
drop policy if exists "admin_update_orders" on orders;
drop policy if exists "admin_all_categories" on categories;
drop policy if exists "admin_all_menu" on menu_items;
drop policy if exists "admin_all_orders" on orders;
drop policy if exists "admin_all_settings" on restaurant_settings;
drop policy if exists "admin_all_coupons" on coupons;
drop policy if exists "admin_all_tables" on restaurant_tables;
drop policy if exists "admin_all_orders_update" on orders;

-- Public: read-only access
create policy "pub_read_categories" on categories for select using (true);
create policy "pub_read_menu" on menu_items for select using (true);
create policy "pub_read_settings" on restaurant_settings for select using (true);
create policy "pub_read_tables" on restaurant_tables for select using (true);
create policy "pub_read_coupons" on coupons for select using (active = true);
create policy "pub_read_orders" on orders for select using (true);

-- ══════════════════════════════════════════════════
-- FIX: Public INSERT on orders — this is what was
-- broken. "admin_all_orders for all" was blocking
-- anon inserts. Separate policies fix this.
-- ══════════════════════════════════════════════════
create policy "pub_insert_orders" on orders for insert with check (true);

-- Admin: full control (authenticated users)
create policy "admin_select_orders"  on orders for select  using (auth.role() = 'authenticated');
create policy "admin_insert_orders"  on orders for insert  with check (auth.role() = 'authenticated');
create policy "admin_update_orders"  on orders for update  using (auth.role() = 'authenticated') with check (auth.role() = 'authenticated');
create policy "admin_delete_orders"  on orders for delete  using (auth.role() = 'authenticated');
create policy "admin_all_categories" on categories for all using (auth.role() = 'authenticated');
create policy "admin_all_menu"       on menu_items for all using (auth.role() = 'authenticated');
create policy "admin_all_settings"   on restaurant_settings for all using (auth.role() = 'authenticated');
create policy "admin_all_coupons"    on coupons for all using (auth.role() = 'authenticated');
create policy "admin_all_tables"     on restaurant_tables for all using (auth.role() = 'authenticated');

-- ── increment_coupon_use function ─────────────────
create or replace function increment_coupon_use(coupon_id uuid)
returns void as $$
  update coupons set uses = uses + 1 where id = coupon_id;
$$ language sql security definer;
grant execute on function increment_coupon_use to anon, authenticated;

-- ── Default settings ──────────────────────────────
insert into restaurant_settings (key, value) values
  ('site_url', 'https://beshoy1402.github.io/flaver-house/index.html'),
  ('currency_symbol', 'ج.م'),
  ('tax_rate', '14'),
  ('service_charge', '10')
on conflict (key) do nothing;

-- ── Sample tables (edit as needed) ───────────────
insert into restaurant_tables (table_number, capacity, active) values
  (1,2,true),(2,4,true),(3,4,true),(4,6,true),
  (5,4,true),(6,4,true),(7,8,true),(8,2,true)
on conflict (table_number) do nothing;
