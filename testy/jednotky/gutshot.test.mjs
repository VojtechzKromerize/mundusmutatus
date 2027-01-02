import {test} from "node:test";
import assert from "node:assert/strict";
import {stranka} from "./stranka.mjs";

test("Gut Shot: zapsání dá cíli účinek na minutu, podruhé se nesčítá", async () => {
  const S = await stranka();
  const n = JSON.parse(
    S.ev(`(() => { const z = {kolo: 2, tah: 1, npc: [{id: "n1", n: "Voják"}]};
      bojGutShotDej(z, {r: [{ci: "n1", gs: 1}]}); bojGutShotDej(z, {r: [{ci: "n1", gs: 1}]}); return JSON.stringify(z.npc[0]); })()`),
  );
  assert.equal(n.ef.length, 1);
  assert.equal(n.ef[0].k, 10);
  assert.deepEqual(n.stav, ["střela v těle"]);
});
