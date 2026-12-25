// A migration as one text for Supabase's SQL Editor, for the days the Database workflow cannot run (GitHub does not
// start a private repository's jobs while a payment is open). The text does the whole migration or nothing, and notes
// it in the list the Supabase CLI keeps, so the workflow does not apply it a second time later.
// Run from the repo root: node supabase/by-hand.mjs 20261225130000_design_links.sql design_links roof_plans > out.sql
//   the second word is a table the migration makes, the third one a table that must be there before.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const [file, makes, needs] = process.argv.slice(2);
const [, version, name] = /^(\d{14})_(\w+)\.sql$/.exec(file);
const sql = readFileSync(join(dirname(fileURLToPath(import.meta.url)), 'migrations', file), 'utf8');
process.stdout.write(`-- Arka: "${name}" for the SQL Editor of the project ark-test. Paste all of it, press Run once.
-- It is done as a whole or not at all. A second run changes nothing and says so.
begin;

do $check$
begin
  if to_regclass('public.${needs}') is null then
    raise exception 'This is not Arka''s database (no table ${needs}). Nothing was changed.';
  end if;
  if to_regclass('public.${makes}') is not null then
    raise exception 'Already done: ${name} is in this database. Nothing was changed.';
  end if;
end
$check$;

${sql.trimEnd()}

-- the list of the Supabase CLI
do $note$
begin
  if to_regclass('supabase_migrations.schema_migrations') is not null then
    insert into supabase_migrations.schema_migrations (version) values ('${version}') on conflict do nothing;
  end if;
exception when insufficient_privilege then
  -- the migration stands all the same; the workflow then has to be told of it (supabase migration repair)
  raise notice 'The version was not written into the list of the Supabase CLI.';
end
$note$;

notify pgrst, 'reload schema';
commit;

select 'Done: ${name}' as result;
`);
