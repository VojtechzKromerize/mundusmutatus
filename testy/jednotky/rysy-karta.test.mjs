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
