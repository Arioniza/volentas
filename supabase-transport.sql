-- ============================================================
--  VOLENTAS: Transportbestätigung
--  Einmal komplett im Supabase SQL-Editor ausführen.
--  Macht: 1) zwei neue Felder in der Tabelle bestaetigung
--         2) die Link-Seite liest diese Felder mit
--         3) neue Funktion zum Unterschreiben eines Transports
--  Das Script kann gefahrlos mehrmals ausgeführt werden.
-- ============================================================

-- 1) Neue Felder: Art (reinigung / transport) und Transport-Angaben
alter table public.bestaetigung add column if not exists art text not null default 'reinigung';
alter table public.bestaetigung add column if not exists transport jsonb;

-- 2) Link-Seite: liest jetzt auch art und transport
create or replace function public.get_bestaetigung_by_token(p_token text)
returns json
language sql
security definer
set search_path = public
as $$
  select to_json(t) from (
    select rechnung_id, kunde, objekt, datum,
           unterschrift, mitarbeiter_unterschrift,
           kunde_name, mitarbeiter_name, bewertung,
           art, transport
    from bestaetigung
    where token = p_token
    limit 1
  ) t;
$$;

-- 3) Transport unterschreiben: speichert Unterschriften, Namen, Datum
--    und die Angaben des Fahrers (Zeiten, km, Menge, Bemerkung).
--    Nur solange noch nicht unterschrieben wurde.
create or replace function public.sign_transport(
  p_token text,
  p_unterschrift text,
  p_mitarbeiter_unterschrift text,
  p_kunde_name text,
  p_mitarbeiter_name text,
  p_datum text,
  p_transport jsonb
)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  n int;
begin
  update bestaetigung set
    unterschrift             = p_unterschrift,
    mitarbeiter_unterschrift = p_mitarbeiter_unterschrift,
    kunde_name               = p_kunde_name,
    mitarbeiter_name         = p_mitarbeiter_name,
    datum                    = coalesce(p_datum, datum),
    transport                = coalesce(transport, '{}'::jsonb) || coalesce(p_transport, '{}'::jsonb)
  where token = p_token
    and art = 'transport'
    and (unterschrift is null or unterschrift = '');
  get diagnostics n = row_count;
  return n > 0;
end;
$$;

grant execute on function public.get_bestaetigung_by_token(text) to anon, authenticated;
grant execute on function public.sign_transport(text,text,text,text,text,text,jsonb) to anon, authenticated;
