-- Build 20, request R73, note 101: the office pin.
-- Bharat read it standing in the office on 1 Dec 2026: latitude 27.198554, longitude 77.933763 (27 11' 54.79" N,
-- 77 56' 1.55" E), accurate to about 13 m. A check-in or check-out within 100 m of it is at the office; farther is
-- away ("Away, 2.4 km from the office"). He asked for 50 or 100 m: 100, because a phone indoors often reads 20 to
-- 50 m off, and 50 m would mark people at their desks as away. Settings can change it (office_set, 50 m to 1 km).
-- The name follows the office's address, HIG/B-175 Shastripuram (the starting data said Sanjay Place).
insert into public.settings as x (key, value, updated_at)
values ('attendance', jsonb_build_object('office', jsonb_build_object('lat', 27.198554, 'lng', 77.933763, 'radius_m', 100,
                                                                      'name', 'Office, Shastripuram')), now())
on conflict (key) do update
  set value = x.value || jsonb_build_object('office', jsonb_build_object('lat', 27.198554, 'lng', 77.933763, 'radius_m', 100,
                                                                         'name', 'Office, Shastripuram')),
      updated_at = now();
