# Automatizace rysů a featů – soupis ke schválení

Stav k 2. 1. 2027 podle kódu `dev`. Rozsah: povolání do **12. úrovně** a featy (Vojta 2. 1. 2027).
**Zatím jen soupis – programovat se začne, až ho Vojta schválí.**

**Dnes:** ✅ hotovo · ◐ částečně · ✗ chybí · – není co počítat (je to v PDF postavy nebo jen příběh).
Hodnocení vychází ze čtení a prohledání kódu, ne z proklikání každého rysu; před úpravou rysu se ověří znovu.

**Cíl:** **S** samo · **Ť** na jedno ťuknutí · **P** připomínka vypravěči nebo hráči · **T** jen text.
Zásada: web nikdy neutratí kostku ani použití bez ťuknutí.

👤 = má ho některá z nahraných postav: Jáchym (Fighter 8, Battle Master), Ctibor (Ranger 8, Fey Wanderer),
Mikuláš (Gunslinger 8, Karbaník). Barbar, klerik a kouzelník kartu v ostré databázi nemají.

## Pořadí prací

1. Společný seznam rysů (kdy · co stojí · co udělá), test úplnosti, převod hotového beze změny chování. **Hotovo 2027-01-02:** `zdroj/web/js/10z-rysy.js` (test `rysy.test.mjs`); hotový kód se nepřepisoval, seznam ho jen eviduje, nové rysy se zapojují přes něj.
2. Rysy tří nahraných postav.
3. Barbar, klerik, kouzelník.
4. Zbytek do 12. úrovně.
5. Featy (nejdřív ty s 👤).

## Fighter + Battle Master

| Úr. | Rys | Dnes | Cíl | Co přibude |
|---|---|---|---|---|
| 1 | Fighting Style | viz featy | | |
| 1 👤 | Second Wind | ✅ | Ť | |
| 1 👤 | Weapon Mastery | ✅ | Ť | |
| 2 👤 | Action Surge | ✅ | Ť | |
| 2 👤 | Tactical Mind | ✅ | Ť | po neúspěšném ověření +1d10 ze Second Wind; použití se vrátí, když ani tak neuspěje |
| 3 👤 | Combat Superiority | ✅ | Ť | |
| 3 👤 | Student of War | – | T | |
| 3 👤 | Bait and Switch | ✅ | Ť | výměna místa, hod kostkou, +AC sobě nebo spojenci |
| 3 👤 | Evasive Footwork | ✅ | Ť | |
| 3 👤 | Goading, Pushing Attack | ✅ | Ť | |
| 3 👤 | Tactical Assessment | ✅ | Ť | |
| 3 | Trip, Menacing, Disarming, Precision, Riposte, Parry, Commanding Presence | ✅ | Ť | |
| 3 | Lunging, Distracting, Feinting, Maneuvering Attack | ✅ | Ť+P | Distracting dá cíli stav s výhodou; u ostatních tří pokyn u přídavku (pohyb a fintu hlídá hráč) |
| 3 | Rally, Commander's Strike, Sweeping Attack | ✅ | Ť | nabídka spojenci na telefon, druhý cíl |
| 5 👤 | Extra Attack | ✅ | S | |
| 5 👤 | Tactical Shift | ✗ | P | při Second Wind pohyb o půl rychlosti bez příležitostných útoků |
| 7 👤 | Know Your Enemy | ◐ tlačítko a zápis | Ť | odolnosti a imunity cíle rovnou hráči; obnova kostkou převahy |
| 9 | Indomitable | ✅ | Ť | přehození neúspěšné záchrany s bonusem |
| 9 | Tactical Master | ✅ | Ť | volba Push, Sap nebo Slow u zásahu |
| 10 | Improved Combat Superiority | ✅ (k10) – ověřit | S | |
| 11 | Two Extra Attacks | ✅ | S | |

## Ranger + Fey Wanderer

| Úr. | Rys | Dnes | Cíl | Co přibude |
|---|---|---|---|---|
| 1 👤 | Spellcasting, Weapon Mastery | ✅ | S | |
| 1 👤 | Favored Enemy | ✅ | Ť | Hunter's Mark bez slotu přímo z Kouzel |
| 2 👤 | Deft Explorer | – | T | |
| 2 👤 | Fighting Style | viz featy | | |
| 3 👤 | Dreadful Strikes | ✅ | Ť | |
| 3 👤 | Fey Wanderer Spells | ✅ | S | |
| 3 👤 | Otherworldly Glamour | ✅ | S | |
| 5 👤 | Extra Attack | ✅ | S | |
| 6 👤 | Roving | ✅ rychlost | S | |
| 7 👤 | Beguiling Twist | ◐ | S+Ť | výhoda proti Charmed a Frightened sama; reakce na cizí úspěch pošle cíli záchranu (hotová reakce; výhodu proti Charmed/Frightened si hráč zapíná sám) |
| 9 | Expertise | – | S | |
| 10 | Tireless | ✅ | Ť | dočasné HP 1d8 + WIS; krátký odpočinek ubere stupeň vyčerpání |
| 11 | Fey Reinforcements | ◐ | Ť | Summon Fey bez slotu a bez soustředění (hotové seslání bez slotu; bez soustředění zatím ne) |

