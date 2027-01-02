// Manévry Battle Mastera mimo útok na kartě: tlačítka v pruhu tahu jen pro manévry, které postava umí.
import {test} from "node:test";
import assert from "node:assert/strict";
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
