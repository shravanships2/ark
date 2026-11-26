-- Build 17, piece Q2a (request R54, 26 Nov): the product list of the quote maker (docs/leads-visits-quotes.md,
-- sections 19 and 20; docs/build-17.md). One list of everything ST Green fits, for every phone and PC: makes
-- (product_brands) with their models (products), the kits that fill a quote in one tap (quote_kits), and what
-- the team typed that is not in the list (product_aliases keeps Same as and Leave). No price is asked: a model
-- needs a make and a label to be quoted. A make, a model or a kit is retired, never deleted, so old quotes keep
-- it. Everyone reads the list; the CEO and whoever holds "Edit the product list" change it, through the
-- functions below. Filled once from Quote Maker v2.11's own list (reference/quote-maker/, data/defaults.json)
-- with Bharat's rules of 26 Nov: Deye on-grid sizes added and made the default inverter, ACDB and DCDB Havells or
-- Waaree, cables Havells or Polycab in pure copper, earthing by the Boghi process with a GI or copper bonded rod.

-- ============================================================ 1. the right
insert into public.rights (key, area, position, label, detail)
select 'products.edit', 'leads', coalesce(max(position), 0) + 1, 'Edit the product list',
       'Add makes, models and kits to the quote maker, set the defaults, and retire what is no longer fitted'
  from public.rights where area = 'leads'
on conflict (key) do nothing;
update public.roles set rights = rights || 'products.edit'::text where key = 'owner' and not ('products.edit' = any (rights));

-- ============================================================ 2. the tables
-- category: panel, inverter, battery, structure, cable, box (ACDB and DCDB), earthing, extra.
create table if not exists public.product_brands (
  id             uuid primary key default gen_random_uuid(),
  category       text not null check (category in ('panel', 'inverter', 'battery', 'structure', 'cable', 'box', 'earthing', 'extra')),
  name           text not null check (length(btrim(name)) between 1 and 60),
  why            text check (length(why) <= 200),   -- the line the full PDF prints, such as "India's largest panel maker"
  warranty_years numeric check (warranty_years between 0 and 50),   -- what its models take unless they say otherwise
  power_years    numeric check (power_years between 0 and 50),      -- panels: the power warranty
  is_default     boolean not null default false,
  retired        boolean not null default false,
  position       int not null default 0,
  made_by        uuid references public.staff (id),
  made_at        timestamptz not null default now(),
  updated_by     uuid references public.staff (id),
  updated_at     timestamptz not null default now()
);
create unique index if not exists product_brands_name on public.product_brands (category, lower(btrim(name)));
create unique index if not exists product_brands_one_default on public.product_brands (category) where is_default and not retired;

-- specs: what the category asks (private.product_spec). price waits for Bharat's figures (stage 3 of the price).
create table if not exists public.products (
  id             uuid primary key default gen_random_uuid(),
  brand_id       uuid not null references public.product_brands (id) on delete cascade,
  category       text not null,
  label          text not null check (length(btrim(label)) between 1 and 120),
  specs          jsonb not null default '{}' check (jsonb_typeof(specs) = 'object'),
  warranty_years numeric check (warranty_years between 0 and 50),
  power_years    numeric check (power_years between 0 and 50),
  is_default     boolean not null default false,
  retired        boolean not null default false,
  position       int not null default 0,
  price          numeric check (price >= 0),
  made_by        uuid references public.staff (id),
  made_at        timestamptz not null default now(),
  updated_by     uuid references public.staff (id),
  updated_at     timestamptz not null default now()
);
create unique index if not exists products_label on public.products (brand_id, lower(btrim(label)));
create unique index if not exists products_one_default on public.products (category) where is_default and not retired;
create index if not exists products_category on public.products (category, retired);

-- parts: {panel: {product_id, count}, inverter: {product_id}, battery: {product_id, count}, structure: {product_id},
-- earthing: {product_id, pits}, cable: {makes}, box: {makes}}. price: stage 2 of the price, later.
create table if not exists public.quote_kits (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (length(btrim(name)) between 1 and 160),
  system_type text not null check (system_type in ('on_grid', 'hybrid', 'off_grid')),
  system_kw   numeric not null check (system_kw > 0 and system_kw <= 500),
  phase       text check (phase in ('single', 'three')),
  parts       jsonb not null default '{}' check (jsonb_typeof(parts) = 'object'),
  price       numeric check (price >= 0),
  retired     boolean not null default false,
  position    int not null default 0,
  made_by     uuid references public.staff (id),
  made_at     timestamptz not null default now(),
  updated_by  uuid references public.staff (id),
  updated_at  timestamptz not null default now()
);
create index if not exists quote_kits_size on public.quote_kits (system_type, system_kw) where not retired;

-- A part typed in a quote ("waree 580"), as the office decided: same_as a model in the list, left (not added), or
-- added (it became a model). typed is kept in lower case with single spaces.
create table if not exists public.product_aliases (
  id         uuid primary key default gen_random_uuid(),
  category   text not null check (category in ('panel', 'inverter', 'battery', 'structure', 'cable', 'box', 'earthing', 'extra')),
  typed      text not null check (length(typed) between 1 and 120),
  product_id uuid references public.products (id) on delete cascade,
  state      text not null check (state in ('same_as', 'left', 'added')),
  made_by    uuid references public.staff (id),
  made_at    timestamptz not null default now(),
  check (state = 'left' or product_id is not null),
  unique (category, typed)
);

do $do$
declare t text;
begin
  foreach t in array array['product_brands', 'products', 'quote_kits', 'product_aliases'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format('drop policy if exists %I on public.%I', t || '_read', t);
    execute format('create policy %I on public.%I for select to authenticated using (public.current_staff_id() is not null or public.has_right(''view.all''))', t || '_read', t);
    if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
       and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end
$do$;

-- ============================================================ 3. what each category asks
create or replace function private.product_spec(p_category text) returns jsonb
language sql immutable as $$
  select (case p_category
    when 'panel' then '{"watt": {"t": "int", "min": 100, "max": 1000, "required": true},
      "cell": {"t": "enum", "values": ["mono_perc", "topcon", "hjt", "poly", "other"]}, "bifacial": {"t": "bool"}, "dcr": {"t": "bool"},
      "almm": {"t": "bool"}, "spec": {"t": "text", "max": 300}}'
    when 'inverter' then '{"kw": {"t": "num", "min": 0.3, "max": 500, "required": true},
      "type": {"t": "enum", "values": ["on_grid", "hybrid", "off_grid", "micro"], "required": true},
      "phase": {"t": "enum", "values": ["single", "three"], "required": true}, "max_kw": {"t": "num", "min": 0.3, "max": 1000},
      "volt": {"t": "int", "min": 12, "max": 1000}, "monitoring": {"t": "bool"}, "spec": {"t": "text", "max": 300}}'
    when 'battery' then '{"kwh": {"t": "num", "min": 0.1, "max": 500, "required": true},
      "chem": {"t": "enum", "values": ["lithium", "lead_acid"], "required": true}, "volt": {"t": "int", "min": 2, "max": 1000},
      "ah": {"t": "int", "min": 1, "max": 5000}, "model": {"t": "text", "max": 60}, "spec": {"t": "text", "max": 300}}'
    when 'structure' then '{"material": {"t": "enum", "values": ["zam", "hdg", "pregi", "alu", "other"], "required": true},
      "size": {"t": "text", "max": 20}, "width_mm": {"t": "int", "min": 20, "max": 500},
      "mounting": {"t": "enum", "values": ["standard", "elevated"]}, "psg_ok": {"t": "bool"}, "spec": {"t": "text", "max": 300}}'
    when 'cable' then '{"kind": {"t": "enum", "values": ["ac", "dc"], "required": true}, "copper": {"t": "bool"},
      "sqmm": {"t": "num", "min": 1, "max": 400}, "spec": {"t": "text", "max": 300}}'
    when 'box' then '{"box": {"t": "enum", "values": ["acdb", "dcdb", "both"], "required": true}, "surge": {"t": "bool"},
      "phase": {"t": "enum", "values": ["single", "three"]}, "spec": {"t": "text", "max": 300}}'
    when 'earthing' then '{"rod": {"t": "enum", "values": ["gi", "copper"], "required": true},
      "length_m": {"t": "num", "min": 0.5, "max": 10, "required": true}, "spec": {"t": "text", "max": 300}}'
    when 'extra' then '{"unit": {"t": "enum", "values": ["nos", "m", "set"], "required": true}, "spec": {"t": "text", "max": 300}}'
  end)::jsonb
