// Seznam rysů (10z) a to, co z něj web počítá: úplnost pro povolání a podtřídy družiny, Evasion, stálé výhody.
import {test} from "node:test";
import assert from "node:assert/strict";
import {readFileSync, readdirSync} from "node:fs";
import {ciste} from "./ciste.mjs";

const C = ciste();
const json = p => JSON.parse(readFileSync(new URL(`../../${p}`, import.meta.url), "utf8"));
const najdi = (n, t) => C.V(`rysNajdi(${JSON.stringify(n)}, ${JSON.stringify(t || "")})`);

test("každý rys povolání družiny do 12. úrovně má řádek v seznamu", () => {
  const S = json("art/srd-urovne.json"),
    chybi = [];
  for (const t of ["Barbarian", "Cleric", "Fighter", "Ranger", "Wizard"])
    for (const r of S[t].r.slice(0, 12))
      for (const n of r[S[t].h.indexOf("Rysy povolání")].split(",").map(x => x.trim())) {
        if (!n || n === "—" || /Subclass|Rys podtřídy|Ability Score Improvement/.test(n)) continue;
        if (!najdi(n, t)) chybi.push(`${t}: ${n}`);
      }
  assert.deepEqual(chybi, []);
});

test("každý rys na zlatých kartách (vzory podtříd družiny) má řádek v seznamu", () => {
  const dir = "testy/zlate/karty",
    podtridy = /^(Path of the Zealot|Peace Domain|Battle Master|Fey Wanderer|School of Divination)$/,
    chybi = [];
  for (const f of readdirSync(new URL(`../../${dir}`, import.meta.url)))
    for (const n of json(`${dir}/${f}`).rysy || []) if (!podtridy.test(n) && !najdi(n)) chybi.push(`${f}: ${n}`);
  assert.deepEqual(chybi, []);
});

test("seznam: platné stupně a žádný rys dvakrát u téhož povolání", () => {
  const L = C.V("RYSY");
  assert.ok(L.every(r => "STPX".includes(r.s) && [0, 1, 2].includes(r.h) && r.u >= 1 && r.u <= 12));
  const k = L.map(r => `${r.t}:${r.n}`);
  assert.equal(new Set(k).size, k.length);
});

test("Evasion: záchrana DEX s polovinou – úspěch nic, neúspěch polovina", () => {
  assert.equal(C.ev(`rysEvasion([{n: "Gunslinger", u: 8}], false)`), true);
  assert.equal(C.ev(`rysEvasion([{n: "Gunslinger", u: 6}], false)`), false);
  assert.equal(C.ev(`rysEvasion([{n: "Gunslinger", u: 8}], true)`), false, "neschopný ji nepoužije");
  assert.equal(C.ev(`rysZachZraneni(15, true, true, "DEX", true)`), 0);
  assert.equal(C.ev(`rysZachZraneni(15, false, true, "DEX", true)`), 7);
  assert.equal(C.ev(`rysZachZraneni(15, true, true, "CON", true)`), 7);
  assert.equal(C.ev(`rysZachZraneni(15, false, false, "DEX", true)`), 15, "bez poloviny se nepoužije");
});

test("Danger Sense a Feral Instinct dávají výhodu od správné úrovně", () => {
  assert.deepEqual(C.V(`rysVyhody([{n: "Barbarian", u: 2}], "za", "DEX")`), ["Danger Sense"]);
  assert.deepEqual(C.V(`rysVyhody([{n: "Barbarian", u: 2}], "za", "DEX", true)`), []);
  assert.deepEqual(C.V(`rysVyhody([{n: "Barbarian", u: 7}], "in")`), ["Feral Instinct"]);
  assert.deepEqual(C.V(`rysVyhody([{n: "Barbarian", u: 6}], "in")`), []);
});

test("po hodu: Tactical Mind k ověření, Indomitable a Fanatical Focus k záchraně", () => {
  const ids = (typ, S) => C.V(`rysPoHodu("${typ}", ${JSON.stringify(S)}).map(x => x.id)`);
  const F = {tridy: [{n: "Fighter", u: 9}], sw: 2, indom: 1};
  assert.deepEqual(ids("ov", F), ["tm"]);
  assert.deepEqual(ids("za", F), ["indom"]);
  assert.deepEqual(ids("ov", {...F, sw: 0}), []);
  const B = {tridy: [{n: "Barbarian", u: 9}], rage: true};
  assert.deepEqual(ids("za", B), ["ff"]);
  assert.deepEqual(ids("za", {...B, ffPouzito: true}), []);
  assert.deepEqual(ids("za", {...B, rage: false}), []);
  assert.equal(C.ev("rysZurivost(9)"), 3);
});

test("Rally: kostka převahy + polovina úrovně bojovníka", () => {
  assert.equal(C.ev("rysRally(5, 9)"), 9);
});

test("Heavy Armor Master: jen drtivé, bodné a sečné, o zdatnostní bonus", () => {
  assert.equal(C.ev(`rysTezkaRedukce(10, "Slashing", 3)`), 7);
  assert.equal(C.ev(`rysTezkaRedukce(2, "Piercing", 3)`), 0);
  assert.equal(C.ev(`rysTezkaRedukce(10, "Fire", 3)`), 10);
});
