/* ===== Ruční kostky (2026-10-29, Vojta): „Házím vlastními kostkami“ =====
   Přepínač je u Hodu kostkou (kHodForm). Je-li zapnutý, hody d20 z karty (i s kostkami jako Bless), přehození a úpravy hodu, kostky rysů
   a předmětů, hody proti smrti, iniciativa a ověření NPC vypravěče se před hodem zeptají na výsledek kostek hozených u stolu (okno `mmRucOkno`). U více stejných kostek se zadává jejich součet (rozloží se na kostky). Zadaná čísla se uloží do fronty a stávající kód hodu
   je převezme ve funkci bK (11): zadaná kostka se nehází ani nepřehrává ve 3D; prázdné pole hodí web jako dřív.
   Fronta se sama zruší po dokončení synchronní části obsluhy (setTimeout 0), takže nespotřebovaná čísla nepřeskočí do jiného hodu. */
const MMRUC = {q: null, t: 0};
function mmRucZap() {
  try {
    return localStorage.getItem("mm-ruc") === "1";
  } catch (e) {
    return false;
  }
}
function mmRucNastav(on) {
  try {
    localStorage.setItem("mm-ruc", on ? "1" : "0");
  } catch (e) {}
  document.querySelectorAll("[data-mmruc]").forEach(x => {
    x.checked = on;
  });
}
/* další zadaná hodnota pro kostku o s stěnách, jinak null (hodí web); prázdné pole ve frontě je null = hodí web */
function mmRucVezmi(s) {
  const a = MMRUC.q && MMRUC.q[s];
  if (!a || !a.length) return null;
  const v = a.shift();
  return v == null ? null : v;
}
/* součet n kostek rozložený na jednotlivé hodnoty se stejným součtem (web je sčítá po kostkách); null = hodí web */
function mmRucRozloz(soucet, n) {
  if (soucet == null) return Array(n).fill(null);
  return [...Array(n)].map((_, i) => Math.floor(soucet / n) + (i < soucet % n ? 1 : 0));
}
/* okno s kostkami k zadání: spec = {popis, kostky: [{s: stěn, n: kolik, lbl: popisek}]}; vrátí frontu {s: [čísla|null]} nebo null (zrušeno) */
function mmRucOkno(spec) {
  return new Promise(res => {
    const dlg = document.createElement("dialog");
    dlg.className = "mmruc";
    const radky = spec.kostky
      .map(k => {
        const n = k.n || 1,
          /* d20 se zadávají po jedné (výhoda, nevýhoda, předzvěst), ostatní kostky součtem */
          soucet = n > 1 && k.s !== 20,
          jm = k.t || "d" + k.s;
        return [...Array(soucet ? 1 : n)]
          .map(
            (_, j) =>
              `<label class="mmrucr"><span>${soucet ? `${besc(k.t ? `${jm} ${n}d${k.s}` : `${n}d${k.s}`)} <small>součet</small>` : n > 1 ? `${besc(jm)} ${j + 1}.` : besc(jm)}${k.lbl ? ` <small>${besc(k.lbl)}</small>` : ""}</span>` +
              `<input type="number" inputmode="numeric" min="${soucet ? n : 1}" max="${soucet ? n * k.s : k.s}" data-mmrucs="${k.s}" data-mmrucn="${soucet ? n : 1}" placeholder="padlo"></label>`,
          )
          .join("");
      })
      .join("");
    dlg.innerHTML = `<form method="dialog" class="mmrucf"><h3>${besc(spec.popis)}</h3><p class="mmrucn">Zadej, co padlo na kostkách. Prázdné pole hodí web.</p>${radky}<p class="mmruce" role="alert" hidden></p><div class="mmrucb"><button type="button" class="gbtn ghost" data-mmrucz>Zrušit</button><button type="submit" class="gbtn">Potvrdit</button></div></form>`;
    document.body.appendChild(dlg);
    const konec = q => {
      if (dlg.open) dlg.close();
      dlg.remove();
      res(q);
    };
    dlg.querySelector("[data-mmrucz]").addEventListener("click", () => konec(null));
    dlg.addEventListener("cancel", e => {
      e.preventDefault();
      konec(null);
    });
    dlg.querySelector("form").addEventListener("submit", e => {
      e.preventDefault();
      const q = {};
      let chyba = "";
      dlg.querySelectorAll("[data-mmrucs]").forEach(inp => {
        const s = +inp.dataset.mmrucs,
          k = +inp.dataset.mmrucn || 1,
          raw = inp.value.trim(),
          n = bRucN(raw, k, k * s);
        inp.classList.toggle("bad", raw !== "" && n == null);
        if (raw !== "" && n == null) chyba = k > 1 ? `Součet ${k}d${s} musí být ${k}–${k * s}.` : `d${s} musí být 1–${s}.`;
        (q[s] = q[s] || []).push(...mmRucRozloz(n, k));
      });
      const er = dlg.querySelector(".mmruce");
      er.hidden = !chyba;
      er.textContent = chyba;
      if (chyba) return;
      konec(q);
    });
    dlg.showModal();
    const p = dlg.querySelector("input");
    if (p) p.focus();
  });
}
/* před hodem: je-li ruční režim zapnutý, zeptá se; vrátí false při zrušení, jinak true a fronta platí do konce synchronní obsluhy.
   Vypnutý režim neudělá nic a nečeká (hod zůstává synchronní). Použití v async obsluze: `if (mmRucZap() && !(await mmRucPred(spec))) return;` */
async function mmRucPred(spec) {
  const q = await mmRucOkno(spec);
  if (!q) return false;
  MMRUC.q = q;
  clearTimeout(MMRUC.t);
  MMRUC.t = setTimeout(() => {
    MMRUC.q = null;
  }, 0);
  return true;
}
/* kostky výrazu („2d8+3“, „1d4 + 1d6“) jako položky okna; volitelný název se ukáže místo „dX“ */
function mmRucKostky(vyraz, nazev) {
  return [...String(vyraz || "").matchAll(/(\d*)d(\d+)/gi)].map(m => Object.assign({s: +m[2], n: +(m[1] || 1)}, nazev ? {t: nazev} : {}));
}
/* hod rysu, předmětu nebo úpravy hodu: v ručním režimu se zeptá na kostky výrazu; false = zrušeno (nic se neutratí ani nehodí).
   Volat těsně před hodem – mezi tímto voláním a hodem nesmí být žádné další `await`. */
async function mmRucV(popis, vyraz) {
  if (!mmRucZap()) return true;
  const kostky = mmRucKostky(vyraz);
  return kostky.length ? mmRucPred({popis, kostky}) : true;
}
/* synchronní místo hodu: fn se provede hned (režim vypnutý), nebo po zadání kostek (promise) */
function mmRucS(spec, fn) {
  if (!mmRucZap()) return fn();
  return mmRucPred(spec).then(ok => (ok ? fn() : undefined));
}
document.addEventListener("change", e => {
  if (e.target.matches && e.target.matches("[data-mmruc]")) mmRucNastav(e.target.checked);
});