$$;

create or replace function private.product_specs_check(p_category text, p_specs jsonb) returns void
language plpgsql stable security definer set search_path = public as $$
declare
  s jsonb := private.product_spec(p_category);
  k text;
begin
  perform private.need(s is not null, 'invalid_value');
  perform private.need(jsonb_typeof(coalesce(p_specs, '{}')) = 'object', 'invalid_value');
  for k in select jsonb_object_keys(coalesce(p_specs, '{}')) loop
    if not (s ? k) then raise exception 'invalid_value' using detail = 'specs.' || k; end if;
    continue when jsonb_typeof(p_specs->k) = 'null';
    perform private.setting_check('specs.' || k, s->k, p_specs->k);
  end loop;
  for k in select jsonb_object_keys(s) loop
    if coalesce((s->k->>'required')::boolean, false) and jsonb_typeof(coalesce(p_specs->k, 'null')) = 'null' then
      raise exception 'invalid_value' using detail = 'specs.' || k;
    end if;
  end loop;
end $$;

-- The words Arka gives a model when none are typed: "580 W TOPCon bifacial, DCR", "3 kW on-grid, single phase".
create or replace function private.product_label(p_category text, p_specs jsonb) returns text
language sql immutable as $$
  select case p_category
    when 'panel' then (p_specs->>'watt') || ' W'
      || coalesce(' ' || case p_specs->>'cell' when 'mono_perc' then 'Mono PERC' when 'topcon' then 'TOPCon' when 'hjt' then 'HJT'
                                             when 'poly' then 'Poly' end, '')
      || case when (p_specs->>'bifacial')::boolean then ' bifacial' else '' end
      || case when (p_specs->>'dcr')::boolean then ', DCR' when (p_specs->>'dcr')::boolean is false then ', non-DCR' else '' end
    when 'inverter' then trim_scale((p_specs->>'kw')::numeric)::text || ' kW '
      || case p_specs->>'type' when 'on_grid' then 'on-grid' when 'hybrid' then 'hybrid' when 'off_grid' then 'off-grid' else 'micro' end
      || ', ' || (p_specs->>'phase') || ' phase'
    when 'battery' then trim_scale((p_specs->>'kwh')::numeric)::text || ' kWh '
      || case p_specs->>'chem' when 'lithium' then 'lithium (LFP)' else 'tubular lead-acid' end
      || coalesce(', ' || nullif(p_specs->>'model', ''), '')
    when 'structure' then case p_specs->>'material' when 'zam' then 'ZAM coated steel' when 'hdg' then 'Hot-dip galvanised steel (HDG)'
                                                    when 'pregi' then 'Pre-galvanised steel (Pre-GI)' when 'alu' then 'Aluminium rails'
                                                    else 'Structure' end
      || coalesce(', ' || nullif(p_specs->>'size', ''), '')
    when 'cable' then upper(p_specs->>'kind') || ' cable' || case when (p_specs->>'copper')::boolean then ', pure copper' else '' end
    when 'box' then case p_specs->>'box' when 'acdb' then 'ACDB' when 'dcdb' then 'DCDB' else 'ACDB and DCDB' end
      || case when (p_specs->>'surge')::boolean then ', with surge guards' else '' end
    when 'earthing' then case p_specs->>'rod' when 'copper' then 'Copper bonded rod' else 'GI rod' end
      || ', ' || trim_scale((p_specs->>'length_m')::numeric)::text || ' m'
  end
$$;

create or replace function private.typed_norm(p_text text) returns text
language sql immutable as $$
  select nullif(lower(regexp_replace(btrim(coalesce(p_text, '')), '\s+', ' ', 'g')), '')
$$;

-- ============================================================ 4. changing the list
create or replace function private.products_editor() returns uuid
language plpgsql stable security definer set search_path = public as $$
declare me uuid := public.current_staff_id();
begin
  perform private.need(me is not null, 'not_staff');
  perform private.need(private.can(me, 'products.edit'), 'not_allowed');
  return me;
end $$;

-- A make, new (p_brand null: category and name a must) or changed. p_data: category, name, why, warranty_years,
-- power_years, position. name_taken when the category has that name already.
create or replace function public.product_brand_save(p_brand uuid, p_data jsonb) returns public.product_brands
language plpgsql security definer set search_path = public as $$
declare
  me uuid := private.products_editor();
  d  jsonb := coalesce(p_data, '{}');
  b  public.product_brands%rowtype;
begin
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  if p_brand is null then
    perform private.need(nullif(btrim(d->>'name'), '') is not null, 'name_required');
    perform private.need(not exists (select 1 from public.product_brands x where x.category = d->>'category'
                                      and lower(btrim(x.name)) = lower(btrim(d->>'name'))), 'name_taken');
    insert into public.product_brands (category, name, why, warranty_years, power_years, position, made_by, updated_by)
    values (d->>'category', btrim(d->>'name'), nullif(btrim(d->>'why'), ''), (d->>'warranty_years')::numeric, (d->>'power_years')::numeric,
            coalesce((d->>'position')::int, (select coalesce(max(position), 0) + 1 from public.product_brands where category = d->>'category')),
            me, me)
    returning * into b;
  else
    select * into b from public.product_brands where id = p_brand for update;
    if not found then raise exception 'not_found'; end if;
    perform private.need(not (d ? 'category') or d->>'category' = b.category, 'invalid_value');
    if d ? 'name' then
      perform private.need(nullif(btrim(d->>'name'), '') is not null, 'name_required');
      perform private.need(not exists (select 1 from public.product_brands x where x.category = b.category and x.id <> b.id
                                        and lower(btrim(x.name)) = lower(btrim(d->>'name'))), 'name_taken');
    end if;
    update public.product_brands set
      name = case when d ? 'name' then btrim(d->>'name') else name end,
      why = case when d ? 'why' then nullif(btrim(d->>'why'), '') else why end,
      warranty_years = case when d ? 'warranty_years' then (d->>'warranty_years')::numeric else warranty_years end,
      power_years = case when d ? 'power_years' then (d->>'power_years')::numeric else power_years end,
      position = coalesce((d->>'position')::int, position),
      updated_by = me, updated_at = now()
     where id = b.id returning * into b;
  end if;
  return b;
end $$;

