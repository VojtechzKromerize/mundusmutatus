// Manévry Battle Mastera mimo útok na kartě: tlačítka v pruhu tahu jen pro manévry, které postava umí.
import {test} from "node:test";
import assert from "node:assert/strict";
import {readFileSync} from "node:fs";
import {stranka} from "./stranka.mjs";

const S = await stranka();
const V = v => JSON.parse(S.ev(`JSON.stringify(${v})`));
test.after(() => S.zavri());

test("pruh tahu nabízí jen naučené manévry a Rally jen s volnou bonusovou akcí", () => {
  const h = P =>
    V(`bdmManevryHtml(Object.assign({}, KARTBY.balduin, {rysy: ["Maneuvers: Rally", "Maneuvers: Sweeping Attack"]}), ${P}, {k: "d8", zb: 2})`);
  assert.match(h("{}"), /data-btman="rally"/);
  assert.match(h("{}"), /data-btman="sweep"/);
  assert.doesNotMatch(h("{}"), /data-btman="bait"/);
  assert.doesNotMatch(h("{b: 1}"), /data-btman="rally"/);
});

test("Favored Enemy: Hunter's Mark jde seslat bez pozice, dokud zbývá použití", () => {
  const vzor = readFileSync(new URL("../zlate/karty/vzor-poutnik.json", import.meta.url), "utf8");
  const K = `Object.assign(${vzor}, {zdroje: [{n: "Favored Enemy", max: 3}]})`;
  const L = V(`kSlX(${K}, {n: "Hunter's Mark", st: 1}).map(q => q.k)`);
  assert.equal(L[0], "Favored Enemy");
});

test("Heavy Armor Master: snížení platí jen v těžké zbroji a jen na útok, před půlením", () => {
  const karta = zbroj =>
    `({id: "ham", n: "Zkouška", povolani: "Fighter 8", uroven: 8, vl: {STR: 16, DEX: 10, CON: 14, INT: 10, WIS: 10, CHA: 10}, rysy: ["Heavy Armor Master"], vybaveni: [{n: "${zbroj}", q: 1}]})`;
  const dmg = (zbroj, utok) => V(`bojZranEf(${karta(zbroj)}, 20, "Slashing", {utok: ${utok}}).v`);
  assert.equal(dmg("Plate Armor", true), 8, "plná zbroj: (20 − 3) a půl");
  assert.equal(dmg("Plate Armor", false), 10, "plošné zranění se nesnižuje");
  assert.equal(dmg("Leather Armor", true), 20, "lehká zbroj nic");
});

test("Divine Intervention: klerické kouzlo do 5. stupně jde seslat bez pozice", () => {
  const K = `({id: "di", n: "Zkouška", povolani: "Cleric 10", uroven: 10, vl: {STR: 10, DEX: 10, CON: 14, INT: 10, WIS: 16, CHA: 10}, zdroje: [{n: "Divine Intervention", max: 1}]})`;
  assert.ok(V(`kSlX(${K}, {n: "Revivify", st: 3}).map(q => q.k)`).includes("Divine Intervention"));
  assert.ok(!V(`kSlX(${K}, {n: "Heal", st: 6}).map(q => q.k)`).includes("Divine Intervention"));
});

test("pruh tahu: Zealous Presence a Third Eye podle úrovně a rysu, SO Relentless Rage 10", () => {
  const K = `({id: "ze", n: "Zkouška", povolani: "Barbarian 10", uroven: 10, vl: {STR: 16, DEX: 10, CON: 14, INT: 10, WIS: 10, CHA: 10}, rysy: ["Zealous Presence", "The Third Eye"], zdroje: [{n: "Zealous Presence", max: 1}]})`;
  const h = V(`bdmFeatTahHtml(${K}, {})`);
  assert.match(h, /data-btfeat="zeal"/);
  assert.match(h, /data-btfeat="eye0"/);
  assert.equal(V(`rysRelentSO(${K})`), 10);
});

test("featy víry: chorál jde do účinků, Oroduj za nás po záchraně, Ve jménu Páně! vyděsí", () => {
  assert.equal(V(`ucSecti([{n: "Ktož sú Boží bojovníci!"}])[0].e.kostka`), "1d4");
  assert.deepEqual(V(`rysPoHodu("za", {tridy: [], oroduj: true}).map(x => x.id)`), ["oroduj"]);
  assert.deepEqual(V(`rysPoHodu("ov", {tridy: [], oroduj: true})`), []);
  S.ev("KSPD = KSPD || []");
  assert.deepEqual(V(`bojSpStav("Ve jménu Páně!").st`), ["vyděšen"]);
});

test("Know Your Enemy: odpověď nese imunity, odolnosti a zranitelnosti cíle", () => {
  const r =
    V(`(() => { const e = bojEff, o = bojOdolnosti; bojEff = () => ({}); bojOdolnosti = () => ({res: new Set(["Fire"]), resZ: new Set(), imu: new Set(["Poison"]), zra: new Set()});
    const q = bojKyeInfo({npc: [{id: "n1", n: "Vlk"}]}, "n1"); bojEff = e; bojOdolnosti = o; return q; })()`);
  assert.equal(r.n, "Vlk");
  assert.equal(V(`bojKyeInfo({npc: [{id: "n1", n: "Vlk", skryt: true}]}, "n1")`), null, "skrytého tvora neprozradí");
  assert.match(r.txt, /^Imunní: \S+ · Odolá: \S+$/);
});

test("Zealous Presence: spojenec má výhodu na útoky a záchrany", () => {
  const K = `{id: "zp", n: "Spojenec", povolani: "Fighter 1", uroven: 1, vl: {STR: 10, DEX: 10, CON: 10, INT: 10, WIS: 10, CHA: 10}}`;
  S.ev(`window.__a = kBufy; kBufy = () => [{n: "Zealous Presence", od: "Barbar"}]`);
  assert.deepEqual(V(`kBufAdvUt(${K})`), ["Zealous Presence"]);
  assert.deepEqual(V(`kBufAdv(${K}, "DEX")`), ["Zealous Presence"]);
  S.ev(`kBufy = window.__a`);
});
