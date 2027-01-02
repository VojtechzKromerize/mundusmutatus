/* @čisté – Rysy povolání a featy (2027-01-02): jeden seznam, co web s kterým rysem dělá, a výpočty kolem nich =====
   RYSY: řádek „Povolání|úroveň|jméno|stupeň|hotovo“ (jméno anglicky jako na kartě; více jmen téhož zápisu odděluje „;“).
     stupeň  S samo · T na jedno ťuknutí (utrácí zdroj nebo je to volba) · P připomínka · X jen text
     hotovo  2 ano · 1 částečně · 0 ne
   Soupis do 12. úrovně je v docs/AUTOMATIZACE.md; test (testy/jednotky/rysy.test.mjs) hlídá, že každý rys povolání
   družiny a každý rys na zlatých kartách má svůj řádek. Web zdroj (kostku, použití) nikdy neutratí bez ťuknutí. ===== */
const RYSY_T = `
Barbarian|1|Rage|T|2
Barbarian|1|Unarmored Defense|S|2
Barbarian|1|Weapon Mastery|T|2
Barbarian|2|Danger Sense|S|2
Barbarian|2|Reckless Attack|T|2
Barbarian|3|Primal Knowledge|T|1
Barbarian|3|Divine Fury|T|2
Barbarian|3|Warrior of the Gods|T|2
Barbarian|5|Extra Attack|S|2
Barbarian|5|Fast Movement|S|2
Barbarian|6|Fanatical Focus|T|2
Barbarian|7|Feral Instinct|S|2
Barbarian|7|Instinctive Pounce|P|2
Barbarian|9|Brutal Strike|T|2
Barbarian|10|Zealous Presence|T|1
Barbarian|11|Relentless Rage|T|2
Cleric|1|Spellcasting|S|2
Cleric|1|Divine Order|X|2
Cleric|2|Channel Divinity|T|2
Cleric|2|Divine Spark|T|2
Cleric|2|Turn Undead|T|2
Cleric|3|Peace Domain Spells;Domain Spells|S|2
Cleric|3|Implement of Peace|X|2
Cleric|3|Emboldening Bond|T|2
Cleric|3|Balm of Peace|T|1
Cleric|5|Sear Undead|S|2
Cleric|6|Protective Bond|T|2
Cleric|7|Blessed Strikes|T|2
Cleric|10|Divine Intervention|T|2
Fighter|1|Fighting Style|S|2
Fighter|1|Second Wind|T|2
Fighter|1|Weapon Mastery|T|2
Fighter|2|Action Surge|T|2
Fighter|2|Tactical Mind|T|2
Fighter|3|Combat Superiority|T|2
Fighter|3|Student of War|X|2
Fighter|3|Bait and Switch|T|2
Fighter|3|Evasive Footwork;Goading Attack;Pushing Attack;Tactical Assessment|T|2
Fighter|3|Trip Attack;Menacing Attack;Disarming Attack;Precision Attack;Riposte;Parry;Commanding Presence|T|2
Fighter|3|Lunging Attack;Distracting Strike;Feinting Attack;Maneuvering Attack|T|1
Fighter|3|Rally;Commander's Strike;Sweeping Attack|T|2
Fighter|5|Extra Attack|S|2
Fighter|5|Tactical Shift|P|2
Fighter|7|Know Your Enemy|T|1
Fighter|9|Indomitable|T|2
Fighter|9|Tactical Master|T|0
Fighter|10|Improved Combat Superiority|S|2
Fighter|11|Two Extra Attacks|S|2
Ranger|1|Spellcasting|S|2
Ranger|1|Weapon Mastery|T|2
Ranger|1|Favored Enemy|T|2
Ranger|2|Deft Explorer|X|2
Ranger|2|Fighting Style|S|2
Ranger|3|Dreadful Strikes|T|2
Ranger|3|Fey Wanderer Spells|S|2
Ranger|3|Otherworldly Glamour|S|2
Ranger|5|Extra Attack|S|2
Ranger|6|Roving|S|2
Ranger|7|Beguiling Twist|T|1
Ranger|9|Expertise|S|2
Ranger|10|Tireless|T|2
Ranger|11|Fey Reinforcements|T|1
Gunslinger|1|Quick Draw|S|2
Gunslinger|1|Weapon Mastery|T|2
Gunslinger|2|Critical Shot|S|2
Gunslinger|2|Risk|S|2
Gunslinger|2|Bite the Bullet;Grazing Shot;Maverick Spirit;Skin of Your Teeth|T|2
Gunslinger|2|Blindfire;Dodge Roll|T|2
Gunslinger|3|Poker Face|X|2
Gunslinger|3|Liar's Dice|T|2
Gunslinger|5|Extra Attack|S|2
Gunslinger|5|Gut Shot|T|2
Gunslinger|6|Risky Business|T|2
Gunslinger|7|Evasion|S|2
Gunslinger|10|Risk Taker|S|2
Gunslinger|11|Overkill|S|2
Wizard|1|Spellcasting|S|2
Wizard|1|Arcane Recovery|T|2
Wizard|1|Ritual Adept|S|1
Wizard|2|Scholar|X|2
Wizard|3|Divination Savant|X|2
Wizard|3|Portent|T|2
Wizard|5|Memorize Spell|T|1
Wizard|6|Expert Divination|S|2
Wizard|10|The Third Eye|T|2
Feat|4|Ability Score Improvement;Resilient;Skilled;Skill Expert;Keen Mind;Observant;Crafter;Magic Initiate;Weapon Master;Medium Armor Master;Heavily Armored;Moderately Armored;Lightly Armored;Martial Weapon Training|X|2
Feat|1|Archery;Defense;Tough;Two-Weapon Fighting|S|2
Feat|4|Great Weapon Master;Speedy;War Caster;Martial Adept|S|2
Feat|4|Sentinel;Defensive Duelist|T|2
Feat|1|Alert|T|2
Feat|1|Lucky|T|1
Feat|4|Sharpshooter|S|1
Feat|4|Crossbow Expert|S|2
Feat|4|Heavy Armor Master|S|2
Feat|4|Mage Slayer|T|2
Feat|4|Fey Touched;Shadow Touched;Telepathic;Ritual Caster|T|1
Feat|1|Savage Attacker|T|2
Feat|1|Lords' Alliance Agent|T|2
Feat|1|Protection|T|2
Feat|4|Dual Wielder|T|2
Feat|4|Shield Master|T|1
Feat|1|Great Weapon Fighting;Dueling;Thrown Weapon Fighting;Unarmed Fighting;Tavern Brawler|S|0
Feat|4|Piercer;Crusher;Slasher;Charger;Elemental Adept;Poisoner|T|0
Feat|1|Interception;Healer;Musician|T|0
Feat|4|Polearm Master;Inspiring Leader;Chef;Durable|T|0
Feat|4|Mounted Combatant;Athlete;Grappler;Skulker;Spell Sniper;Telekinetic;Actor|P|0
Feat|1|Blind Fighting|P|0
`;
const rysKlic = n =>
  String(n || "")
    .toLowerCase()
    .replace(/[’`]/g, "'")
    .replace(/-/g, " ")
    .replace(/\s*\(.*\)\s*$/, "")
    .trim();
const RYSY = RYSY_T.trim()
  .split("\n")
  .flatMap(r => {
    const [t, u, jm, s, h] = r.split("|");
    return jm.split(";").map(n => ({t, u: +u, n, s, h: +h}));
  });
/* řádek seznamu pro jméno rysu (volitelně jen v povolání t); neznámý rys → null */
const rysNajdi = (n, t) => {
  const k = rysKlic(n);
  return RYSY.find(r => rysKlic(r.n) === k && (!t || r.t === t)) || null;
};
/* Evasion (Střelec 7., Rogue 7., Monk 7.): záchrana DEX, po které by úspěch dal polovinu – úspěch nic, neúspěch polovina.
   Neschopná postava ji nepoužije. tridy = [{n, u}] */
const rysEvasion = (tridy, neschopny) => !neschopny && (tridy || []).some(x => ["Gunslinger", "Rogue", "Monk"].includes(x.n) && x.u >= 7);
const rysZachZraneni = (dmg, ok, pol, ab, evasion) => {
  const pul = Math.floor(dmg / 2);
  if (evasion && pol && ab === "DEX") return ok ? 0 : pul;
  return ok ? (pol ? pul : 0) : dmg;
};
/* stálé výhody k hodu z rysů povolání: typ = za | in, ab = vlastnost záchrany; vrací jména rysů */
const rysVyhody = (tridy, typ, ab, neschopny) => {
  const ba = ((tridy || []).find(x => x.n === "Barbarian") || {}).u || 0,
    r = [];
  if (typ === "za" && ab === "DEX" && ba >= 2 && !neschopny) r.push("Danger Sense");
  if (typ === "in" && ba >= 7) r.push("Feral Instinct");
  return r;
};
/* bonus ke zranění ze Zuřivosti (barbar): +2, od 9. úrovně +3, od 16. +4 */
const rysZurivost = u => (u >= 16 ? 4 : u >= 9 ? 3 : 2);
/* co rys nabídne po hodu (ověření „ov“, záchrana „za“): S = {tridy, sw a indom = zbývající použití, rage, ffPouzito} */
const rysPoHodu = (typ, S) => {
  const lv = n => ((S.tridy || []).find(x => x.n === n) || {}).u || 0,
    f = lv("Fighter"),
    ba = lv("Barbarian"),
    r = [];
  if (typ === "ov" && f >= 2 && S.sw > 0)
    r.push({
      id: "tm",
      n: "+1d10 Tactical Mind",
      tip: `Po neúspěšném ověření: +1d10 za jedno použití Second Wind (zbývá ${S.sw}). Když ani tak neuspěješ, použití si vrať tečkou u Second Wind.`,
    });
  if (typ === "za" && f >= 9 && S.indom > 0)
    r.push({id: "indom", n: "↻ Indomitable", b: f, tip: `Přehodíš neúspěšnou záchranu s bonusem +${f}; platí nový hod (zbývá ${S.indom}).`});
  if (typ === "za" && ba >= 6 && S.rage && !S.ffPouzito)
    r.push({
      id: "ff",
      n: "↻ Fanatical Focus",
      b: rysZurivost(ba),
      tip: `Přehodíš neúspěšnou záchranu s bonusem +${rysZurivost(ba)}; jednou za Rage, platí nový hod.`,
    });
  /* Mage Slayer – Guarded Mind: neúspěšná záchrana na INT, WIS nebo CHA se změní v úspěch */
  if (typ === "za" && S.mysl > 0 && /^(INT|WIS|CHA)$/.test(S.ab || ""))
    r.push({id: "mind", n: "Guarded Mind – uspět", tip: `Mage Slayer: neúspěšnou záchranu na ${S.ab} změníš v úspěch (zbývá ${S.mysl}).`});
  /* feat víry katolíků (Artikule): reakcí přehodí neúspěšnou záchranu */
  if (typ === "za" && S.oroduj)
    r.push({id: "oroduj", n: "↻ Oroduj za nás", tip: "Reakce, 1× za dlouhý odpočinek: přehodíš neúspěšnou záchranu; platí nový hod."});
  return r;
};
/* Battle Master mimo útok: [klíč, manévr, cena, co udělá]; Rally dává dočasné životy kostka + polovina úrovně bojovníka */
const RYSMAN = [
  ["rally", "Rally", "BA", "spojenec do 30 stop dostane dočasné životy: kostka převahy + polovina úrovně bojovníka"],
  ["bait", "Bait and Switch", "", "vyměníte si místo (5 stop pohybu); ty nebo spojenec máte k AC kostku převahy do začátku tvého příštího tahu"],
  ["cmd", "Commander's Strike", "", "místo jednoho svého útoku: spojenec reakcí zaútočí a ke zranění přičte kostku převahy"],
  ["sweep", "Sweeping Attack", "", "po zásahu na blízko: druhý cíl do 5 stop utrpí kostku převahy, pokud by ho hod zasáhl"],
];
const rysRally = (d, u) => d + Math.floor(u / 2);
/* kouzlo, které rys dovolí seslat bez pozice: jméno kouzla → jméno zdroje na kartě */
const RYSZDARMA = {"Hunter's Mark": /^favored enemy$/i, "Summon Fey": /^fey reinforcements$/i};
/* Heavy Armor Master (Vojta 2027-01-02): v těžké zbroji zásah útokem zraní drtivě, bodně a sečně o zdatnostní bonus méně,
   a to před půlením odolností; vedle toho zbroj snese o 1 obětování víc */
const rysTezkaRedukce = (x, typ, pb) => (["Bludgeoning", "Piercing", "Slashing"].includes(typ) ? Math.max(0, x - pb) : x);