## Gunslinger + Karbaník

| Úr. | Rys | Dnes | Cíl | Co přibude |
|---|---|---|---|---|
| 1 👤 | Quick Draw | ✅ iniciativa | S | tasení dvou zbraní je jen text |
| 1 👤 | Weapon Mastery | ✅ | Ť | |
| 2 👤 | Critical Shot, Risk | ✅ | S | |
| 2 👤 | Bite the Bullet, Grazing Shot, Maverick Spirit, Skin of Your Teeth | ✅ | Ť | |
| 2 👤 | Blindfire, Dodge Roll | ✅ | Ť+P | Naslepo = účinek na kartě do konce tahu; nabíjení zbraní web nesleduje |
| 3 👤 | Poker Face | – | T | |
| 3 👤 | Liar's Dice | ✅ | Ť | tajný hod, ohlášený součet, vypravěč „věřím / prokouknuto“, následek spočítá web. Strop: maximum kostek + modifikátor |
| 5 👤 | Extra Attack (i těžká rána) | ✅ | S | |
| 5 👤 | Gut Shot | ✅ | Ť | zapsání kritu dá cíli účinek na 10 kol; u Obrovského ho vypravěč zruší |
| 6 👤 | Risky Business | ✅ | Ť | |
| 7 👤 | Evasion | ✅ | S | záchrana DEX: úspěch nic, neúspěch polovina |
| 10 | Risk Taker | ✅ | S | |
| 11 | Overkill | ✅ | S | |

## Barbarian + Zealot

| Úr. | Rys | Dnes | Cíl | Co přibude |
|---|---|---|---|---|
| 1 | Rage | ✅ zranění, odolnosti, STR | Ť | hlídání konce zuřivosti |
| 1 | Unarmored Defense, Weapon Mastery | ✅ | S | |
| 2 | Danger Sense | ✅ | S | výhoda na záchrany DEX |
| 2 | Reckless Attack | ✅ | Ť | tlačítko v tahu: výhoda útoků zblízka, na tebe také; skončí na začátku dalšího tahu |
| 3 | Primal Knowledge | ◐ | Ť | v zuřivosti výhoda na vybrané dovednosti; bonus ze STR místo obvyklé vlastnosti zatím ne |
| 3 | Divine Fury | ✅ | Ť | |
| 3 | Warrior of the Gods | ✅ | Ť | |
| 5 | Extra Attack, Fast Movement | ✅ | S | |
| 6 | Fanatical Focus | ✅ | Ť | přehození záchrany jednou za zuřivost |
| 7 | Feral Instinct | ✅ | S | výhoda na iniciativu |
| 7 | Instinctive Pounce | ✅ | P | připomínka při zapnutí Rage |
| 9 | Brutal Strike | ✅ | Ť | přepínač u zbraně: bez výhody, při zásahu +1d10; účinek určí vypravěč |
| 10 | Zealous Presence | ◐ | Ť | tlačítko utratí použití a zapíše; výhodu si spojenci zapnou sami |
| 11 | Relentless Rage | ✅ | Ť | na 0 životů v zuřivosti tlačítko se záchranou CON, SO roste |

## Cleric + Peace

| Úr. | Rys | Dnes | Cíl | Co přibude |
|---|---|---|---|---|
| 1 | Spellcasting | ✅ | S | |
| 1 | Divine Order | – | T | |
| 2 | Channel Divinity: Divine Spark | ✅ | Ť | výběr nepřátel: záchrana CON a zranění jdou vypravěči |
| 2 | Channel Divinity: Turn Undead | ✅ | Ť | výběr nemrtvých: záchrany WIS a stavy na minutu; zrušení při zranění hlídá vypravěč |
| 3 | Peace Domain Spells, Emboldening Bond | ✅ | S/Ť | |
| 3 | Implement of Peace | – | T | |
| 3 | Balm of Peace | ◐ jen postavy s kartou | Ť | i společníci a NPC |
| 5 | Sear Undead | ✅ | S | od 5. úrovně přidá Turn Undead svaté zranění tomu, kdo neuspěje |
| 6 | Protective Bond | ✅ | Ť | |
| 7 | Blessed Strikes | ✅ | Ť | Potent Spellcasting sám, Divine Strike jako přídavek k zásahu |
| 10 | Divine Intervention | ✅ | Ť | v Kouzlech volba seslání do 5. stupně bez pozice |

## Wizard + Divination

