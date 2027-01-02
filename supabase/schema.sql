-- Mundus Mutatus · databáze odhalování (Supabase / PostgreSQL 15+)
--
-- Vložte celý soubor do Supabase → SQL Editor → Run. Lze spustit opakovaně (nic nesmaže).
-- Na konci je příkaz, který z vašeho účtu udělá vypravěče (GM) – doplňte do něj svůj e‑mail.
--
-- Jak to funguje
--   obsah   – úplná data rodů, osob, vazeb, rodokmenů a míst pro každou větev webu (main, dev).
--             Nahrává je build na Netlify (tajným klíčem). Číst je smí jen vypravěč.
--   stavy   – co družina zná: 0 = skryté, 1 = slyšeli, 2 = potkali. Mění je jen vypravěč.
--   snimek  – hráčský výřez obsahu podle stavů. Veřejně čitelný; nikdy neobsahuje nic skrytého.
--             Přepočítává se sám při každé změně stavu nebo nahrání obsahu.
--   denik   – záznam změn stavů (z něj vznikají Novinky). Čte jen vypravěč.
--   zaznamy – texty rodů, osob, Kroniky, míst… (zdroj pravdy). Upravuje je vypravěč na webu;
--             soubory v repozitáři jsou záloha (denní záloha z webu, změny ze souborů se přenesou).
--   zaznamy_historie – předchozí verze textů (lze obnovit).
--
-- Značky v datech (vyrábí je build.py, viz zdroj/obsah/NÁVOD.md):
--   {"$g": "id" | ["id",…], "$u": 1|2, …}  objekt (nebo prvek pole) jen pokud všechna id mají stav ≥ $u (výchozí 1)
--   {"$g": …, "$x": hodnota}               místo objektu se dosadí hodnota (podmíněný odkaz)
--   "$plne": {…}                           pole přidaná jen při stavu 2 (potkali)
--   v textu [[id|text]], [[id|text|jinak]], [[?id|text]], [[!id|text]]

create table if not exists public.obsah (
  vetev   text primary key,
  hrac    jsonb not null,
  gm      jsonb not null,
  nahrano timestamptz not null default now()
);

create table if not exists public.stavy (
  id      text primary key,
  stav    smallint not null check (stav in (0, 1, 2)),
  zmeneno timestamptz not null default now()
);

create table if not exists public.snimek (
  vetev   text primary key,
  data    jsonb not null,
  verze   bigint not null default 1,
  zmeneno timestamptz not null default now()
);

create table if not exists public.denik (
  n    bigserial primary key,
  id   text not null,
  stav smallint not null,
  kdy  timestamptz not null default now()
);

create table if not exists public.zaznamy (
  soubor   text primary key,                 -- cesta v zdroj/obsah, např. osoby/140-jindrich4.md
  md       text not null,
  md_hash  text,                             -- otisk textu při posledním souladu se soubory v gitu
  web      boolean not null default false,   -- upraveno na webu od poslední zálohy
  smazano  boolean not null default false,   -- smazáno na webu (záloha soubor odstraní)
  upraveno timestamptz not null default now()
);

create table if not exists public.zaznamy_historie (
  n      bigserial primary key,
  soubor text not null,
  md     text,
  akce   text not null,
  kdy    timestamptz not null default now()
);
create index if not exists zaznamy_historie_soubor on public.zaznamy_historie (soubor, n desc);

create table if not exists public.nastaveni (
  klic    text primary key,
  hodnota jsonb not null,
  zmeneno timestamptz not null default now()
);

create table if not exists public.boj (
  id      text primary key,
  stav    jsonb not null,
  verze   bigint not null default 1,
  zmeneno timestamptz not null default now()
);

-- karty postav (import listu z PDF D&D Beyond) a jejich trvalý stav (životy, zdroje, vybavení…); čte každý, zapisuje se jen přes funkce
create table if not exists public.karty (
  id      text primary key,
  karta   jsonb,
  stav    jsonb not null default '{}'::jsonb,
  verze   bigint not null default 1,
  zmeneno timestamptz not null default now()
);
-- herní záznam: hody z karet postav (ověření, záchrany, útoky, kouzla); čte každý
create table if not exists public.hody (
  id   bigserial primary key,
  cas  timestamptz not null default now(),
  data jsonb not null
);

-- přihlášení hráčů: heslo ke kartě postavy (bcrypt přes pgcrypto) a relace (v tabulce jen otisk tokenu); nikdo je nečte přímo
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
create table if not exists public.hesla (
  karta  text primary key,
  hash   text not null,
  pokusy int not null default 0,
  blok   timestamptz
);
create table if not exists public.relace_hracu (
  token text primary key,
  karta text not null,
  exp   timestamptz not null
);
create index if not exists relace_hracu_karta on public.relace_hracu (karta);
alter table public.karty add column if not exists zamceno boolean not null default false;
-- hráči přihlášení přes Discord (Supabase Auth): každý účet si jednou zvolí postavu, změnit ji může jen vypravěč
create table if not exists public.hraci_ucty (
  user_id uuid primary key,
  karta   text unique,
  jmeno   text,
  zmeneno timestamptz not null default now()
);
alter table public.karty add column if not exists hrac text;
-- texty schopností z PDF hráče (texty příruček): čte jen vlastník postavy a vypravěč
create table if not exists public.karty_texty (
  id    text primary key,
  texty jsonb not null default '{}'::jsonb
);
-- výzvy k hodu od vypravěče (záchrana, ověření, iniciativa, krátký odpočinek); čte každý, odpovídá hráč za svou postavu
create table if not exists public.vyzvy (
  id       bigserial primary key,
  cas      timestamptz not null default now(),
  data     jsonb not null,
  odpovedi jsonb not null default '{}'::jsonb,
  zavrena  boolean not null default false
);
-- tajné zprávy mezi hráčem a vypravěčem: jen přes funkce (hráč vidí jen zprávy své postavy)
create table if not exists public.zpravy (
  id     bigserial primary key,
  cas    timestamptz not null default now(),
  karta  text not null,
  od_gm  boolean not null,
  t      text not null
);
create index if not exists zpravy_karta on public.zpravy (karta, id);

-- ukázky pro hráče: obrázek, dopis nebo mapka, které vypravěč pošle na telefony; čte každý
create table if not exists public.ukazky (
  id   bigserial primary key,
  cas  timestamptz not null default now(),
  data jsonb not null
);

create table if not exists public.gm (
  user_id uuid primary key references auth.users (id) on delete cascade
);
-- historie karet (2026-10-17): předchozí stav karty, nejvýš jeden snímek za 10 minut a 40 na kartu; čte a obnovuje jen přes funkce
create table if not exists public.karty_historie (
  n     bigserial primary key,
  karta text not null,
  cas   timestamptz not null default now(),
  stav  jsonb not null
);
create index if not exists karty_historie_karta on public.karty_historie (karta, n desc);
-- návrhy hráčů ke schválení vypravěčem (2026-10-18): léčení a Bardic Inspiration pro spojence apod.; čte každý (bez tajností)
create table if not exists public.navrhy (
  id    bigserial primary key,
  cas   timestamptz not null default now(),
  karta text not null,
  data  jsonb not null,
  stav  text not null default 'ceka',
  vys   text
);
-- časová osa sezení (2026-10-18): každá změna stavu karty (po polích), boje a herního stavu s předchozí hodnotou; čte jen vypravěč přes funkce
create table if not exists public.zmeny (
  id    bigserial primary key,
  cas   timestamptz not null default now(),
  druh  text not null,
  klic  text not null,
  pole  text,
  pred  jsonb,
  po    jsonb,
  gm    boolean not null default false,
  souhrn text
);
create index if not exists zmeny_cas on public.zmeny (cas desc);
-- odběry upozornění v telefonu (Web Push): hráč za svou postavu, vypravěč za sebe; čte jen služba upozornění
create table if not exists public.push_odbery (
  endpoint text primary key,
  karta    text,
  gm       boolean not null default false,
  klice    jsonb not null,
  cas      timestamptz not null default now()
);

alter table public.obsah  enable row level security;
alter table public.stavy  enable row level security;
alter table public.snimek enable row level security;
alter table public.denik  enable row level security;
alter table public.gm     enable row level security;
alter table public.nastaveni enable row level security;
alter table public.boj enable row level security;
alter table public.karty enable row level security;
alter table public.hody enable row level security;
alter table public.ukazky enable row level security;
alter table public.hesla enable row level security;
alter table public.relace_hracu enable row level security;
alter table public.vyzvy enable row level security;
alter table public.zpravy enable row level security;
alter table public.hraci_ucty enable row level security;
alter table public.karty_texty enable row level security;
alter table public.zaznamy enable row level security;
alter table public.zaznamy_historie enable row level security;
alter table public.karty_historie enable row level security;
alter table public.push_odbery enable row level security;
alter table public.navrhy enable row level security;
alter table public.zmeny enable row level security;
alter table public.obsah add column if not exists gen text;

-- Je přihlášený uživatel vypravěč?
create or replace function public.mm_je_gm() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.gm where user_id = auth.uid())
$$;

drop policy if exists "snimek: čte každý" on public.snimek;
create policy "snimek: čte každý" on public.snimek for select to anon, authenticated using (true);
drop policy if exists "obsah: čte vypravěč" on public.obsah;
create policy "obsah: čte vypravěč" on public.obsah for select to authenticated using (public.mm_je_gm());
drop policy if exists "stavy: čte vypravěč" on public.stavy;
create policy "stavy: čte vypravěč" on public.stavy for select to authenticated using (public.mm_je_gm());
drop policy if exists "denik: čte vypravěč" on public.denik;
create policy "denik: čte vypravěč" on public.denik for select to authenticated using (public.mm_je_gm());
drop policy if exists "karty: čte každý" on public.karty;
create policy "karty: čte každý" on public.karty for select to anon, authenticated using (true);
-- karta přihlášeného hráče (účet Discordem nebo heslem); pro pravidla RLS, která nesmí číst hraci_ucty přímo
create or replace function public.mm_moje_karta() returns text
language sql stable security definer set search_path = public as $$
  select karta from public.hraci_ucty where user_id = auth.uid()
$$;
grant execute on function public.mm_moje_karta() to anon, authenticated;
drop policy if exists "hody: čte každý" on public.hody;
-- hod „jen vypravěči“ (data.taj, 2026-10-23): ostatní hráči ho nedostanou; vidí ho vypravěč a hráč přihlášený za tu postavu
create policy "hody: čte každý" on public.hody for select to anon, authenticated using (
  coalesce(data ->> 'taj', '') <> 'true' or public.mm_je_gm()
  or (data ->> 'k') = public.mm_moje_karta());
drop policy if exists "ukazky: čte každý" on public.ukazky;
create policy "ukazky: čte každý" on public.ukazky for select to anon, authenticated using (true);
drop policy if exists "vyzvy: čte každý" on public.vyzvy;
create policy "vyzvy: čte každý" on public.vyzvy for select to anon, authenticated using (true);
-- skrytí nepřátelé (2026-10-19): tabulku boj čte přímo jen vypravěč; hráči přes mm_boj_cti, která vyřízne účastníky „hráči zatím nevidí“
drop policy if exists "boj: čte každý" on public.boj;
drop policy if exists "boj: čte vypravěč" on public.boj;
create policy "boj: čte vypravěč" on public.boj for select to authenticated using (public.mm_je_gm());
drop policy if exists "gm: vidí sebe" on public.gm;
create policy "gm: vidí sebe" on public.gm for select to authenticated using (user_id = (select auth.uid()));
-- Zápisy přímo do tabulek nejsou povoleny nikomu kromě tajného klíče; vše jde přes funkce níže.

-- Nejnižší stav ze skupiny id (chybějící id = skryté; prázdná skupina = viditelné)
create or replace function public.mm_uroven(s jsonb, g jsonb) returns int
language sql immutable as $$
  select coalesce(min(coalesce((s ->> x)::int, 0)), 2)
  from jsonb_array_elements_text(case jsonb_typeof(g) when 'array' then g else jsonb_build_array(g) end) as x
$$;

-- Zmínky v textu: [[id|text]] / [[id|text|jinak]] / [[?id|text]] / [[!id|text]]
create or replace function public.mm_zminky(t text, s jsonb) returns text
language plpgsql immutable as $$
declare
  m text[];
  lv int;
  nahrada text;
  vysledek text := t;
begin
  for m in select regexp_matches(t, '(\[\[([?!]?)([A-Za-z0-9_-]+)\|([^]|]*)(\|([^]]*))?\]\])', 'g') loop
    lv := coalesce((s ->> m[3])::int, 0);
    if m[2] = '' then
      nahrada := case when lv >= 1 then '[[' || m[3] || '|' || m[4] || ']]'
                      when m[5] is not null then m[6] else m[4] end;
    elsif m[2] = '?' then
      nahrada := case when lv >= 1 then m[4] else coalesce(m[6], '') end;
    else
      nahrada := case when lv >= 2 then m[4] else coalesce(m[6], '') end;
    end if;
    vysledek := replace(vysledek, m[1], nahrada);
  end loop;
  return vysledek;
end $$;

-- Hráčský výřez: projde data a vynechá vše, co družina nezná (vrací SQL NULL = vynechat)
create or replace function public.mm_orez(j jsonb, s jsonb) returns jsonb
language plpgsql immutable as $$
declare
  typ text := jsonb_typeof(j);
  lv int;
  plne jsonb;