-- A model, new (p_product null: brand_id a must) or changed. p_data: brand_id, label (Arka makes one from the
-- specs when it is empty), specs, warranty_years, power_years (null: the make's), position.
create or replace function public.product_save(p_product uuid, p_data jsonb) returns public.products
language plpgsql security definer set search_path = public as $$
declare
  me      uuid := private.products_editor();
  d       jsonb := coalesce(p_data, '{}');
  b       public.product_brands%rowtype;
  p       public.products%rowtype;
  v_specs jsonb;
  v_label text;
begin
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  if p_product is not null then
    select * into p from public.products where id = p_product for update;
    if not found then raise exception 'not_found'; end if;
  end if;
  select * into b from public.product_brands where id = coalesce((d->>'brand_id')::uuid, p.brand_id);
  if not found then raise exception 'not_found'; end if;
  perform private.need(p_product is null or b.category = p.category, 'invalid_value');
  v_specs := case when d ? 'specs' then coalesce(d->'specs', '{}') else coalesce(p.specs, '{}') end;
  perform private.product_specs_check(b.category, v_specs);
  v_label := coalesce(nullif(btrim(d->>'label'), ''), case when p_product is not null and not (d ? 'label') then p.label end,
                      private.product_label(b.category, v_specs));
  perform private.need(v_label is not null, 'label_required');
  perform private.need(not exists (select 1 from public.products x where x.brand_id = b.id and x.id is distinct from p_product
                                    and lower(btrim(x.label)) = lower(btrim(v_label))), 'name_taken');
  if p_product is null then
    insert into public.products (brand_id, category, label, specs, warranty_years, power_years, position, made_by, updated_by)
    values (b.id, b.category, v_label, v_specs, (d->>'warranty_years')::numeric, (d->>'power_years')::numeric,
            coalesce((d->>'position')::int, (select coalesce(max(position), 0) + 1 from public.products where brand_id = b.id)), me, me)
    returning * into p;
  else
    update public.products set brand_id = b.id, label = v_label, specs = v_specs,
      warranty_years = case when d ? 'warranty_years' then (d->>'warranty_years')::numeric else warranty_years end,
      power_years = case when d ? 'power_years' then (d->>'power_years')::numeric else power_years end,
      position = coalesce((d->>'position')::int, position), updated_by = me, updated_at = now()
     where id = p.id returning * into p;
  end if;
  return p;
end $$;

-- Many models at once (Paste a list, and Add to our list from a quote): p_rows [{category, brand, label, specs,
-- warranty_years, power_years, typed}]. A make not in the list is added; a model already there is skipped; typed
-- (what was typed in quotes) is marked added. Returns {added, brands, skipped}.
create or replace function public.products_add(p_rows jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  me        uuid := private.products_editor();
  r         jsonb;
  b         public.product_brands%rowtype;
  p         public.products%rowtype;
  v_cat     text;
  v_label   text;
  v_specs   jsonb;
  n_add     int := 0;
  n_brand   int := 0;
  n_skip    int := 0;
begin
  perform private.need(jsonb_typeof(p_rows) = 'array' and jsonb_array_length(p_rows) between 1 and 500, 'invalid_value');
  for r in select x from jsonb_array_elements(p_rows) x loop
    v_cat := r->>'category';
    perform private.need(private.product_spec(v_cat) is not null, 'invalid_value');
    perform private.need(nullif(btrim(r->>'brand'), '') is not null, 'name_required');
    v_specs := coalesce(r->'specs', '{}');
    perform private.product_specs_check(v_cat, v_specs);
    select * into b from public.product_brands where category = v_cat and lower(btrim(name)) = lower(btrim(r->>'brand'));
    if not found then
      insert into public.product_brands (category, name, position, made_by, updated_by)
      values (v_cat, btrim(r->>'brand'), (select coalesce(max(position), 0) + 1 from public.product_brands where category = v_cat), me, me)
      returning * into b;
      n_brand := n_brand + 1;
    end if;
    v_label := coalesce(nullif(btrim(r->>'label'), ''), private.product_label(v_cat, v_specs));
    perform private.need(v_label is not null, 'label_required');
    select * into p from public.products where brand_id = b.id and lower(btrim(label)) = lower(btrim(v_label));
    if found then
      n_skip := n_skip + 1;
    else
      insert into public.products (brand_id, category, label, specs, warranty_years, power_years, position, made_by, updated_by)
      values (b.id, v_cat, v_label, v_specs, (r->>'warranty_years')::numeric, (r->>'power_years')::numeric,
              (select coalesce(max(position), 0) + 1 from public.products where brand_id = b.id), me, me)
      returning * into p;
      n_add := n_add + 1;
    end if;
    if private.typed_norm(r->>'typed') is not null then
      insert into public.product_aliases (category, typed, product_id, state, made_by)
      values (v_cat, private.typed_norm(r->>'typed'), p.id, 'added', me)
      on conflict (category, typed) do update set product_id = excluded.product_id, state = 'added', made_by = me, made_at = now();
    end if;
  end loop;
  return jsonb_build_object('added', n_add, 'brands', n_brand, 'skipped', n_skip);
end $$;

-- Retire (or bring back) a make, a model or a kit: p_kind brand, product or kit. A retired default stops being
-- the default.
create or replace function public.product_retire(p_kind text, p_id uuid, p_retired boolean default true) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := private.products_editor();
begin
  perform private.need(p_kind in ('brand', 'product', 'kit'), 'invalid_value');
  if p_kind = 'brand' then
    update public.product_brands set retired = coalesce(p_retired, true), is_default = is_default and not coalesce(p_retired, true),
           updated_by = me, updated_at = now() where id = p_id;
  elsif p_kind = 'product' then
    update public.products set retired = coalesce(p_retired, true), is_default = is_default and not coalesce(p_retired, true),
           updated_by = me, updated_at = now() where id = p_id;
  else
    update public.quote_kits set retired = coalesce(p_retired, true), updated_by = me, updated_at = now() where id = p_id;
  end if;
  if not found then raise exception 'not_found'; end if;
end $$;

-- The default make of a category (Deye for inverters), or the default model of a category: one at a time.
create or replace function public.product_default(p_kind text, p_id uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  me    uuid := private.products_editor();
  v_cat text;
begin
  perform private.need(p_kind in ('brand', 'product'), 'invalid_value');
  if p_kind = 'brand' then
    select category into v_cat from public.product_brands where id = p_id and not retired;
    if not found then raise exception 'not_found'; end if;
    update public.product_brands set is_default = false, updated_by = me, updated_at = now() where category = v_cat and is_default and id <> p_id;
    update public.product_brands set is_default = true, updated_by = me, updated_at = now() where id = p_id;
  else
    select category into v_cat from public.products where id = p_id and not retired;
    if not found then raise exception 'not_found'; end if;
    update public.products set is_default = false, updated_by = me, updated_at = now() where category = v_cat and is_default and id <> p_id;
    update public.products set is_default = true, updated_by = me, updated_at = now() where id = p_id;
  end if;
end $$;

-- The name Arka gives a kit: "3 kW on-grid: Waaree 580 W x 6, Deye 3 kW".
create or replace function private.kit_name(p_type text, p_kw numeric, p_parts jsonb) returns text
language sql stable security definer set search_path = public as $$
  select trim_scale(p_kw)::text || ' kW ' || case p_type when 'on_grid' then 'on-grid' when 'hybrid' then 'hybrid' else 'off-grid' end
    || coalesce(': ' || nullif(concat_ws(', ',
         (select b.name || ' ' || (p.specs->>'watt') || ' W x ' || coalesce(p_parts->'panel'->>'count', '1')
            from public.products p join public.product_brands b on b.id = p.brand_id where p.id = (p_parts->'panel'->>'product_id')::uuid),
         (select b.name || ' ' || trim_scale((p.specs->>'kw')::numeric)::text || ' kW'
            from public.products p join public.product_brands b on b.id = p.brand_id where p.id = (p_parts->'inverter'->>'product_id')::uuid),
         (select b.name || ' ' || trim_scale((p.specs->>'kwh')::numeric * coalesce((p_parts->'battery'->>'count')::numeric, 1))::text || ' kWh'
            from public.products p join public.product_brands b on b.id = p.brand_id where p.id = (p_parts->'battery'->>'product_id')::uuid)), ''), '')
$$;

-- A kit, new (p_kit null) or changed. p_data: name (Arka makes one when empty), system_type, system_kw, phase,
-- parts, position. Each part's product must be in the list and of that part's category.
create or replace function public.quote_kit_save(p_kit uuid, p_data jsonb) returns public.quote_kits
language plpgsql security definer set search_path = public as $$
declare
  me      uuid := private.products_editor();
  d       jsonb := coalesce(p_data, '{}');
  k       public.quote_kits%rowtype;
  v_parts jsonb;
  v_part  text;
  v_type  text;
  v_kw    numeric;
begin
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  if p_kit is not null then
    select * into k from public.quote_kits where id = p_kit for update;
    if not found then raise exception 'not_found'; end if;
  end if;
  v_parts := case when d ? 'parts' then coalesce(d->'parts', '{}') else coalesce(k.parts, '{}') end;
  v_type := coalesce(d->>'system_type', k.system_type);
  v_kw := coalesce((d->>'system_kw')::numeric, k.system_kw);
  perform private.need(jsonb_typeof(v_parts) = 'object', 'invalid_value');
  perform private.need(v_type in ('on_grid', 'hybrid', 'off_grid') and v_kw > 0, 'invalid_value');
  foreach v_part in array array['panel', 'inverter', 'battery', 'structure', 'earthing'] loop
    continue when v_parts->v_part->>'product_id' is null;
    perform private.need(exists (select 1 from public.products p where p.id = (v_parts->v_part->>'product_id')::uuid and p.category = v_part),
                         'invalid_value');
  end loop;
  if p_kit is null then
    insert into public.quote_kits (name, system_type, system_kw, phase, parts, position, made_by, updated_by)
    values (coalesce(nullif(btrim(d->>'name'), ''), private.kit_name(v_type, v_kw, v_parts)), v_type, v_kw, nullif(d->>'phase', ''), v_parts,
            coalesce((d->>'position')::int, (select coalesce(max(position), 0) + 1 from public.quote_kits)), me, me)
    returning * into k;
  else
    update public.quote_kits set
      name = coalesce(nullif(btrim(d->>'name'), ''), case when d ? 'name' or d ? 'parts' or d ? 'system_kw' or d ? 'system_type'
                                                          then private.kit_name(v_type, v_kw, v_parts) else name end),
      system_type = v_type, system_kw = v_kw, phase = case when d ? 'phase' then nullif(d->>'phase', '') else phase end,
      parts = v_parts, position = coalesce((d->>'position')::int, position), updated_by = me, updated_at = now()
     where id = k.id returning * into k;
  end if;
  return k;
end $$;

-- What the office decided about a part typed in quotes: same_as a model (p_product), or left out of the list.
create or replace function public.product_alias_set(p_category text, p_typed text, p_state text, p_product uuid default null)
returns public.product_aliases
language plpgsql security definer set search_path = public as $$
declare
  me uuid := private.products_editor();
  a  public.product_aliases%rowtype;
begin
  perform private.need(private.typed_norm(p_typed) is not null and p_state in ('same_as', 'left'), 'invalid_value');
  perform private.need(p_state = 'left' or exists (select 1 from public.products where id = p_product and category = p_category), 'invalid_value');
  insert into public.product_aliases (category, typed, product_id, state, made_by)
  values (p_category, private.typed_norm(p_typed), case when p_state = 'same_as' then p_product end, p_state, me)
  on conflict (category, typed) do update set product_id = excluded.product_id, state = excluded.state, made_by = me, made_at = now()
  returning * into a;
  return a;
end $$;

-- ============================================================ 5. the starting list (Quote Maker v2.11 and Bharat's rules)
insert into public.product_brands (category, name, why, warranty_years, power_years, is_default, position) values
  ('panel', 'Waaree', 'India''s largest panel maker', 12, 30, true, 1),
  ('panel', 'Adani', null, 12, 30, false, 2),
  ('panel', 'Premier Energies', null, 12, 30, false, 3),
  ('panel', 'UTL', null, 12, 30, false, 4),
  ('panel', 'Reliance', null, 15, 30, false, 5),
  ('panel', 'Avaada', null, 12, 30, false, 6),
  ('inverter', 'Deye', 'Our first choice in inverters', 5, null, true, 1),
  ('inverter', 'Havells', null, 10, null, false, 2),
  ('inverter', 'Luminous', null, 10, null, false, 3),
  ('inverter', 'Polycab', null, 8, null, false, 4),
  ('inverter', 'V-TAC', null, null, null, false, 11),
  ('battery', 'Deye', null, 10, null, true, 1),
  ('battery', 'V-TAC', null, null, null, false, 2),
  ('battery', 'Cellcronic', null, null, null, false, 3),
  ('battery', 'Flowatt', null, null, null, false, 4),
  ('battery', 'Luminous', null, null, null, false, 5),
  ('battery', 'Exide', null, null, null, false, 6),
  ('battery', 'Livguard', null, null, null, false, 7),
  ('structure', 'ST Green', null, null, null, true, 1),
  ('cable', 'Havells', null, null, null, true, 1),
  ('cable', 'Polycab', null, null, null, false, 2),
  ('box', 'Havells', null, null, null, true, 1),
  ('box', 'Waaree', null, null, null, false, 2),
  ('earthing', 'ST Green', null, null, null, true, 1),
  ('extra', 'ST Green', null, null, null, true, 1);

insert into public.products (brand_id, category, label, specs, warranty_years, power_years, is_default, position, retired)
select b.id, v.category, v.label, v.specs::jsonb, v.w, v.pw, v.dflt, v.pos, v.retired
  from (values
    ('panel', 'Waaree', '550 W Mono PERC bifacial, DCR', '{"watt": 550, "cell": "mono_perc", "bifacial": true, "dcr": true, "spec": "550 Wp Mono PERC bifacial, 144 half-cut cells, dual glass"}', null::numeric, null::numeric, false, 1, false),
    ('panel', 'Waaree', '580 W TOPCon bifacial, DCR', '{"watt": 580, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "580 Wp Elite series (BiN-08-580) N-type TOPCon bifacial, 144 half-cut cells, dual glass"}', null::numeric, null::numeric, true, 2, false),
    ('panel', 'Waaree', '605 W TOPCon bifacial, DCR', '{"watt": 605, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "605 Wp Elite R series (BiN-21-605) N-type TOPCon bifacial, 132 G12R cells, dual glass"}', null::numeric, null::numeric, false, 3, false),
    ('panel', 'Waaree', '615 W TOPCon bifacial, DCR', '{"watt": 615, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "615 Wp Elite R series (BiN-21-615) N-type TOPCon bifacial, 132 G12R cells, dual glass"}', null::numeric, null::numeric, false, 4, false),
    ('panel', 'Adani', '620 W TOPCon bifacial, DCR', '{"watt": 620, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "620 Wp ELAN SHINE N-type TOPCon bifacial, 132 half-cut G12R cells, dual glass"}', null::numeric, null::numeric, false, 1, false),
    ('panel', 'Adani', '625 W TOPCon bifacial, DCR', '{"watt": 625, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "625 Wp ELAN SHINE N-type TOPCon bifacial, 132 half-cut G12R cells, dual glass"}', null::numeric, null::numeric, false, 2, false),
    ('panel', 'Adani', '630 W TOPCon bifacial, DCR', '{"watt": 630, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "630 Wp ELAN SHINE N-type TOPCon bifacial, 132 half-cut G12R cells, dual glass"}', null::numeric, null::numeric, false, 3, false),
    ('panel', 'Premier Energies', '580 W TOPCon bifacial, DCR', '{"watt": 580, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "580 Wp N-type TOPCon bifacial, 144 half-cut cells, glass and transparent backsheet"}', null::numeric, null::numeric, false, 1, false),
    ('panel', 'Premier Energies', '590 W TOPCon bifacial, DCR', '{"watt": 590, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "590 Wp N-type TOPCon bifacial, 144 half-cut cells, glass and transparent backsheet"}', null::numeric, null::numeric, false, 2, false),
    ('panel', 'Premier Energies', '620 W TOPCon bifacial, DCR', '{"watt": 620, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "620 Wp N-type TOPCon bifacial, 132 half-cut G12R cells"}', null::numeric, null::numeric, false, 3, false),
    ('panel', 'Premier Energies', '625 W TOPCon bifacial, DCR', '{"watt": 625, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "625 Wp NeoBlack all-black N-type TOPCon bifacial, 132 half-cut G12R cells, dual glass"}', null::numeric, null::numeric, false, 4, false),
    ('panel', 'UTL', '600 W TOPCon bifacial, DCR', '{"watt": 600, "cell": "topcon", "bifacial": true, "dcr": true, "spec": "600 Wp N-type TOPCon bifacial, dual glass"}', null::numeric, null::numeric, false, 1, false),
    ('panel', 'Reliance', '710 W HJT bifacial, DCR', '{"watt": 710, "cell": "hjt", "bifacial": true, "dcr": true, "spec": "710 Wp RNE Pro-L series N-type HJT bifacial, 132 half-cut G12 cells, dual glass"}', null::numeric, null::numeric, false, 1, false),
    ('panel', 'Avaada', '720 W TOPCon bifacial, non-DCR', '{"watt": 720, "cell": "topcon", "bifacial": true, "dcr": false, "spec": "720 Wp Enlume G12 series (AVN66G12G) N-type TOPCon bifacial, 132 half-cut cells, dual glass"}', null::numeric, null::numeric, false, 1, false),
    ('inverter', 'Deye', '2 kW on-grid, single phase', '{"kw": 2, "type": "on_grid", "phase": "single", "max_kw": 2.6}', null::numeric, null::numeric, false, 1, false),
    ('inverter', 'Deye', '3 kW on-grid, single phase', '{"kw": 3, "type": "on_grid", "phase": "single", "max_kw": 3.9}', null::numeric, null::numeric, false, 2, false),
    ('inverter', 'Deye', '3.6 kW on-grid, single phase', '{"kw": 3.6, "type": "on_grid", "phase": "single", "max_kw": 4.68}', null::numeric, null::numeric, false, 3, false),
    ('inverter', 'Deye', '4 kW on-grid, single phase', '{"kw": 4, "type": "on_grid", "phase": "single", "max_kw": 5.2}', null::numeric, null::numeric, false, 4, false),
    ('inverter', 'Deye', '5 kW on-grid, single phase', '{"kw": 5, "type": "on_grid", "phase": "single", "max_kw": 6.5}', null::numeric, null::numeric, false, 5, false),
    ('inverter', 'Deye', '6 kW on-grid, single phase', '{"kw": 6, "type": "on_grid", "phase": "single", "max_kw": 7.8}', null::numeric, null::numeric, false, 6, false),
    ('inverter', 'Deye', '5 kW on-grid, three phase', '{"kw": 5, "type": "on_grid", "phase": "three", "max_kw": 6.5}', null::numeric, null::numeric, false, 7, false),
    ('inverter', 'Deye', '6 kW on-grid, three phase', '{"kw": 6, "type": "on_grid", "phase": "three", "max_kw": 7.8}', null::numeric, null::numeric, false, 8, false),
    ('inverter', 'Deye', '8 kW on-grid, three phase', '{"kw": 8, "type": "on_grid", "phase": "three", "max_kw": 10.4}', null::numeric, null::numeric, false, 9, false),
    ('inverter', 'Deye', '10 kW on-grid, three phase', '{"kw": 10, "type": "on_grid", "phase": "three", "max_kw": 13.0}', null::numeric, null::numeric, false, 10, false),
    ('inverter', 'Deye', '12 kW on-grid, three phase', '{"kw": 12, "type": "on_grid", "phase": "three", "max_kw": 15.6}', null::numeric, null::numeric, false, 11, false),
    ('inverter', 'Deye', '15 kW on-grid, three phase', '{"kw": 15, "type": "on_grid", "phase": "three", "max_kw": 19.5}', null::numeric, null::numeric, false, 12, false),
    ('inverter', 'Deye', '20 kW on-grid, three phase', '{"kw": 20, "type": "on_grid", "phase": "three", "max_kw": 26.0}', null::numeric, null::numeric, false, 13, false),
    ('inverter', 'Deye', '25 kW on-grid, three phase', '{"kw": 25, "type": "on_grid", "phase": "three", "max_kw": 32.5}', null::numeric, null::numeric, false, 14, false),
    ('inverter', 'Deye', '30 kW on-grid, three phase', '{"kw": 30, "type": "on_grid", "phase": "three", "max_kw": 39.0}', null::numeric, null::numeric, false, 15, false),
    ('inverter', 'Havells', '1 kW on-grid, single phase', '{"kw": 1, "type": "on_grid", "phase": "single", "max_kw": 1.1}', null::numeric, null::numeric, false, 1, false),
    ('inverter', 'Havells', '2 kW on-grid, single phase', '{"kw": 2, "type": "on_grid", "phase": "single", "max_kw": 2.2}', null::numeric, null::numeric, false, 2, false),
    ('inverter', 'Havells', '3 kW on-grid, single phase', '{"kw": 3, "type": "on_grid", "phase": "single", "max_kw": 3.3}', null::numeric, null::numeric, false, 3, false),
    ('inverter', 'Havells', '4 kW on-grid, single phase', '{"kw": 4, "type": "on_grid", "phase": "single", "max_kw": 4.4}', null::numeric, null::numeric, false, 4, true),
    ('inverter', 'Havells', '5 kW on-grid, single phase', '{"kw": 5, "type": "on_grid", "phase": "single", "max_kw": 5.5}', null::numeric, null::numeric, false, 5, true),
    ('inverter', 'Havells', '6 kW on-grid, single phase', '{"kw": 6, "type": "on_grid", "phase": "single", "max_kw": 6.6}', null::numeric, null::numeric, false, 6, true),
    ('inverter', 'Havells', '5 kW on-grid, three phase', '{"kw": 5, "type": "on_grid", "phase": "three", "max_kw": 5.5}', null::numeric, null::numeric, false, 7, false),
    ('inverter', 'Havells', '6 kW on-grid, three phase', '{"kw": 6, "type": "on_grid", "phase": "three", "max_kw": 6.6}', null::numeric, null::numeric, false, 8, false),
    ('inverter', 'Havells', '8 kW on-grid, three phase', '{"kw": 8, "type": "on_grid", "phase": "three", "max_kw": 8.8}', null::numeric, null::numeric, false, 9, true),
    ('inverter', 'Havells', '10 kW on-grid, three phase', '{"kw": 10, "type": "on_grid", "phase": "three", "max_kw": 11}', null::numeric, null::numeric, false, 10, false),
    ('inverter', 'Havells', '12 kW on-grid, three phase', '{"kw": 12, "type": "on_grid", "phase": "three", "max_kw": 13.2}', null::numeric, null::numeric, false, 11, true),
    ('inverter', 'Havells', '15 kW on-grid, three phase', '{"kw": 15, "type": "on_grid", "phase": "three", "max_kw": 16.5}', null::numeric, null::numeric, false, 12, true),
    ('inverter', 'Havells', '20 kW on-grid, three phase', '{"kw": 20, "type": "on_grid", "phase": "three", "max_kw": 22}', null::numeric, null::numeric, false, 13, false),
    ('inverter', 'Havells', '25 kW on-grid, three phase', '{"kw": 25, "type": "on_grid", "phase": "three", "max_kw": 27.5}', null::numeric, null::numeric, false, 14, false),
    ('inverter', 'Havells', '30 kW on-grid, three phase', '{"kw": 30, "type": "on_grid", "phase": "three", "max_kw": 33}', null::numeric, null::numeric, false, 15, false),
    ('inverter', 'Havells', '40 kW on-grid, three phase', '{"kw": 40, "type": "on_grid", "phase": "three", "max_kw": 44}', null::numeric, null::numeric, false, 16, true),
    ('inverter', 'Havells', '50 kW on-grid, three phase', '{"kw": 50, "type": "on_grid", "phase": "three", "max_kw": 55}', null::numeric, null::numeric, false, 17, false),
    ('inverter', 'Luminous', '1 kW on-grid, single phase', '{"kw": 1, "type": "on_grid", "phase": "single", "max_kw": 1.5}', null::numeric, null::numeric, false, 1, true),
    ('inverter', 'Luminous', '2 kW on-grid, single phase', '{"kw": 2, "type": "on_grid", "phase": "single", "max_kw": 3}', null::numeric, null::numeric, false, 2, false),
    ('inverter', 'Luminous', '3 kW on-grid, single phase', '{"kw": 3, "type": "on_grid", "phase": "single", "max_kw": 4.5}', null::numeric, null::numeric, false, 3, false),
    ('inverter', 'Luminous', '4 kW on-grid, single phase', '{"kw": 4, "type": "on_grid", "phase": "single", "max_kw": 6}', null::numeric, null::numeric, false, 4, false),
    ('inverter', 'Luminous', '5 kW on-grid, single phase', '{"kw": 5, "type": "on_grid", "phase": "single", "max_kw": 7.5}', null::numeric, null::numeric, false, 5, false),
    ('inverter', 'Luminous', '6 kW on-grid, single phase', '{"kw": 6, "type": "on_grid", "phase": "single", "max_kw": 9}', null::numeric, null::numeric, false, 6, false),
    ('inverter', 'Luminous', '5 kW on-grid, three phase', '{"kw": 5, "type": "on_grid", "phase": "three", "max_kw": 7.5}', null::numeric, null::numeric, false, 7, false),
    ('inverter', 'Luminous', '6 kW on-grid, three phase', '{"kw": 6, "type": "on_grid", "phase": "three", "max_kw": 9}', null::numeric, null::numeric, false, 8, false),
    ('inverter', 'Luminous', '8 kW on-grid, three phase', '{"kw": 8, "type": "on_grid", "phase": "three", "max_kw": 12}', null::numeric, null::numeric, false, 9, false),
    ('inverter', 'Luminous', '10 kW on-grid, three phase', '{"kw": 10, "type": "on_grid", "phase": "three", "max_kw": 15}', null::numeric, null::numeric, false, 10, false),
    ('inverter', 'Luminous', '12 kW on-grid, three phase', '{"kw": 12, "type": "on_grid", "phase": "three", "max_kw": 18}', null::numeric, null::numeric, false, 11, false),
    ('inverter', 'Luminous', '15 kW on-grid, three phase', '{"kw": 15, "type": "on_grid", "phase": "three", "max_kw": 22.5}', null::numeric, null::numeric, false, 12, false),
    ('inverter', 'Luminous', '20 kW on-grid, three phase', '{"kw": 20, "type": "on_grid", "phase": "three", "max_kw": 30}', null::numeric, null::numeric, false, 13, false),
    ('inverter', 'Luminous', '25 kW on-grid, three phase', '{"kw": 25, "type": "on_grid", "phase": "three", "max_kw": 37.5}', null::numeric, null::numeric, false, 14, false),
    ('inverter', 'Luminous', '30 kW on-grid, three phase', '{"kw": 30, "type": "on_grid", "phase": "three", "max_kw": 45}', null::numeric, null::numeric, false, 15, false),
    ('inverter', 'Luminous', '40 kW on-grid, three phase', '{"kw": 40, "type": "on_grid", "phase": "three", "max_kw": 60}', null::numeric, null::numeric, false, 16, false),
    ('inverter', 'Luminous', '50 kW on-grid, three phase', '{"kw": 50, "type": "on_grid", "phase": "three", "max_kw": 75}', null::numeric, null::numeric, false, 17, false),
    ('inverter', 'Polycab', '1 kW on-grid, single phase', '{"kw": 1, "type": "on_grid", "phase": "single", "max_kw": 1.5}', null::numeric, null::numeric, false, 1, false),
    ('inverter', 'Polycab', '2 kW on-grid, single phase', '{"kw": 2, "type": "on_grid", "phase": "single", "max_kw": 3}', null::numeric, null::numeric, false, 2, false),
    ('inverter', 'Polycab', '3 kW on-grid, single phase', '{"kw": 3, "type": "on_grid", "phase": "single", "max_kw": 4.5}', null::numeric, null::numeric, false, 3, false),
    ('inverter', 'Polycab', '3.6 kW on-grid, single phase', '{"kw": 3.6, "type": "on_grid", "phase": "single", "max_kw": 5.4}', null::numeric, null::numeric, false, 4, false),
    ('inverter', 'Polycab', '4 kW on-grid, single phase', '{"kw": 4, "type": "on_grid", "phase": "single", "max_kw": 6}', null::numeric, null::numeric, false, 5, false),
    ('inverter', 'Polycab', '5 kW on-grid, single phase', '{"kw": 5, "type": "on_grid", "phase": "single", "max_kw": 7.5}', null::numeric, null::numeric, false, 6, false),
    ('inverter', 'Polycab', '6 kW on-grid, single phase', '{"kw": 6, "type": "on_grid", "phase": "single", "max_kw": 9}', null::numeric, null::numeric, false, 7, false),
    ('inverter', 'Polycab', '5 kW on-grid, three phase', '{"kw": 5, "type": "on_grid", "phase": "three", "max_kw": 7.5}', null::numeric, null::numeric, false, 8, false),
    ('inverter', 'Polycab', '6 kW on-grid, three phase', '{"kw": 6, "type": "on_grid", "phase": "three", "max_kw": 9}', null::numeric, null::numeric, false, 9, false),
    ('inverter', 'Polycab', '8 kW on-grid, three phase', '{"kw": 8, "type": "on_grid", "phase": "three", "max_kw": 12}', null::numeric, null::numeric, false, 10, false),
    ('inverter', 'Polycab', '10 kW on-grid, three phase', '{"kw": 10, "type": "on_grid", "phase": "three", "max_kw": 15}', null::numeric, null::numeric, false, 11, false),
    ('inverter', 'Polycab', '12 kW on-grid, three phase', '{"kw": 12, "type": "on_grid", "phase": "three", "max_kw": 18}', null::numeric, null::numeric, false, 12, false),
    ('inverter', 'Polycab', '15 kW on-grid, three phase', '{"kw": 15, "type": "on_grid", "phase": "three", "max_kw": 22.5}', null::numeric, null::numeric, false, 13, false),
    ('inverter', 'Polycab', '20 kW on-grid, three phase', '{"kw": 20, "type": "on_grid", "phase": "three", "max_kw": 30}', null::numeric, null::numeric, false, 14, false),
    ('inverter', 'Polycab', '25 kW on-grid, three phase', '{"kw": 25, "type": "on_grid", "phase": "three", "max_kw": 37.5}', null::numeric, null::numeric, false, 15, false),
    ('inverter', 'Polycab', '30 kW on-grid, three phase', '{"kw": 30, "type": "on_grid", "phase": "three", "max_kw": 45}', null::numeric, null::numeric, false, 16, false),
    ('inverter', 'Polycab', '40 kW on-grid, three phase', '{"kw": 40, "type": "on_grid", "phase": "three", "max_kw": 60}', null::numeric, null::numeric, false, 17, false),
    ('inverter', 'Polycab', '50 kW on-grid, three phase', '{"kw": 50, "type": "on_grid", "phase": "three", "max_kw": 75}', null::numeric, null::numeric, false, 18, false),
    ('inverter', 'Deye', '3 kW hybrid, single phase', '{"kw": 3, "type": "hybrid", "phase": "single", "max_kw": 3.9, "volt": 48}', null::numeric, null::numeric, false, 16, false),
    ('inverter', 'Deye', '3.6 kW hybrid, single phase', '{"kw": 3.6, "type": "hybrid", "phase": "single", "max_kw": 4.68, "volt": 48}', null::numeric, null::numeric, false, 17, false),
    ('inverter', 'Deye', '5 kW hybrid, single phase', '{"kw": 5, "type": "hybrid", "phase": "single", "max_kw": 6.5, "volt": 48}', null::numeric, null::numeric, false, 18, false),
    ('inverter', 'Deye', '6 kW hybrid, single phase', '{"kw": 6, "type": "hybrid", "phase": "single", "max_kw": 7.8, "volt": 48}', null::numeric, null::numeric, false, 19, false),
    ('inverter', 'Deye', '8 kW hybrid, single phase', '{"kw": 8, "type": "hybrid", "phase": "single", "max_kw": 10.4, "volt": 48}', null::numeric, null::numeric, false, 20, false),
    ('inverter', 'Deye', '5 kW hybrid, three phase', '{"kw": 5, "type": "hybrid", "phase": "three", "max_kw": 6.5, "volt": 48}', null::numeric, null::numeric, false, 21, false),
    ('inverter', 'Deye', '6 kW hybrid, three phase', '{"kw": 6, "type": "hybrid", "phase": "three", "max_kw": 7.8, "volt": 48}', null::numeric, null::numeric, false, 22, false),
    ('inverter', 'Deye', '8 kW hybrid, three phase', '{"kw": 8, "type": "hybrid", "phase": "three", "max_kw": 10.4, "volt": 48}', null::numeric, null::numeric, false, 23, false),
    ('inverter', 'Deye', '10 kW hybrid, three phase', '{"kw": 10, "type": "hybrid", "phase": "three", "max_kw": 13, "volt": 48}', null::numeric, null::numeric, false, 24, false),
    ('inverter', 'Deye', '12 kW hybrid, three phase', '{"kw": 12, "type": "hybrid", "phase": "three", "max_kw": 15.6, "volt": 48}', null::numeric, null::numeric, false, 25, false),
    ('inverter', 'V-TAC', '3.6 kW hybrid, single phase', '{"kw": 3.6, "type": "hybrid", "phase": "single", "max_kw": 5.4, "volt": 48}', null::numeric, null::numeric, false, 16, false),
    ('inverter', 'V-TAC', '5 kW hybrid, single phase', '{"kw": 5, "type": "hybrid", "phase": "single", "max_kw": 7.5, "volt": 48}', null::numeric, null::numeric, false, 17, false),
    ('inverter', 'V-TAC', '6 kW hybrid, single phase', '{"kw": 6, "type": "hybrid", "phase": "single", "max_kw": 9, "volt": 48}', null::numeric, null::numeric, false, 18, false),
    ('battery', 'Deye', '5.12 kWh lithium (LFP), 48 V 100 Ah, SE-G5.1 Pro', '{"kwh": 5.12, "chem": "lithium", "volt": 48, "ah": 100, "model": "SE-G5.1 Pro"}', null::numeric, null::numeric, true, 1, false),
    ('battery', 'V-TAC', '5.12 kWh lithium (LFP), 48 V 100 Ah, VT-51201', '{"kwh": 5.12, "chem": "lithium", "volt": 48, "ah": 100, "model": "VT-51201"}', null::numeric, null::numeric, false, 1, false),
    ('battery', 'Cellcronic', '2.56 kWh lithium (LFP), 24 V 100 Ah', '{"kwh": 2.56, "chem": "lithium", "volt": 24, "ah": 100}', null::numeric, null::numeric, false, 1, false),
    ('battery', 'Cellcronic', '5.12 kWh lithium (LFP), 48 V 100 Ah', '{"kwh": 5.12, "chem": "lithium", "volt": 48, "ah": 100}', null::numeric, null::numeric, false, 2, false),
    ('battery', 'Flowatt', '2.56 kWh lithium (LFP), 24 V 100 Ah', '{"kwh": 2.56, "chem": "lithium", "volt": 24, "ah": 100}', null::numeric, null::numeric, false, 1, false),
    ('battery', 'Flowatt', '5.12 kWh lithium (LFP), 48 V 100 Ah', '{"kwh": 5.12, "chem": "lithium", "volt": 48, "ah": 100}', null::numeric, null::numeric, false, 2, false),
    ('battery', 'Luminous', '1.8 kWh tubular lead-acid, 12 V 150 Ah, LPTT 12150H', '{"kwh": 1.8, "chem": "lead_acid", "volt": 12, "ah": 150, "model": "LPTT 12150H"}', 6::numeric, null::numeric, false, 1, false),
    ('battery', 'Luminous', '2.4 kWh tubular lead-acid, 12 V 200 Ah', '{"kwh": 2.4, "chem": "lead_acid", "volt": 12, "ah": 200}', null::numeric, null::numeric, false, 2, false),
    ('battery', 'Exide', '1.8 kWh tubular lead-acid, 12 V 150 Ah', '{"kwh": 1.8, "chem": "lead_acid", "volt": 12, "ah": 150}', null::numeric, null::numeric, false, 1, false),
    ('battery', 'Exide', '2.4 kWh tubular lead-acid, 12 V 200 Ah', '{"kwh": 2.4, "chem": "lead_acid", "volt": 12, "ah": 200}', null::numeric, null::numeric, false, 2, false),
    ('battery', 'Livguard', '1.8 kWh tubular lead-acid, 12 V 150 Ah', '{"kwh": 1.8, "chem": "lead_acid", "volt": 12, "ah": 150}', null::numeric, null::numeric, false, 1, false),
    ('battery', 'Livguard', '2.4 kWh tubular lead-acid, 12 V 200 Ah', '{"kwh": 2.4, "chem": "lead_acid", "volt": 12, "ah": 200}', null::numeric, null::numeric, false, 2, false),
    ('structure', 'ST Green', 'ZAM coated steel, 6-inch', '{"material": "zam", "size": "6-inch", "width_mm": 160, "mounting": "elevated", "psg_ok": true}', 10::numeric, null::numeric, false, 1, false),
    ('structure', 'ST Green', 'Hot-dip galvanised steel (HDG), 6-inch', '{"material": "hdg", "size": "6-inch", "width_mm": 150, "mounting": "elevated", "psg_ok": true}', 10::numeric, null::numeric, true, 2, false),
    ('structure', 'ST Green', 'Hot-dip galvanised steel (HDG), 3-inch', '{"material": "hdg", "size": "3-inch", "mounting": "elevated", "psg_ok": true}', 10::numeric, null::numeric, false, 3, false),
    ('structure', 'ST Green', 'Pre-galvanised steel (Pre-GI), 3-inch', '{"material": "pregi", "size": "3-inch", "mounting": "elevated", "psg_ok": false}', 0::numeric, null::numeric, false, 4, false),
    ('structure', 'ST Green', 'Aluminium rails, for a tin shed or metal roof', '{"material": "alu", "mounting": "standard", "psg_ok": true}', null::numeric, null::numeric, false, 5, false),
    ('cable', 'Havells', 'AC cable, pure copper', '{"kind": "ac", "copper": true}', null::numeric, null::numeric, true, 1, false),
    ('cable', 'Havells', 'DC cable, pure copper', '{"kind": "dc", "copper": true}', null::numeric, null::numeric, false, 2, false),
    ('cable', 'Polycab', 'AC cable, pure copper', '{"kind": "ac", "copper": true}', null::numeric, null::numeric, false, 1, false),
    ('cable', 'Polycab', 'DC cable, pure copper', '{"kind": "dc", "copper": true}', null::numeric, null::numeric, false, 2, false),
    ('box', 'Havells', 'ACDB and DCDB, with surge guards', '{"box": "both", "surge": true}', null::numeric, null::numeric, true, 1, false),
    ('box', 'Waaree', 'ACDB and DCDB, with surge guards', '{"box": "both", "surge": true}', null::numeric, null::numeric, false, 1, false),
    ('earthing', 'ST Green', 'Copper bonded rod, 2 m', '{"rod": "copper", "length_m": 2}', null::numeric, null::numeric, true, 1, false),
    ('earthing', 'ST Green', 'Copper bonded rod, 3 m', '{"rod": "copper", "length_m": 3}', null::numeric, null::numeric, false, 2, false),
    ('earthing', 'ST Green', 'GI rod, 2 m', '{"rod": "gi", "length_m": 2}', null::numeric, null::numeric, false, 3, false),
    ('earthing', 'ST Green', 'GI rod, 3 m', '{"rod": "gi", "length_m": 3}', null::numeric, null::numeric, false, 4, false),
    ('extra', 'ST Green', 'Wi-Fi monitoring stick', '{"unit": "nos"}', null::numeric, null::numeric, false, 1, false),
    ('extra', 'ST Green', 'Extra DC cable', '{"unit": "m"}', null::numeric, null::numeric, false, 2, false),
    ('extra', 'ST Green', 'Extra AC cable', '{"unit": "m"}', null::numeric, null::numeric, false, 3, false),
    ('extra', 'ST Green', 'Raised structure, extra height', '{"unit": "set"}', null::numeric, null::numeric, false, 4, false)
  ) v (category, brand, label, specs, w, pw, dflt, pos, retired)
  join public.product_brands b on b.category = v.category and b.name = v.brand;

-- The starting kits, from the defaults above: Waaree 580 W panels (count by the size), the Deye inverter of the
-- size, type and phase, the HDG structure, 3 copper bonded pits, Havells or Polycab cables, Havells or Waaree
-- boxes; a hybrid with Deye 5.12 kWh lithium batteries. They are a start: Settings, Quote Maker, Kits changes them.
insert into public.quote_kits (name, system_type, system_kw, phase, parts, position)
select private.kit_name(v.t, v.kw, x.parts), v.t, v.kw, v.ph, x.parts, v.pos
  from (values ('on_grid', 2, 'single', 0, 1), ('on_grid', 3, 'single', 0, 2), ('on_grid', 4, 'single', 0, 3), ('on_grid', 5, 'single', 0, 4),
               ('on_grid', 5, 'three', 0, 5), ('on_grid', 6, 'three', 0, 6), ('on_grid', 8, 'three', 0, 7), ('on_grid', 10, 'three', 0, 8),
               ('hybrid', 3, 'single', 1, 9), ('hybrid', 5, 'single', 1, 10), ('hybrid', 5, 'three', 1, 11), ('hybrid', 8, 'three', 2, 12))
       v (t, kw, ph, bat, pos)
  cross join lateral (
    select jsonb_strip_nulls(jsonb_build_object(
             'panel', jsonb_build_object('product_id', pan.id, 'count', ceil(v.kw * 1000.0 / 580)),
             'inverter', jsonb_build_object('product_id', inv.id),
             'battery', case when v.bat > 0 then jsonb_build_object('product_id', bat.id, 'count', v.bat) end,
             'structure', jsonb_build_object('product_id', st.id),
             'earthing', jsonb_build_object('product_id', ea.id, 'pits', 3),
             'cable', '{"makes": ["Havells", "Polycab"]}'::jsonb,
             'box', '{"makes": ["Havells", "Waaree"]}'::jsonb)) as parts
      from public.products pan
      join public.product_brands pb on pb.id = pan.brand_id and pb.name = 'Waaree'
      join public.products inv on inv.category = 'inverter' and inv.specs->>'type' = v.t and (inv.specs->>'kw')::numeric = v.kw
                              and inv.specs->>'phase' = v.ph
      join public.product_brands ib on ib.id = inv.brand_id and ib.name = 'Deye'
      left join public.products bat on bat.category = 'battery' and bat.is_default
      join public.products st on st.category = 'structure' and st.is_default
      join public.products ea on ea.category = 'earthing' and ea.is_default
     where pan.category = 'panel' and (pan.specs->>'watt')::int = 580
  ) x;

-- ============================================================ 6. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('product_brand_save', 'product_save', 'products_add', 'product_retire',
              'product_default', 'quote_kit_save', 'product_alias_set')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end
$do$;
revoke execute on function private.product_spec(text) from public, anon, authenticated;
revoke execute on function private.product_specs_check(text, jsonb) from public, anon, authenticated;
revoke execute on function private.product_label(text, jsonb) from public, anon, authenticated;
revoke execute on function private.typed_norm(text) from public, anon, authenticated;
revoke execute on function private.products_editor() from public, anon, authenticated;
revoke execute on function private.kit_name(text, numeric, jsonb) from public, anon, authenticated;
