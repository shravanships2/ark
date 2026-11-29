-- Build 18 (29 Nov 2026, request R68): the panels and inverters ST Green offers for now, as Bharat listed them.
-- Every other panel and inverter is switched off (retired), never deleted, so a quote that carries one keeps its
-- copy, and Settings, Quote Maker can switch it back on.
--   Panels: Waaree 585, 605 and 615 W DCR; Adani 620 W DCR and 630 W non-DCR; Reliance 710 W non-DCR; Premier
--   Energies 600 and 620 W DCR.
--   Inverters: Deye on-grid and hybrid, as on the distributor's two price lists he sent (models only: prices come
--   later); Havells on-grid from 2 to 5 kW, the sizes its Enviro GTi range comes in.
--   Warranties he gave on 27 Nov: Deye on-grid 10 years up to 10 kW and 8 years above (the price list says the
--   same); the ZAM structure 25 years.
-- The starting kits move to the Waaree 585 W panel, and to an offered Deye inverter where theirs is switched off.

do $do$
declare
  r record;
  v_brand uuid;
  v_id uuid;
  v_claimed uuid[] := '{}';
  v_panel uuid;
  v_inv uuid;
  v_parts jsonb;
begin
  -- 1. switch off every panel and inverter; the lists below switch back on what stays
  update public.products set retired = true, is_default = false, updated_at = now()
   where category in ('panel', 'inverter') and (not retired or is_default);
  update public.product_brands set retired = name not in ('Waaree', 'Adani', 'Premier Energies', 'Reliance'), updated_at = now()
   where category = 'panel';
  update public.product_brands set retired = name not in ('Deye', 'Havells'), updated_at = now()
   where category = 'inverter';

  -- 2. the panels: a model already in the list is updated in place (the kits and quotes that point at it stay)
  for r in select * from (values
      ('Waaree', 585, 'topcon', null::boolean, true, '585 W TOPCon, DCR', '585 Wp N-type TOPCon, DCR', 1),
      ('Waaree', 605, 'topcon', true, true, '605 W TOPCon bifacial, DCR',
       '605 Wp Elite R series (BiN-21-605) N-type TOPCon bifacial, 132 G12R cells, dual glass', 2),
      ('Waaree', 615, 'topcon', true, true, '615 W TOPCon bifacial, DCR',
       '615 Wp Elite R series (BiN-21-615) N-type TOPCon bifacial, 132 G12R cells, dual glass', 3),
      ('Adani', 620, 'topcon', true, true, '620 W TOPCon bifacial, DCR',
       '620 Wp ELAN SHINE N-type TOPCon bifacial, 132 half-cut G12R cells, dual glass', 1),
      ('Adani', 630, 'topcon', true, false, '630 W TOPCon bifacial, non-DCR',
       '630 Wp ELAN SHINE N-type TOPCon bifacial, 132 half-cut G12R cells, dual glass, non-DCR', 2),
      ('Reliance', 710, 'hjt', true, false, '710 W HJT bifacial, non-DCR',
       '710 Wp RNE Pro-L series N-type HJT bifacial, 132 half-cut G12 cells, dual glass, non-DCR', 1),
      ('Premier Energies', 600, 'topcon', null::boolean, true, '600 W TOPCon, DCR', '600 Wp N-type TOPCon, DCR', 1),
      ('Premier Energies', 620, 'topcon', true, true, '620 W TOPCon bifacial, DCR',
       '620 Wp N-type TOPCon bifacial, 132 half-cut G12R cells', 2)
    ) v (brand, watt, cell, bifacial, dcr, label, spec, pos)
  loop
    select id into v_brand from public.product_brands where category = 'panel' and name = r.brand;
    v_id := null;
    select id into v_id from public.products
     where brand_id = v_brand and category = 'panel' and (specs->>'watt')::int = r.watt and not (id = any (v_claimed))
     order by position limit 1;
    if v_id is null then
      insert into public.products (brand_id, category, label, specs, position)
      values (v_brand, 'panel', r.label,
              jsonb_strip_nulls(jsonb_build_object('watt', r.watt, 'cell', r.cell, 'bifacial', r.bifacial, 'dcr', r.dcr, 'spec', r.spec)),
              r.pos)
      returning id into v_id;
    else
      update public.products
         set label = r.label, retired = false, position = r.pos, updated_at = now(),
             specs = jsonb_strip_nulls(jsonb_build_object('watt', r.watt, 'cell', r.cell, 'bifacial', r.bifacial, 'dcr', r.dcr, 'spec', r.spec))
       where id = v_id;
    end if;
    v_claimed := v_claimed || v_id;
  end loop;
  select p.id into v_panel from public.products p join public.product_brands b on b.id = p.brand_id and b.name = 'Waaree'
   where p.category = 'panel' and (p.specs->>'watt')::int = 585;
  update public.products set is_default = true where id = v_panel;

  -- 3. the inverters: Deye from the distributor's lists, Havells from 2 to 5 kW; the main variant of a size
  --    comes first, so it takes the model already in the list
  for r in select * from (values
      -- Deye on-grid (max DC input in kW, the model and its MPPTs as the list gives them)
      ('Deye', 'micro', 'single', 1.0, 1.4, null::int, '1 kW micro inverter, single phase', 'SUN-M100G4, 2 MPPT', 10, 1),
      ('Deye', 'micro', 'single', 2.2, 2.8, null, '2.2 kW micro inverter, single phase', 'SUN-M220G4, 4 MPPT', 10, 2),
      ('Deye', 'on_grid', 'single', 1.5, 2.0, null, '1.5 kW on-grid, single phase', 'SUN-1.5-G03, 1 MPPT', 10, 3),
      ('Deye', 'on_grid', 'single', 2.2, 2.8, null, '2.2 kW on-grid, single phase', 'SUN-2.2-G03, 1 MPPT', 10, 4),
      ('Deye', 'on_grid', 'single', 3, 3.9, null, '3 kW on-grid, single phase', 'SUN-3-G03, 1 MPPT', 10, 5),
      ('Deye', 'on_grid', 'single', 3.3, 4.3, null, '3.3 kW on-grid, single phase', 'SUN-3.3-G03, 1 MPPT', 10, 6),
      ('Deye', 'on_grid', 'single', 4, 5.2, null, '4 kW on-grid, single phase', 'SUN-4-G03, 1 MPPT', 10, 7),
      ('Deye', 'on_grid', 'single', 5, 6.2, null, '5 kW on-grid, single phase', 'SUN-5-G03, 1 MPPT', 10, 8),
      ('Deye', 'on_grid', 'single', 6, 7.5, null, '6 kW on-grid, single phase', 'SUN-6-G03, 1 MPPT', 10, 10),
      ('Deye', 'on_grid', 'single', 5, 6.2, null, '5 kW on-grid, single phase, 2 MPPT', 'SUN-5-G03, 2 MPPT', 10, 9),
      ('Deye', 'on_grid', 'single', 6, 7.5, null, '6 kW on-grid, single phase, 2 MPPT', 'SUN-6-G03, 2 MPPT', 10, 11),
      ('Deye', 'on_grid', 'three', 5, 6.2, null, '5 kW on-grid, three phase', 'SUN-5-G03, 2 MPPT', 10, 12),
      ('Deye', 'on_grid', 'three', 6, 7.5, null, '6 kW on-grid, three phase', 'SUN-6-G03, 2 MPPT', 10, 13),
      ('Deye', 'on_grid', 'three', 7, 9.1, null, '7 kW on-grid, three phase', 'SUN-7-G03, 2 MPPT', 10, 14),
      ('Deye', 'on_grid', 'three', 8, 10.4, null, '8 kW on-grid, three phase', 'SUN-8-G03, 2 MPPT', 10, 15),
      ('Deye', 'on_grid', 'three', 10, 13.0, null, '10 kW on-grid, three phase', 'SUN-10-G03, 2 MPPT', 10, 16),
      ('Deye', 'on_grid', 'three', 12, 15.6, null, '12 kW on-grid, three phase', 'SUN-12-G03, 2 MPPT', 8, 17),
      ('Deye', 'on_grid', 'three', 15, 19.5, null, '15 kW on-grid, three phase', 'SUN-15-G05, 2 MPPT', 8, 18),
      ('Deye', 'on_grid', 'three', 20, 26.0, null, '20 kW on-grid, three phase', 'SUN-20-G05, 2 MPPT', 8, 19),
      ('Deye', 'on_grid', 'three', 25, 32.5, null, '25 kW on-grid, three phase', 'SUN-25-G05, 2 MPPT', 8, 20),
      ('Deye', 'on_grid', 'three', 30, 39.0, null, '30 kW on-grid, three phase', 'SUN-30-G03, 2 MPPT', 8, 21),
      ('Deye', 'on_grid', 'three', 33, 42.9, null, '33 kW on-grid, three phase', 'SUN-33-G03, 2 MPPT', 8, 22),
      ('Deye', 'on_grid', 'three', 40, 52.0, null, '40 kW on-grid, three phase', 'SUN-40-G03, 3 MPPT', 8, 23),
      ('Deye', 'on_grid', 'three', 50, 65.0, null, '50 kW on-grid, three phase', 'SUN-50-G03, 4 MPPT', 8, 24),
      ('Deye', 'on_grid', 'three', 60, 78.0, null, '60 kW on-grid, three phase', 'SUN-60-G03, 4 MPPT', 8, 25),
      ('Deye', 'on_grid', 'three', 70, 91.0, null, '70 kW on-grid, three phase', 'SUN-70-G03, 4 MPPT', 8, 26),
      ('Deye', 'on_grid', 'three', 80, 104.0, null, '80 kW on-grid, three phase', 'SUN-80-G03, 4 MPPT', 8, 27),
      ('Deye', 'on_grid', 'three', 100, 150.0, null, '100 kW on-grid, three phase', 'SUN-100-G03, 6 MPPT', 8, 28),
      ('Deye', 'on_grid', 'three', 110, 150.0, null, '110 kW on-grid, three phase', 'SUN-110-G03, 6 MPPT', 8, 29),
      ('Deye', 'on_grid', 'three', 125, 187.5, null, '125 kW on-grid, three phase', 'SUN-125-G01P3, 8 MPPT', 8, 30),
      ('Deye', 'on_grid', 'three', 135, 202.5, null, '135 kW on-grid, three phase', 'SUN-135-G01P3, 8 MPPT', 8, 31),
      -- Deye hybrid: up to 20 kW a 48 V battery, lead-acid or lithium; from 25 kW a high-voltage Deye lithium battery
      ('Deye', 'hybrid', 'single', 3, 3.9, 48, '3 kW hybrid, single phase', 'SUN-3K-SG04LP1, 1 MPPT, 48 V lead-acid or lithium battery', null::int, 41),
      ('Deye', 'hybrid', 'single', 3, 3.9, 24, '3 kW hybrid, single phase, 24 V battery', 'SUN-3K-SG04LP1, 1 MPPT, 24 V lead-acid or lithium battery', null, 40),
      ('Deye', 'hybrid', 'single', 3.6, 4.6, 48, '3.6 kW hybrid, single phase', 'SUN-3.6K-SG04LP1, 2 MPPT, 48 V lead-acid or lithium battery', null, 42),
      ('Deye', 'hybrid', 'single', 5, 6.5, 48, '5 kW hybrid, single phase', 'SUN-5K-SG04LP1, 2 MPPT, 48 V lead-acid or lithium battery', null, 43),
      ('Deye', 'hybrid', 'single', 6, 7.8, 48, '6 kW hybrid, single phase', 'SUN-6K-SG04LP1, 2 MPPT, 48 V lead-acid or lithium battery', null, 44),
      ('Deye', 'hybrid', 'single', 8, 10.4, 48, '8 kW hybrid, single phase', 'SUN-8K-SG05LP1, 2 MPPT, 48 V lead-acid or lithium battery', null, 45),
      ('Deye', 'hybrid', 'three', 5, 6.5, 48, '5 kW hybrid, three phase', 'SUN-5K-SG04LP3, 2 MPPT, 48 V lead-acid or lithium battery', null, 46),
      ('Deye', 'hybrid', 'three', 6, 7.8, 48, '6 kW hybrid, three phase', 'SUN-6K-SG04LP3, 2 MPPT, 48 V lead-acid or lithium battery', null, 47),
      ('Deye', 'hybrid', 'three', 8, 10.4, 48, '8 kW hybrid, three phase', 'SUN-8K-SG04LP3, 2 MPPT, 48 V lead-acid or lithium battery', null, 48),
      ('Deye', 'hybrid', 'three', 10, 13.0, 48, '10 kW hybrid, three phase', 'SUN-10K-SG04LP3, 2 MPPT, 48 V lead-acid or lithium battery', null, 49),
      ('Deye', 'hybrid', 'three', 12, 15.6, 48, '12 kW hybrid, three phase', 'SUN-12K-SG04LP3, 2 MPPT, 48 V lead-acid or lithium battery', null, 50),
      ('Deye', 'hybrid', 'three', 15, 22.5, 48, '15 kW hybrid, three phase', 'SUN-15K-SG04LP3, 2 MPPT, 48 V lead-acid or lithium battery', null, 51),
      ('Deye', 'hybrid', 'three', 20, 30.0, 48, '20 kW hybrid, three phase', 'SUN-20K-SG01HP3, 2 MPPT, 48 V lead-acid or lithium battery', null, 52),
      ('Deye', 'hybrid', 'three', 25, 32.5, null, '25 kW hybrid, three phase, high-voltage battery', 'SUN-25K-SG01HP3, 2 MPPT, Deye high-voltage lithium battery only', null, 53),
      ('Deye', 'hybrid', 'three', 30, 39.0, null, '30 kW hybrid, three phase, high-voltage battery', 'SUN-30K-SG01HP3, 3 MPPT, Deye high-voltage lithium battery only', null, 54),
      ('Deye', 'hybrid', 'three', 40, 52.0, null, '40 kW hybrid, three phase, high-voltage battery', 'SUN-40K-SG01HP3, 4 MPPT, Deye high-voltage lithium battery only', null, 55),
      ('Deye', 'hybrid', 'three', 50, 65.0, null, '50 kW hybrid, three phase, high-voltage battery', 'SUN-50K-SG01HP3, 4 MPPT, Deye high-voltage lithium battery only', null, 56),
      ('Deye', 'hybrid', 'three', 60, 90.0, null, '60 kW hybrid, three phase, high-voltage battery', 'SUN-60K-G03 (as the list names it), 6 MPPT, Deye high-voltage lithium battery only', null, 57),
      ('Deye', 'hybrid', 'three', 80, 120.0, null, '80 kW hybrid, three phase, high-voltage battery', 'SUN-80K-G03 (as the list names it), 6 MPPT, Deye high-voltage lithium battery only', null, 58),
      ('Deye', 'hybrid', 'three', 100, 160.0, null, '100 kW hybrid, three phase, high-voltage battery', 'SUN-100K-G03 (as the list names it), 8 MPPT, Deye high-voltage lithium battery only', null, 59),
      ('Deye', 'hybrid', 'three', 125, 200.0, null, '125 kW hybrid, three phase, high-voltage battery', 'SUN-125K-G03 (as the list names it), 8 MPPT, Deye high-voltage lithium battery only', null, 60),
      -- Havells on-grid, Enviro GTi, from 2 to 5 kW (10 years, the make's warranty)
      ('Havells', 'on_grid', 'single', 2.2, null::numeric, null, '2.2 kW on-grid, single phase', 'Enviro GTi 2.2KT-G3, 1 MPPT', null, 1),
      ('Havells', 'on_grid', 'single', 3, null, null, '3 kW on-grid, single phase', 'Enviro GTi 3KT-G3, 1 MPPT', null, 2),
      ('Havells', 'on_grid', 'single', 3.3, null, null, '3.3 kW on-grid, single phase', 'Enviro GTi 3.3KT-G3, 1 MPPT', null, 3),
      ('Havells', 'on_grid', 'single', 4, null, null, '4 kW on-grid, single phase', 'Enviro GTi 4KT-G3, 1 MPPT', null, 4),
      ('Havells', 'on_grid', 'single', 5, 5.5, null, '5 kW on-grid, single phase', 'Enviro GTi 5000 D', null, 5),
      ('Havells', 'on_grid', 'three', 5, 7.32, null, '5 kW on-grid, three phase', 'Enviro GTi 5500 TX, 2 MPPT', null, 6)
    ) v (brand, kind, phase, kw, max_kw, volt, label, spec, years, pos)
  loop
    select id into v_brand from public.product_brands where category = 'inverter' and name = r.brand;
    v_id := null;
    select id into v_id from public.products
     where brand_id = v_brand and category = 'inverter' and specs->>'type' = r.kind and specs->>'phase' = r.phase
       and (specs->>'kw')::numeric = r.kw and not (id = any (v_claimed))
     order by position limit 1;
    if v_id is null then
      insert into public.products (brand_id, category, label, specs, warranty_years, position)
      values (v_brand, 'inverter', r.label,
              jsonb_strip_nulls(jsonb_build_object('kw', r.kw, 'type', r.kind, 'phase', r.phase, 'max_kw', r.max_kw, 'volt', r.volt, 'spec', r.spec)),
              r.years, r.pos)
      returning id into v_id;
    else
      update public.products
         set label = r.label, retired = false, position = r.pos, warranty_years = r.years, updated_at = now(),
             specs = jsonb_strip_nulls(jsonb_build_object('kw', r.kw, 'type', r.kind, 'phase', r.phase, 'max_kw', r.max_kw, 'volt', r.volt, 'spec', r.spec))
       where id = v_id;
    end if;
    v_claimed := v_claimed || v_id;
  end loop;

  -- 4. the ZAM structure: 25 years
  update public.products set warranty_years = 25, updated_at = now() where category = 'structure' and specs->>'material' = 'zam';

  -- 5. the kits: the Waaree 585 W panel, and an offered Deye inverter of the kit's type and phase in place of a
  --    switched off one (the smallest at or above the kit's size)
  for r in select * from public.quote_kits loop
    v_parts := r.parts;
    if v_parts ? 'panel' and exists (select 1 from public.products where id = (v_parts->'panel'->>'product_id')::uuid and retired) then
      v_parts := jsonb_set(v_parts, '{panel}', jsonb_build_object('product_id', v_panel, 'count', ceil(r.system_kw * 1000.0 / 585)));
    end if;
    if v_parts ? 'inverter' and exists (select 1 from public.products where id = (v_parts->'inverter'->>'product_id')::uuid and retired) then
      v_inv := null;
      select p.id into v_inv from public.products p join public.product_brands b on b.id = p.brand_id and b.name = 'Deye'
       where p.category = 'inverter' and not p.retired and p.specs->>'type' = r.system_type and p.specs->>'phase' = r.phase
         and (p.specs->>'kw')::numeric >= r.system_kw
       order by (p.specs->>'kw')::numeric, p.position limit 1;
      if v_inv is not null then v_parts := jsonb_set(v_parts, '{inverter}', jsonb_build_object('product_id', v_inv)); end if;
    end if;
    if v_parts is distinct from r.parts then
      update public.quote_kits set parts = v_parts, name = private.kit_name(r.system_type, r.system_kw, v_parts), updated_at = now()
       where id = r.id;
    end if;
  end loop;
end
$do$;