| Úr. | Rys | Dnes | Cíl | Co přibude |
|---|---|---|---|---|
| 1 | Spellcasting, Arcane Recovery | ✅ | Ť | |
| 1 | Ritual Adept | ◐ rituály obecně | S | rituál i z knihy bez přípravy |
| 2 | Scholar | – | T | |
| 3 | Divination Savant | – | T | kouzla přijdou z PDF |
| 3 | Portent | ✅ | Ť | |
| 5 | Memorize Spell | ◐ | Ť | připomínka po krátkém odpočinku |
| 6 | Expert Divination | ✅ | S | |
| 10 | The Third Eye | ✅ | Ť | tři tlačítka, účinek na kartě do zrušení |

## Featy nahraných postav

| Feat | Kdo | Dnes | Cíl | Co přibude |
|---|---|---|---|---|
| Archery | Mikuláš | ✅ | S | |
| Alert | Mikuláš | ✅ | Ť | tlačítko Předstih v tahu, jednou za boj (po herní hodině se vrátí) |
| Crossbow Expert | Mikuláš | ✅ | S | web nevýhodu střelby v kontaktu neuplatňuje, těžká rána ho zohledňuje |
| Savage Attacker | Mikuláš | ✅ | Ť | přepínač u zbraně, jednou za tah; ručně zadané kostky si hráč hodí dvakrát sám |
| Lords' Alliance Agent | Mikuláš | ✅ | Ť | tlačítka Inspirující úder (inspirace spojenci) a Obnova cti (výhoda) |
| Two-Weapon Fighting | Ctibor | ✅ | S | |
| Dual Wielder | Ctibor | ✅ | Ť | přepínač „Útok navíc“ i u jiné než lehké zbraně na blízko |
| Protection | Jáchym | ✅ | Ť | tlačítko utratí reakci a zapíše; nevýhodu útoku uplatní vypravěč |
| Shield Master | Jáchym | ◐ | Ť | úder štítem po zásahu se záchranou cíle; u záchrany DEX zatím ručně |
| Mage Slayer | Jáchym | ✅ | Ť | tlačítko „Guarded Mind – uspět“ po neúspěšné záchraně; u útoku na soustředícího se cíle připomínka nevýhody |
| Heavy Armor Master | Jáchym | ◐ obětování +1 (Artikule) | S | snížení zranění o PB před půlením |
| Tough | Jáchym | ✅ | S | |

## Ostatní featy

| Skupina | Featy | Dnes |
|---|---|---|
| Hotovo | Great Weapon Master, Sentinel, Defensive Duelist, War Caster, Speedy, Defense, Martial Adept | ✅ |
| Částečně | Lucky (přehození po hodu, Artikule ani útok na tebe ověřit), Sharpshooter (krytí), Fey Touched, Shadow Touched, Telepathic, Ritual Caster (kouzla a počítadlo) | ◐ |
| Úprava hodu nebo zranění – cíl Ť/S | Great Weapon Fighting, Dueling, Thrown Weapon Fighting, Unarmed Fighting, Tavern Brawler, Piercer, Crusher, Slasher, Charger, Elemental Adept, Poisoner | ✗ (u Dueling a Thrown ověřit, zda číslo nese PDF) |
| Akce, reakce, odpočinek – cíl Ť | Polearm Master, Interception, Inspiring Leader, Chef, Healer, Musician, Durable | ✗ |
| Pozice a pohyb – cíl P | Mounted Combatant, Athlete, Grappler, Skulker, Blind Fighting, Spell Sniper, Telekinetic, Actor | ✗ |
| Jen čísla z PDF | Ability Score Improvement, Resilient, Skilled, Skill Expert, Keen Mind, Observant, Crafter, Magic Initiate, Weapon Master, Medium Armor Master, Heavily / Moderately / Lightly Armored, Martial Weapon Training | – |
| Epic Boon | od 19. úrovně | mimo rozsah |

**Featy víry (Artikule):** všechny mají popis a většina počítadlo; účinek dnes provádí Přijímání podobojí, Přímluva patrona
a Zřídlo místa. Chorál Ktož sú Boží bojovníci! přidá družině k4, Oroduj za nás je tlačítko po záchraně, Ve jménu Páně! vyděsí vybrané nepřátele; Vtělení zůstává na vypravěči.

**Nehodnocené featy:** dalších víc než sto featů z doplňků (Eberron, Ravenloft, Forgotten Realms…). Vyhodnotí se ten,
který se objeví na kartě; test úplnosti na to upozorní.

**Mimo rozsah:** rysy druhů (Stonecunning, Shifting…), nejsou to rysy povolání ani featy.

## Rozhodnuto (Vojta 2. 1. 2027)

1. **Liar's Dice:** ohlášené zranění má strop maximum kostek + modifikátor.
2. **Heavy Armor Master:** platí i pevné snížení drtivého, bodného a sečného zranění o PB (v těžké zbroji, při zásahu útokem),
   a to vedle půlení zbrojí a obětování +1. Pořadí podle 2024: nejdřív odečíst PB, potom půlit.
