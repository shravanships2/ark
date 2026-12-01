-- Build 20, piece Q (request R90): the simple quote of 1 Dec in the app (design/new-look/quote/simple; notes 109 to 133).
-- The database keeps what the app's PDF reads from Settings and from the product list:
--   1. Settings, Quote Maker: the short quote's front page (front: a, the warranty and the price side by side; c, the
--      price as the table's last line; note 126) and the pages of each kind in their order (pages: {short, full};
--      notes 111 and 114). A list of pages is a value of its own kind: one page at least, each once, from the kind's
--      own pages.
--   2. The structures: ZAM and hot-dip are JSW's, what ST Green fits (request R74), a make of their own in the list and
--      the default; the hot-dip structure's warranty is 15 years for now (request R86, note 137).
--   3. Earthing rods of 1 m, copper bonded and GI (note 115).
-- The rest lives in the quote's own terms and parts, which the app writes through requirement_save as before:
-- terms.segment (residential or commercial; a commercial site takes no subsidy), terms.front, terms.pages,
-- terms.contact ({"kind": "office"} or {"kind": "person", "staff_id"}; note 118), parts.box.make (one make, note
-- 127) and parts.cable.ac_m and dc_m (the lengths, note 128).

-- ============================================================ 1. Settings, Quote Maker: the front page and the pages
alter function private.setting_check(text, jsonb, jsonb) rename to setting_check_b20;
create or replace function private.setting_check(p_path text, p_spec jsonb, p_v jsonb) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if p_spec->>'t' = 'pages' then
    if jsonb_typeof(p_v) is distinct from 'array' then raise exception 'invalid_value' using detail = p_path; end if;
    if jsonb_array_length(p_v) = 0
       or exists (select 1 from jsonb_array_elements(p_v) x where jsonb_typeof(x) <> 'string' or not ((p_spec->'values') ? (x #>> '{}')))
       or (select count(distinct x) from jsonb_array_elements(p_v) x) <> jsonb_array_length(p_v) then
      raise exception 'invalid_value' using detail = p_path;
    end if;
    return;
  end if;
  perform private.setting_check_b20(p_path, p_spec, p_v);
end $$;

alter function private.setting_spec(text) rename to setting_spec_b20q;
create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case
    when p_key = 'quote' then private.setting_spec_b20q(p_key) || $j${
      "front": {"t": "enum", "values": ["a", "c"]},
      "pages": {"t": "obj", "keys": {
        "short": {"t": "pages", "values": ["front", "steps"], "optional": true},
        "full": {"t": "pages", "values": ["offer", "system", "savings", "price", "next"], "optional": true}}}}$j$::jsonb
    else private.setting_spec_b20q(p_key) end
$$;

update public.settings
   set value = value || '{"front": "a", "pages": {"short": ["front", "steps"], "full": ["offer", "system", "savings", "price", "next"]}}'::jsonb
 where key = 'quote' and not value ? 'front';

-- ============================================================ 2. the structures: JSW, and hot-dip 15 years for now
do $do$
declare
  v_jsw uuid;
begin
  select id into v_jsw from public.product_brands where category = 'structure' and lower(btrim(name)) = 'jsw';
  if v_jsw is null then
    insert into public.product_brands (category, name, position) values ('structure', 'JSW', 0) returning id into v_jsw;
  end if;
  update public.product_brands set retired = false, updated_at = now() where id = v_jsw and retired;
  update public.products set brand_id = v_jsw, updated_at = now()
   where category = 'structure' and specs->>'material' in ('zam', 'hdg') and brand_id <> v_jsw;
  -- one default make in a category: JSW now holds the default structure
  update public.product_brands set is_default = false, updated_at = now() where category = 'structure' and is_default and id <> v_jsw;
  update public.product_brands set is_default = true, updated_at = now() where id = v_jsw and not is_default;
  update public.products set warranty_years = 15, updated_at = now()
   where category = 'structure' and specs->>'material' = 'hdg' and warranty_years is distinct from 15;
end
$do$;

-- ============================================================ 3. earthing rods of 1 m
insert into public.products (brand_id, category, label, specs, position)
select b.id, 'earthing', v.label, v.specs, v.pos
  from (values ('Copper bonded rod, 1 m', '{"rod": "copper", "length_m": 1}'::jsonb, 5),
               ('GI rod, 1 m', '{"rod": "gi", "length_m": 1}'::jsonb, 6)) v (label, specs, pos)
  join public.product_brands b on b.category = 'earthing' and b.name = 'ST Green'
 where not exists (select 1 from public.products p
                    where p.category = 'earthing' and p.specs->>'rod' = v.specs->>'rod' and (p.specs->>'length_m')::numeric = 1);

-- ============================================================ 4. rights
revoke execute on function private.setting_check(text, jsonb, jsonb) from public, anon, authenticated;
revoke execute on function private.setting_check_b20(text, jsonb, jsonb) from public, anon, authenticated;
revoke execute on function private.setting_spec(text) from public, anon, authenticated;
revoke execute on function private.setting_spec_b20q(text) from public, anon, authenticated;
