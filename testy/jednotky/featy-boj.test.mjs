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
