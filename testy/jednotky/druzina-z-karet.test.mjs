/* Družina z nahraných karet a zkratky měsíců v kalendáriu */
import {test, after} from "node:test";
import assert from "node:assert/strict";
import {stranka} from "./stranka.mjs";

const S = await stranka();
after(() => S.zavri());

test("červen a červenec mají v kalendáriu různé zkratky", () => {
  assert.equal(S.ev("MESKR.length"), 12);
  assert.equal(S.ev("new Set(MESKR).size"), 12);
  assert.deepEqual([S.ev("MESKR[5]"), S.ev("MESKR[6]")], ["čvn", "čvc"]);
});

test("Družina ukáže nahrané postavy bez zkušebních a bez zdvojení", () => {
  const radky = `[{n: "Ctibor z Řečice"}, {n: "Balduin", test: "true"}, {n: "Jáchym"}, {n: null}]`;
  assert.deepEqual(JSON.parse(S.ev(`JSON.stringify(druzinaZKaret([{n: "jáchym "}], ${radky}).map(r => r.n))`)), ["Ctibor z Řečice"]);
});

test("nahraná postava zabere volné místo a její jméno se vloží jako text", () => {
  S.ev(`PARTY.length = 0; DRUZ_KARTY = [{n: "<b>Ctibor</b>", povolani: "Ranger 3"}]; renderDruzina("")`);
  const L = S.w.document.getElementById("druzinalist");
  assert.equal(L.querySelectorAll(".pslot").length, 4);
  assert.equal(L.querySelector(".pchar:not(.pslot) b").textContent, "<b>Ctibor</b>");
  assert.doesNotMatch(L.textContent, /teprve chystají/);
});
