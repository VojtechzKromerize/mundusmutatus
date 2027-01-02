import {test} from "node:test";
import assert from "node:assert/strict";
import {stranka} from "./stranka.mjs";

const S = await stranka();

test("Savage Attacker: kostky zbraně dvakrát, platí vyšší hod", () => {
  S.kostky([
    [15, 20],
    [2, 8],
    [7, 8],
  ]);
  const p = JSON.parse(
    S.ev(`JSON.stringify(bojUtokPriprav({s: {}, w: {n: "Longsword", b: 5, z: "1d8+3", t: "Slashing"}, v: 0, ac: 12, svg: true}))`),
  );
  assert.equal(p.dmg, 10);
  assert.equal(p.svg, true);
  assert.match(p.zx, /Savage Attacker, druhý hod 5/);
});

test("Dual Wielder: bonusový útok i nelehkou zbraní na blízko, obouruční ne", () => {
  const navic = (rysy, vl) =>
    JSON.parse(
      S.ev(`(() => { const K = {id: "x", n: "X", rysy2: ${JSON.stringify(rysy.map(n => ({n})))}, utoky: [], lvl: 5};
        return JSON.stringify(bojWmNavic(K, {n: "Zbraň", b: 5, z: "1d8+3", vl: ${JSON.stringify(vl)}}, {nl: true})); })()`),
    );
  assert.equal(navic(["Dual Wielder"], ["Versatile (1d10)"]).n, "Dual Wielder");
  assert.equal(navic(["Dual Wielder"], ["Two-Handed", "Heavy"]), null);
  assert.equal(navic([], ["Versatile (1d10)"]), null);
});

test("Shield Master: úder štítem jde jako záchrana STR, po selhání sráží", () => {
  const r = JSON.parse(S.ev(`JSON.stringify(manVysledek("Shield Bash", false))`));
  assert.equal(r.st, "sražen");
});

test("Mage Slayer: Guarded Mind jen po záchraně na INT, WIS a CHA", () => {
  const n = ab => JSON.parse(S.ev(`JSON.stringify(rysPoHodu("za", {tridy: [], mysl: 1, ab: "${ab}"}).map(x => x.id))`));
  assert.deepEqual(n("WIS"), ["mind"]);
  assert.deepEqual(n("DEX"), []);
});

test("Featy s akcí v boji: tlačítka jen tomu, kdo feat má", () => {
  const h = rysy => S.ev(`bdmFeatTahHtml({id: "x", n: "X", rysy2: ${JSON.stringify(rysy.map(n => ({n})))}, lvl: 5}, {jt: []})`);
  assert.match(h(["Lords' Alliance Agent", "Alert", "Protection"]), /Inspirující úder[\s\S]*Protection[\s\S]*Předstih/);
  assert.equal(h([]), "");
});

test("Brutal Strike: při zásahu přidá 1d10", () => {
  S.kostky([
    [15, 20],
    [5, 12],
    [9, 10],
  ]);
  const p = JSON.parse(
    S.ev(`JSON.stringify(bojUtokPriprav({s: {}, w: {n: "Greataxe", b: 7, z: "1d12+4", t: "Slashing"}, v: 0, ac: 12, bru: true}))`),
  );
  assert.equal(p.dmg, 18);
  assert.match(p.zx, /Brutal Strike/);
});

test("Turn Undead: po neúspěchu stavy na minutu", () => {
  S.ev("KSPD = KSPD || []");
  const r = JSON.parse(S.ev(`JSON.stringify(bojSpStav("Turn Undead"))`));
  assert.deepEqual(r.st, ["vyděšen", "neschopný"]);
  assert.equal(r.k, 10);
});