begin
  if typ = 'object' then
    if j ? '$g' then
      lv := public.mm_uroven(s, j -> '$g');
      if lv < coalesce((j ->> '$u')::int, 1) then
        return null;
      end if;
      if j ? '$x' then
        return public.mm_orez(j -> '$x', s);
      end if;
      plne := j -> '$plne';
      j := j - '$g' - '$u' - '$plne';
      if plne is not null and jsonb_typeof(plne) = 'object' and lv >= 2 then
        j := j || plne;
      end if;
    end if;
    return coalesce((select jsonb_object_agg(k, x)
                       from (select k, public.mm_orez(v, s) as x from jsonb_each(j) as e(k, v)) q
                      where x is not null), '{}'::jsonb);
  elsif typ = 'array' then
    return coalesce((select jsonb_agg(x order by o)
                       from (select o, public.mm_orez(v, s) as x
                               from jsonb_array_elements(j) with ordinality as e(v, o)) q
                      where x is not null), '[]'::jsonb);
  elsif typ = 'string' and strpos(j #>> '{}', '[[') > 0 then
    return to_jsonb(public.mm_zminky(j #>> '{}', s));
  end if;
  return j;
end $$;

-- Přepočítá hráčské výřezy (všech větví, nebo jen jedné)
create or replace function public.mm_prepocitej(p_vetev text default null) returns void
language plpgsql security definer set search_path = public as $$
declare
  s jsonb;
  doplnek jsonb;
begin
  select coalesce(jsonb_object_agg(id, stav), '{}'::jsonb) into s from public.stavy;
  -- herní stav (datum, hodina, poloha družiny) a novinky: jen to, co družina právě zná
  doplnek := jsonb_build_object(
    'HRA', (select hodnota from public.nastaveni where klic = 'hra'),
    'NOVINKY', (select coalesce(jsonb_agg(jsonb_build_object('id', q.id, 'stav', q.stav, 'kdy', q.kdy) order by q.kdy desc), '[]'::jsonb)
                  from (select d.id, d.stav, d.kdy
                          from (select distinct on (id) id, stav, kdy from public.denik order by id, kdy desc) d
                          join public.stavy st on st.id = d.id
                         where d.stav >= 1 and st.stav >= 1 and d.kdy > now() - interval '120 days'
                         order by d.kdy desc limit 60) q));
  insert into public.snimek as sn (vetev, data, verze, zmeneno)
  select o.vetev, public.mm_orez(o.hrac, s) || doplnek, 1, now()
    from public.obsah o
   where p_vetev is null or o.vetev = p_vetev
  on conflict (vetev) do update
     set data = excluded.data, verze = sn.verze + 1, zmeneno = now();
end $$;

-- Vypravěč mění stavy: {"jindrich4": 2, "var": 0, …}. Vrátí nové stavy všech id.
create or replace function public.mm_nastav_stavy(p_zmeny jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  r record;
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  for r in select key as id, value::text::smallint as stav from jsonb_each(p_zmeny) loop
    if r.stav not in (0, 1, 2) then
      raise exception 'neplatný stav % pro %', r.stav, r.id;
    end if;
    insert into public.stavy (id, stav, zmeneno) values (r.id, r.stav, now())
    on conflict (id) do update set stav = excluded.stav, zmeneno = now()
    where public.stavy.stav is distinct from excluded.stav;
    if found then
      insert into public.denik (id, stav) values (r.id, r.stav);
    end if;
  end loop;
  perform public.mm_prepocitej(null);
  return (select coalesce(jsonb_object_agg(id, stav), '{}'::jsonb) from public.stavy);
end $$;

-- Vypravěč nastavuje herní stav: {"datum":"1458-03-03","hodina":10,"misto":"Praha","praha":16}
-- (předchozí hodina se uloží sama, aby ručička na Úvodu mohla dojet z minulé polohy)
create or replace function public.mm_nastav_hru(p_hra jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  stara jsonb;
  nova jsonb;
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  select hodnota into stara from public.nastaveni where klic = 'hra';
  nova := coalesce(stara, '{}'::jsonb) || (p_hra - 'hodinaPred');
  if stara is not null and (stara -> 'hodina') is distinct from (nova -> 'hodina') then
    nova := nova || jsonb_build_object('hodinaPred', stara -> 'hodina');
  end if;
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('hra', nova, now())
  on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
  -- výřez se nepřepočítává: hráči si herní stav načtou přes mm_hra, když jim puls ohlásí změnu (stránka se jim nepřenačte)
  return nova;
end $$;

-- Tracker iniciativy: vypravěč ukládá celý stav boje (sloty, přiřazení, nepřátelé, kostka)
-- stav boje pro hráče: bez účastníků se skryt=true, bez jejich řádků záznamu a bez jejich obsazení slotů
create or replace function public.mm_boj_orez(s jsonb) returns jsonb
language sql immutable set search_path = public as $$
  select case when s is null then null else
    (s - 'npc' - 'zaz' - 'obsazeni')
    -- údaje NPC jen pro vypravěče (scéna 2026-10-23: postoj, DC, víra, cíle, statistiky) hráčům nechodí
    || jsonb_build_object('npc', coalesce((select jsonb_agg(e - 'gm') from jsonb_array_elements(coalesce(s -> 'npc', '[]'::jsonb)) e
         where coalesce((e ->> 'skryt')::boolean, false) = false), '[]'::jsonb))
    || case when s ? 'zaz' then jsonb_build_object('zaz', coalesce((select jsonb_agg(z) from jsonb_array_elements(coalesce(s -> 'zaz', '[]'::jsonb)) z
         where not exists (select 1 from jsonb_array_elements(coalesce(s -> 'npc', '[]'::jsonb)) e where coalesce((e ->> 'skryt')::boolean, false)
           and (z ->> 'a' = e ->> 'n' or z ->> 'c' = e ->> 'n' or z ->> 'ai' = e ->> 'id' or z ->> 'ci' = e ->> 'id'))), '[]'::jsonb)) else '{}'::jsonb end
    || case when s ? 'obsazeni' then jsonb_build_object('obsazeni', coalesce((select jsonb_object_agg(kv.key, kv.value) from jsonb_each(coalesce(s -> 'obsazeni', '{}'::jsonb)) kv
         where not exists (select 1 from jsonb_array_elements(coalesce(s -> 'npc', '[]'::jsonb)) e where coalesce((e ->> 'skryt')::boolean, false) and kv.value #>> '{}' = e ->> 'id')), '{}'::jsonb)) else '{}'::jsonb end
  end
$$;
create or replace function public.mm_boj_cti() returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.mm_je_gm() then jsonb_build_object('stav', stav, 'verze', verze)
              else jsonb_build_object('stav', public.mm_boj_orez(stav), 'verze', verze) end
    from public.boj where id = 'aktivni'
$$;
create or replace function public.mm_boj_verze() returns bigint
language sql stable security definer set search_path = public as $$
  select verze from public.boj where id = 'aktivni'
$$;
revoke all on function public.mm_boj_orez(jsonb), public.mm_boj_cti(), public.mm_boj_verze() from public;
grant execute on function public.mm_boj_cti(), public.mm_boj_verze() to anon, authenticated;

create or replace function public.mm_boj_uloz(p_stav jsonb) returns bigint
language plpgsql security definer set search_path = public as $$
declare v bigint;
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  insert into public.boj as b (id, stav, verze, zmeneno) values ('aktivni', p_stav, 1, now())
  on conflict (id) do update set stav = excluded.stav, verze = b.verze + 1, zmeneno = now()
  returning verze into v;
  return v;
end $$;
-- uložení s kontrolou verze: když mezitím zapsal hráč z telefonu (zbraň, stav, hod…), vrátí konflikt a prohlížeč
-- vypravěče si stav načte znovu a své změny přehraje – hráčovy zápisy se tak nepřepíšou starší kopií
create or replace function public.mm_boj_uloz_v(p_stav jsonb, p_verze bigint) returns bigint
language plpgsql security definer set search_path = public as $$
declare v bigint; cur bigint;
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  select verze into cur from public.boj where id = 'aktivni' for update;
  if cur is not null and p_verze is not null and cur <> p_verze then
    -- PT409 = HTTP 409 (PostgREST); 40001 by PostgREST opakoval pořád dokola a uložení vypravěče by viselo
    raise exception 'konflikt verze boje' using errcode = 'PT409';
  end if;
  insert into public.boj as b (id, stav, verze, zmeneno) values ('aktivni', p_stav, 1, now())
  on conflict (id) do update set stav = excluded.stav, verze = b.verze + 1, zmeneno = now()
  returning verze into v;
  return v;
end $$;

-- ===== Přihlášení hráčů =====
-- Zápis za postavu smí: vypravěč; kdokoli, dokud karta nemá heslo; jinak jen s platnou relací té postavy.
create or replace function public.mm_karta_chranena(p_karta text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.hesla h where h.karta = p_karta) or exists (select 1 from public.hraci_ucty u where u.karta = p_karta)
$$;
create or replace function public.mm_hrac_ok(p_karta text, p_token text) returns boolean
language sql stable security definer set search_path = public as $$
  select public.mm_je_gm()
    or not public.mm_karta_chranena(p_karta)
    or (auth.uid() is not null and exists (select 1 from public.hraci_ucty u where u.user_id = auth.uid() and u.karta = p_karta))
    or (p_token is not null and exists (select 1 from public.relace_hracu r
          where r.token = encode(sha256(convert_to(p_token, 'UTF8')), 'hex') and r.karta = p_karta and r.exp > now()))
$$;
-- karta, za kterou hraje postava v boji (podle k nebo jména)
create or replace function public.mm_boj_karta(h jsonb) returns text
language sql stable security definer set search_path = public as $$
  select coalesce(nullif(h ->> 'k', ''), (select k.id from public.karty k where k.karta ->> 'n' = h ->> 'n' limit 1))
$$;
create or replace function public.mm_boj_over(s jsonb, p_hrac text, p_token text) returns void
language plpgsql stable security definer set search_path = public as $$
declare h jsonb; k text;
begin
  select e into h from jsonb_array_elements(coalesce(s -> 'hraci', '[]'::jsonb)) e where e ->> 'id' = p_hrac;
  if h is null then return; end if;
  k := public.mm_boj_karta(h);
  if k is not null and not public.mm_hrac_ok(k, p_token) then
    raise exception 'za tuto postavu hraje přihlášený hráč' using errcode = '42501';
  end if;
end $$;
create or replace function public.mm_hrac_relace(p_karta text) returns text
language plpgsql security definer set search_path = public as $$
declare t text := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
begin
  delete from public.relace_hracu where exp < now();
  insert into public.relace_hracu (token, karta, exp) values (encode(sha256(convert_to(t, 'UTF8')), 'hex'), p_karta, now() + interval '180 days');
  return t;
end $$;
-- nastavení hesla: vypravěč komukoli; hráč u karty bez hesla (zabere si ji) nebo s platnou relací (změna)
create or replace function public.mm_hrac_heslo(p_karta text, p_heslo text, p_token text default null) returns text
language plpgsql security definer set search_path = public as $$
begin
  if p_karta is null or p_karta !~ '^[a-z0-9-]{1,40}$' then raise exception 'neplatná karta'; end if;
  if p_heslo is null or char_length(p_heslo) not between 4 and 100 then raise exception 'heslo má mít 4 až 100 znaků'; end if;
  if not public.mm_hrac_ok(p_karta, p_token) then raise exception 'karta už má heslo – přihlas se, nebo požádej vypravěče o nové' using errcode = '42501'; end if;
  insert into public.hesla (karta, hash) values (p_karta, extensions.crypt(p_heslo, extensions.gen_salt('bf')))
    on conflict (karta) do update set hash = excluded.hash, pokusy = 0, blok = null;
  insert into public.karty (id, stav, zamceno) values (p_karta, '{}'::jsonb, true) on conflict (id) do update set zamceno = true;
  delete from public.relace_hracu where karta = p_karta;
  return public.mm_hrac_relace(p_karta);
end $$;
create or replace function public.mm_hrac_prihlas(p_karta text, p_heslo text) returns text
language plpgsql security definer set search_path = public as $$
declare h public.hesla;
begin
  select * into h from public.hesla where karta = p_karta for update;
  if h is null then raise exception 'karta zatím nemá heslo'; end if;
  if h.blok is not null and h.blok > now() then raise exception 'příliš mnoho pokusů – zkus to za pár minut'; end if;
  if h.hash <> extensions.crypt(coalesce(p_heslo, ''), h.hash) then
    update public.hesla set pokusy = pokusy + 1, blok = case when pokusy + 1 >= 5 then now() + interval '5 minutes' else null end where karta = p_karta;
    return null;
  end if;
  update public.hesla set pokusy = 0, blok = null where karta = p_karta;
  return public.mm_hrac_relace(p_karta);
end $$;
create or replace function public.mm_hrac_kdo(p_token text) returns text
language sql stable security definer set search_path = public as $$
  select r.karta from public.relace_hracu r where r.token = encode(sha256(convert_to(coalesce(p_token, ''), 'UTF8')), 'hex') and r.exp > now()
$$;
create or replace function public.mm_hrac_odhlas(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from public.relace_hracu where token = encode(sha256(convert_to(coalesce(p_token, ''), 'UTF8')), 'hex')
$$;
create or replace function public.mm_hrac_zrus_heslo(p_karta text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  delete from public.hesla where karta = p_karta;
  delete from public.relace_hracu where karta = p_karta;
  -- upozornění v telefonu patří hráči, ne postavě: po zrušení hesla už nechodí na jeho telefon (2026-10-29)
  delete from public.push_odbery where karta = p_karta;
  update public.karty set zamceno = false where id = p_karta;
end $$;

-- ===== Hráči přes Discord =====
create or replace function public.mm_ja() returns jsonb
language sql stable security definer set search_path = public as $$
  select case when auth.uid() is null then null else
    coalesce((select jsonb_build_object('karta', karta, 'jmeno', jmeno) from public.hraci_ucty where user_id = auth.uid()), '{}'::jsonb) end
$$;
create or replace function public.mm_ja_karta(p_karta text, p_jmeno text default null) returns void
language plpgsql security definer set search_path = public as $$
declare u public.hraci_ucty;
begin
  if auth.uid() is null then raise exception 'přihlas se přes Discord' using errcode = '42501'; end if;
  if p_karta is null or p_karta !~ '^[a-z0-9-]{1,40}$' then raise exception 'neplatná karta'; end if;
  select * into u from public.hraci_ucty where user_id = auth.uid();
  if u.karta is not null and u.karta <> p_karta then raise exception 'postavu už máš zvolenou – změnit ji může jen vypravěč'; end if;
  if exists (select 1 from public.hraci_ucty where karta = p_karta and user_id <> auth.uid())
     or exists (select 1 from public.hesla where karta = p_karta) then
    raise exception 'za tuto postavu už hraje někdo jiný';
  end if;
  insert into public.hraci_ucty (user_id, karta, jmeno) values (auth.uid(), p_karta, left(coalesce(p_jmeno, ''), 60))
    on conflict (user_id) do update set karta = excluded.karta, jmeno = coalesce(nullif(excluded.jmeno, ''), public.hraci_ucty.jmeno), zmeneno = now();
  insert into public.karty (id, stav, zamceno, hrac) values (p_karta, '{}'::jsonb, true, left(coalesce(p_jmeno, ''), 60))
    on conflict (id) do update set zamceno = true, hrac = left(coalesce(p_jmeno, ''), 60);
end $$;
create or replace function public.mm_ja_uvolni(p_karta text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  delete from public.hraci_ucty where karta = p_karta;
  delete from public.push_odbery where karta = p_karta;
  update public.karty set zamceno = exists (select 1 from public.hesla where karta = p_karta), hrac = null where id = p_karta;
end $$;
-- texty schopností z PDF: jen vlastník chráněné postavy a vypravěč
create or replace function public.mm_karta_texty_uloz(p_id text, p_texty jsonb, p_token text default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_id is null or p_id !~ '^[a-z0-9-]{1,40}$' or jsonb_typeof(coalesce(p_texty, 'null'::jsonb)) <> 'object' or octet_length(p_texty::text) > 300000 then
    raise exception 'neplatné texty';
  end if;
  if not public.mm_hrac_ok(p_id, p_token) then raise exception 'karta je chráněná – přihlas se' using errcode = '42501'; end if;
  insert into public.karty_texty (id, texty) values (p_id, p_texty) on conflict (id) do update set texty = excluded.texty;
end $$;
create or replace function public.mm_karta_texty(p_id text, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() and (not public.mm_karta_chranena(p_id) or not public.mm_hrac_ok(p_id, p_token)) then return null; end if;
  return (select texty from public.karty_texty where id = p_id);
end $$;
-- pokladna družiny: čte každý, mění vypravěč a přihlášení hráči
create or replace function public.mm_pokladna_nacti() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select hodnota from public.nastaveni where klic = 'pokladna'), '{}'::jsonb)
$$;
create or replace function public.mm_pokladna(p_zmena jsonb, p_pozn text default null, p_karta text default null, p_token text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare st jsonb; pen jsonb; k text; v int; kdo text := 'Vypravěč';
begin
  if not public.mm_je_gm() then
    if p_karta is null or not public.mm_karta_chranena(p_karta) or not public.mm_hrac_ok(p_karta, p_token) then
      raise exception 'pokladnu mění jen přihlášený hráč nebo vypravěč' using errcode = '42501';
    end if;
    kdo := coalesce((select karta ->> 'n' from public.karty where id = p_karta), p_karta);
  end if;
  if jsonb_typeof(coalesce(p_zmena, 'null'::jsonb)) <> 'object' or exists (select 1 from jsonb_each(p_zmena) e where e.key not in ('CP', 'SP', 'EP', 'GP', 'PP') or jsonb_typeof(e.value) <> 'number' or abs((e.value #>> '{}')::numeric) > 1000000)
     or char_length(coalesce(p_pozn, '')) > 200 then
    raise exception 'neplatná změna pokladny';
  end if;
  select hodnota into st from public.nastaveni where klic = 'pokladna' for update;
  st := coalesce(st, '{}'::jsonb); pen := coalesce(st -> 'pen', '{}'::jsonb);
  for k in select jsonb_object_keys(p_zmena) loop
    v := coalesce((pen ->> k)::int, 0) + (p_zmena ->> k)::int;
    if v < 0 then raise exception 'v pokladně není dost (%)', k; end if;
    pen := pen || jsonb_build_object(k, v);
  end loop;
  st := st || jsonb_build_object('pen', pen, 'log', (select coalesce(jsonb_agg(x), '[]'::jsonb) from (select x from jsonb_array_elements(
      jsonb_build_array(jsonb_build_object('cas', now(), 'kdo', kdo, 'z', p_zmena, 'p', coalesce(p_pozn, ''))) || coalesce(st -> 'log', '[]'::jsonb)) x limit 60) q));
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('pokladna', st, now()) on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
  return st;
end $$;
-- hody do Discordu: vypravěč nastaví webhook kanálu; nový hod se odešle přes pg_net (když je v databázi zapnutý)
create or replace function public.mm_discord_nastav(p_url text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if p_url is not null and p_url <> '' and p_url !~ '^https://(discord|discordapp)\.com/api/webhooks/[0-9]+/[A-Za-z0-9_-]+$' then
    raise exception 'adresa webhooku má tvar https://discord.com/api/webhooks/…';
  end if;
  if coalesce(p_url, '') = '' then delete from public.nastaveni where klic = 'discord';
  else insert into public.nastaveni (klic, hodnota, zmeneno) values ('discord', jsonb_build_object('url', p_url), now()) on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now(); end if;
end $$;
create or replace function public.mm_discord_stav() returns boolean
language sql stable security definer set search_path = public as $$
  select public.mm_je_gm() and exists (select 1 from public.nastaveni where klic = 'discord')
$$;
create or replace function public.mm_hody_discord() returns trigger
language plpgsql security definer set search_path = public as $$
declare u text; d jsonb := new.data; m text;
begin
  select hodnota ->> 'url' into u from public.nastaveni where klic = 'discord';
  if d ->> 'src' = 'discord' or d ->> 'taj' = 'true' then return new; end if;
  if u is null or to_regproc('net.http_post') is null then return new; end if;
  m := '**' || coalesce(d ->> 'kdo', '?') || '** · ' || coalesce(d ->> 'co', '') || coalesce(': **' || (d ->> 'tot') || '**', '')
    || coalesce(' — ' || left(d ->> 'txt', 300), '')
    || case when d ? 'zav' then ' · Závoj ' || (d ->> 'zav') || case when (d ->> 'zav')::int <= 2 then ' (Pokušení)' when (d ->> 'zav')::int >= 5 then ' (Požehnání)' else '' end else '' end;
  begin
    execute 'select net.http_post(url := $1, body := $2, headers := $3)' using u, jsonb_build_object('content', left(m, 1900), 'allowed_mentions', jsonb_build_object('parse', '[]'::jsonb)), '{"Content-Type": "application/json"}'::jsonb;
  exception when others then null;
  end;
  return new;
end $$;
drop trigger if exists hody_discord on public.hody;
create trigger hody_discord after insert on public.hody for each row execute function public.mm_hody_discord();
do $$ begin
  create extension if not exists pg_net;
exception when others then raise notice 'pg_net není k dispozici – hody do Discordu se neposílají';
end $$;

-- ===== Výzvy k hodu =====
create or replace function public.mm_vyzva(p_vyzva jsonb) returns bigint
language plpgsql security definer set search_path = public as $$
declare x jsonb := coalesce(p_vyzva, '{}'::jsonb); i bigint;
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if jsonb_typeof(x) <> 'object' or octet_length(x::text) > 3000
     or exists (select 1 from jsonb_object_keys(x) k where k not in ('typ', 'ab', 'dov', 'dc', 'skryt', 'komu', 'pozn', 'adv'))
     or coalesce(x ->> 'typ', '') not in ('zach', 'over', 'ini', 'odp', 'hod')
     or (x ? 'ab' and coalesce(x ->> 'ab', '') not in ('STR', 'DEX', 'AGI', 'CON', 'INT', 'WIS', 'CHA'))
     or (x ? 'dov' and (jsonb_typeof(x -> 'dov') <> 'string' or char_length(x ->> 'dov') > 40))
     or not public.mm_cislo(x -> 'dc', 1, 40) or not public.mm_cislo(x -> 'adv', -1, 1)
     or (x ? 'skryt' and jsonb_typeof(x -> 'skryt') <> 'boolean')
     or (x ? 'pozn' and (jsonb_typeof(x -> 'pozn') <> 'string' or char_length(x ->> 'pozn') > 200))
     or (x ? 'komu' and (jsonb_typeof(x -> 'komu') <> 'array' or jsonb_array_length(x -> 'komu') > 12
         or exists (select 1 from jsonb_array_elements(x -> 'komu') e where jsonb_typeof(e) <> 'string' or (e #>> '{}') !~ '^[a-z0-9-]{1,40}$'))) then
    raise exception 'neplatná výzva';
  end if;
  update public.vyzvy set zavrena = true where not zavrena and cas < now() - interval '6 hours';
  insert into public.vyzvy (data) values (x) returning id into i;
  delete from public.vyzvy where id <= i - 100;
  return i;
end $$;
create or replace function public.mm_vyzva_odpoved(p_id bigint, p_karta text, p_hod jsonb, p_token text default null) returns void
language plpgsql security definer set search_path = public as $$
declare v public.vyzvy; x jsonb := coalesce(p_hod, '{}'::jsonb);
begin
  select * into v from public.vyzvy where id = p_id for update;
  if v is null or v.zavrena then raise exception 'výzva už neplatí'; end if;
  if v.data ? 'komu' and jsonb_array_length(v.data -> 'komu') > 0 and not (v.data -> 'komu') ? p_karta then raise exception 'výzva není pro tuto postavu'; end if;
  if not public.mm_hrac_ok(p_karta, p_token) then raise exception 'přihlas se za svou postavu' using errcode = '42501'; end if;
  if jsonb_typeof(x) <> 'object' or octet_length(x::text) > 600
     or exists (select 1 from jsonb_object_keys(x) k where k not in ('tot', 'd', 'zav', 'txt', 'adv', 'n'))
     or not public.mm_cislo(x -> 'tot', -50, 999) or not public.mm_cislo(x -> 'd', 0, 100) or not public.mm_cislo(x -> 'zav', 1, 6) then
    raise exception 'neplatný hod';
  end if;
  update public.vyzvy set odpovedi = odpovedi || jsonb_build_object(p_karta, x) where id = p_id;
end $$;
create or replace function public.mm_vyzva_zavri(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  update public.vyzvy set zavrena = true where id = p_id or p_id is null;
end $$;

-- ===== Tajné zprávy hráč ↔ vypravěč =====
create or replace function public.mm_zprava(p_karta text, p_t text, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare i bigint; gm boolean := public.mm_je_gm();
begin
  if p_t is null or char_length(btrim(p_t)) not between 1 and 2000 then raise exception 'prázdná nebo dlouhá zpráva'; end if;
  if not exists (select 1 from public.karty where id = p_karta) then raise exception 'neznámá postava'; end if;
  if not gm and (not public.mm_karta_chranena(p_karta) or not public.mm_hrac_ok(p_karta, p_token)) then
    raise exception 'zprávy posílá jen přihlášený hráč' using errcode = '42501';
  end if;
  insert into public.zpravy (karta, od_gm, t) values (p_karta, gm, btrim(p_t)) returning id into i;
  delete from public.zpravy where karta = p_karta and id <= i - 200;
  return i;
end $$;
create or replace function public.mm_zpravy(p_karta text, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() and (not public.mm_karta_chranena(p_karta) or not public.mm_hrac_ok(p_karta, p_token)) then
    raise exception 'zprávy čte jen přihlášený hráč' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'cas', cas, 'gm', od_gm, 't', t) order by id) from public.zpravy where karta = p_karta), '[]'::jsonb);
end $$;
create or replace function public.mm_zpravy_gm() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'cas', cas, 'k', karta, 'gm', od_gm, 't', t) order by id)
    from (select * from public.zpravy order by id desc limit 300) z), '[]'::jsonb);
end $$;

-- Hráč si sám obsadí volný hráčský slot (bez přihlášení). Smí jen platný tah: volný slot hráčů
-- a postava, která v tomto kole ještě nejednala.
drop function if exists public.mm_boj_obsad(int, text);
create or replace function public.mm_boj_obsad(p_slot int, p_hrac text, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  s jsonb;
  v bigint;
begin
  select stav into s from public.boj where id = 'aktivni' for update;
  perform public.mm_boj_over(s, p_hrac, p_token);
  if s is null or coalesce((s ->> 'aktivni')::boolean, false) = false then
    raise exception 'žádný boj neprobíhá';
  end if;
  if coalesce(s -> 'sloty' -> p_slot ->> 't', '') <> 'h' then
    raise exception 'tento slot nepatří hráčům';
  end if;
  if coalesce(s -> 'obsazeni', '{}'::jsonb) ? p_slot::text then
    raise exception 'slot už je obsazený';
  end if;
  if not exists (select 1 from jsonb_array_elements(coalesce(s -> 'hraci', '[]'::jsonb)) h where h ->> 'id' = p_hrac) then
    raise exception 'neznámá postava';
  end if;
  if exists (select 1 from jsonb_each_text(coalesce(s -> 'obsazeni', '{}'::jsonb)) o where o.value = p_hrac) then
    raise exception 'postava už v tomto kole jednala';
  end if;
  s := jsonb_set(s, '{obsazeni}', coalesce(s -> 'obsazeni', '{}'::jsonb) || jsonb_build_object(p_slot::text, p_hrac));
  update public.boj set stav = s, verze = verze + 1, zmeneno = now() where id = 'aktivni' returning verze into v;
  return v;
end $$;

-- Příprava boje: hráč si sám zapíše hod iniciativy své postavy (bez přihlášení), jen dokud boj nezačal.
drop function if exists public.mm_boj_hod(text, int);
create or replace function public.mm_boj_hod(p_hrac text, p_hod int, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  s jsonb;
  v bigint;
  i int;
begin
  select stav into s from public.boj where id = 'aktivni' for update;
  perform public.mm_boj_over(s, p_hrac, p_token);
  if s is null or coalesce((s ->> 'priprava')::boolean, false) = false or coalesce((s ->> 'aktivni')::boolean, false) then
    raise exception 'boj se právě nepřipravuje';
  end if;
  if p_hod is null or p_hod < -10 or p_hod > 50 then
    raise exception 'neplatný hod';
  end if;
  select (h.ord - 1)::int into i from jsonb_array_elements(coalesce(s -> 'hraci', '[]'::jsonb)) with ordinality h(val, ord) where h.val ->> 'id' = p_hrac;
  if i is null then
    raise exception 'neznámá postava';
  end if;
  s := jsonb_set(s, array['hraci', i::text, 'hod'], to_jsonb(p_hod));
  update public.boj set stav = s, verze = verze + 1, zmeneno = now() where id = 'aktivni' returning verze into v;
  return v;
end $$;

-- Boj: celé číslo v rozmezí (nebo nic) – pomocník pro kontrolu vstupů od hráčů
create or replace function public.mm_cislo(v jsonb, lo int, hi int) returns boolean
language sql immutable as $$
  select v is null or jsonb_typeof(v) = 'null'
    or (jsonb_typeof(v) = 'number' and (v #>> '{}') ~ '^-?[0-9]{1,4}$' and (v #>> '{}')::int between lo and hi)
$$;

-- stavy postavy (2026-10-22): jeden seznam pro kartu i boj (názvy od 2026-10-24: paralyzovaný, spoután, otráven, vyděšen;
-- dřívější ochromen, zadržen, otrávený, vyděšený zůstávají pro starší data – web je při čtení převede) – stavy postavy s kartou se ukládají jen na kartě,
-- včetně stavů, které jí v boji dá vypravěč (vlastnosti zbraní, účinky); s koncem boje je web z karty zase odebere
create or replace function public.mm_stavy_pc_ok(x jsonb) returns boolean
language sql immutable as $$
  select jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 24 and not exists (
    select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'string' or not ((e #>> '{}') = any (array[
      'krvácí k4','krvácí k6','krvácí k8','sražen','omráčen','spoután','chycen','oslepen','ohlušen','neviditelný','otráven','vyděšen',
      'okouzlen','neschopný','paralyzovaný','zkamenělý',
      'zadržen','otrávený','vyděšený','ochromen','v bezvědomí','úhyb','soustředí','zapřeno','zbraň uvízla','zbraň selhala','zbraň praská',
      'odkrytý','zaskočen','přibodnut','ve vazbě','v dýmu','odzbrojen','bezohledný'])))
$$;

-- Boj: hráč z telefonu u své postavy – stavy, kryt, hody proti smrti, připravená akce, reakce (jen během přípravy nebo boje, jen povolené hodnoty)
drop function if exists public.mm_boj_hrac(text, text, jsonb);
create or replace function public.mm_boj_hrac(p_hrac text, p_pole text, p_hodnota jsonb, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  s jsonb;
  v bigint;
  i int;
  x jsonb := coalesce(p_hodnota, 'null'::jsonb);
begin
  select stav into s from public.boj where id = 'aktivni' for update;
  perform public.mm_boj_over(s, p_hrac, p_token);
  if s is null or not (coalesce((s ->> 'aktivni')::boolean, false) or coalesce((s ->> 'priprava')::boolean, false)) then
    raise exception 'žádný boj neprobíhá';
  end if;
  select (h.ord - 1)::int into i from jsonb_array_elements(coalesce(s -> 'hraci', '[]'::jsonb)) with ordinality h(val, ord) where h.val ->> 'id' = p_hrac;
  if i is null then
    raise exception 'neznámá postava';
  end if;
  if p_pole = 'stav' then
    if jsonb_typeof(x) = 'null' or x = '[]'::jsonb then
      s := s #- array['hraci', i::text, 'stav'];
    elsif public.mm_stavy_pc_ok(x) then
      s := jsonb_set(s, array['hraci', i::text, 'stav'], x);
    else
      raise exception 'neplatné stavy';
    end if;
  elsif p_pole = 'kryt' then
    if jsonb_typeof(x) = 'null' or x = '0'::jsonb then
      s := s #- array['hraci', i::text, 'kryt'];
    elsif x = '2'::jsonb or x = '5'::jsonb then
      s := jsonb_set(s, array['hraci', i::text, 'kryt'], x);
    else
      raise exception 'neplatný kryt';
    end if;
  elsif p_pole = 'ds' then
    if jsonb_typeof(x) = 'null' then
      s := s #- array['hraci', i::text, 'ds'];
    elsif jsonb_typeof(x) = 'object'
        and not exists (select 1 from jsonb_object_keys(x) k where k not in ('u', 'n', 'st'))
        and jsonb_typeof(x -> 'u') = 'number' and (x ->> 'u') ~ '^[0-3]$'
        and jsonb_typeof(x -> 'n') = 'number' and (x ->> 'n') ~ '^[0-3]$'
        and (not (x ? 'st') or x ->> 'st' in ('stab', 'mrtev')) then
      s := jsonb_set(s, array['hraci', i::text, 'ds'], x);
    else
      raise exception 'neplatné hody proti smrti';
    end if;
  elsif p_pole = 'ready' then
    if jsonb_typeof(x) = 'null' or x = '""'::jsonb then
      s := jsonb_set(s, '{ready}', coalesce(s -> 'ready', '{}'::jsonb) - p_hrac);
    elsif jsonb_typeof(x) = 'string' and char_length(x #>> '{}') <= 160 then
      s := jsonb_set(s, '{ready}', coalesce(s -> 'ready', '{}'::jsonb) || jsonb_build_object(p_hrac, x));
    else
      raise exception 'neplatná připravená akce';
    end if;
  elsif p_pole in ('hp', 'thp') then
    if jsonb_typeof(x) = 'null' then
      s := s #- array['hraci', i::text, p_pole];
    elsif jsonb_typeof(x) = 'number' and public.mm_cislo(x, case when p_pole = 'hp' then -999 else 0 end, 999) then
      s := jsonb_set(s, array['hraci', i::text, p_pole], x);
    else
      raise exception 'neplatné životy';
    end if;
  elsif p_pole = 'kye' then
    -- Know Your Enemy: koho si hráč prohlíží; odpověď (kyeI) doplní zařízení vypravěče
    if jsonb_typeof(x) = 'null' or x = '""'::jsonb then
      s := s #- array['hraci', i::text, 'kye'];
    elsif jsonb_typeof(x) = 'string' and char_length(x #>> '{}') <= 60 then
      s := jsonb_set(s, array['hraci', i::text, 'kye'], x);
    else
      raise exception 'neplatný cíl';
    end if;
  elsif p_pole = 'zdr' then
    if jsonb_typeof(x) = 'null' or x = '{}'::jsonb then
      s := s #- array['hraci', i::text, 'zdr'];
    elsif jsonb_typeof(x) = 'object' and (select count(*) from jsonb_object_keys(x)) <= 24 and not exists (
        select 1 from jsonb_each(x) e where char_length(e.key) > 60 or jsonb_typeof(e.value) <> 'number' or not public.mm_cislo(e.value, 0, 20)) then
      s := jsonb_set(s, array['hraci', i::text, 'zdr'], x);
    else
      raise exception 'neplatné zdroje';
    end if;
  elsif p_pole = 'zbrane' then
    if coalesce(s -> 'hraci' -> i ->> 'n', '') = '' then
      raise exception 'postava nemá jméno';
    end if;
    if jsonb_typeof(x) = 'null' or x = '[]'::jsonb then
      s := jsonb_set(s, '{zbrane}', coalesce(s -> 'zbrane', '{}'::jsonb) - (s -> 'hraci' -> i ->> 'n'));
    elsif jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 12 and not exists (
        select 1 from jsonb_array_elements(x) e
        where jsonb_typeof(e) <> 'object'
          or exists (select 1 from jsonb_object_keys(e) k where k not in ('n', 'b', 'z', 't', 'drt', 'pru', 'dal'))
          or jsonb_typeof(e -> 'n') is distinct from 'string' or char_length(e ->> 'n') not between 1 and 40
          or not public.mm_cislo(e -> 'b', -5, 30)
          or (e ? 'z' and (jsonb_typeof(e -> 'z') <> 'string' or (e ->> 'z') !~ '^[0-9]{0,2}d[0-9]{1,3}([+-][0-9]{1,2})?$'))
          or (e ? 't' and coalesce(e ->> 't', '') not in ('Slashing','Piercing','Bludgeoning','Fire','Cold','Lightning','Thunder','Acid','Poison','Necrotic','Radiant','Psychic','Force'))
          or exists (select 1 from unnest(array['drt', 'pru', 'dal']) f where e ? f and jsonb_typeof(e -> f) <> 'boolean')) then
      s := jsonb_set(s, '{zbrane}', coalesce(s -> 'zbrane', '{}'::jsonb) || jsonb_build_object(s -> 'hraci' -> i ->> 'n', x));
    else
      raise exception 'neplatné zbraně';
    end if;
  elsif p_pole = 'spol' then
    -- společník hráče v boji (2026-10-19): familiár, vyvolaný tvor, oř – spojenec s vlastníkem (vl), životy hpc/hpm sdílené
    -- s vypravěčem; {id, n, ac, hpc, hpm, ut, src?} přidá nebo přepíše (stavy a účinky od vypravěče zůstanou), {id, x: true} odebere
    if jsonb_typeof(x) <> 'object' or jsonb_typeof(x -> 'id') is distinct from 'string' or (x ->> 'id') !~ '^s[A-Za-z0-9_-]{1,40}$' then
      raise exception 'neplatný společník';
    end if;
    if exists (select 1 from jsonb_array_elements(coalesce(s -> 'npc', '[]'::jsonb)) q where q ->> 'id' = x ->> 'id' and coalesce(q ->> 'vl', '') <> p_hrac) then
      raise exception 'cizí společník';
    end if;
    if coalesce((x ->> 'x')::boolean, false) then
      s := jsonb_set(s, '{npc}', coalesce((select jsonb_agg(q) from jsonb_array_elements(coalesce(s -> 'npc', '[]'::jsonb)) q where q ->> 'id' <> x ->> 'id'), '[]'::jsonb));
      if s ? 'obsazeni' then
        s := jsonb_set(s, '{obsazeni}', coalesce((select jsonb_object_agg(kv.key, kv.value) from jsonb_each(s -> 'obsazeni') kv where kv.value #>> '{}' <> x ->> 'id'), '{}'::jsonb));
      end if;
    else
      if exists (select 1 from jsonb_object_keys(x) k where k not in ('id', 'n', 'ac', 'hpc', 'hpm', 'ut', 'src'))
         or jsonb_typeof(x -> 'n') is distinct from 'string' or char_length(x ->> 'n') not between 1 and 60
         or jsonb_typeof(x -> 'hpc') is distinct from 'number' or jsonb_typeof(x -> 'hpm') is distinct from 'number'
         or not public.mm_cislo(x -> 'ac', 0, 40) or not public.mm_cislo(x -> 'hpc', 0, 999) or not public.mm_cislo(x -> 'hpm', 1, 999)
         or (x ? 'src' and (jsonb_typeof(x -> 'src') <> 'string' or char_length(x ->> 'src') > 60))
         or (x ? 'ut' and (jsonb_typeof(x -> 'ut') <> 'array' or jsonb_array_length(x -> 'ut') > 8 or exists (
            select 1 from jsonb_array_elements(x -> 'ut') e
            where jsonb_typeof(e) <> 'object' or exists (select 1 from jsonb_object_keys(e) k where k not in ('n', 'b', 'z', 't'))
              or jsonb_typeof(e -> 'n') is distinct from 'string' or char_length(e ->> 'n') not between 1 and 40
              or not public.mm_cislo(e -> 'b', -5, 30)
              or (e ? 'z' and (jsonb_typeof(e -> 'z') <> 'string' or (e ->> 'z') !~ '^[0-9]{0,2}d[0-9]{1,3}([+-][0-9]{1,2})?$'))
              or (e ? 't' and coalesce(e ->> 't', '') not in ('Slashing','Piercing','Bludgeoning','Fire','Cold','Lightning','Thunder','Acid','Poison','Necrotic','Radiant','Psychic','Force'))))) then
        raise exception 'neplatný společník';
      end if;
      s := jsonb_set(s, '{npc}', coalesce((select jsonb_agg(q) from jsonb_array_elements(coalesce(s -> 'npc', '[]'::jsonb)) q where q ->> 'id' <> x ->> 'id'), '[]'::jsonb)
             || jsonb_build_array(coalesce((select q from jsonb_array_elements(coalesce(s -> 'npc', '[]'::jsonb)) q where q ->> 'id' = x ->> 'id'), '{}'::jsonb)
               || jsonb_build_object('id', x ->> 'id', 'n', x ->> 'n', 'str', 'h', 'druh', 'pacholek', 'vl', p_hrac, 'spol', true, 'ac', x -> 'ac', 'hpc', x -> 'hpc', 'hpm', x -> 'hpm', 'ut', coalesce(x -> 'ut', '[]'::jsonb))
               || case when x ? 'src' then jsonb_build_object('b', x ->> 'src') else '{}'::jsonb end));
    end if;
  elsif p_pole = 'hotovo' then
    -- hráč ukončil tah: kolo × 100 + slot
    if jsonb_typeof(x) = 'null' then
      s := jsonb_set(s, '{hotovo}', coalesce(s -> 'hotovo', '{}'::jsonb) - p_hrac);
    elsif public.mm_cislo(x, 0, 9999) and jsonb_typeof(x) = 'number' then
      s := jsonb_set(s, '{hotovo}', coalesce(s -> 'hotovo', '{}'::jsonb) || jsonb_build_object(p_hrac, x));
    else
      raise exception 'neplatný konec tahu';
    end if;
  elsif p_pole = 'tah' then
    -- účet tahu hráče (2026-10-31): {k: "kolo:tah", p, a, b, m, d, as, a2, ah, sl} – vypravěč vidí, co hráč v tahu použil
    if jsonb_typeof(x) = 'null' then
      s := jsonb_set(s, '{tahy}', coalesce(s -> 'tahy', '{}'::jsonb) - p_hrac);
    elsif jsonb_typeof(x) = 'object' and coalesce(x ->> 'k', '') ~ '^\d{1,4}:\d{1,3}$' and octet_length(x::text) <= 300
      and not exists (select 1 from jsonb_each(x) e where e.key <> 'k' and (e.key not in ('p', 'a', 'b', 'm', 'd', 'as', 'a2', 'ah', 'sl') or not public.mm_cislo(e.value, 0, 999))) then
      s := jsonb_set(s, '{tahy}', coalesce(s -> 'tahy', '{}'::jsonb) || jsonb_build_object(p_hrac, x));
    else
      raise exception 'neplatný účet tahu';
    end if;
  elsif p_pole = 'reak' then
    if x = 'true'::jsonb then
      s := jsonb_set(s, '{reak}', coalesce(s -> 'reak', '{}'::jsonb) || jsonb_build_object(p_hrac, 1));
    else
      s := jsonb_set(s, '{reak}', coalesce(s -> 'reak', '{}'::jsonb) - p_hrac);
    end if;
  else
    raise exception 'neznámé pole';
  end if;
  update public.boj set stav = s, verze = verze + 1, zmeneno = now() where id = 'aktivni' returning verze into v;
  return v;
end $$;

-- Boj: hráč z telefonu pošle útok (cíl, čím, hod, zranění; plošně SO a záchrana). Vyhodnotí ho vypravěč, který zná AC nepřátel.
drop function if exists public.mm_boj_utok(text, jsonb);
create or replace function public.mm_boj_utok(p_hrac text, p_utok jsonb, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  s jsonb;
  v bigint;
  u jsonb;
  ci jsonb;
  pl jsonb;
  x jsonb := coalesce(p_utok, '{}'::jsonb);
begin
  select stav into s from public.boj where id = 'aktivni' for update;
  perform public.mm_boj_over(s, p_hrac, p_token);
  if s is null or coalesce((s ->> 'aktivni')::boolean, false) = false then
    raise exception 'žádný boj neprobíhá';
  end if;
  if not exists (select 1 from jsonb_array_elements(coalesce(s -> 'hraci', '[]'::jsonb)) h where h ->> 'id' = p_hrac) then
    raise exception 'neznámá postava';
  end if;
  if jsonb_typeof(x) <> 'object' or exists (select 1 from jsonb_object_keys(x) k where k not in ('ci', 'cim', 'hod', 'd', 'adv', 'dmg', 't', 'drt', 'pru', 'plos', 'kmin', 'sl', 'sid', 'zv', 'wm', 'man', 'sram', 'lhar')) then
    raise exception 'neplatný útok';
  end if;
  -- Šrám Střelce (Grazing Shot, 2026-10-28): zranění při minutí (kostka Štěstěny + DEX)
  if x ? 'sram' and not public.mm_cislo(x -> 'sram', 1, 40) then
    raise exception 'neplatný šrám';
  end if;
  -- Lhářské kostky Střelce (2027-01-02): skutečný hod; v dmg je ohlášený součet, vypravěč ho může prokouknout
  if x ? 'lhar' and not public.mm_cislo(x -> 'lhar', 0, 300) then
    raise exception 'neplatné lhářské kostky';
  end if;
  -- manévr Battle Mastera se záchranou cíle (2026-10-25): jméno a SO; následek vyhodnotí vypravěč při potvrzení
  if x ? 'man' and (jsonb_typeof(x -> 'man') <> 'object' or exists (select 1 from jsonb_object_keys(x -> 'man') k where k not in ('n', 'dc'))
      or coalesce(x -> 'man' ->> 'n', '') not in ('Trip Attack', 'Menacing Attack', 'Pushing Attack', 'Disarming Attack', 'Goading Attack', 'Distracting Strike', 'Shield Bash')
      or not public.mm_cislo(x -> 'man' -> 'dc', 1, 40)) then
    raise exception 'neplatný manévr';
  end if;
  -- mistrovství zbraně (Weapon Mastery, 2026-10-24): jméno, SO Topple, zranění Graze
  if x ? 'wm' and (jsonb_typeof(x -> 'wm') <> 'object' or exists (select 1 from jsonb_object_keys(x -> 'wm') k where k not in ('n', 'dc', 'x'))
      or coalesce(x -> 'wm' ->> 'n', '') not in ('Cleave', 'Graze', 'Nick', 'Push', 'Sap', 'Slow', 'Topple', 'Vex')
      or not public.mm_cislo(x -> 'wm' -> 'dc', 1, 40) or not public.mm_cislo(x -> 'wm' -> 'x', 0, 10)) then
    raise exception 'neplatné mistrovství zbraně';
  end if;
  -- vlastnosti zbraně podle Artikulí (2026-10-20): kostka Závoje, zvolené a aktivní vlastnosti, Vpřed! / Půlmeč, SO záchrany
  if x ? 'zv' and (jsonb_typeof(x -> 'zv') <> 'object' or exists (select 1 from jsonb_object_keys(x -> 'zv') k where k not in ('z', 'r', 'v', 'a', 'vp', 'pm', 'dc'))
      or not public.mm_cislo(x -> 'zv' -> 'z', 0, 6) or not public.mm_cislo(x -> 'zv' -> 'dc', 1, 40)
      or (x -> 'zv' ? 'r' and coalesce(x -> 'zv' ->> 'r', '') not in ('', 'pok', 'poz'))
      or (x -> 'zv' ? 'vp' and jsonb_typeof(x -> 'zv' -> 'vp') <> 'boolean') or (x -> 'zv' ? 'pm' and jsonb_typeof(x -> 'zv' -> 'pm') <> 'boolean')
      or exists (select 1 from (values (x -> 'zv' -> 'v'), (x -> 'zv' -> 'a')) q(l) where l is not null and (jsonb_typeof(l) <> 'array' or jsonb_array_length(l) > 8
          or exists (select 1 from jsonb_array_elements(l) e where jsonb_typeof(e) <> 'string' or char_length(e #>> '{}') > 24)))) then
    raise exception 'neplatné vlastnosti zbraně';
  end if;
  -- útok společníka hráče (2026-10-19): sid = id spojence s vlastníkem p_hrac
  if x ? 'sid' and (jsonb_typeof(x -> 'sid') <> 'string' or not exists (
      select 1 from jsonb_array_elements(coalesce(s -> 'npc', '[]'::jsonb)) q where q ->> 'id' = x ->> 'sid' and q ->> 'vl' = p_hrac)) then
    raise exception 'cizí společník';
  end if;
  ci := x -> 'ci';
  if jsonb_typeof(ci) is distinct from 'array' or jsonb_array_length(ci) not between 1 and 12 or exists (
      select 1 from jsonb_array_elements(ci) e
      where jsonb_typeof(e) <> 'string' or not exists (select 1 from jsonb_array_elements(coalesce(s -> 'npc', '[]'::jsonb)) q where q ->> 'id' = e #>> '{}')) then
    raise exception 'neplatný cíl';
  end if;
  if not public.mm_cislo(x -> 'hod', -10, 60) or not public.mm_cislo(x -> 'd', 1, 20) or not public.mm_cislo(x -> 'adv', -1, 1) or not public.mm_cislo(x -> 'dmg', 0, 300) or not public.mm_cislo(x -> 'kmin', 15, 20)
     or (x ? 'cim' and (jsonb_typeof(x -> 'cim') <> 'string' or char_length(x ->> 'cim') > 60))
     or (x ? 't' and coalesce(x ->> 't', '') not in ('Slashing','Piercing','Bludgeoning','Fire','Cold','Lightning','Thunder','Acid','Poison','Necrotic','Radiant','Psychic','Force'))
     or (x ? 'drt' and jsonb_typeof(x -> 'drt') <> 'boolean') or (x ? 'pru' and jsonb_typeof(x -> 'pru') <> 'boolean')
     or (x ? 'sl' and coalesce(x ->> 'sl', '') !~ '^slot[1-9]p?$') then
    raise exception 'neplatné hodnoty útoku';
  end if;
  pl := x -> 'plos';
  if pl is not null and jsonb_typeof(pl) <> 'null' then
    if jsonb_typeof(pl) <> 'object' or exists (select 1 from jsonb_object_keys(pl) k where k not in ('ab', 'dc', 'pol'))
       or coalesce(pl ->> 'ab', '') not in ('STR', 'DEX', 'AGI', 'CON', 'INT', 'WIS', 'CHA') or jsonb_typeof(pl -> 'dc') is distinct from 'number' or not public.mm_cislo(pl -> 'dc', 1, 40)
       or (pl ? 'pol' and jsonb_typeof(pl -> 'pol') <> 'boolean') then
      raise exception 'neplatný plošný útok';
    end if;
  else
    pl := null;
    if jsonb_typeof(x -> 'hod') is distinct from 'number' then
      raise exception 'chybí hod na útok';
    end if;
  end if;
  if (select count(*) from jsonb_array_elements(coalesce(s -> 'utoky', '[]'::jsonb)) e where e ->> 'h' = p_hrac and e ->> 'stav' = 'ceka') >= 5 then
    raise exception 'příliš mnoho útoků čeká na vypravěče';
  end if;
  u := jsonb_build_object('id', 'u' || to_char(clock_timestamp(), 'YYMMDDHH24MISSMS') || (floor(random() * 900) + 100)::int, 'h', p_hrac, 'ci', ci,
    'cim', coalesce(x ->> 'cim', ''), 'hod', x -> 'hod', 'd', x -> 'd', 'adv', coalesce(x -> 'adv', '0'::jsonb), 'dmg', coalesce(x -> 'dmg', '0'::jsonb),
    't', coalesce(x -> 't', '"Slashing"'::jsonb), 'drt', coalesce(x -> 'drt', 'false'::jsonb), 'pru', coalesce(x -> 'pru', 'false'::jsonb),
    'kmin', coalesce(x -> 'kmin', '20'::jsonb), 'k', coalesce(s -> 'kolo', '1'::jsonb), 'stav', 'ceka');
  if pl is not null then
    u := u || jsonb_build_object('plos', jsonb_build_object('ab', pl -> 'ab', 'dc', pl -> 'dc', 'pol', coalesce(pl -> 'pol', 'false'::jsonb)));
  end if;
  if x ? 'sl' then u := u || jsonb_build_object('sl', x -> 'sl'); end if;
  if x ? 'sid' then u := u || jsonb_build_object('sid', x -> 'sid'); end if;
  if x ? 'zv' then u := u || jsonb_build_object('zv', x -> 'zv'); end if;
  -- mistrovství zbraně, manévr a Šrám (2026-10-28): dřív se jen kontrolovaly a do útoku neuložily – vypravěč je neviděl
  if x ? 'wm' then u := u || jsonb_build_object('wm', x -> 'wm'); end if;
  if x ? 'man' then u := u || jsonb_build_object('man', x -> 'man'); end if;
  if x ? 'sram' then u := u || jsonb_build_object('sram', x -> 'sram'); end if;
  if x ? 'lhar' then u := u || jsonb_build_object('lhar', x -> 'lhar'); end if;
  s := jsonb_set(s, '{utoky}', (select coalesce(jsonb_agg(e order by o), '[]'::jsonb) from (
      select e, o from jsonb_array_elements(coalesce(s -> 'utoky', '[]'::jsonb) || jsonb_build_array(u)) with ordinality t(e, o) order by o desc limit 30) w));
  update public.boj set stav = s, verze = verze + 1, zmeneno = now() where id = 'aktivni' returning verze into v;
  return v;
end $$;

-- Karty postav: uložení importované karty (kdokoli z družiny; jen kontrola tvaru a velikosti), smazání jen vypravěč
drop function if exists public.mm_karta_uloz(jsonb);
create or replace function public.mm_karta_uloz(p_karta jsonb, p_token text default null) returns text
language plpgsql security definer set search_path = public as $$
declare
  k jsonb := coalesce(p_karta, '{}'::jsonb);
  i text := k ->> 'id';
begin
  if jsonb_typeof(k) <> 'object' or octet_length(k::text) > 200000 then
    raise exception 'neplatná karta';
  end if;
  if i is null or i !~ '^[a-z0-9-]{1,40}$' or jsonb_typeof(k -> 'n') is distinct from 'string' or char_length(k ->> 'n') not between 1 and 60
     or not public.mm_cislo(k -> 'ac', 1, 40) or jsonb_typeof(k -> 'ac') is distinct from 'number'
     or not public.mm_cislo(k -> 'hp', 1, 999) or jsonb_typeof(k -> 'hp') is distinct from 'number' then
    raise exception 'karta potřebuje id, jméno, AC a životy';
  end if;
  if not public.mm_hrac_ok(i, p_token) then
    raise exception 'karta je chráněná heslem – přihlas se' using errcode = '42501';
  end if;
  insert into public.karty (id, karta) values (i, k)
    on conflict (id) do update set karta = excluded.karta, verze = public.karty.verze + 1, zmeneno = now();
  return i;
end $$;

create or replace function public.mm_karta_smaz(p_id text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  delete from public.karty where id = p_id;
  delete from public.hesla where karta = p_id;
  delete from public.relace_hracu where karta = p_id;
end $$;

-- Karty postav: trvalý stav (životy, dočasné HP, spotřebované zdroje a sloty, kostky životů, vyčerpání, inspirace, vybavení, peníze, poznámky)
drop function if exists public.mm_karta_stav(text, text, jsonb);
create or replace function public.mm_karta_stav(p_id text, p_pole text, p_hodnota jsonb, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  x jsonb := coalesce(p_hodnota, 'null'::jsonb);
  ok boolean;
  v bigint;
begin
  if p_id is null or p_id !~ '^[a-z0-9-]{1,40}$' then
    raise exception 'neplatná karta';
  end if;
  if not public.mm_hrac_ok(p_id, p_token) then
    raise exception 'karta je chráněná heslem – přihlas se' using errcode = '42501';
  end if;
  ok := case p_pole
    when 'hp' then public.mm_cislo(x, -999, 999)
    when 'thp' then public.mm_cislo(x, 0, 999)
    when 'kz' then public.mm_cislo(x, 0, 40)
    when 'vycerp' then public.mm_cislo(x, 0, 10)
    when 'insp' then jsonb_typeof(x) in ('boolean', 'null')
    when 'zdr' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and (select count(*) from jsonb_object_keys(x)) <= 40
      and not exists (select 1 from jsonb_each(x) e where char_length(e.key) > 60 or jsonb_typeof(e.value) <> 'number' or not public.mm_cislo(e.value, 0, 30)))
    when 'inv' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 300 and not exists (
      select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'object'
        or exists (select 1 from jsonb_object_keys(e) k where k not in ('n', 'q', 'w', 'pripoutano', 'mag', 'obl', 'nab', 'v', 'pozn', 'typ', 'def'))
        -- vlastní předmět z Dílny vypravěče (2026-10-28): popis mechaniky, obsah kontroluje web (vecDefNorm), tady jen tvar a velikost
        or (e ? 'def' and (jsonb_typeof(e -> 'def') <> 'object' or octet_length((e -> 'def')::text) > 2000))
        or (e ? 'typ' and coalesce(e ->> 'typ', '') not in ('boj', 'spo', 'mag', 'cen', 'vys'))
        or (e ? 'pozn' and (jsonb_typeof(e -> 'pozn') <> 'string' or char_length(e ->> 'pozn') > 300))
        or (e ? 'v' and (jsonb_typeof(e -> 'v') <> 'string' or char_length(e ->> 'v') not between 1 and 80))
        or (e ? 'obl' and jsonb_typeof(e -> 'obl') <> 'boolean') or (e ? 'nab' and not public.mm_cislo(e -> 'nab', 0, 99))
        or jsonb_typeof(e -> 'n') is distinct from 'string' or char_length(e ->> 'n') not between 1 and 80 or not public.mm_cislo(e -> 'q', 0, 9999)
        or (e ? 'w' and (jsonb_typeof(e -> 'w') <> 'string' or char_length(e ->> 'w') > 20))
        or (e ? 'mag' and (jsonb_typeof(e -> 'mag') <> 'string' or (e ->> 'mag') !~ '^[a-z0-9-]{1,60}$'))))
    -- složky vybavení (2026-10-23): [{n, nen?}] – nen = postava složku nenese (kůň, vůz), nepočítá se do nosnosti
    when 'slozky' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 20 and not exists (
      select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'object' or exists (select 1 from jsonb_object_keys(e) k where k not in ('n', 'nen'))
        or jsonb_typeof(e -> 'n') is distinct from 'string' or char_length(e ->> 'n') not between 1 and 40 or (e ? 'nen' and jsonb_typeof(e -> 'nen') <> 'boolean')))
    when 'pen' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and not exists (
      select 1 from jsonb_each(x) e where e.key not in ('CP', 'SP', 'EP', 'GP', 'PP') or jsonb_typeof(e.value) <> 'number' or (e.value #>> '{}') !~ '^[0-9]{1,7}$'))
    when 'pozn' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'string' and char_length(x #>> '{}') <= 4000)
    -- vystřelené střelivo od posledního sebrání po boji (2026-10-27): {název věci: počet}
    when 'mun' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and (select count(*) from jsonb_object_keys(x)) <= 20
      and not exists (select 1 from jsonb_each(x) e where char_length(e.key) not between 1 and 80 or not public.mm_cislo(e.value, 0, 999)))
    -- duše postavy (Artikule): Svědomí 0–10, body hříchu a dobrých skutků, vyznání, Ctnosti a Neřesti, stupeň featu víry, odkaz na postavu v Družině
    when 'sv' then public.mm_cislo(x, 0, 10)
    when 'hr' then public.mm_cislo(x, 0, 99)
    when 'sk' then public.mm_cislo(x, 0, 99)
    when 'duse' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object'
      and not exists (select 1 from jsonb_object_keys(x) k where k not in ('vz', 'ctn', 'ner', 'fs', 'dr'))
      and (not x ? 'vz' or x ->> 'vz' in ('kal', 'kat', 'old'))
      and (not x ? 'fs' or public.mm_cislo(x -> 'fs', 1, 3))
      and (not x ? 'dr' or (jsonb_typeof(x -> 'dr') = 'string' and (x ->> 'dr') ~ '^[a-z0-9-]{1,40}$'))
      and not exists (select 1 from unnest(array['ctn', 'ner']) f where x ? f and (jsonb_typeof(x -> f) <> 'array' or jsonb_array_length(x -> f) > 3
        or exists (select 1 from jsonb_array_elements(x -> f) e where jsonb_typeof(e) <> 'string' or char_length(e #>> '{}') not between 1 and 40))))
    -- naučené šermířské techniky a zápasnické chvaty (id)
    when 'tech' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 30
      and not exists (select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'string' or (e #>> '{}') !~ '^[a-z0-9-]{1,40}$'))
    -- účinky s trváním v herním čase: {n, h (hodiny), do (herní hodina konce), kon}
    when 'uc' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 30 and not exists (
      select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'object'
        or exists (select 1 from jsonb_object_keys(e) k where k not in ('n', 'h', 'do', 'kon', 'ac', 'acmin'))
        or (e ? 'ac' and not public.mm_cislo(e -> 'ac', -10, 10)) or (e ? 'acmin' and not public.mm_cislo(e -> 'acmin', 0, 30))
        or jsonb_typeof(e -> 'n') is distinct from 'string' or char_length(e ->> 'n') not between 1 and 80
        or (e ? 'h' and (jsonb_typeof(e -> 'h') <> 'number' or (e ->> 'h')::numeric not between 0 and 8760))
        or (e ? 'do' and (jsonb_typeof(e -> 'do') <> 'number' or abs((e ->> 'do')::numeric) > 1e9))
        or (e ? 'kon' and jsonb_typeof(e -> 'kon') <> 'boolean')))
    -- nemoci, jedy a kletby s průběhem v herním čase (2026-10-31, 10n-neduhy.js)
    when 'ned' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 12 and octet_length(x::text) <= 6000 and not exists (
      select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'object'
        or exists (select 1 from jsonb_object_keys(e) k where k not in ('id', 'n', 'typ', 'ab', 'dc', 'int', 'cil', 'uc', 'st', 'ok', 'nok', 'dalsi', 'do', 'pz'))
        or jsonb_typeof(e -> 'n') is distinct from 'string' or char_length(e ->> 'n') not between 1 and 80
        or coalesce(e ->> 'typ', '') not in ('nemoc', 'jed', 'kletba')
        or (e ? 'ab' and coalesce(e ->> 'ab', '') not in ('STR', 'DEX', 'CON', 'INT', 'WIS', 'CHA'))
        or (e ? 'dc' and not public.mm_cislo(e -> 'dc', 1, 30)) or (e ? 'int' and not public.mm_cislo(e -> 'int', 0, 720))
        or (e ? 'cil' and not public.mm_cislo(e -> 'cil', 0, 9)) or (e ? 'ok' and not public.mm_cislo(e -> 'ok', 0, 99)) or (e ? 'nok' and not public.mm_cislo(e -> 'nok', 0, 99))
        or (e ? 'uc' and coalesce(e ->> 'uc', '') not in ('', 'vycerp', 'stav'))
        or (e ? 'st' and (jsonb_typeof(e -> 'st') <> 'string' or char_length(e ->> 'st') > 30))
        or (e ? 'pz' and (jsonb_typeof(e -> 'pz') <> 'string' or char_length(e ->> 'pz') > 200))
        or (e ? 'id' and (jsonb_typeof(e -> 'id') <> 'string' or char_length(e ->> 'id') > 20))
        or exists (select 1 from unnest(array['dalsi', 'do']) f where e ? f and (jsonb_typeof(e -> f) <> 'number' or abs((e ->> f)::numeric) > 1e9))))
    -- stavy mimo boj, bez štítu, změny připravených kouzel, společníci a doplňky hráče
    when 'stavy' then jsonb_typeof(x) = 'null' or public.mm_stavy_pc_ok(x)
    when 'bezstit' then jsonb_typeof(x) in ('boolean', 'null')
    -- hody proti smrti mimo boj (2026-10-19): {u, n, st?}
    when 'ds' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and not exists (select 1 from jsonb_object_keys(x) k where k not in ('u', 'n', 'st'))
        and public.mm_cislo(coalesce(x -> 'u', '0'::jsonb), 0, 3) and public.mm_cislo(coalesce(x -> 'n', '0'::jsonb), 0, 3) and (not x ? 'st' or x ->> 'st' in ('stab', 'mrtev')))
    when 'kpn' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 80 and not exists (select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'string' or char_length(e #>> '{}') not between 1 and 60))
    when 'kpx' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 80 and not exists (select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'string' or char_length(e #>> '{}') not between 1 and 60))
    when 'spol' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 8 and octet_length(x::text) <= 30000 and not exists (
        select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'object' or jsonb_typeof(e -> 'n') is distinct from 'string' or char_length(e ->> 'n') not between 1 and 60))
    when 'dopl' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and octet_length(x::text) <= 30000
        and not exists (select 1 from jsonb_each(x) e where e.key not in ('utoky', 'rysy', 'zdat', 'zbroj', 'zbrane', 'nastroje', 'jazyky', 'bez') or jsonb_typeof(e.value) <> 'array' or jsonb_array_length(e.value) > 80))
    when 'mun' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and (select count(*) from jsonb_object_keys(x)) <= 20
        and not exists (select 1 from jsonb_each(x) e where char_length(e.key) > 60 or jsonb_typeof(e.value) <> 'string' or char_length(e.value #>> '{}') > 80))
    -- pravidla postavy (2026-10-17): povolání a úrovně, přepsaná skóre, odebrané rozdíly z PDF, vlastní úpravy
    when 'tridy' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) between 1 and 6 and not exists (
        select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'object' or exists (select 1 from jsonb_object_keys(e) k where k not in ('n', 'u'))
          or jsonb_typeof(e -> 'n') is distinct from 'string' or char_length(e ->> 'n') not between 1 and 40 or jsonb_typeof(e -> 'u') is distinct from 'number' or not public.mm_cislo(e -> 'u', 1, 20)))
    when 'vlU' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and not exists (
        select 1 from jsonb_each(x) e where e.key not in ('STR', 'DEX', 'AGI', 'CON', 'INT', 'WIS', 'CHA') or jsonb_typeof(e.value) <> 'number' or not public.mm_cislo(e.value, 1, 30)))
    when 'pdfx' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 80 and not exists (
        select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'string' or char_length(e #>> '{}') > 60))
    when 'upr' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 30 and not exists (
        select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'object' or exists (select 1 from jsonb_object_keys(e) k where k not in ('c', 'v', 'n'))
          or jsonb_typeof(e -> 'c') is distinct from 'string' or char_length(e ->> 'c') > 20 or jsonb_typeof(e -> 'v') is distinct from 'number' or not public.mm_cislo(e -> 'v', -20, 20)
          or (e ? 'n' and (jsonb_typeof(e -> 'n') <> 'string' or char_length(e ->> 'n') > 40))))
    -- přídavky k útokům a hodům (2026-10-17): zapnuté přepínače (Rage, Bless…) – jen názvy
    when 'pri' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 20 and not exists (
        select 1 from jsonb_array_elements(x) e where jsonb_typeof(e) <> 'string' or char_length(e #>> '{}') > 40))
    -- Předzvěst věštce (Portent, 2026-10-22): hody d20 z dlouhého odpočinku, nejvýš 3
    when 'port' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'array' and jsonb_array_length(x) <= 3 and not exists (
        select 1 from jsonb_array_elements(x) e where not public.mm_cislo(e, 1, 20)))
    -- portrét (zmenšený obrázek jako data URL), podoba (Wild Shape, Polymorph), vypočtené bonusy pro hody z Discordu
    when 'img' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'string' and char_length(x #>> '{}') <= 60000 and (x #>> '{}') ~ '^data:image/(jpeg|webp|png);base64,[A-Za-z0-9+/=]+$')
    when 'forma' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and octet_length(x::text) <= 4000
        and not exists (select 1 from jsonb_object_keys(x) k where k not in ('n', 'src', 'typ', 'ac', 'rych', 'ut', 'vl', 'hp'))
        and jsonb_typeof(x -> 'n') = 'string' and char_length(x ->> 'n') between 1 and 60 and coalesce(x ->> 'typ', '') in ('ws', 'poly')
        and (not x ? 'src' or (jsonb_typeof(x -> 'src') = 'string' and (x ->> 'src') ~ '^[a-z0-9-]{1,60}$'))
        and (not x ? 'ac' or public.mm_cislo(x -> 'ac', 1, 40)) and (not x ? 'hp' or public.mm_cislo(x -> 'hp', 1, 999))
        and (not x ? 'ut' or (jsonb_typeof(x -> 'ut') = 'array' and jsonb_array_length(x -> 'ut') <= 8))
        and (not x ? 'vl' or (jsonb_typeof(x -> 'vl') = 'object' and not exists (select 1 from jsonb_each(x -> 'vl') e where e.key not in ('STR', 'DEX', 'AGI', 'CON') or not public.mm_cislo(e.value, 1, 30)))))
    when 'mods' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and octet_length(x::text) <= 3000
        and not exists (select 1 from jsonb_object_keys(x) k where k not in ('ov', 'za', 'dv', 'in', 'n')))
    -- obětování zbroje (Artikule › Zbroj): kolikrát byla zbroj / štít obětována
    when 'zbrU' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and not exists (
        select 1 from jsonb_each(x) e where e.key not in ('Vycpávaná', 'Kroužková', 'Plátová', 'Komplexní', 'Štít') or jsonb_typeof(e.value) <> 'number' or not public.mm_cislo(e.value, 0, 10)))
    -- vlastnosti zbraní podle Artikulí, jak si je hráč nastavil (2026-10-18): {"Dlouhý meč": {"vl": ["Šikovná", …], "t": ["Slashing", "Piercing"]}}
    when 'zbrVl' then jsonb_typeof(x) = 'null' or (jsonb_typeof(x) = 'object' and octet_length(x::text) <= 6000 and not exists (
        select 1 from jsonb_each(x) e where char_length(e.key) > 80 or jsonb_typeof(e.value) <> 'object'
          or exists (select 1 from jsonb_object_keys(e.value) k where k not in ('vl', 't'))
          or jsonb_typeof(e.value -> 'vl') is distinct from 'array' or jsonb_array_length(e.value -> 'vl') > 17
          or exists (select 1 from jsonb_array_elements(e.value -> 'vl') q where coalesce(q #>> '{}', '') not in ('Drtivá', 'Průrazná', 'Šikovná', 'Ostrá', 'Půlmeč', 'Ratiště', 'Do slabin!', 'Strhující', 'Vpřed!', 'Štěpící', 'Hrom a kouř!', 'Krvežíznivá', 'Omračující', 'Ničivá', 'Odvetná', 'Přibodnutí', 'Nepřímá'))
          or (e.value ? 't' and (jsonb_typeof(e.value -> 't') <> 'array' or jsonb_array_length(e.value -> 't') > 3
            or exists (select 1 from jsonb_array_elements(e.value -> 't') q where coalesce(q #>> '{}', '') not in ('Slashing', 'Piercing', 'Bludgeoning'))))))
    else false end;
  if not coalesce(ok, false) then
    raise exception 'neplatná hodnota (%)', p_pole;
  end if;
  insert into public.karty (id, stav) values (p_id, '{}'::jsonb) on conflict (id) do nothing;
  update public.karty set stav = case when jsonb_typeof(x) = 'null' then stav - p_pole else jsonb_set(stav, array[p_pole], x) end,
    verze = verze + 1, zmeneno = now() where id = p_id returning verze into v;
  return v;
end $$;

-- ===== Věci mezi kartami a v pokladně (2026-10-19) =====
-- vybavení karty: stav.inv, dokud ho nikdo nezměnil, platí karta.vybaveni z PDF
-- (karty z obsahu webu nemají v databázi kartu, jen stav – výchozí vybavení pak pošle prohlížeč jako p_zaklad)
create or replace function public.mm_inv(k text, p_zaklad jsonb default null) returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select coalesce(stav -> 'inv', karta -> 'vybaveni') from public.karty where id = k),
    case when jsonb_typeof(p_zaklad) = 'array' and jsonb_array_length(p_zaklad) <= 300 then p_zaklad end, '[]'::jsonb)
$$;
-- odebere q kusů věci jménem n (bez ohledu na velikost písmen); vrátí {inv, vec} – vec je kopie předmětu s počtem q
create or replace function public.mm_inv_uber(inv jsonb, n text, q int) returns jsonb
language plpgsql immutable set search_path = public as $$
declare i int := 0; e jsonb; m int;
begin
  if q is null or q < 1 then raise exception 'neplatný počet'; end if;
  for e in select * from jsonb_array_elements(coalesce(inv, '[]'::jsonb)) loop
    if lower(trim(e ->> 'n')) = lower(trim(n)) and coalesce((e ->> 'q')::int, 1) >= q then
      m := coalesce((e ->> 'q')::int, 1) - q;
      if m <= 0 then inv := inv - i; else inv := jsonb_set(inv, array[i::text, 'q'], to_jsonb(m)); end if;
      return jsonb_build_object('inv', inv, 'vec', (e - 'pripoutano' - 'obl' - 'v') || jsonb_build_object('q', q));
    end if;
    i := i + 1;
  end loop;
  raise exception 'tolik kusů (%) nemáš', n;
end $$;
-- přidá věc: ke stejné věci (jméno, magický předmět, ne v batohu) se přičte počet, jinak nový řádek
create or replace function public.mm_inv_pridej(inv jsonb, v jsonb) returns jsonb
language plpgsql immutable set search_path = public as $$
declare i int := 0; e jsonb;
begin
  for e in select * from jsonb_array_elements(coalesce(inv, '[]'::jsonb)) loop
    if lower(trim(e ->> 'n')) = lower(trim(v ->> 'n')) and coalesce(e ->> 'mag', '') = coalesce(v ->> 'mag', '') and not (e ? 'v')
      and coalesce(e -> 'def', 'null'::jsonb) = coalesce(v -> 'def', 'null'::jsonb) then
      return jsonb_set(inv, array[i::text, 'q'], to_jsonb(coalesce((e ->> 'q')::int, 1) + coalesce((v ->> 'q')::int, 1)));
    end if;
    i := i + 1;
  end loop;
  return coalesce(inv, '[]'::jsonb) || jsonb_build_array(v);
end $$;
create or replace function public.mm_vec_ok(v jsonb) returns boolean
language sql immutable set search_path = public as $$
  select jsonb_typeof(v) = 'object' and jsonb_typeof(v -> 'n') = 'string' and char_length(v ->> 'n') between 1 and 80
    and jsonb_typeof(v -> 'q') = 'number' and public.mm_cislo(v -> 'q', 1, 9999)
    and not exists (select 1 from jsonb_object_keys(v) k where k not in ('n', 'q', 'mag', 'w', 'pozn', 'nab', 'def'))
    and (not v ? 'def' or (jsonb_typeof(v -> 'def') = 'object' and octet_length((v -> 'def')::text) <= 2000))
    and (not v ? 'mag' or (jsonb_typeof(v -> 'mag') = 'string' and (v ->> 'mag') ~ '^[a-z0-9-]{1,60}$'))
    and (not v ? 'w' or (jsonb_typeof(v -> 'w') = 'string' and char_length(v ->> 'w') <= 20))
    and (not v ? 'pozn' or (jsonb_typeof(v -> 'pozn') = 'string' and char_length(v ->> 'pozn') <= 300))
$$;
-- dar spolubojovníkovi: hráč (za svou kartu p_od) nebo vypravěč přesune q kusů věci p_n na kartu p_komu
drop function if exists public.mm_inv(text);
drop function if exists public.mm_karta_dar(text, text, text, int, text);
drop function if exists public.mm_pokladna_vec(jsonb, int, text, text);
create or replace function public.mm_karta_dar(p_od text, p_komu text, p_n text, p_q int, p_token text default null, p_zaklad jsonb default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare r jsonb; kn_od text; kn_komu text; v bigint;
begin
  if p_od is null or p_komu is null or p_od = p_komu or p_od !~ '^[a-z0-9-]{1,40}$' or p_komu !~ '^[a-z0-9-]{1,40}$' or char_length(coalesce(p_n, '')) not between 1 and 80 then
    raise exception 'neplatný dar';
  end if;
  if not public.mm_hrac_ok(p_od, p_token) then raise exception 'karta je chráněná heslem – přihlas se' using errcode = '42501'; end if;
  insert into public.karty (id, stav) values (p_od, '{}'::jsonb), (p_komu, '{}'::jsonb) on conflict (id) do nothing;
  perform 1 from public.karty where id in (p_od, p_komu) order by id for update;
  select coalesce(karta ->> 'n', id) into kn_od from public.karty where id = p_od;
  select coalesce(karta ->> 'n', id) into kn_komu from public.karty where id = p_komu;
  r := public.mm_inv_uber(public.mm_inv(p_od), p_n, p_q);
  update public.karty set stav = jsonb_set(stav, '{inv}', r -> 'inv'), verze = verze + 1, zmeneno = now() where id = p_od;
  update public.karty set stav = jsonb_set(stav, '{inv}', public.mm_inv_pridej(public.mm_inv(p_komu, p_zaklad), r -> 'vec')), verze = verze + 1, zmeneno = now() where id = p_komu returning verze into v;
  insert into public.hody (data) values (jsonb_build_object('k', p_od, 'kdo', kn_od, 'co', 'Dar', 'txt', format('%s ×%s → %s', p_n, p_q, kn_komu))),
    (jsonb_build_object('k', p_komu, 'kdo', kn_komu, 'co', 'Dar', 'txt', format('%s ×%s od %s', p_n, p_q, kn_od)));
  return v;
end $$;
-- věci v pokladně družiny (stav.veci): p_smer 1 vloží (z karty p_karta, vypravěč i bez karty – kořist), −1 vybere (na kartu p_karta)
create or replace function public.mm_pokladna_vec(p_vec jsonb, p_smer int, p_karta text default null, p_token text default null, p_zaklad jsonb default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare st jsonb; veci jsonb; r jsonb; vec jsonb; kdo text := 'Vypravěč'; n text := p_vec ->> 'n'; q int;
begin
  if not public.mm_je_gm() then
    if p_karta is null or not public.mm_karta_chranena(p_karta) or not public.mm_hrac_ok(p_karta, p_token) then
      raise exception 'pokladnu mění jen přihlášený hráč nebo vypravěč' using errcode = '42501';
    end if;
  end if;
  if p_smer not in (1, -1) or jsonb_typeof(coalesce(p_vec, 'null'::jsonb)) <> 'object' or char_length(coalesce(n, '')) not between 1 and 80
     or jsonb_typeof(p_vec -> 'q') is distinct from 'number' or not public.mm_cislo(p_vec -> 'q', 1, 9999) then
    raise exception 'neplatná věc';
  end if;
  q := (p_vec ->> 'q')::int;
  if p_karta is not null then
    if p_karta !~ '^[a-z0-9-]{1,40}$' then raise exception 'neplatná karta'; end if;
    insert into public.karty (id, stav) values (p_karta, '{}'::jsonb) on conflict (id) do nothing;
    perform 1 from public.karty where id = p_karta for update;
    select coalesce(karta ->> 'n', p_karta) into kdo from public.karty where id = p_karta;
  end if;
  select hodnota into st from public.nastaveni where klic = 'pokladna' for update;
  st := coalesce(st, '{}'::jsonb); veci := coalesce(st -> 'veci', '[]'::jsonb);
  if p_smer = 1 then
    if p_karta is not null then
      r := public.mm_inv_uber(public.mm_inv(p_karta, p_zaklad), n, q); vec := r -> 'vec';
      update public.karty set stav = jsonb_set(stav, '{inv}', r -> 'inv'), verze = verze + 1, zmeneno = now() where id = p_karta;
    else
      if not public.mm_vec_ok(p_vec) then raise exception 'neplatná věc'; end if;
      vec := p_vec;
    end if;
    veci := public.mm_inv_pridej(veci, vec);
  else
    r := public.mm_inv_uber(veci, n, q); veci := r -> 'inv'; vec := r -> 'vec';
    if p_karta is not null then
      update public.karty set stav = jsonb_set(stav, '{inv}', public.mm_inv_pridej(public.mm_inv(p_karta, p_zaklad), vec)), verze = verze + 1, zmeneno = now() where id = p_karta;
    end if;
  end if;
  if jsonb_array_length(veci) > 200 then raise exception 'pokladna je plná'; end if;
  st := st || jsonb_build_object('veci', veci, 'log', (select coalesce(jsonb_agg(x), '[]'::jsonb) from (select x from jsonb_array_elements(
      jsonb_build_array(jsonb_build_object('cas', now(), 'kdo', kdo, 'vec', format('%s%s ×%s', case when p_smer = 1 then '+' else '−' end, n, q))) || coalesce(st -> 'log', '[]'::jsonb)) x limit 60) q));
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('pokladna', st, now()) on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
  return st;
end $$;
revoke all on function public.mm_inv(text, jsonb), public.mm_inv_uber(jsonb, text, int), public.mm_inv_pridej(jsonb, jsonb), public.mm_vec_ok(jsonb) from public, anon, authenticated;
grant execute on function public.mm_karta_dar(text, text, text, int, text, jsonb), public.mm_pokladna_vec(jsonb, int, text, text, jsonb) to anon, authenticated;

-- léčení spojence (2026-10-17): hráč za svou postavu (p_od) vyléčí jinou kartu – přičte životy do maxima (posílá ho klient,
-- pravidla postavy počítá prohlížeč); umírající postavu v běžícím boji stabilizuje (Artikule: do konce boje mimo hru)
create or replace function public.mm_karta_lecit(p_id text, p_hp int, p_max int, p_od text, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare st jsonb; cur int; nov int; s jsonb; h jsonb; i int; v bigint; zm boolean := false;
begin
  if p_id is null or p_id !~ '^[a-z0-9-]{1,40}$' or p_od is null or p_od !~ '^[a-z0-9-]{1,40}$' then
    raise exception 'neplatná karta';
  end if;
  if p_hp is null or p_hp not between 1 and 300 or p_max is null or p_max not between 1 and 999 then
    raise exception 'neplatné léčení';
  end if;
  if not public.mm_hrac_ok(p_od, p_token) then
    raise exception 'léčí jen přihlášený hráč za svou postavu' using errcode = '42501';
  end if;
  select stav into st from public.karty where id = p_id for update;
  if not found then
    raise exception 'neznámá karta';
  end if;
  cur := case when jsonb_typeof(st -> 'hp') = 'number' then (st ->> 'hp')::int else p_max end;
  nov := least(p_max, greatest(0, cur) + p_hp);
  st := case when nov >= p_max then st - 'hp' else jsonb_set(st, '{hp}', to_jsonb(nov)) end;
  select stav into s from public.boj where id = 'aktivni' for update;
  -- hody proti smrti jsou na kartě (2026-10-22): v běžícím boji léčení umírajícího stabilizuje, mimo boj se probere
  if jsonb_typeof(st -> 'ds') = 'object' and coalesce(st -> 'ds' ->> 'st', '') <> 'mrtev' then
    if s is not null and coalesce((s ->> 'aktivni')::boolean, false)
        and exists (select 1 from jsonb_array_elements(coalesce(s -> 'hraci', '[]'::jsonb)) e where public.mm_boj_karta(e) = p_id) then
      st := jsonb_set(st, '{ds}', jsonb_build_object('u', 3, 'n', coalesce(st -> 'ds' -> 'n', '0'::jsonb), 'st', 'stab'));
    else
      st := st - 'ds';
    end if;
  end if;
  update public.karty set stav = st, verze = verze + 1, zmeneno = now() where id = p_id returning verze into v;
  if s is not null and coalesce((s ->> 'aktivni')::boolean, false) then
    for i in 0 .. coalesce(jsonb_array_length(s -> 'hraci'), 0) - 1 loop
      h := s -> 'hraci' -> i;
      if public.mm_boj_karta(h) = p_id and jsonb_typeof(h -> 'ds') = 'object' and coalesce(h -> 'ds' ->> 'st', '') = '' then
        s := jsonb_set(s, array['hraci', i::text, 'ds'], jsonb_build_object('u', 3, 'n', coalesce(h -> 'ds' -> 'n', '0'::jsonb), 'st', 'stab'));
        zm := true;
      end if;
    end loop;
    if zm then
      update public.boj set stav = s, verze = verze + 1, zmeneno = now() where id = 'aktivni';
    end if;
  end if;
  return v;
end $$;
revoke all on function public.mm_karta_lecit(text, int, int, text, text) from public;
grant execute on function public.mm_karta_lecit(text, int, int, text, text) to anon, authenticated;
-- rána vyléčena (2026-10-21): přihlášený hráč (za svou postavu, p_od) nebo vypravěč odebere kritické zranění z herního stavu
-- (hra.krit[jméno][p_j]); jako u léčení smí hráč ošetřit i spolubojovníka. Změna hra spustí puls, takže ji vypravěč i hráči uvidí hned.
drop function if exists public.mm_rana_vylecena(text, text, int, text);
create or replace function public.mm_rana_vylecena(p_od text, p_jmeno text, p_j int, p_token text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare h jsonb; r jsonb; n jsonb;
begin
  if p_jmeno is null or char_length(p_jmeno) not between 1 and 80 or p_j is null or p_j not between 0 and 99 then
    raise exception 'neplatná rána';
  end if;
  if not public.mm_je_gm() then
    if p_od is null or p_od !~ '^[a-z0-9-]{1,40}$' or not public.mm_hrac_ok(p_od, p_token) then
      raise exception 'rány léčí jen přihlášený hráč za svou postavu' using errcode = '42501';
    end if;
  end if;
  select hodnota into h from public.nastaveni where klic = 'hra' for update;
  r := coalesce(h, '{}'::jsonb) -> 'krit' -> p_jmeno;
  if r is null or jsonb_typeof(r) <> 'array' or p_j >= jsonb_array_length(r) then
    raise exception 'taková rána není';
  end if;
  n := coalesce(h, '{}'::jsonb) -> 'krit';
  r := r - p_j;
  n := case when jsonb_array_length(r) = 0 then n - p_jmeno else jsonb_set(n, array[p_jmeno], r) end;
  n := coalesce(h, '{}'::jsonb) || jsonb_build_object('krit', n);
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('hra', n, now())
  on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
  return n -> 'krit';
end $$;
revoke all on function public.mm_rana_vylecena(text, text, int, text) from public;
grant execute on function public.mm_rana_vylecena(text, text, int, text) to anon, authenticated;

-- Bardic Inspiration spojenci (2026-10-17): bard (p_od, přihlášený za svou postavu) dá kostku jiné kartě – nahradí předchozí kostku v pri
create or replace function public.mm_karta_bardic(p_id text, p_kostka int, p_od text, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare st jsonb; p jsonb; v bigint;
begin
  if p_id is null or p_id !~ '^[a-z0-9-]{1,40}$' or p_od is null or p_od !~ '^[a-z0-9-]{1,40}$' or p_id = p_od then
    raise exception 'neplatná karta';
  end if;
  if p_kostka is null or p_kostka not in (6, 8, 10, 12) then raise exception 'neplatná kostka'; end if;
  if not public.mm_hrac_ok(p_od, p_token) then
    raise exception 'inspiraci dává jen přihlášený hráč za svou postavu' using errcode = '42501';
  end if;
  select stav into st from public.karty where id = p_id for update;
  if not found then raise exception 'neznámá karta'; end if;
  select coalesce(jsonb_agg(e), '[]'::jsonb) into p from jsonb_array_elements(case when jsonb_typeof(st -> 'pri') = 'array' then st -> 'pri' else '[]'::jsonb end) e
    where (e #>> '{}') !~ '^Bardic ';
  p := p || to_jsonb('Bardic d' || p_kostka);
  update public.karty set stav = jsonb_set(stav, '{pri}', p), verze = verze + 1, zmeneno = now() where id = p_id returning verze into v;
  return v;
end $$;
revoke all on function public.mm_karta_bardic(text, int, text, text) from public;
grant execute on function public.mm_karta_bardic(text, int, text, text) to anon, authenticated;

-- Warding Bond (2026-10-27): chráněná postava (p_od, přihlášený hráč za svou postavu) přenese utrpěné zranění na sesilatele (p_id),
-- jen když jeho karta nese pouto „Warding Bond … ⇒ jméno“ (jméno z karty p_od; karta bez jména v databázi pošle p_jmeno).
-- Dočasné HP pohltí první; v bezvědomí = neúspěch hodu proti smrti; pád na 0 = hody proti smrti a vyčerpání +1 (Artikule).
-- Pouto končí, padne-li sesilatel na 0 HP nebo chráněná postava (p_konec).
drop function if exists public.mm_karta_warding(text, int, int, text, boolean, text);
create or replace function public.mm_karta_warding(p_id text, p_zr int, p_max int, p_od text, p_konec boolean default false,
  p_token text default null, p_jmeno text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare st jsonb; jm text; uc jsonb; cur int; th int; zb int; ds jsonb; v bigint; konec boolean := coalesce(p_konec, false);
begin
  if p_id is null or p_id !~ '^[a-z0-9-]{1,40}$' or p_od is null or p_od !~ '^[a-z0-9-]{1,40}$' or p_id = p_od then
    raise exception 'neplatná karta';
  end if;
  if p_zr is null or p_zr not between 1 and 300 or p_max is null or p_max not between 1 and 999 then raise exception 'neplatné zranění'; end if;
  if not public.mm_hrac_ok(p_od, p_token) then
    raise exception 'zranění přenáší jen přihlášený hráč za svou postavu' using errcode = '42501';
  end if;
  select coalesce(karta ->> 'n', left(p_jmeno, 80)) into jm from public.karty where id = p_od;
  if jm is null or jm = '' then raise exception 'neznámá karta'; end if;
  select stav into st from public.karty where id = p_id for update;
  if not found then raise exception 'neznámá karta'; end if;
  uc := case when jsonb_typeof(st -> 'uc') = 'array' then st -> 'uc' else '[]'::jsonb end;
  if not exists (select 1 from jsonb_array_elements(uc) e
      where (e ->> 'n') like 'Warding Bond%' and right(e ->> 'n', char_length(jm) + 3) = ' ⇒ ' || jm) then
    raise exception 'Warding Bond na tuto postavu nedrží' using errcode = '42501';
  end if;
  zb := p_zr;
  th := case when jsonb_typeof(st -> 'thp') = 'number' then (st ->> 'thp')::int else 0 end;
  if th > 0 then
    st := case when th > zb then jsonb_set(st, '{thp}', to_jsonb(th - zb)) else st - 'thp' end;
    zb := greatest(0, zb - th);
  end if;
  cur := case when jsonb_typeof(st -> 'hp') = 'number' then (st ->> 'hp')::int else p_max end;
  ds := case when jsonb_typeof(st -> 'ds') = 'object' then st -> 'ds' else null end;
  if zb > 0 then
    if ds is not null then
      if coalesce(ds ->> 'st', '') not in ('mrtev', 'stab') then
        ds := jsonb_set(ds, '{n}', to_jsonb(least(3, coalesce((ds ->> 'n')::int, 0) + 1)));
        if (ds ->> 'n')::int >= 3 then ds := jsonb_set(ds, '{st}', '"mrtev"'); end if;
        st := jsonb_set(st, '{ds}', ds);
      end if;
    elsif cur - zb <= 0 then
      -- přesah ≥ maximum HP = okamžitá smrt (jako na kartě)
      st := jsonb_set(jsonb_set(st, '{hp}', '0'), '{ds}', case when zb - cur >= p_max then jsonb_build_object('u', 0, 'n', 3, 'st', 'mrtev')
        else jsonb_build_object('u', 0, 'n', 0) end);
      st := jsonb_set(st, '{vycerp}', to_jsonb(least(10, coalesce((st ->> 'vycerp')::int, 0) + 1)));
      konec := true;
    else
      st := jsonb_set(st, '{hp}', to_jsonb(cur - zb));
    end if;
  end if;
  if konec then
    select coalesce(jsonb_agg(e), '[]'::jsonb) into uc from jsonb_array_elements(uc) e
      where not ((e ->> 'n') like 'Warding Bond%' and right(e ->> 'n', char_length(jm) + 3) = ' ⇒ ' || jm);
    st := case when jsonb_array_length(uc) = 0 then st - 'uc' else jsonb_set(st, '{uc}', uc) end;
  end if;
  update public.karty set stav = st, verze = verze + 1, zmeneno = now() where id = p_id returning verze into v;
  return v;
end $$;
revoke all on function public.mm_karta_warding(text, int, int, text, boolean, text, text) from public;
grant execute on function public.mm_karta_warding(text, int, int, text, boolean, text, text) to anon, authenticated;

-- historie karty: před změnou stavu se uloží předchozí stav (nejvýš jednou za 10 minut, 40 snímků na kartu)
create or replace function public.mm_karty_historie() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if old.stav is distinct from new.stav and old.stav <> '{}'::jsonb
     and not exists (select 1 from public.karty_historie where karta = old.id and cas > now() - interval '10 minutes') then
    insert into public.karty_historie (karta, stav) values (old.id, old.stav);
    delete from public.karty_historie where karta = old.id and n not in (select n from public.karty_historie where karta = old.id order by n desc limit 40);
  end if;
  return new;
end $$;
drop trigger if exists karty_historie on public.karty;
create trigger karty_historie before update on public.karty for each row execute function public.mm_karty_historie();
create or replace function public.mm_karta_historie(p_id text, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not (public.mm_je_gm() or public.mm_hrac_ok(p_id, p_token)) then
    raise exception 'historii vidí hráč postavy a vypravěč' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object('n', n, 'cas', cas, 'stav', stav) order by n desc) from public.karty_historie where karta = p_id), '[]'::jsonb);
end $$;
create or replace function public.mm_karta_obnov(p_id text, p_n bigint, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare h jsonb; v bigint;
begin
  if not (public.mm_je_gm() or public.mm_hrac_ok(p_id, p_token)) then
    raise exception 'obnovit smí hráč postavy a vypravěč' using errcode = '42501';
  end if;
  select stav into h from public.karty_historie where karta = p_id and n = p_n;
  if h is null then raise exception 'snímek neexistuje'; end if;
  insert into public.karty_historie (karta, stav) select id, stav from public.karty where id = p_id and stav <> '{}'::jsonb;
  update public.karty set stav = h, verze = verze + 1, zmeneno = now() where id = p_id returning verze into v;
  return v;
end $$;
revoke all on function public.mm_karty_historie() from public, anon, authenticated;
revoke all on function public.mm_karta_historie(text, text), public.mm_karta_obnov(text, bigint, text) from public;
grant execute on function public.mm_karta_historie(text, text), public.mm_karta_obnov(text, bigint, text) to anon, authenticated;

-- upozornění v telefonu (Web Push): odběr za postavu (hráč) nebo za vypravěče; služba upozornění (edge funkce mm-push)
-- dostane z databáze přes pg_net, komu a co poslat; adresa a tajemství služby jsou v nastaveni (klic 'push')
create or replace function public.mm_push_prihlas(p_odber jsonb, p_karta text, p_token text default null) returns void
language plpgsql security definer set search_path = public as $$
declare e text := p_odber ->> 'endpoint'; k jsonb := p_odber -> 'keys'; g boolean := p_karta is null;
begin
  if e is null or e !~ '^https://[A-Za-z0-9.-]+(:[0-9]+)?/' or char_length(e) > 800 or jsonb_typeof(k) <> 'object'
     or jsonb_typeof(k -> 'p256dh') <> 'string' or jsonb_typeof(k -> 'auth') <> 'string' or octet_length(k::text) > 400 then
    raise exception 'neplatný odběr';
  end if;
  if g then
    if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  elsif p_karta !~ '^[a-z0-9-]{1,40}$' or not public.mm_hrac_ok(p_karta, p_token) then
    raise exception 'upozornění si zapíná hráč za svou postavu' using errcode = '42501';
  end if;
  insert into public.push_odbery (endpoint, karta, gm, klice, cas) values (e, case when g then null else p_karta end, g, jsonb_build_object('p256dh', k ->> 'p256dh', 'auth', k ->> 'auth'), now())
    on conflict (endpoint) do update set karta = excluded.karta, gm = excluded.gm, klice = excluded.klice, cas = now();
end $$;
create or replace function public.mm_push_odhlas(p_endpoint text) returns void
language sql security definer set search_path = public as $$
  delete from public.push_odbery where endpoint = p_endpoint
$$;
create or replace function public.mm_push_posli(p_karty text[], p_gm boolean, p_titul text, p_text text, p_url text) returns void
language plpgsql security definer set search_path = public as $$
declare c jsonb;
begin
  select hodnota into c from public.nastaveni where klic = 'push';
  if c is null or to_regproc('net.http_post') is null then return; end if;
  if not exists (select 1 from public.push_odbery where karta = any (coalesce(p_karty, '{}')) or (p_gm and gm)) then return; end if;
  begin
    execute 'select net.http_post(url := $1, body := $2, headers := $3)' using c ->> 'url',
      jsonb_build_object('karty', to_jsonb(coalesce(p_karty, '{}')), 'gm', p_gm, 'titul', left(p_titul, 80), 'text', left(p_text, 200), 'url', p_url),
      jsonb_build_object('Content-Type', 'application/json', 'x-mm-tajemstvi', c ->> 'tajemstvi');
  exception when others then null;
  end;
end $$;
create or replace function public.mm_push_vyzva() returns trigger
language plpgsql security definer set search_path = public as $$
declare d jsonb := new.data; k text[]; t text;
begin
  if d ? 'komu' then select array_agg(e) into k from jsonb_array_elements_text(d -> 'komu') e;
  else select array_agg(distinct karta) into k from public.push_odbery where karta is not null; end if;
  t := case d ->> 'typ' when 'zach' then 'Záchranný hod ' || coalesce(d ->> 'ab', '') when 'over' then 'Ověření ' || coalesce(d ->> 'dov', d ->> 'ab', '')
    when 'ini' then 'Hoď iniciativu' when 'odp' then 'Krátký odpočinek' else 'Hod kostkou' end;
  perform public.mm_push_posli(k, false, 'Vypravěč: ' || t, coalesce(d ->> 'pozn', 'Otevři kartu a hoď.'), '#hra');
  return new;
end $$;
create or replace function public.mm_push_zprava() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.od_gm then perform public.mm_push_posli(array[new.karta], false, 'Tajná zpráva od vypravěče', 'Otevři stránku Hra.', '#hra');
  else perform public.mm_push_posli('{}', true, 'Zpráva od hráče', 'Nová tajná zpráva (' || new.karta || ').', '#hra'); end if;
  return new;
end $$;
create or replace function public.mm_push_tah() returns trigger
language plpgsql security definer set search_path = public as $$
declare hid text; h jsonb; k text;
begin
  if not coalesce((new.stav ->> 'aktivni')::boolean, false) or (new.stav -> 'tah') is not distinct from (old.stav -> 'tah') then return new; end if;
  hid := new.stav -> 'obsazeni' ->> (new.stav ->> 'tah');
  if hid is null then return new; end if;
  select e into h from jsonb_array_elements(coalesce(new.stav -> 'hraci', '[]'::jsonb)) e where e ->> 'id' = hid limit 1;
  k := public.mm_boj_karta(h);
  if k is not null then perform public.mm_push_posli(array[k], false, 'Jsi na tahu', coalesce(h ->> 'n', '') || ' – ' || coalesce(new.stav ->> 'kolo', '?') || '. kolo', '#hra'); end if;
  return new;
end $$;
drop trigger if exists vyzvy_push on public.vyzvy;
create trigger vyzvy_push after insert on public.vyzvy for each row execute function public.mm_push_vyzva();
drop trigger if exists zpravy_push on public.zpravy;
create trigger zpravy_push after insert on public.zpravy for each row execute function public.mm_push_zprava();
drop trigger if exists boj_push on public.boj;
create trigger boj_push after update on public.boj for each row execute function public.mm_push_tah();
revoke all on function public.mm_push_posli(text[], boolean, text, text, text), public.mm_push_vyzva(), public.mm_push_zprava(), public.mm_push_tah() from public, anon, authenticated;
revoke all on function public.mm_push_prihlas(jsonb, text, text), public.mm_push_odhlas(text) from public;
grant execute on function public.mm_push_prihlas(jsonb, text, text), public.mm_push_odhlas(text) to anon, authenticated;

-- Discord (2026-10-17): příkaz /hod ze serveru – služba (edge funkce mm-discord) najde postavu podle účtu Discord přihlášeného na webu.
-- Služby nemají práva k tabulkám, jen k těmto funkcím (stejně jako sestavení webu).
create or replace function public.mm_discord_postava(p_discord text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text; r jsonb;
begin
  execute 'select h.karta from public.hraci_ucty h join auth.identities i on i.user_id = h.user_id where i.provider = ''discord'' and i.provider_id = $1 limit 1' into k using p_discord;
  if k is null then return null; end if;
  select jsonb_build_object('id', id, 'karta', karta, 'stav', stav) into r from public.karty where id = k;
  return r;
exception when others then return null;
end $$;
create or replace function public.mm_discord_hod(p_hod jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if jsonb_typeof(p_hod) <> 'object' or octet_length(p_hod::text) > 2000 or coalesce(p_hod ->> 'src', '') <> 'discord' then raise exception 'neplatný hod'; end if;
  insert into public.hody (data) values (p_hod);
end $$;
-- služba upozornění: nastavení a odběry pro dané postavy / vypravěče; smazání neplatných odběrů
create or replace function public.mm_push_data(p_karty text[], p_gm boolean) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('cfg', (select hodnota from public.nastaveni where klic = 'push'),
    'odbery', coalesce((select jsonb_agg(jsonb_build_object('endpoint', endpoint, 'klice', klice)) from public.push_odbery
      where karta = any (coalesce(p_karty, '{}')) or (p_gm and gm)), '[]'::jsonb))
$$;
create or replace function public.mm_push_smaz(p_endpointy text[]) returns void
language sql security definer set search_path = public as $$
  delete from public.push_odbery where endpoint = any (p_endpointy)
$$;
revoke all on function public.mm_discord_postava(text), public.mm_discord_hod(jsonb), public.mm_push_data(text[], boolean), public.mm_push_smaz(text[]) from public, anon, authenticated;
grant execute on function public.mm_discord_postava(text), public.mm_discord_hod(jsonb), public.mm_push_data(text[], boolean), public.mm_push_smaz(text[]) to service_role;

-- návrhy hráčů: hráč za svou postavu pošle návrh (léčení, Bardic Inspiration…), vypravěč ho schválí nebo zamítne
create or replace function public.mm_navrh(p_od text, p_data jsonb, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare i bigint;
begin
  if p_od is null or p_od !~ '^[a-z0-9-]{1,40}$' then raise exception 'neplatná karta'; end if;
  if not public.mm_hrac_ok(p_od, p_token) then raise exception 'návrh posílá jen přihlášený hráč za svou postavu' using errcode = '42501'; end if;
  if jsonb_typeof(p_data) <> 'object' or octet_length(p_data::text) > 2000 or coalesce(p_data ->> 'typ', '') not in ('lec', 'bardic', 'vec', 'nakup', 'vykup', 'zakazka')
     or (p_data ? 'cil' and coalesce(p_data ->> 'cil', '') !~ '^[a-z0-9-]{1,40}$') then
    raise exception 'neplatný návrh';
  end if;
  if (select count(*) from public.navrhy where karta = p_od and stav = 'ceka') >= 12 then raise exception 'příliš mnoho návrhů čeká na vypravěče'; end if;
  insert into public.navrhy (karta, data) values (p_od, p_data) returning id into i;
  delete from public.navrhy where id <= i - 300;
  perform public.mm_push_posli('{}', true, 'Ke schválení', coalesce(p_data ->> 'popis', 'Návrh hráče'), '#hra');
  return i;
end $$;
create or replace function public.mm_navrh_vyrid(p_id bigint, p_stav text, p_vys text default null) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if p_stav not in ('ok', 'ne') then raise exception 'neplatný stav'; end if;
  update public.navrhy set stav = p_stav, vys = left(p_vys, 200) where id = p_id and stav = 'ceka';
end $$;
revoke all on function public.mm_navrh(text, jsonb, text), public.mm_navrh_vyrid(bigint, text, text) from public;
grant execute on function public.mm_navrh(text, jsonb, text) to anon, authenticated;
revoke all on function public.mm_navrh_vyrid(bigint, text, text) from anon;
grant execute on function public.mm_navrh_vyrid(bigint, text, text) to authenticated;

-- nastavení potvrzování akcí hráčů (2026-10-18): čte každý (hráč podle něj posílá akce), mění vypravěč; mimo herní stav, aby změna nepřenačítala stránky hráčů
create or replace function public.mm_potvrz() returns jsonb
language sql stable security definer set search_path = public as $$
  select hodnota from public.nastaveni where klic = 'potvrz'
$$;
create or replace function public.mm_potvrz_nastav(p_hodnota jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if jsonb_typeof(p_hodnota) <> 'object' or octet_length(p_hodnota::text) > 300 or coalesce(p_hodnota ->> 'rezim', '') not in ('vse', 'cast', 'nic') then
    raise exception 'neplatné nastavení';
  end if;
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('potvrz', p_hodnota, now())
  on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
  return p_hodnota;
end $$;
revoke all on function public.mm_potvrz(), public.mm_potvrz_nastav(jsonb) from public;
grant execute on function public.mm_potvrz() to anon, authenticated;
revoke all on function public.mm_potvrz_nastav(jsonb) from anon;
grant execute on function public.mm_potvrz_nastav(jsonb) to authenticated;

-- pověst družiny u rodů (2026-10-30): {r: {id_rodu: {u: −3..3, pz: důvod}}}; čte každý, ale rody, které družina nezná (stav odhalení 0),
-- hráčům vyřízne; mění vypravěč po jednom rodu
create or replace function public.mm_povest() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('r', coalesce((
    select jsonb_object_agg(e.key, e.value)
      from jsonb_each(coalesce((select hodnota -> 'r' from public.nastaveni where klic = 'povest'), '{}'::jsonb)) e
     where public.mm_je_gm() or not exists (select 1 from public.stavy s where s.id = e.key and s.stav = 0)
  ), '{}'::jsonb))
$$;
create or replace function public.mm_povest_nastav(p_id text, p_u int, p_pz text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare st jsonb; r jsonb;
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if p_id is null or p_id !~ '^[A-Za-z0-9_-]{1,60}$' or p_u is null or p_u not between -3 and 3 then raise exception 'neplatná pověst'; end if;
  select hodnota into st from public.nastaveni where klic = 'povest' for update;
  r := coalesce(st -> 'r', '{}'::jsonb);
  if p_u = 0 and coalesce(btrim(p_pz), '') = '' then r := r - p_id;
  else r := jsonb_set(r, array[p_id], jsonb_strip_nulls(jsonb_build_object('u', p_u, 'pz', nullif(left(btrim(coalesce(p_pz, '')), 200), ''))));
  end if;
  st := jsonb_build_object('r', r);
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('povest', st, now())
  on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
  return st;
end $$;
revoke all on function public.mm_povest(), public.mm_povest_nastav(text, int, text) from public;
grant execute on function public.mm_povest() to anon, authenticated;
revoke all on function public.mm_povest_nastav(text, int, text) from anon;
grant execute on function public.mm_povest_nastav(text, int, text) to authenticated;

-- obchody (2026-10-30): {L: [{id, n, typ, misto, prir, otevr, ven, pol, pozn, rod, vaz, zpust, zas, prod, dopl, dc, kup, zak}]}; hráči čtou jen
-- otevřené obchody (bez poznámky vypravěče a bez toho, co obchodník chce a ví – kup.chce, kup.zv),
-- vypravěč ukládá celý seznam; nákup hráče jde návrhem (mm_navrh, typ „nakup“), který vypravěč schválí
create or replace function public.mm_obchody() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('L', coalesce((
    select jsonb_agg(case when public.mm_je_gm() then o else o - 'pozn' #- '{kup,chce}' #- '{kup,zv}' end order by n)
      from jsonb_array_elements(coalesce((select hodnota -> 'L' from public.nastaveni where klic = 'obchody'), '[]'::jsonb)) with ordinality as x(o, n)
     where public.mm_je_gm() or coalesce((o ->> 'otevr')::boolean, false)
  ), '[]'::jsonb))
$$;
create or replace function public.mm_obchody_uloz(p_hodnota jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if jsonb_typeof(p_hodnota) <> 'object' or jsonb_typeof(p_hodnota -> 'L') <> 'array' or jsonb_array_length(p_hodnota -> 'L') > 60
     or octet_length(p_hodnota::text) > 100000 then
    raise exception 'neplatné obchody';
  end if;
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('obchody', p_hodnota, now())
  on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
  return p_hodnota;
end $$;
revoke all on function public.mm_obchody(), public.mm_obchody_uloz(jsonb) from public;
grant execute on function public.mm_obchody() to anon, authenticated;
revoke all on function public.mm_obchody_uloz(jsonb) from anon;
grant execute on function public.mm_obchody_uloz(jsonb) to authenticated;

-- puls (2026-10-19): co se kde změnilo – jen druh a pořadové číslo, žádný obsah. Telefony se ptají jedním dotazem
-- (mm_puls) místo šesti, a s Realtime se neptají vůbec: nový řádek přijde sám. Jen vkládání, takže zápisy na sebe nečekají.
create table if not exists public.puls (
  id   bigserial primary key,
  druh text not null,
  cas  timestamptz not null default now()
);
create index if not exists puls_druh on public.puls (druh, id desc);
alter table public.puls enable row level security;
drop policy if exists "puls: čte každý" on public.puls;
create policy "puls: čte každý" on public.puls for select to anon, authenticated using (true);
revoke insert, update, delete, truncate on public.puls from anon, authenticated;
grant select on public.puls to anon, authenticated;

create or replace function public.mm_puls_tg() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  d text := tg_argv[0];
begin
  if tg_level = 'ROW' then
    -- nastavení: jen klíče, které čtou hráči (herní stav, potvrzování, pokladna, pověst, obchody)
    d := case when tg_op = 'DELETE' then old.klic else new.klic end;
    if d not in ('hra', 'potvrz', 'pokladna', 'povest', 'obchody') then return null; end if;
    if tg_op = 'UPDATE' and old.hodnota is not distinct from new.hodnota then return null; end if;
  end if;
  insert into public.puls (druh) values (d);
  if random() < 0.02 then
    delete from public.puls p
     where p.id < (select max(id) - 2000 from public.puls)
       and p.id not in (select max(id) from public.puls group by druh);
  end if;
  return null;
end $$;
revoke all on function public.mm_puls_tg() from public, anon, authenticated;
do $$
declare
  t text;
begin
  foreach t in array array['karty', 'hody', 'vyzvy', 'zpravy', 'ukazky', 'navrhy', 'boj', 'snimek'] loop
    execute format('drop trigger if exists mm_puls on public.%I', t);
    execute format('create trigger mm_puls after insert or update or delete on public.%I for each statement execute function public.mm_puls_tg(%L)', t, t);
  end loop;
end $$;
drop trigger if exists mm_puls on public.nastaveni;
create trigger mm_puls after insert or update or delete on public.nastaveni for each row execute function public.mm_puls_tg('nastaveni');

create or replace function public.mm_puls() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(druh, m), '{}'::jsonb) from (select druh, max(id) as m from public.puls group by druh) q
$$;
-- herní stav zvlášť: změna času či polohy družiny se hráčům pošle sama, bez přepočtu výřezu a přenačtení stránky
create or replace function public.mm_hra() returns jsonb
language sql stable security definer set search_path = public as $$
  select hodnota from public.nastaveni where klic = 'hra'
$$;
revoke all on function public.mm_puls(), public.mm_hra() from public;
grant execute on function public.mm_puls(), public.mm_hra() to anon, authenticated;

-- časová osa sezení: záznam změn karet (po polích, bez vypočtených bonusů), boje a herního stavu
create or replace function public.mm_zmeny_karty() returns trigger
language plpgsql security definer set search_path = public as $$
declare k text; g boolean := public.mm_je_gm();
begin
  if old.stav is not distinct from new.stav then return new; end if;
  for k in select key from (select jsonb_object_keys(old.stav) key union select jsonb_object_keys(new.stav)) q loop
    if k <> 'mods' and (old.stav -> k) is distinct from (new.stav -> k) then
      insert into public.zmeny (druh, klic, pole, pred, po, gm) values ('karta', new.id, k, old.stav -> k,
        case when k = 'img' then to_jsonb('obrázek'::text) else new.stav -> k end, g);
    end if;
  end loop;
  return new;
end $$;
drop trigger if exists karty_zmeny on public.karty;
create trigger karty_zmeny after update on public.karty for each row execute function public.mm_zmeny_karty();
create or replace function public.mm_zmeny_boj() returns trigger
language plpgsql security definer set search_path = public as $$
declare z text;
begin
  if old.stav is not distinct from new.stav then return new; end if;
  z := concat_ws(' · ', 'kolo ' || coalesce(new.stav ->> 'kolo', '–'),
    case when (old.stav -> 'zaz' -> 0) is distinct from (new.stav -> 'zaz' -> 0) and new.stav -> 'zaz' -> 0 is not null
      then concat(new.stav -> 'zaz' -> 0 ->> 'a', ' → ', new.stav -> 'zaz' -> 0 ->> 'c', ': ', new.stav -> 'zaz' -> 0 ->> 'v') end,
    (select string_agg(key, ', ') from (select key from jsonb_each(new.stav) union select key from jsonb_each(old.stav)) q
      where key not in ('zaz', 'sloty') and (old.stav -> key) is distinct from (new.stav -> key)));
  insert into public.zmeny (druh, klic, pred, gm, souhrn) values ('boj', new.id, old.stav, public.mm_je_gm(), left(z, 300));
  if new.verze % 50 = 0 then  -- celé stavy boje jsou velké: drží se jen posledních 500 změn boje
    delete from public.zmeny where druh = 'boj' and id < (select min(id) from (select id from public.zmeny where druh = 'boj' order by id desc limit 500) q);
  end if;
  return new;
end $$;
drop trigger if exists boj_zmeny on public.boj;
create trigger boj_zmeny after update on public.boj for each row execute function public.mm_zmeny_boj();
create or replace function public.mm_zmeny_hra() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.klic <> 'hra' or (tg_op = 'UPDATE' and old.hodnota is not distinct from new.hodnota) then return new; end if;
  insert into public.zmeny (druh, klic, pred, po, gm, souhrn) values ('hra', 'hra', case when tg_op = 'UPDATE' then old.hodnota end, new.hodnota, public.mm_je_gm(),
    concat_ws(' · ', new.hodnota ->> 'datum', (new.hodnota ->> 'hodina') || ':00', coalesce(new.hodnota -> 'cesta' ->> 'do', new.hodnota ->> 'misto')));
  delete from public.zmeny where cas < now() - interval '10 days';
  return new;
end $$;
drop trigger if exists hra_zmeny on public.nastaveni;
create trigger hra_zmeny after insert or update on public.nastaveni for each row execute function public.mm_zmeny_hra();
-- přehled pro vypravěče (bez celých stavů boje – ty si vyžádá při vracení)
create or replace function public.mm_zmeny(p_od timestamptz default null, p_limit int default 400) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'cas', cas, 'druh', druh, 'klic', klic, 'pole', pole, 'gm', gm, 'souhrn', souhrn,
      'pred', case when druh = 'boj' then null else pred end, 'po', case when druh = 'boj' then null else po end) order by id desc)
    from (select * from public.zmeny where p_od is null or cas >= p_od order by id desc limit least(coalesce(p_limit, 400), 2000)) q), '[]'::jsonb);
end $$;
create or replace function public.mm_zmena(p_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  return (select to_jsonb(z) from public.zmeny z where id = p_id);
end $$;
revoke all on function public.mm_zmeny_karty(), public.mm_zmeny_boj(), public.mm_zmeny_hra() from public, anon, authenticated;
revoke all on function public.mm_zmeny(timestamptz, int), public.mm_zmena(bigint) from public, anon;
grant execute on function public.mm_zmeny(timestamptz, int), public.mm_zmena(bigint) to authenticated;

-- Herní záznam: hod z karty (kdo, co, výsledek, Závoj); drží se posledních 300
drop function if exists public.mm_hod(jsonb);
create or replace function public.mm_hod(p_hod jsonb, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  x jsonb := coalesce(p_hod, '{}'::jsonb);
  i bigint;
begin
  if jsonb_typeof(x) <> 'object' or octet_length(x::text) > 2000
     or exists (select 1 from jsonb_object_keys(x) k where k not in ('k', 'kdo', 'co', 'txt', 'tot', 'd', 'krit', 'mis', 'zav', 'zr', 'adv', 'typ', 'taj'))
     or (x ? 'taj' and jsonb_typeof(x -> 'taj') <> 'boolean')
     or jsonb_typeof(x -> 'kdo') is distinct from 'string' or char_length(x ->> 'kdo') not between 1 and 60
     or jsonb_typeof(x -> 'co') is distinct from 'string' or char_length(x ->> 'co') not between 1 and 80
     or not public.mm_cislo(x -> 'tot', -50, 999) or not public.mm_cislo(x -> 'zav', 1, 6) then
    raise exception 'neplatný hod';
  end if;
  if x ? 'k' then
    if jsonb_typeof(x -> 'k') <> 'string' or not public.mm_hrac_ok(x ->> 'k', p_token) then
      raise exception 'za tuto postavu hází přihlášený hráč' using errcode = '42501';
    end if;
  elsif not public.mm_je_gm() then
    raise exception 'hod bez postavy zapisuje jen vypravěč' using errcode = '42501';
  end if;
  insert into public.hody (data) values (x) returning id into i;
  delete from public.hody where id <= i - 300;
  return i;
end $$;

-- Ukázat hráčům: vypravěč pošle obrázek, dopis nebo mapku (drží se posledních 50)
create or replace function public.mm_ukaz(p_ukazka jsonb) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  x jsonb := coalesce(p_ukazka, '{}'::jsonb);
  i bigint;
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  if jsonb_typeof(x) <> 'object' or octet_length(x::text) > 6000
     or exists (select 1 from jsonb_object_keys(x) k where k not in ('n', 't', 'img'))
     or exists (select 1 from jsonb_each(x) e where jsonb_typeof(e.value) <> 'string')
     or char_length(coalesce(x ->> 'n', '')) > 120 or char_length(coalesce(x ->> 't', '')) > 4000 or char_length(coalesce(x ->> 'img', '')) > 500
     or (x ? 'img' and (x ->> 'img') !~ '^(https://|art/)') then
    raise exception 'neplatná ukázka';
  end if;
  insert into public.ukazky (data) values (x) returning id into i;
  delete from public.ukazky where id <= i - 50;
  return i;
end $$;

create or replace function public.mm_ukaz_smaz(p_id bigint) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  delete from public.ukazky where id = p_id;
end $$;

-- Příprava sezení (scény, poznámky, setkání, ukázky): jen pro vypravěče, v nastavení pod klíčem 'sezeni'
create or replace function public.mm_sezeni_nacti() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  return (select hodnota from public.nastaveni where klic = 'sezeni');
end $$;

create or replace function public.mm_sezeni_uloz(p_sezeni jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  if octet_length(coalesce(p_sezeni, '{}'::jsonb)::text) > 2000000 then
    raise exception 'příprava sezení je příliš velká';
  end if;
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('sezeni', p_sezeni, now())
  on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
end $$;

-- Výprava (cesta družiny): stav plánovače cest jen pro vypravěče, uložený v nastavení pod klíčem 'vyprava'
create or replace function public.mm_vyprava_nacti() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  return (select hodnota from public.nastaveni where klic = 'vyprava');
end $$;

create or replace function public.mm_vyprava_uloz(p_stav jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('vyprava', p_stav, now())
  on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
end $$;

-- Vlastní kouzla vypravěče (texty mimo SRD, které si vypravěč zapíše sám): jen pro vypravěče,
-- uložená v nastavení pod klíčem 'kouzla' (pole objektů ve stejném tvaru jako art/kouzla.json)
create or replace function public.mm_kouzla_nacti() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  return coalesce((select hodnota from public.nastaveni where klic = 'kouzla'), '[]'::jsonb);
end $$;

create or replace function public.mm_kouzla_uloz(p_kouzla jsonb) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  if jsonb_typeof(p_kouzla) <> 'array' then
    raise exception 'očekávám pole kouzel' using errcode = '22023';
  end if;
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('kouzla', p_kouzla, now())
  on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
end $$;

-- Vypravěč čte všechny stavy najednou (bez limitu počtu řádků)
create or replace function public.mm_stavy() returns jsonb
language sql stable security definer set search_path = public as $$
  select case when public.mm_je_gm()
              then (select coalesce(jsonb_object_agg(id, stav), '{}'::jsonb) from public.stavy) end
$$;

-- Uložení obsahu větve; výchozí stavy (p_vychozi) se zapíší jen pro nová id.
drop function if exists public.mm_nahraj_obsah(text, jsonb, jsonb, jsonb);
create or replace function public.mm__uloz_obsah(p_vetev text, p_hrac jsonb, p_gm jsonb, p_vychozi jsonb, p_gen text)
returns bigint
language plpgsql security definer set search_path = public as $$
begin
  insert into public.obsah (vetev, hrac, gm, nahrano, gen) values (p_vetev, p_hrac, p_gm, now(), p_gen)
  on conflict (vetev) do update set hrac = excluded.hrac, gm = excluded.gm, nahrano = now(), gen = excluded.gen;
  insert into public.stavy (id, stav)
  select key, value::text::smallint from jsonb_each(coalesce(p_vychozi, '{}'::jsonb))
  on conflict (id) do nothing;
  perform public.mm_prepocitej(p_vetev);
  return (select verze from public.snimek where vetev = p_vetev);
end $$;

-- Build na Netlify (tajný klíč)
create or replace function public.mm_nahraj_obsah(p_vetev text, p_hrac jsonb, p_gm jsonb, p_vychozi jsonb, p_gen text default null)
returns bigint
language sql security definer set search_path = public as $$
  select public.mm__uloz_obsah(p_vetev, p_hrac, p_gm, p_vychozi, p_gen)
$$;

-- Vypravěč po úpravě textu na webu (jeho prohlížeč obsah znovu vygeneruje)
create or replace function public.mm_uloz_obsah(p_vetev text, p_hrac jsonb, p_gm jsonb, p_vychozi jsonb, p_gen text)
returns bigint
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  return public.mm__uloz_obsah(p_vetev, p_hrac, p_gm, p_vychozi, p_gen);
end $$;

-- ===== Texty v databázi =====
-- Build: soubory z gitu → databáze. Nový soubor se vloží; změněný se přepíše, jen pokud záznam
-- nebyl od poslední zálohy upraven na webu (jinak konflikt – vyhrává web). p_uplny: soubory, které
-- v gitu už nejsou, se smažou (pokud je web neupravil).
create or replace function public.mm_sync_zaznamy(p_soubory jsonb, p_uplny boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  f record; z record;
  nove int := 0; zmenene int := 0; smazane int := 0; konflikty jsonb := '[]'::jsonb;
begin
  for f in select x ->> 'soubor' as soubor, x ->> 'md' as md, x ->> 'hash' as hash from jsonb_array_elements(p_soubory) x loop
    select * into z from public.zaznamy where soubor = f.soubor;
    if not found then
      insert into public.zaznamy (soubor, md, md_hash) values (f.soubor, f.md, f.hash);
      insert into public.zaznamy_historie (soubor, md, akce) values (f.soubor, f.md, 'soubor');
      nove := nove + 1;
    elsif z.md_hash is not distinct from f.hash then
      null;
    elsif not z.web and not z.smazano then
      insert into public.zaznamy_historie (soubor, md, akce) values (f.soubor, z.md, 'před změnou ze souboru');
      update public.zaznamy set md = f.md, md_hash = f.hash, upraveno = now() where soubor = f.soubor;
      zmenene := zmenene + 1;
    elsif z.md = f.md then
      update public.zaznamy set md_hash = f.hash where soubor = f.soubor;
    else
      konflikty := konflikty || to_jsonb(f.soubor);
    end if;
  end loop;
  if p_uplny then
    with pryc as (
      delete from public.zaznamy zz
       where not zz.web and not zz.smazano and zz.md_hash is not null
         and not exists (select 1 from jsonb_array_elements(p_soubory) x where x ->> 'soubor' = zz.soubor)
      returning zz.soubor, zz.md)
    insert into public.zaznamy_historie (soubor, md, akce) select soubor, md, 'smazáno v souborech' from pryc;
    get diagnostics smazane = row_count;
  end if;
  return jsonb_build_object('nove', nove, 'zmenene', zmenene, 'smazane', smazane, 'konflikty', konflikty);
end $$;

-- Všechny platné texty {soubor: md} – pro build (tajný klíč) a pro vypravěče
create or replace function public.mm_zaznamy_vse() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_object_agg(soubor, md), '{}'::jsonb) from public.zaznamy where not smazano
$$;
create or replace function public.mm_zaznamy_gm() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  return public.mm_zaznamy_vse();
end $$;

-- Vypravěč uloží text. p_puvodni = text, ze kterého úprava vyšla (null u nového záznamu):
-- když se mezitím změnil, uložení se odmítne, aby se nic nepřepsalo.
create or replace function public.mm_uloz_zaznam(p_soubor text, p_md text, p_puvodni text) returns timestamptz
language plpgsql security definer set search_path = public as $$
declare z record;
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  if p_soubor !~ '^[a-z/_-]+/[0-9A-Za-z_.-]+\.md$' and p_soubor not in ('vazby.md', 'rodokmeny.json') then
    raise exception 'neplatný název souboru %', p_soubor;
  end if;
  select * into z from public.zaznamy where soubor = p_soubor for update;
  if found and not z.smazano and z.md is distinct from p_puvodni then
    raise exception 'Text se mezitím změnil (jiné okno nebo sestavení). Obnovte stránku a úpravu zopakujte.';
  end if;
  if found and p_puvodni is null and not z.smazano then
    raise exception 'Soubor % už existuje.', p_soubor;
  end if;
  if found then
    insert into public.zaznamy_historie (soubor, md, akce) values (p_soubor, z.md, 'před úpravou na webu');
    update public.zaznamy set md = p_md, web = true, smazano = false, upraveno = now() where soubor = p_soubor;
  else
    insert into public.zaznamy (soubor, md, web) values (p_soubor, p_md, true);
  end if;
  insert into public.zaznamy_historie (soubor, md, akce) values (p_soubor, p_md, 'upraveno na webu');
  return now();
end $$;

create or replace function public.mm_smaz_zaznam(p_soubor text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  insert into public.zaznamy_historie (soubor, md, akce) select soubor, md, 'smazáno na webu' from public.zaznamy where soubor = p_soubor;
  update public.zaznamy set smazano = true, web = true, upraveno = now() where soubor = p_soubor;
end $$;

-- Historie jednoho textu (posledních 40 verzí)
create or replace function public.mm_historie(p_soubor text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('n', n, 'kdy', kdy, 'akce', akce, 'md', md) order by n desc), '[]'::jsonb)
            from (select * from public.zaznamy_historie where soubor = p_soubor order by n desc limit 40) h);
end $$;

-- Záloha do gitu (GitHub Actions, tajný klíč): co se změnilo na webu, a potvrzení po zapsání souborů
create or replace function public.mm_zaloha_seznam() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(jsonb_build_object('soubor', soubor, 'md', md, 'smazano', smazano, 'hash', md5(md)) order by soubor), '[]'::jsonb)
    from public.zaznamy where web
$$;
create or replace function public.mm_zaloha_hotovo(p_soubory jsonb) returns int
language plpgsql security definer set search_path = public as $$
declare n int := 0; k int;
begin
  -- jen pokud se text od exportu nezměnil (otisk sedí); jinak zůstane označený k další záloze
  delete from public.zaznamy z using jsonb_array_elements(p_soubory) x
   where z.soubor = x ->> 'soubor' and z.smazano and md5(z.md) = x ->> 'hash';
  get diagnostics k = row_count; n := n + k;
  update public.zaznamy z set web = false, md_hash = x ->> 'hash'
    from jsonb_array_elements(p_soubory) x
   where z.soubor = x ->> 'soubor' and not z.smazano and md5(z.md) = x ->> 'hash';
  get diagnostics k = row_count; n := n + k;
  return n;
end $$;

-- Nahrané obrázky (portréty, erby, obrázky plemen) – {"portrety":{"jiri":{"f":url,"m":url}}, "erby":{…}, "draci":{…}}
create or replace function public.mm_obrazky() returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce((select hodnota from public.nastaveni where klic = 'obrazky'), '{}'::jsonb)
$$;
create or replace function public.mm_nastav_obrazek(p_typ text, p_klic text, p_hodnota jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare o jsonb;
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  if p_typ not in ('portrety', 'erby', 'draci') then
    raise exception 'neznámý druh obrázku %', p_typ;
  end if;
  o := coalesce((select hodnota from public.nastaveni where klic = 'obrazky'), '{}'::jsonb);
  o := jsonb_set(o, array[p_typ], coalesce(o -> p_typ, '{}'::jsonb) || jsonb_build_object(p_klic, p_hodnota));
  insert into public.nastaveni (klic, hodnota, zmeneno) values ('obrazky', o, now())
  on conflict (klic) do update set hodnota = excluded.hodnota, zmeneno = now();
  return o;
end $$;

-- Práva: veřejnost smí jen číst snimek; vypravěč smí měnit stavy; nahrávat smí jen tajný klíč.
revoke all on function public.mm_prepocitej(text) from public, anon, authenticated;
revoke all on function public.mm__uloz_obsah(text, jsonb, jsonb, jsonb, text) from public, anon, authenticated;
revoke all on function public.mm_nahraj_obsah(text, jsonb, jsonb, jsonb, text) from public, anon, authenticated;
revoke all on function public.mm_uloz_obsah(text, jsonb, jsonb, jsonb, text) from public, anon;
revoke all on function public.mm_sync_zaznamy(jsonb, boolean) from public, anon, authenticated;
revoke all on function public.mm_zaznamy_vse() from public, anon, authenticated;
revoke all on function public.mm_zaznamy_gm() from public, anon;
revoke all on function public.mm_uloz_zaznam(text, text, text) from public, anon;
revoke all on function public.mm_smaz_zaznam(text) from public, anon;
revoke all on function public.mm_historie(text) from public, anon;
revoke all on function public.mm_zaloha_seznam() from public, anon, authenticated;
revoke all on function public.mm_zaloha_hotovo(jsonb) from public, anon, authenticated;
revoke all on function public.mm_obrazky() from public, anon, authenticated;
revoke all on function public.mm_nastav_obrazek(text, text, jsonb) from public, anon;
grant execute on function public.mm_uloz_obsah(text, jsonb, jsonb, jsonb, text), public.mm_zaznamy_gm(), public.mm_uloz_zaznam(text, text, text),
  public.mm_smaz_zaznam(text), public.mm_historie(text), public.mm_nastav_obrazek(text, text, jsonb) to authenticated;
grant execute on function public.mm_sync_zaznamy(jsonb, boolean), public.mm_zaznamy_vse(), public.mm_zaloha_seznam(),
  public.mm_zaloha_hotovo(jsonb), public.mm_obrazky(), public.mm__uloz_obsah(text, jsonb, jsonb, jsonb, text) to service_role;
revoke all on function public.mm_nastav_stavy(jsonb) from public, anon;
revoke all on function public.mm_stavy() from public, anon;
revoke all on function public.mm_nastav_hru(jsonb) from public, anon;
revoke all on function public.mm_boj_uloz(jsonb) from public, anon;
grant execute on function public.mm_boj_uloz(jsonb) to authenticated;
revoke all on function public.mm_boj_uloz_v(jsonb, bigint) from public, anon;
grant execute on function public.mm_boj_uloz_v(jsonb, bigint) to authenticated;
revoke all on function public.mm_vyprava_nacti() from public, anon;
revoke all on function public.mm_vyprava_uloz(jsonb) from public, anon;
grant execute on function public.mm_vyprava_nacti(), public.mm_vyprava_uloz(jsonb) to authenticated;
revoke all on function public.mm_kouzla_nacti() from public, anon;
revoke all on function public.mm_kouzla_uloz(jsonb) from public, anon;
grant execute on function public.mm_kouzla_nacti(), public.mm_kouzla_uloz(jsonb) to authenticated;
grant execute on function public.mm_boj_obsad(int, text, text) to anon, authenticated;
grant execute on function public.mm_boj_hod(text, int, text) to anon, authenticated;
grant execute on function public.mm_boj_hrac(text, text, jsonb, text) to anon, authenticated;
grant execute on function public.mm_boj_utok(text, jsonb, text) to anon, authenticated;
grant execute on function public.mm_karta_uloz(jsonb, text) to anon, authenticated;
grant execute on function public.mm_karta_stav(text, text, jsonb, text) to anon, authenticated;
revoke all on function public.mm_karta_smaz(text) from public, anon;
grant execute on function public.mm_karta_smaz(text) to authenticated;
grant execute on function public.mm_hod(jsonb, text) to anon, authenticated;
revoke all on function public.mm_ukaz(jsonb) from public, anon;
revoke all on function public.mm_ukaz_smaz(bigint) from public, anon;
revoke all on function public.mm_sezeni_nacti() from public, anon;
revoke all on function public.mm_sezeni_uloz(jsonb) from public, anon;
grant execute on function public.mm_ukaz(jsonb), public.mm_ukaz_smaz(bigint), public.mm_sezeni_nacti(), public.mm_sezeni_uloz(jsonb) to authenticated;
revoke all on function public.mm_hrac_ok(text, text), public.mm_boj_karta(jsonb), public.mm_boj_over(jsonb, text, text), public.mm_hrac_relace(text), public.mm_karta_chranena(text), public.mm_hody_discord() from public, anon, authenticated;
grant execute on function public.mm_ja(), public.mm_ja_karta(text, text), public.mm_karta_texty_uloz(text, jsonb, text), public.mm_karta_texty(text, text), public.mm_pokladna_nacti(), public.mm_pokladna(jsonb, text, text, text) to anon, authenticated;
revoke all on function public.mm_ja_uvolni(text), public.mm_discord_nastav(text), public.mm_discord_stav() from public, anon;
grant execute on function public.mm_ja_uvolni(text), public.mm_discord_nastav(text), public.mm_discord_stav() to authenticated;
grant execute on function public.mm_hrac_heslo(text, text, text), public.mm_hrac_prihlas(text, text), public.mm_hrac_kdo(text), public.mm_hrac_odhlas(text) to anon, authenticated;
revoke all on function public.mm_hrac_zrus_heslo(text), public.mm_vyzva(jsonb), public.mm_vyzva_zavri(bigint), public.mm_zpravy_gm() from public, anon;
grant execute on function public.mm_hrac_zrus_heslo(text), public.mm_vyzva(jsonb), public.mm_vyzva_zavri(bigint), public.mm_zpravy_gm() to authenticated;
grant execute on function public.mm_vyzva_odpoved(bigint, text, jsonb, text), public.mm_zprava(text, text, text), public.mm_zpravy(text, text) to anon, authenticated;
grant execute on function public.mm_nastav_hru(jsonb) to authenticated;
grant execute on function public.mm_stavy() to authenticated;
-- pomocné čisté funkce: pevná search_path (doporučení Supabase)
alter function public.mm_cislo(jsonb, int, int) set search_path = pg_catalog, public;
alter function public.mm_stavy_pc_ok(jsonb) set search_path = pg_catalog, public;
alter function public.mm_uroven(jsonb, jsonb) set search_path = pg_catalog, public;
alter function public.mm_zminky(text, jsonb) set search_path = pg_catalog, public;
alter function public.mm_orez(jsonb, jsonb) set search_path = pg_catalog, public;
revoke all on function public.mm_orez(jsonb, jsonb) from public, anon, authenticated;
revoke all on function public.mm_zminky(text, jsonb) from public, anon, authenticated;
revoke all on function public.mm_uroven(jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.mm_nastav_stavy(jsonb) to authenticated;
grant execute on function public.mm_je_gm() to anon, authenticated;
grant execute on function public.mm_prepocitej(text) to service_role;
grant execute on function public.mm_nahraj_obsah(text, jsonb, jsonb, jsonb, text) to service_role;
grant execute on function public.mm_orez(jsonb, jsonb), public.mm_zminky(text, jsonb), public.mm_uroven(jsonb, jsonb) to service_role;

revoke insert, update, delete, truncate on public.obsah, public.stavy, public.snimek, public.denik, public.gm, public.nastaveni, public.boj, public.karty, public.hody, public.ukazky, public.hesla, public.relace_hracu, public.vyzvy, public.zpravy, public.hraci_ucty, public.karty_texty,
  public.zaznamy, public.zaznamy_historie, public.karty_historie, public.push_odbery, public.navrhy, public.zmeny from anon, authenticated;
revoke select on public.karty_historie, public.push_odbery from anon, authenticated;
revoke select on public.zaznamy, public.zaznamy_historie from anon, authenticated;
revoke select on public.hesla, public.relace_hracu, public.zpravy, public.hraci_ucty, public.karty_texty from anon, authenticated;
grant select on public.boj to anon, authenticated;
-- Supabase už novým tabulkám práva nedává sám: veřejně čitelné tabulky (RLS „čte každý“) je musí mít výslovně
grant select on public.karty, public.hody, public.vyzvy, public.ukazky, public.navrhy to anon, authenticated;
drop policy if exists "navrhy: čte každý" on public.navrhy;
create policy "navrhy: čte každý" on public.navrhy for select to anon, authenticated using (true);
revoke select on public.zmeny from anon, authenticated;
revoke select on public.nastaveni from anon, authenticated;
grant select on public.snimek to anon, authenticated;
grant select on public.obsah, public.stavy, public.denik, public.gm to authenticated;

-- Realtime pro tracker boje: hráči dostanou změnu hned, dotazování klesne na zálohu jednou za minutu.
-- Respektuje RLS (tabulku boj smí číst každý, zapisuje jen vypravěč přes funkce). Bez publikace web funguje dál dotazováním.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'boj') then
    execute 'alter publication supabase_realtime add table public.boj';
  end if;
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'puls') then
    execute 'alter publication supabase_realtime add table public.puls';
  end if;
end $$;

-- Úložiště nahraných obrázků (veřejné čtení přes nečitelné adresy, nahrává jen vypravěč)
do $$
begin
  if exists (select 1 from information_schema.schemata where schema_name = 'storage') then
    insert into storage.buckets (id, name, public) values ('obrazky', 'obrazky', true) on conflict (id) do nothing;
    execute 'drop policy if exists "obrazky: nahrává vypravěč" on storage.objects';
    execute 'create policy "obrazky: nahrává vypravěč" on storage.objects for insert to authenticated with check (bucket_id = ''obrazky'' and public.mm_je_gm())';
    execute 'drop policy if exists "obrazky: mění vypravěč" on storage.objects';
    execute 'create policy "obrazky: mění vypravěč" on storage.objects for update to authenticated using (bucket_id = ''obrazky'' and public.mm_je_gm())';
    -- obrázky do příspěvků fóra (2026-11-01): nahrává i hráč přihlášený účtem za svou postavu, jen do složky forum/
    execute 'drop policy if exists "obrazky: fórum hráči" on storage.objects';
    execute 'create policy "obrazky: fórum hráči" on storage.objects for insert to authenticated with check (bucket_id = ''obrazky'' and name like ''forum/%'' and public.mm_moje_karta() is not null)';
    execute 'drop policy if exists "obrazky: maže vypravěč" on storage.objects';
    execute 'create policy "obrazky: maže vypravěč" on storage.objects for delete to authenticated using (bucket_id = ''obrazky'' and public.mm_je_gm())';
  end if;
end $$;

-- Plné znění pravidel mimo SRD (Vojtův překlad featů, 2026-10-24): jen pro přihlášené (vypravěč, hráč s účtem
-- nebo s heslem ke kartě), nikdy ve veřejných souborech webu. Zapisuje se SQL (vývojová hned, ostrá s nasazením).
create table if not exists public.pravidla_texty (
  klic    text primary key,
  data    jsonb not null,
  zmeneno timestamptz not null default now()
);
alter table public.pravidla_texty enable row level security;
revoke all on public.pravidla_texty from anon, authenticated;
create or replace function public.mm_pravidla_texty(p_klic text, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null and public.mm_hrac_kdo(p_token) is null then return null; end if;
  return (select data from public.pravidla_texty where klic = p_klic);
end $$;
revoke all on function public.mm_pravidla_texty(text, text) from public;
grant execute on function public.mm_pravidla_texty(text, text) to anon, authenticated;
-- Kouzla a předměty (Vojtovy tabulky, 2026-10-24): data = objekt id → položka (~2 MB u předmětů), proto se čtou po jedné
-- (mm_pravidla_text) a seznam bez textů (mm_pravidla_seznam: id, název, úroveň/vzácnost…, bez polí t a v).
create or replace function public.mm_pravidla_text(p_klic text, p_id text, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null and public.mm_hrac_kdo(p_token) is null then return null; end if;
  return (select data -> lower(p_id) from public.pravidla_texty where klic = p_klic);
end $$;
revoke all on function public.mm_pravidla_text(text, text, text) from public;
grant execute on function public.mm_pravidla_text(text, text, text) to anon, authenticated;
create or replace function public.mm_pravidla_seznam(p_klic text, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null and public.mm_hrac_kdo(p_token) is null then return null; end if;
  return (select coalesce(jsonb_agg((e.value - 't' - 'v') || jsonb_build_object('id', e.key) order by e.key), '[]'::jsonb)
            from public.pravidla_texty p, jsonb_each(p.data) e where p.klic = p_klic and jsonb_typeof(p.data) = 'object');
end $$;
revoke all on function public.mm_pravidla_seznam(text, text) from public;
grant execute on function public.mm_pravidla_seznam(text, text) to anon, authenticated;
-- nahrání plných textů vypravěčem z webu (Pravidla › Kouzla a Pravidla › Předměty: soubory JSON z převodníku zdroj/mimo-srd/kouzla_predmety_plne.py);
-- texty nejsou v repozitáři, tak je do databáze (vývojové i ostré) nahraje vypravěč sám
create or replace function public.mm_pravidla_texty_uloz(p_klic text, p_data jsonb) returns integer
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then
    raise exception 'jen pro vypravěče' using errcode = '42501';
  end if;
  if p_klic not in ('kouzla', 'predmety', 'featy', 'povolani') then
    raise exception 'neznámý klíč %', p_klic using errcode = '22023';
  end if;
  insert into public.pravidla_texty (klic, data, zmeneno) values (p_klic, p_data, now())
    on conflict (klic) do update set data = excluded.data, zmeneno = now();
  return case jsonb_typeof(p_data) when 'object' then (select count(*) from jsonb_object_keys(p_data))::integer
                                   when 'array' then jsonb_array_length(p_data) else 0 end;
end $$;
revoke all on function public.mm_pravidla_texty_uloz(text, jsonb) from public, anon;
grant execute on function public.mm_pravidla_texty_uloz(text, jsonb) to authenticated;

-- ===== Chyby z prohlížečů (2026-10-29, Vojta): web hlásí své chyby (hráči i vypravěč), vypravěč je vidí v Hra › Sezení =====
-- Zápis smí kdokoli jen přes mm_chyba (omezené délky, stejná chyba do 10 minut jen zvýší počet, nejvýš 300 zápisů za hodinu);
-- tabulku čte jen vypravěč přes mm_chyby; starší než 30 dní se mažou.
create table if not exists public.chyby (
  id      bigserial primary key,
  cas     timestamptz not null default now(),
  posl    timestamptz not null default now(),
  zprava  text not null,
  misto   text not null default '',
  stranka text not null default '',
  kdo     text not null default '',
  ua      text not null default '',
  verze   text not null default '',
  pocet   integer not null default 1
);
create index if not exists chyby_posl on public.chyby (posl desc);
alter table public.chyby enable row level security;
revoke all on table public.chyby from anon, authenticated;
create or replace function public.mm_chyba(p jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare z text; m text; i bigint;
begin
  z := left(coalesce(p->>'zprava', ''), 300);
  m := left(coalesce(p->>'misto', ''), 300);
  if z = '' then return; end if;
  if (select count(*) from public.chyby where posl > now() - interval '1 hour') >= 300 then return; end if;
  select id into i from public.chyby where zprava = z and misto = m and posl > now() - interval '10 minutes' order by id desc limit 1;
  if i is not null then
    update public.chyby set pocet = pocet + 1, posl = now() where id = i;
  else
    insert into public.chyby (zprava, misto, stranka, kdo, ua, verze)
      values (z, m, left(coalesce(p->>'stranka', ''), 120), left(coalesce(p->>'kdo', ''), 60), left(coalesce(p->>'ua', ''), 160), left(coalesce(p->>'verze', ''), 40));
  end if;
  if random() < 0.05 then delete from public.chyby where posl < now() - interval '30 days'; end if;
end $$;
revoke all on function public.mm_chyba(jsonb) from public;
grant execute on function public.mm_chyba(jsonb) to anon, authenticated;
create or replace function public.mm_chyby() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(c) order by c.posl desc) from (select * from public.chyby order by posl desc limit 80) c), '[]'::jsonb);
end $$;
revoke all on function public.mm_chyby() from public, anon;
grant execute on function public.mm_chyby() to authenticated;
create or replace function public.mm_chyby_smaz() returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  delete from public.chyby where true;
end $$;
revoke all on function public.mm_chyby_smaz() from public, anon;
grant execute on function public.mm_chyby_smaz() to authenticated;

-- ===== Fórum (2026-10-31): kategorie, fóra, témata a příspěvky pro pomalou hru mezi sezeními =====
-- Vše jde jen přes funkce mm_forum_*: tabulky nikdo nečte ani nezapisuje přímo. Kdo smí co, určuje mm_forum_kdo
-- (vypravěč = 'gm', hráč = jeho karta) a mm_forum_vidi (téma bez účastníků vidí všichni, jinak jen účastníci a vypravěč).
-- Příspěvky se nemažou: vypravěč je jen skryje, oprava drží staré znění v forum_verze.
create table if not exists public.forum_fora (
  id       text primary key check (id ~ '^[a-z0-9-]{1,40}$'),
  rodic    text references public.forum_fora (id) on delete set null,
  druh     text not null default 'forum' check (druh in ('kategorie', 'forum')),
  nazev    text not null check (char_length(nazev) between 1 and 80),
  popis    text not null default '' check (char_length(popis) <= 300),
  poradi   int not null default 0,
  vede_gm  boolean not null default false,  -- témata zakládá jen vypravěč; po odpovědi hráčů se čeká na vypravěče
  soukrome boolean not null default false,  -- téma musí mít účastníky
  zamceno  boolean not null default false   -- píše jen vypravěč
);
create table if not exists public.forum_temata (
  id             bigserial primary key,
  forum          text not null references public.forum_fora (id),
  nazev          text not null check (char_length(nazev) between 1 and 120),
  zalozil        text,
  herni_datum    text check (char_length(herni_datum) <= 40),
  stav           text not null default 'otevrene' check (stav in ('otevrene', 'uzavrene')),
  prilepene      boolean not null default false,
  ucastnici      text[] not null default '{}',
  ceka_na        text[] not null default '{}',
  pripomenout_dni int check (pripomenout_dni between 1 and 60),
  pocet          int not null default 0,
  posledni_id    bigint,
  posledni_cas   timestamptz,
  posledni_karta text,
  posledni_jako  text,
  zalozeno       timestamptz not null default now()
);
alter table public.forum_temata add column if not exists ceka_od timestamptz;
alter table public.forum_temata add column if not exists pripomenuto timestamptz;
-- „Dosud se stalo“ (2026-11-01): shrnutí questu nahoře v tématu, píše vypravěč
alter table public.forum_temata add column if not exists shrnuti text check (char_length(shrnuti) <= 2000);
create index if not exists forum_temata_forum on public.forum_temata (forum, posledni_cas desc);
create index if not exists forum_temata_ucastnici on public.forum_temata using gin (ucastnici);
create table if not exists public.forum_prispevky (
  id         bigserial primary key,
  tema       bigint not null references public.forum_temata (id) on delete cascade,
  karta      text,
  jako       text check (char_length(jako) <= 60),
  ooc        boolean not null default false,
  t          text not null check (char_length(btrim(t)) between 1 and 8000),
  hod        jsonb,
  odpoved_na bigint,
  skryto     boolean not null default false,
  upraveno   timestamptz,
  cas        timestamptz not null default now()
);
create index if not exists forum_prispevky_tema on public.forum_prispevky (tema, id);
alter table public.forum_prispevky add column if not exists vyzvy jsonb;
alter table public.forum_prispevky add column if not exists odpovedi jsonb not null default '{}'::jsonb;
alter table public.forum_prispevky add column if not exists npc jsonb;
-- komu je příspěvek určený (2026-11-01): null = všem, jinak jen těmto postavám a vypravěči ('{}' = jen vypravěči)
alter table public.forum_prispevky add column if not exists pro text[];
create table if not exists public.forum_verze (
  id        bigserial primary key,
  prispevek bigint not null references public.forum_prispevky (id) on delete cascade,
  t         text not null,
  cas       timestamptz not null default now()
);
create table if not exists public.forum_cteno (
  karta    text not null,
  tema     bigint not null references public.forum_temata (id) on delete cascade,
  posledni bigint not null default 0,
  primary key (karta, tema)
);
alter table public.forum_fora enable row level security;
alter table public.forum_temata enable row level security;
alter table public.forum_prispevky enable row level security;
alter table public.forum_verze enable row level security;
alter table public.forum_cteno enable row level security;
revoke all on public.forum_fora, public.forum_temata, public.forum_prispevky, public.forum_verze, public.forum_cteno from anon, authenticated;

-- kdo čte a píše: vypravěč → 'gm', hráč s platným přihlášením za postavu → její karta, jinak null
create or replace function public.mm_forum_kdo(p_karta text, p_token text) returns text
language sql stable security definer set search_path = public as $$
  select case
    when public.mm_je_gm() then 'gm'
    when p_karta is not null and public.mm_karta_chranena(p_karta) and public.mm_hrac_ok(p_karta, p_token) then p_karta
  end
$$;
create or replace function public.mm_forum_vidi(p_kdo text, p_ucastnici text[]) returns boolean
language sql immutable set search_path = pg_catalog as $$
  select p_kdo = 'gm' or (p_kdo is not null and (cardinality(p_ucastnici) = 0 or p_kdo = any (p_ucastnici)))
$$;
create or replace function public.mm_forum_jmeno(p_karta text, p_jako text default null) returns text
language sql stable security definer set search_path = public as $$
  select coalesce(nullif(p_jako, ''), case when p_karta is null or p_karta = 'gm' then 'Vypravěč'
    else coalesce((select kk.karta ->> 'n' from public.karty kk where kk.id = p_karta), p_karta) end)
$$;
create or replace function public.mm_forum_karty_ok(p_a text[]) returns boolean
language sql immutable set search_path = pg_catalog as $$
  select p_a is not null and cardinality(p_a) <= 12 and not exists (select 1 from unnest(p_a) e where e is null or e !~ '^[a-z0-9-]{1,40}$')
$$;

-- obsah fóra: všechna fóra s počty jen z témat, která smí tazatel vidět
create or replace function public.mm_forum_strom(p_karta text default null, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token);
begin
  if k is null then raise exception 'fórum čte jen přihlášený hráč nebo vypravěč' using errcode = '42501'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
        'id', f.id, 'rodic', f.rodic, 'druh', f.druh, 'nazev', f.nazev, 'popis', f.popis, 'poradi', f.poradi,
        'vede_gm', f.vede_gm, 'soukrome', f.soukrome, 'zamceno', f.zamceno,
        'temat', coalesce(s.temat, 0), 'prispevku', coalesce(s.prispevku, 0), 'nove', coalesce(s.nove, 0), 'ceka', coalesce(s.ceka, 0),
        'posledni', s.posledni) order by f.poradi, f.nazev)
    from public.forum_fora f
    left join lateral (
      select count(*) as temat, sum(t.pocet) as prispevku,
        count(*) filter (where t.posledni_id > coalesce(c.posledni, 0)) as nove,
        count(*) filter (where k = any (t.ceka_na) and t.stav = 'otevrene') as ceka,
        (select jsonb_build_object('tema', x.id, 'nazev', x.nazev, 'jmeno', public.mm_forum_jmeno(x.posledni_karta, x.posledni_jako), 'cas', x.posledni_cas)
           from public.forum_temata x where x.forum = f.id and public.mm_forum_vidi(k, x.ucastnici)
           order by x.posledni_cas desc nulls last limit 1) as posledni
      from public.forum_temata t
      left join public.forum_cteno c on c.tema = t.id and c.karta = k
      where t.forum = f.id and public.mm_forum_vidi(k, t.ucastnici)
    ) s on true
  ), '[]'::jsonb);
end $$;

-- seznam témat jednoho fóra (přilepená nahoře, pak podle posledního příspěvku)
-- jeden řádek seznamu témat; p_cteno = poslední přečtený příspěvek tazatele
create or replace function public.mm_forum_radek(q public.forum_temata, k text, p_cteno bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'id', q.id, 'nazev', q.nazev, 'forum', q.forum, 'forum_nazev', (select f.nazev from public.forum_fora f where f.id = q.forum),
    'zalozil', public.mm_forum_jmeno(q.zalozil), 'herni_datum', q.herni_datum, 'stav', q.stav,
    'prilepene', q.prilepene, 'ucastnici', q.ucastnici, 'ceka_na', q.ceka_na,
    'ceka_jmena', (select coalesce(jsonb_agg(public.mm_forum_jmeno(e)), '[]'::jsonb) from unnest(q.ceka_na) e),
    'ceka_me', k = any (q.ceka_na), 'ceka_od', q.ceka_od,
    'stoji_dni', case when cardinality(q.ceka_na) > 0 and q.stav = 'otevrene' and q.ceka_od is not null then floor(extract(epoch from now() - q.ceka_od) / 86400)::int end,
    'pocet', q.pocet, 'zalozeno', q.zalozeno, 'posledni_cas', q.posledni_cas,
    'posledni_jmeno', public.mm_forum_jmeno(q.posledni_karta, q.posledni_jako),
    'nove', coalesce(q.posledni_id, 0) > coalesce(p_cteno, 0), 'pripomenout_dni', q.pripomenout_dni)
$$;
create or replace function public.mm_forum_temata(p_forum text, p_karta text default null, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token);
begin
  if k is null then raise exception 'fórum čte jen přihlášený hráč nebo vypravěč' using errcode = '42501'; end if;
  return coalesce((
    select jsonb_agg(q.r order by q.prilepene desc, q.posledni_cas desc nulls last)
    from (
      select t.prilepene, t.posledni_cas, public.mm_forum_radek(t, k, c.posledni) as r
      from public.forum_temata t left join public.forum_cteno c on c.tema = t.id and c.karta = k
      where t.forum = p_forum and public.mm_forum_vidi(k, t.ucastnici)
      order by t.prilepene desc, t.posledni_cas desc nulls last limit 200
    ) q
  ), '[]'::jsonb);
end $$;

-- jedno téma s příspěvky po dávkách: bez p_pred posledních p_limit, s p_pred starší než ten příspěvek
-- výzvy k hodu v příspěvku (2026-11-01): vypravěč vidí vše; hráč u tajné výzvy nevidí SO ani úspěch a cizí výsledky vůbec
create or replace function public.mm_forum_vyzvy_pro(p_vyzvy jsonb, p_odp jsonb, k text) returns jsonb
language plpgsql immutable set search_path = pg_catalog as $$
declare v jsonb; o jsonb; r jsonb := '[]'::jsonb; i int := 0; taj boolean;
begin
  if p_vyzvy is null or jsonb_typeof(p_vyzvy) <> 'array' then return null; end if;
  for v in select * from jsonb_array_elements(p_vyzvy) loop
    taj := coalesce((v ->> 'taj')::boolean, false);
    o := p_odp -> i::text;
    if k <> 'gm' and taj then
      v := v - 'dc';
      if v ->> 'k' is distinct from k then o := null; else o := o - 'ok'; end if;
    end if;
    r := r || jsonb_build_array(v || jsonb_build_object('i', i, 'odp', o));
    i := i + 1;
  end loop;
  return r;
end $$;
-- hody u příspěvku: tajné hody (taj) vidí jen vypravěč a autor; seznam hodů {hody: […]} se profiltruje po jednom
create or replace function public.mm_forum_hod_pro(p_hod jsonb, k text, p_autor text) returns jsonb
language sql immutable set search_path = pg_catalog as $$
  select case
    when p_hod is null or k = 'gm' or p_autor is not distinct from k then p_hod
    when jsonb_typeof(p_hod -> 'hody') = 'array' then
      (select case when count(*) = 0 then null else jsonb_build_object('hody', jsonb_agg(e)) end
         from jsonb_array_elements(p_hod -> 'hody') e where coalesce(e ->> 'taj', '') <> 'true')
    when coalesce(p_hod ->> 'taj', '') = 'true' then null
    else p_hod end
$$;
create or replace function public.mm_forum_tema(p_tema bigint, p_pred bigint default null, p_limit int default 30,
  p_karta text default null, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token); tm public.forum_temata; fo public.forum_fora; pr jsonb; mn bigint; cte bigint;
begin
  if k is null then raise exception 'fórum čte jen přihlášený hráč nebo vypravěč' using errcode = '42501'; end if;
  select * into tm from public.forum_temata where id = p_tema;
  if not found or not public.mm_forum_vidi(k, tm.ucastnici) then raise exception 'téma nenalezeno'; end if;
  select * into fo from public.forum_fora where id = tm.forum;
  select coalesce(jsonb_agg(q.x order by q.pid), '[]'::jsonb) into pr from (
    select p.id as pid, jsonb_build_object(
        'id', p.id, 'karta', p.karta, 'jmeno', public.mm_forum_jmeno(p.karta, p.jako), 'ooc', p.ooc, 'cas', p.cas, 'upraveno', p.upraveno,
        'skryto', p.skryto, 'odpoved_na', p.odpoved_na,
        'citace', (select jsonb_build_object('id', c.id, 'jmeno', public.mm_forum_jmeno(c.karta, c.jako), 't', left(c.t, 160))
                     from public.forum_prispevky c where c.id = p.odpoved_na and not (c.skryto and k <> 'gm')
                       and (c.pro is null or k = 'gm' or k = any (c.pro) or c.karta = k)),
        'moje', (k = 'gm' and p.karta is null) or p.karta = k,
        't', case when p.skryto and k <> 'gm' then null else p.t end,
        'hod', case when p.skryto and k <> 'gm' then null else public.mm_forum_hod_pro(p.hod, k, coalesce(p.karta, 'gm')) end,
        'vyzvy', case when p.skryto and k <> 'gm' then null else public.mm_forum_vyzvy_pro(p.vyzvy, p.odpovedi, k) end,
        'npc', p.npc, 'pro', p.pro) as x
    from public.forum_prispevky p
    where p.tema = tm.id and (p_pred is null or p.id < p_pred) and (p.pro is null or k = 'gm' or k = any (p.pro) or p.karta is not distinct from case when k = 'gm' then null else k end)
    order by p.id desc limit greatest(1, least(coalesce(p_limit, 30), 100))
  ) q;
  select min((e ->> 'id')::bigint) into mn from jsonb_array_elements(pr) e;
  select coalesce(c.posledni, 0) into cte from (select 1) z left join public.forum_cteno c on c.tema = tm.id and c.karta = k;
  return jsonb_build_object(
    'tema', jsonb_build_object('id', tm.id, 'nazev', tm.nazev, 'forum', tm.forum, 'forum_nazev', fo.nazev, 'vede_gm', fo.vede_gm,
      'soukrome', fo.soukrome, 'zamceno', fo.zamceno, 'herni_datum', tm.herni_datum, 'stav', tm.stav, 'prilepene', tm.prilepene,
      'ucastnici', tm.ucastnici, 'ceka_na', tm.ceka_na,
      'ceka_jmena', (select coalesce(jsonb_agg(public.mm_forum_jmeno(e)), '[]'::jsonb) from unnest(tm.ceka_na) e),
      'ceka_me', k = any (tm.ceka_na), 'ceka_od', tm.ceka_od, 'shrnuti', tm.shrnuti,
      'stoji_dni', case when cardinality(tm.ceka_na) > 0 and tm.stav = 'otevrene' and tm.ceka_od is not null then floor(extract(epoch from now() - tm.ceka_od) / 86400)::int end,
      'pocet', tm.pocet, 'posledni_id', tm.posledni_id, 'pripomenout_dni', tm.pripomenout_dni),
    'prispevky', pr,
    'starsi', exists (select 1 from public.forum_prispevky p where p.tema = tm.id and p.id < coalesce(mn, 0) and (p.pro is null or k = 'gm' or k = any (p.pro) or p.karta is not distinct from case when k = 'gm' then null else k end)),
    'cteno', cte);
end $$;

-- hráč nebo vypravěč přidá příspěvek; po příspěvku v postavě se z „čeká se na“ odebere autor,
-- ve fóru vedeném vypravěčem se po odpovědi všech čeká na vypravěče, vypravěč nastaví na koho (p_ceka)
drop function if exists public.mm_forum_prispevek(bigint, text, boolean, jsonb, bigint, text, text[], text, text);
drop function if exists public.mm_forum_prispevek(bigint, text, boolean, jsonb, bigint, text, text[], text[], text, text);
drop function if exists public.mm_forum_prispevek(bigint, text, boolean, jsonb, bigint, text, text[], text[], text, text, jsonb, jsonb);
create or replace function public.mm_forum_prispevek(p_tema bigint, p_t text, p_ooc boolean default false, p_hod jsonb default null,
  p_odpoved bigint default null, p_jako text default null, p_ceka text[] default null, p_zminky text[] default null,
  p_karta text default null, p_token text default null, p_vyzvy jsonb default null, p_npc jsonb default null,
  p_pro text[] default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  k text := public.mm_forum_kdo(p_karta, p_token); tm public.forum_temata; fo public.forum_fora; i bigint;
  txt text := btrim(coalesce(p_t, '')); jak text := nullif(left(btrim(coalesce(p_jako, '')), 60), ''); novi text[]; kdo text[]; zm text[];
begin
  if k is null then raise exception 'píše jen přihlášený hráč nebo vypravěč' using errcode = '42501'; end if;
  if char_length(txt) not between 1 and 8000 then raise exception 'prázdný nebo příliš dlouhý příspěvek'; end if;
  select * into tm from public.forum_temata where id = p_tema for update;
  if not found or not public.mm_forum_vidi(k, tm.ucastnici) then raise exception 'téma nenalezeno'; end if;
  select * into fo from public.forum_fora where id = tm.forum;
  if k <> 'gm' and tm.stav <> 'otevrene' then raise exception 'téma je uzavřené'; end if;
  if k <> 'gm' and fo.zamceno then raise exception 'fórum je zamčené'; end if;
  if p_hod is not null and (jsonb_typeof(p_hod) <> 'object' or octet_length(p_hod::text) > 6000) then raise exception 'neplatný hod'; end if;
  if p_ceka is not null and not public.mm_forum_karty_ok(p_ceka) then raise exception 'neplatný seznam, na koho se čeká'; end if;
  if p_zminky is not null and not public.mm_forum_karty_ok(p_zminky) then raise exception 'neplatné zmínky'; end if;
  if p_odpoved is not null and not exists (select 1 from public.forum_prispevky where id = p_odpoved and tema = tm.id) then p_odpoved := null; end if;
  -- výzvy k hodu a NPC jen od vypravěče
  if k <> 'gm' then p_vyzvy := null; p_npc := null; end if;
  if p_vyzvy is not null and (jsonb_typeof(p_vyzvy) <> 'array' or jsonb_array_length(p_vyzvy) > 8 or octet_length(p_vyzvy::text) > 3000
      or exists (select 1 from jsonb_array_elements(p_vyzvy) v
                 where jsonb_typeof(v) <> 'object' or coalesce(v ->> 'k', '') !~ '^[a-z0-9-]{1,40}$'
                    or coalesce(v ->> 'co', '') !~ '^(dv|ov|za|in):[A-Za-z ]{0,30}$'
                    or (v ? 'dc' and jsonb_typeof(v -> 'dc') <> 'null' and coalesce((v ->> 'dc')::numeric, 0) not between 1 and 40))) then
    raise exception 'neplatná výzva k hodu';
  end if;
  if p_npc is not null and (jsonb_typeof(p_npc) <> 'object' or octet_length(p_npc::text) > 400
      or (p_npc ? 'img' and coalesce(p_npc ->> 'img', '') !~ '^art/(bestiar|portrety)/[A-Za-z0-9_/-]+\.webp$')) then
    raise exception 'neplatné NPC';
  end if;
  if p_pro is not null then
    if not public.mm_forum_karty_ok(p_pro) then raise exception 'neplatný seznam, komu je příspěvek'; end if;
    p_pro := array(select distinct e from unnest(p_pro) e where e <> 'gm' and e <> k);
  end if;
  insert into public.forum_prispevky (tema, karta, jako, ooc, t, hod, odpoved_na, vyzvy, npc, pro)
    values (tm.id, case when k = 'gm' then null else k end, case when k = 'gm' then jak end, coalesce(p_ooc, false), txt, p_hod, p_odpoved,
      case when jsonb_array_length(coalesce(p_vyzvy, '[]'::jsonb)) > 0 then p_vyzvy end, p_npc, p_pro)
    returning id into i;
  -- příspěvek jen pro někoho: téma se navenek nemění (počet, poslední příspěvek), upozornění dostanou jen ti, komu je určený
  if p_pro is not null then
    if k = 'gm' and p_ceka is not null then
      update public.forum_temata set ceka_na = p_ceka,
        ceka_od = case when p_ceka is distinct from tm.ceka_na then case when cardinality(p_ceka) > 0 then now() end else ceka_od end,
        pripomenuto = case when p_ceka is distinct from tm.ceka_na then null else pripomenuto end
      where id = tm.id;
    elsif k <> 'gm' and not coalesce(p_ooc, false) and k = any (tm.ceka_na) then
      update public.forum_temata set ceka_na = array_remove(ceka_na, k) || case when fo.vede_gm and cardinality(array_remove(ceka_na, k)) = 0 then array['gm'] else '{}'::text[] end,
        ceka_od = now(), pripomenuto = null
      where id = tm.id;
    end if;
    if cardinality(p_pro) > 0 or k <> 'gm' then
      perform public.mm_push_posli(p_pro, k <> 'gm', 'Fórum: ' || left(tm.nazev, 60), 'Příspěvek jen pro tebe.', '#forum/t/' || tm.id);
    end if;
    return i;
  end if;
  kdo := case when coalesce(p_ooc, false) then tm.ceka_na else array_remove(tm.ceka_na, k) end;
  if k = 'gm' and p_ceka is not null then kdo := p_ceka; end if;
  if k <> 'gm' and not coalesce(p_ooc, false) and cardinality(kdo) = 0 and fo.vede_gm then kdo := array['gm']; end if;
  -- zmíněná postava (@jméno) je na tahu; smí jen taková, kterou téma vidí a která existuje
  zm := array(select z from unnest(coalesce(p_zminky, '{}')) z
              where z <> k and z <> all (kdo) and exists (select 1 from public.karty kk where kk.id = z)
                and (cardinality(tm.ucastnici) = 0 or z = any (tm.ucastnici)));
  kdo := kdo || zm;
  update public.forum_temata set pocet = pocet + 1, posledni_id = i, posledni_cas = now(),
    posledni_karta = case when k = 'gm' then null else k end,
    posledni_jako = case when k = 'gm' then coalesce(jak, 'Vypravěč') end,
    ceka_na = kdo,
    ceka_od = case when kdo is distinct from tm.ceka_na then case when cardinality(kdo) > 0 then now() end else ceka_od end,
    pripomenuto = case when kdo is distinct from tm.ceka_na then null else pripomenuto end
  where id = tm.id;
  insert into public.forum_cteno (karta, tema, posledni) values (k, tm.id, i)
    on conflict (karta, tema) do update set posledni = greatest(public.forum_cteno.posledni, excluded.posledni);
  novi := array(select e from unnest(kdo) e where e <> k and e <> all (tm.ceka_na));
  if cardinality(novi) > 0 then
    perform public.mm_push_posli(array(select e from unnest(novi) e where e <> 'gm'), 'gm' = any (novi), 'Fórum: ' || left(tm.nazev, 60),
      'Čeká se na tebe.', '#forum/t/' || tm.id);
  end if;
  return i;
end $$;

-- nové téma s prvním příspěvkem
create or replace function public.mm_forum_tema_zaloz(p_forum text, p_nazev text, p_t text, p_ucastnici text[] default '{}',
  p_ceka_na text[] default '{}', p_herni_datum text default null, p_karta text default null, p_token text default null) returns bigint
language plpgsql security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token); fo public.forum_fora; i bigint; uc text[] := coalesce(p_ucastnici, '{}'); nz text := btrim(coalesce(p_nazev, ''));
begin
  if k is null then raise exception 'téma zakládá jen přihlášený hráč nebo vypravěč' using errcode = '42501'; end if;
  select * into fo from public.forum_fora where id = p_forum;
  if not found or fo.druh <> 'forum' then raise exception 'fórum nenalezeno'; end if;
  if k <> 'gm' and (fo.zamceno or fo.vede_gm) then raise exception 'v tomto fóru zakládá témata jen vypravěč' using errcode = '42501'; end if;
  if char_length(nz) not between 1 and 120 then raise exception 'název tématu je prázdný nebo dlouhý'; end if;
  if not public.mm_forum_karty_ok(uc) or not public.mm_forum_karty_ok(coalesce(p_ceka_na, '{}')) then raise exception 'neplatný seznam účastníků'; end if;
  if fo.soukrome and cardinality(uc) = 0 then raise exception 'soukromé téma musí mít účastníky'; end if;
  if k <> 'gm' and cardinality(uc) > 0 and not k = any (uc) then uc := uc || k; end if;
  insert into public.forum_temata (forum, nazev, zalozil, herni_datum, ucastnici, ceka_na, ceka_od)
    values (fo.id, nz, case when k = 'gm' then null else k end, nullif(left(btrim(coalesce(p_herni_datum, '')), 40), ''), uc, coalesce(p_ceka_na, '{}'),
      case when cardinality(coalesce(p_ceka_na, '{}')) > 0 then now() end)
    returning id into i;
  perform public.mm_forum_prispevek(i, p_t, false, null, null, null, null, null, p_karta, p_token);
  return i;
end $$;

-- hráč opraví svůj poslední příspěvek v otevřeném tématu, vypravěč jakýkoli; staré znění zůstává ve forum_verze
create or replace function public.mm_forum_uprav(p_prispevek bigint, p_t text, p_karta text default null, p_token text default null) returns void
language plpgsql security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token); pr public.forum_prispevky; tm public.forum_temata; txt text := btrim(coalesce(p_t, ''));
begin
  if k is null then raise exception 'upravuje jen přihlášený hráč nebo vypravěč' using errcode = '42501'; end if;
  if char_length(txt) not between 1 and 8000 then raise exception 'prázdný nebo příliš dlouhý příspěvek'; end if;
  select * into pr from public.forum_prispevky where id = p_prispevek for update;
  if not found then raise exception 'příspěvek nenalezen'; end if;
  select * into tm from public.forum_temata where id = pr.tema;
  if not public.mm_forum_vidi(k, tm.ucastnici) then raise exception 'příspěvek nenalezen'; end if;
  if k <> 'gm' and (pr.karta is distinct from k or pr.id <> tm.posledni_id or tm.stav <> 'otevrene') then
    raise exception 'upravit jde jen svůj poslední příspěvek v otevřeném tématu' using errcode = '42501';
  end if;
  insert into public.forum_verze (prispevek, t) values (pr.id, pr.t);
  update public.forum_prispevky set t = txt, upraveno = now() where id = pr.id;
end $$;

-- vypravěč skryje (nebo vrátí) příspěvek
create or replace function public.mm_forum_skryj(p_prispevek bigint, p_skryto boolean default true) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  update public.forum_prispevky set skryto = coalesce(p_skryto, true) where id = p_prispevek;
end $$;

-- vypravěč mění téma: nazev, herni_datum, stav, prilepene, ucastnici, ceka_na, pripomenout_dni, forum (přesun)
create or replace function public.mm_forum_tema_nastav(p_tema bigint, p_n jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare n jsonb := coalesce(p_n, '{}'::jsonb);
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if jsonb_typeof(n) <> 'object' then raise exception 'neplatné nastavení'; end if;
  if not exists (select 1 from public.forum_temata where id = p_tema) then raise exception 'téma nenalezeno'; end if;
  if n ? 'nazev' then
    if char_length(btrim(n ->> 'nazev')) not between 1 and 120 then raise exception 'neplatný název'; end if;
    update public.forum_temata set nazev = btrim(n ->> 'nazev') where id = p_tema;
  end if;
  if n ? 'shrnuti' then update public.forum_temata set shrnuti = nullif(left(btrim(coalesce(n ->> 'shrnuti', '')), 2000), '') where id = p_tema; end if;
  if n ? 'herni_datum' then update public.forum_temata set herni_datum = nullif(left(btrim(coalesce(n ->> 'herni_datum', '')), 40), '') where id = p_tema; end if;
  if n ? 'stav' then
    if n ->> 'stav' not in ('otevrene', 'uzavrene') then raise exception 'neplatný stav'; end if;
    update public.forum_temata set stav = n ->> 'stav' where id = p_tema;
  end if;
  if n ? 'prilepene' then update public.forum_temata set prilepene = coalesce((n ->> 'prilepene')::boolean, false) where id = p_tema; end if;
  if n ? 'ucastnici' then
    if not public.mm_forum_karty_ok(array(select jsonb_array_elements_text(n -> 'ucastnici'))) then raise exception 'neplatný seznam účastníků'; end if;
    update public.forum_temata set ucastnici = array(select jsonb_array_elements_text(n -> 'ucastnici')) where id = p_tema;
  end if;
  if n ? 'ceka_na' then
    if not public.mm_forum_karty_ok(array(select jsonb_array_elements_text(n -> 'ceka_na'))) then raise exception 'neplatný seznam, na koho se čeká'; end if;
    update public.forum_temata set ceka_na = array(select jsonb_array_elements_text(n -> 'ceka_na')),
      ceka_od = case when cardinality(array(select jsonb_array_elements_text(n -> 'ceka_na'))) > 0 then now() end, pripomenuto = null where id = p_tema;
  end if;
  if n ? 'pripomenout_dni' then update public.forum_temata set pripomenout_dni = nullif(n ->> 'pripomenout_dni', '')::int where id = p_tema; end if;
  if n ? 'forum' then
    if not exists (select 1 from public.forum_fora where id = n ->> 'forum' and druh = 'forum') then raise exception 'fórum nenalezeno'; end if;
    update public.forum_temata set forum = n ->> 'forum' where id = p_tema;
  end if;
end $$;

-- hráč si označí téma jako přečtené po poslední načtený příspěvek
create or replace function public.mm_forum_precteno(p_tema bigint, p_do bigint, p_karta text default null, p_token text default null) returns void
language plpgsql security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token); tm public.forum_temata;
begin
  if k is null then raise exception 'fórum čte jen přihlášený hráč nebo vypravěč' using errcode = '42501'; end if;
  select * into tm from public.forum_temata where id = p_tema;
  if not found or not public.mm_forum_vidi(k, tm.ucastnici) then return; end if;
  insert into public.forum_cteno (karta, tema, posledni) values (k, tm.id, least(coalesce(p_do, 0), coalesce(tm.posledni_id, 0)))
    on conflict (karta, tema) do update set posledni = greatest(public.forum_cteno.posledni, excluded.posledni);
end $$;

-- vypravěč upravuje strukturu: jedna kategorie nebo jedno fórum (vytvoří nebo změní); smazat jde jen prázdné
create or replace function public.mm_forum_fora_uloz(p_f jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare f jsonb := coalesce(p_f, '{}'::jsonb); d text := coalesce(f ->> 'druh', 'forum');
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if jsonb_typeof(f) <> 'object' or d not in ('kategorie', 'forum') then raise exception 'neplatné fórum'; end if;
  insert into public.forum_fora (id, rodic, druh, nazev, popis, poradi, vede_gm, soukrome, zamceno)
    values (f ->> 'id', nullif(f ->> 'rodic', ''), d, btrim(coalesce(f ->> 'nazev', '')), left(coalesce(f ->> 'popis', ''), 300),
      coalesce((f ->> 'poradi')::int, 0), coalesce((f ->> 'vede_gm')::boolean, false), coalesce((f ->> 'soukrome')::boolean, false),
      coalesce((f ->> 'zamceno')::boolean, false))
  on conflict (id) do update set rodic = excluded.rodic, druh = excluded.druh, nazev = excluded.nazev, popis = excluded.popis,
    poradi = excluded.poradi, vede_gm = excluded.vede_gm, soukrome = excluded.soukrome, zamceno = excluded.zamceno;
end $$;
create or replace function public.mm_forum_fora_smaz(p_id text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if exists (select 1 from public.forum_temata where forum = p_id) then raise exception 'fórum má témata, nejdřív je přesuň'; end if;
  delete from public.forum_fora where id = p_id;
end $$;

-- puls: změna struktury, tématu nebo příspěvku (opravy a skrytí příspěvku také)
do $$
declare t text;
begin
  foreach t in array array['forum_fora', 'forum_temata', 'forum_prispevky'] loop
    execute format('drop trigger if exists mm_puls on public.%I', t);
    execute format('create trigger mm_puls after insert or update or delete on public.%I for each statement execute function public.mm_puls_tg(%L)', t, 'forum');
  end loop;
end $$;

revoke all on function public.mm_forum_kdo(text, text), public.mm_forum_vidi(text, text[]), public.mm_forum_jmeno(text, text),
  public.mm_forum_karty_ok(text[]) from public, anon, authenticated;
revoke all on function public.mm_forum_strom(text, text), public.mm_forum_temata(text, text, text), public.mm_forum_tema(bigint, bigint, int, text, text),
  public.mm_forum_prispevek(bigint, text, boolean, jsonb, bigint, text, text[], text[], text, text, jsonb, jsonb, text[]), public.mm_forum_tema_zaloz(text, text, text, text[], text[], text, text, text),
  public.mm_forum_uprav(bigint, text, text, text), public.mm_forum_precteno(bigint, bigint, text, text) from public;
grant execute on function public.mm_forum_strom(text, text), public.mm_forum_temata(text, text, text), public.mm_forum_tema(bigint, bigint, int, text, text),
  public.mm_forum_prispevek(bigint, text, boolean, jsonb, bigint, text, text[], text[], text, text, jsonb, jsonb, text[]), public.mm_forum_tema_zaloz(text, text, text, text[], text[], text, text, text),
  public.mm_forum_uprav(bigint, text, text, text), public.mm_forum_precteno(bigint, bigint, text, text) to anon, authenticated;
revoke all on function public.mm_forum_skryj(bigint, boolean), public.mm_forum_tema_nastav(bigint, jsonb), public.mm_forum_fora_uloz(jsonb),
  public.mm_forum_fora_smaz(text) from public, anon;
grant execute on function public.mm_forum_skryj(bigint, boolean), public.mm_forum_tema_nastav(bigint, jsonb), public.mm_forum_fora_uloz(jsonb),
  public.mm_forum_fora_smaz(text) to authenticated;

-- hráč hodí na výzvu ve fóru: výsledek z karty se zapíše k výzvě (jednou), SO porovná databáze, vypravěč dostane upozornění
create or replace function public.mm_forum_vyzva_odpoved(p_prispevek bigint, p_i int, p_hod jsonb, p_karta text default null, p_token text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token); pr public.forum_prispevky; tm public.forum_temata; v jsonb; dc numeric; vy numeric; o jsonb;
begin
  if k is null or k = 'gm' then raise exception 'na výzvu hází hráč za svou postavu' using errcode = '42501'; end if;
  select * into pr from public.forum_prispevky where id = p_prispevek for update;
  if not found or pr.skryto then raise exception 'výzva nenalezena'; end if;
  select * into tm from public.forum_temata where id = pr.tema;
  if not public.mm_forum_vidi(k, tm.ucastnici) or tm.stav <> 'otevrene' then raise exception 'výzva nenalezena'; end if;
  v := pr.vyzvy -> p_i;
  if v is null or v ->> 'k' is distinct from k then raise exception 'tato výzva není pro tvou postavu' using errcode = '42501'; end if;
  if pr.odpovedi ? p_i::text then raise exception 'na výzvu už se hodilo'; end if;
  if jsonb_typeof(p_hod) <> 'object' or octet_length(p_hod::text) > 1000 or jsonb_typeof(p_hod -> 'vysl') <> 'number' then raise exception 'neplatný hod'; end if;
  vy := (p_hod ->> 'vysl')::numeric;
  dc := case when jsonb_typeof(v -> 'dc') = 'number' then (v ->> 'dc')::numeric end;
  o := jsonb_build_object('vysl', vy, 'txt', left(coalesce(p_hod ->> 'txt', ''), 200), 'zavoj', p_hod -> 'zavoj', 'cas', now(),
    'ok', case when dc is null then null else vy >= dc end);
  update public.forum_prispevky set odpovedi = odpovedi || jsonb_build_object(p_i::text, o) where id = pr.id;
  perform public.mm_push_posli('{}'::text[], true, 'Fórum: ' || left(tm.nazev, 60),
    public.mm_forum_jmeno(k) || ' hodil na výzvu: ' || vy::text, '#forum/t/' || tm.id);
  return o;
end $$;
revoke all on function public.mm_forum_vyzva_odpoved(bigint, int, jsonb, text, text) from public;
grant execute on function public.mm_forum_vyzva_odpoved(bigint, int, jsonb, text, text) to anon, authenticated;
revoke all on function public.mm_forum_vyzvy_pro(jsonb, jsonb, text), public.mm_forum_hod_pro(jsonb, text, text) from public, anon, authenticated;

-- témata „moje“ (zakládal jsem je, psal jsem do nich nebo se čeká na mě) a těch, na která se čeká; vypravěč: čeká se na něj nebo je založil
create or replace function public.mm_forum_moje(p_karta text default null, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token);
begin
  if k is null then raise exception 'fórum čte jen přihlášený hráč nebo vypravěč' using errcode = '42501'; end if;
  return coalesce((
    select jsonb_agg(q.r order by q.posledni_cas desc nulls last)
    from (
      select t.posledni_cas, public.mm_forum_radek(t, k, c.posledni) as r
      from public.forum_temata t left join public.forum_cteno c on c.tema = t.id and c.karta = k
      where public.mm_forum_vidi(k, t.ucastnici)
        and (k = any (t.ceka_na) or t.zalozil is not distinct from case when k = 'gm' then null else k end
             or exists (select 1 from public.forum_prispevky p where p.tema = t.id and p.karta is not distinct from case when k = 'gm' then null else k end))
      order by t.posledni_cas desc nulls last limit 100
    ) q
  ), '[]'::jsonb);
end $$;

-- hledání v textu příspěvků viditelných tazateli (skryté vidí jen vypravěč)
create or replace function public.mm_forum_hledej(p_q text, p_karta text default null, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token); q text := lower(btrim(coalesce(p_q, '')));
begin
  if k is null then raise exception 'fórum čte jen přihlášený hráč nebo vypravěč' using errcode = '42501'; end if;
  if char_length(q) < 2 then return '[]'::jsonb; end if;
  return coalesce((
    select jsonb_agg(x.r order by x.cas desc)
    from (
      select p.cas, jsonb_build_object('tema', t.id, 'nazev', t.nazev, 'forum', t.forum, 'prispevek', p.id, 'jmeno', public.mm_forum_jmeno(p.karta, p.jako),
        'cas', p.cas, 't', left(p.t, 220)) as r
      from public.forum_prispevky p join public.forum_temata t on t.id = p.tema
      where public.mm_forum_vidi(k, t.ucastnici) and (not p.skryto or k = 'gm') and (p.pro is null or k = 'gm' or k = any (p.pro) or p.karta is not distinct from case when k = 'gm' then null else k end)
        and (position(q in lower(p.t)) > 0 or position(q in lower(t.nazev)) > 0)
      order by p.cas desc limit 40
    ) x
  ), '[]'::jsonb);
end $$;

-- počty pro odznak u odkazu Fórum: na kolika tématech se čeká na mě a kolik je nepřečtených
create or replace function public.mm_forum_pocet(p_karta text default null, p_token text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare k text := public.mm_forum_kdo(p_karta, p_token);
begin
  if k is null then return jsonb_build_object('ceka', 0, 'nove', 0); end if;
  return (
    select jsonb_build_object(
      'ceka', count(*) filter (where k = any (t.ceka_na) and t.stav = 'otevrene'),
      'nove', count(*) filter (where t.posledni_id > coalesce(c.posledni, 0)))
    from public.forum_temata t left join public.forum_cteno c on c.tema = t.id and c.karta = k
    where public.mm_forum_vidi(k, t.ucastnici));
end $$;

-- vypravěč sloučí téma p_z do tématu p_do: příspěvky se přesunou (pořadí podle času), účastníci se sečtou, zdrojové téma zmizí
create or replace function public.mm_forum_slouc(p_z bigint, p_do bigint) returns void
language plpgsql security definer set search_path = public as $$
declare a public.forum_temata; b public.forum_temata; pos public.forum_prispevky;
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  if p_z = p_do then raise exception 'téma nejde sloučit samo se sebou'; end if;
  select * into a from public.forum_temata where id = p_z for update;
  select * into b from public.forum_temata where id = p_do for update;
  if a.id is null or b.id is null then raise exception 'téma nenalezeno'; end if;
  update public.forum_prispevky set tema = b.id where tema = a.id;
  select * into pos from public.forum_prispevky where tema = b.id order by id desc limit 1;
  update public.forum_temata set
    pocet = (select count(*) from public.forum_prispevky where tema = b.id),
    posledni_id = pos.id, posledni_cas = pos.cas, posledni_karta = pos.karta, posledni_jako = pos.jako,
    ucastnici = case when cardinality(ucastnici) = 0 or cardinality(a.ucastnici) = 0 then '{}'::text[]
                     else array(select distinct e from unnest(ucastnici || a.ucastnici) e) end,
    ceka_na = array(select distinct e from unnest(ceka_na || a.ceka_na) e),
    ceka_od = coalesce(least(ceka_od, a.ceka_od), ceka_od, a.ceka_od)
  where id = b.id;
  delete from public.forum_temata where id = a.id;
end $$;

-- vypravěč přeskočí postavu, na kterou se čeká: zmizí z „čeká se na“ a do tématu přibude poznámka mimo hru
create or replace function public.mm_forum_preskoc(p_tema bigint, p_koho text) returns void
language plpgsql security definer set search_path = public as $$
declare tm public.forum_temata; i bigint;
begin
  if not public.mm_je_gm() then raise exception 'jen pro vypravěče' using errcode = '42501'; end if;
  select * into tm from public.forum_temata where id = p_tema for update;
  if not found or p_koho <> all (tm.ceka_na) then raise exception 'na tuto postavu se nečeká'; end if;
  insert into public.forum_prispevky (tema, karta, jako, ooc, t)
    values (tm.id, null, 'Vypravěč', true, 'Tah postavy ' || public.mm_forum_jmeno(p_koho) || ' se přeskakuje, děj pokračuje bez ní.') returning id into i;
  update public.forum_temata set ceka_na = array_remove(ceka_na, p_koho), pocet = pocet + 1, posledni_id = i, posledni_cas = now(),
    posledni_karta = null, posledni_jako = 'Vypravěč',
    ceka_od = case when cardinality(array_remove(ceka_na, p_koho)) > 0 then now() end, pripomenuto = null
  where id = tm.id;
end $$;

-- připomínka: témata, na která se čeká déle než pripomenout_dni (výchozí 3), pošlou čekajícím upozornění, nejvýš jednou za tu dobu;
-- volá ji denní workflow (supabase-budicek.yml); vypravěč dostane upozornění, že téma stojí
create or replace function public.mm_forum_pripomen() returns int
language plpgsql security definer set search_path = public as $$
declare t public.forum_temata; n int := 0; dni int;
begin
  for t in select * from public.forum_temata x where x.stav = 'otevrene' and cardinality(x.ceka_na) > 0
      and coalesce(x.ceka_od, x.zalozeno) < now() - make_interval(days => coalesce(x.pripomenout_dni, 3))
      and (x.pripomenuto is null or x.pripomenuto < now() - make_interval(days => coalesce(x.pripomenout_dni, 3)))
  loop
    dni := floor(extract(epoch from now() - coalesce(t.ceka_od, t.zalozeno)) / 86400)::int;
    perform public.mm_push_posli(array(select e from unnest(t.ceka_na) e where e <> 'gm'), 'gm' = any (t.ceka_na), 'Fórum: ' || left(t.nazev, 60),
      'Čeká se na tebe už ' || dni || ' dní.', '#forum/t/' || t.id);
    if 'gm' <> all (t.ceka_na) then
      perform public.mm_push_posli('{}'::text[], true, 'Fórum: téma stojí', left(t.nazev, 60) || ' – čeká se už ' || dni || ' dní.', '#forum/t/' || t.id);
    end if;
    update public.forum_temata set pripomenuto = now() where id = t.id;
    n := n + 1;
  end loop;
  return n;
end $$;

revoke all on function public.mm_forum_radek(public.forum_temata, text, bigint) from public, anon, authenticated;
revoke all on function public.mm_forum_moje(text, text), public.mm_forum_hledej(text, text, text), public.mm_forum_pocet(text, text), public.mm_forum_pripomen() from public;
grant execute on function public.mm_forum_moje(text, text), public.mm_forum_hledej(text, text, text), public.mm_forum_pocet(text, text), public.mm_forum_pripomen() to anon, authenticated;
revoke all on function public.mm_forum_slouc(bigint, bigint), public.mm_forum_preskoc(bigint, text) from public, anon;
grant execute on function public.mm_forum_slouc(bigint, bigint), public.mm_forum_preskoc(bigint, text) to authenticated;

-- výchozí stavba fóra; vypravěč ji pak mění (mm_forum_fora_uloz), proto jen `do nothing`
insert into public.forum_fora (id, rodic, druh, nazev, popis, poradi, vede_gm, soukrome, zamceno) values
  ('oznameni', null, 'kategorie', 'Oznámení', '', 10, false, false, false),
  ('pravidla', 'oznameni', 'forum', 'Pravidla a návody', 'Domácí pravidla Artikulí, jak psát příspěvky a jak házet kostkami.', 11, true, false, false),
  ('kalendar', 'oznameni', 'forum', 'Kalendář sezení', 'Termíny sezení a domluva, kdo kdy může.', 12, true, false, false),
  ('postavy', null, 'kategorie', 'Postavy', '', 20, false, false, false),
  ('pribehy', 'postavy', 'forum', 'Příběhy postav', 'Každá postava má vlastní téma: minulost, vztahy a deník.', 21, false, false, false),
  ('volna-hra', null, 'kategorie', 'Volná hra', 'Pomalu běžící hra mezi sezeními. Bez vypravěče, píše, kdo má čas.', 30, false, false, false),
  ('praha', 'volna-hra', 'forum', 'Praha', 'Staré Město, Nové Město a Malá Strana: setkání postav mezi sebou.', 31, false, false, false),
  ('praha-hospody', 'praha', 'forum', 'Hospody a trhy', '', 32, false, false, false),
  ('praha-domy', 'praha', 'forum', 'Domy', '', 33, false, false, false),
  ('kutna-hora', 'volna-hra', 'forum', 'Kutná Hora', 'Hornické město a stříbro.', 34, false, false, false),
  ('cesty', 'volna-hra', 'forum', 'Cesty a downtime', 'Cestování, obchod, intriky a kontakty mezi sezeními.', 35, false, false, false),
  ('questy', null, 'kategorie', 'Questy', 'Vede vypravěč. Každý quest má vlastní téma, účastníky a tempo.', 40, false, false, false),
  ('aktivni-questy', 'questy', 'forum', 'Aktivní questy', 'Rozběhnuté questy družiny.', 41, true, false, false),
  ('soukrome-sceny', 'questy', 'forum', 'Soukromé scény', 'Šepot mezi tvou postavou a vypravěčem. Téma vidí jen jeho účastníci.', 42, true, true, false),
  ('dokoncene-questy', 'questy', 'forum', 'Dokončené questy', 'Uzavřené questy a záznamy sezení.', 43, true, false, true),
  ('komunita', null, 'kategorie', 'Komunita', '', 50, false, false, false),
  ('mimo-hru', 'komunita', 'forum', 'Mimo hru', 'Domluva, otázky k pravidlům a dojmy ze sezení.', 51, false, false, false)
on conflict (id) do nothing;

-- ▼ Doplňte svůj e‑mail (účet založený v Authentication → Users) a spusťte:
-- insert into public.gm (user_id) select id from auth.users where email = 'VAS@EMAIL.CZ' on conflict do nothing;
