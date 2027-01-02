# Rysy v boji z telefonu (2027-01-02): Know Your Enemy, vlastní kostky, plošný zásah se Shield Masterem, Zealous Presence.
import asyncio, json, urllib.request
from playwright.async_api import async_playwright
import os, sys
from _klid import klid, sleduj  # čekání na stav místo pevných pauz (testy/_klid.py)
from _puls import puls

async def do_pripravy(g):
    """Od 2026-10-23 je Hra vypravěče mimo boj scéna: tlačítko Boj z ní udělá přípravu boje (jako _boj_pomoc.do_pripravy)."""
    await g.wait_for_selector(".bprip, .bscena")
    if not await g.locator(".bprip").count():
        await g.click("[data-bscboj]")
    await g.wait_for_selector(".bprip")
U=os.environ.get("MM_SB","http://localhost:54321");K="sb_publishable_test";BASE=os.environ.get("MM_WEB","http://localhost:8765/")
VYSTUP=os.environ.get("MM_VYSTUP","/tmp")
t=json.loads(urllib.request.urlopen(urllib.request.Request(U+"/auth/v1/token?grant_type=password",data=json.dumps({"email":"gm@x.cz","password":"heslo"}).encode(),headers={"apikey":K,"Content-Type":"application/json"},method="POST")).read())
fails=[]
def chk(c,m):
    print(("OK  " if c else "FAIL"),m)
    if not c: fails.append(m)

async def priprava(g,jmena,hody,dm,npc=(),spoj=()):
    """Příprava boje na stránce Boj: postavy s hody, nepřátelé a spojenci přes formuláře, hod nepřátel, Začít boj."""
    await do_pripravy(g)
    await g.evaluate("bojZmen(z=>{z.hraci="+json.dumps([{"id":"h"+str(i+1),"n":"","hod":None} for i in range(len(jmena))])+";z.npc=[];z.nid=0;z.dm=null;delete z.ticha})")
    await klid(g,400)
    for i,(n,h) in enumerate(zip(jmena,hody)):
        f=g.locator(f'[data-bhn="h{i+1}"]');await f.fill(n);await f.press("Tab");await klid(g,150)
        if h is not None:
            f=g.locator(f'[data-bhhod="h{i+1}"]');await f.fill(str(h));await f.press("Tab");await klid(g,150)
    for fid,rows in (("bnadd",npc),("bnadds",spoj)):
        for (n,d,p) in rows:
            if fid=="bnadd" and not await g.locator("#bnadd").is_visible(): await g.click('[data-otv="pridej-n"] summary')
            if fid=="bnadds" and not await g.locator("#bnadds").is_visible(): await g.click('[data-otv="pridej-s"] summary')
            await g.fill(f'#{fid} [name=nn]',n);await g.select_option(f'#{fid} [name=nd]',d)
            if p: await g.fill(f'#{fid} [name=np]',str(p))
            await g.click(f'#{fid} button[type=submit]');await klid(g,350)
    if dm is not None:
        f=g.locator('[data-bdm]');await f.fill(str(dm));await f.press("Tab");await klid(g,400)
async def main():
  async with async_playwright() as p:
    b=await p.chromium.launch()
    g=await b.new_page(viewport={"width":1300,"height":1000});g.on("dialog",lambda d:asyncio.ensure_future(d.accept()))
    gerr=[];g.on("pageerror",lambda e:gerr.append(str(e)[:200]))
    await g.add_init_script("localStorage.setItem('mm-gm-relace',JSON.stringify("+json.dumps({"at":t["access_token"],"rt":t["refresh_token"],"exp":t["expires_at"],"email":"gm@x.cz"})+"))")
    await sleduj(g);await g.goto(BASE+"#karty");await g.wait_for_function("!document.documentElement.classList.contains('mmload')");await klid(g,2500)
    await g.evaluate("mmLina('hra')");await klid(g,2000)
    base="Object.assign({},KARTBY.balduin,{test:true,povolani:'Fighter 8',uroven:8,vybaveni:[{n:'Longsword',q:1,e:1},{n:'Shield',q:1,e:1}],utoky:[{n:'Longsword',b:7,z:'1d8+4',t:'Slashing'}]"
    await g.evaluate("MMDB.kartaUloz("+base+",id:'rysy-bojovnik',n:'Zkouska',rysy:['Know Your Enemy','Shield Master'],zdroje:[]}))")
    await g.evaluate("MMDB.kartaUloz("+base+",id:'rysy-barbar',n:'Barbar',povolani:'Barbarian 10',uroven:10,rysy:['Zealous Presence','Rage'],zdroje:[{n:'Zealous Presence',max:1}]})).then(()=>kartyNacti(true))");await klid(g,2000)
    async def konec_boje():
        if not await g.locator("[data-bact=konec]").count(): return
        await g.evaluate("mmPopX()");await g.click("[data-bact=konec]");await klid(g,2000)
        if await g.locator('[data-bkon="ok"]').count(): await g.click('[data-bkon="ok"]');await klid(g,2500)
    await g.goto(BASE+"#boj");await klid(g,2500);await konec_boje()
    await priprava(g,["Zkouska","Barbar"],[15,18],5,npc=[("Vlk","sok",None)])
    # tvor s imunitou z bestiáře
    await g.evaluate("window.__tvor=Object.keys(PROTBY).find(k=>{const E=bojEff({b:k});return E&&bojOdolnosti(E).imu.size})")
    await g.evaluate("bojZmen(z=>{z.npc[0]={id:z.npc[0].id,n:PROTBY[window.__tvor].n,b:window.__tvor,hp:[50],ac:12}})");await klid(g,1000)
    await g.click('[data-bstart]');await g.wait_for_selector(".bsloty");await klid(g,2000)
    await g.evaluate("bojZmen(z=>{z.obsazeni={};const ix=z.sloty.map((x,i)=>[x,i]).filter(q=>q[0].t!=='n').map(q=>q[1]);z.obsazeni[ix[0]]='h1';z.obsazeni[ix[1]]='h2';z.tah=ix[0]})");await klid(g,2500)
    async def hrac(jm):
        pl=await b.new_page(viewport={"width":390,"height":844});err=[];pl.on("pageerror",lambda e:err.append(str(e)[:300]))
        pl.on("dialog",lambda d:asyncio.ensure_future(d.accept()))
        await sleduj(pl);await pl.goto(BASE+"#boj");await pl.wait_for_selector(".bsloty",state="attached")
        await pl.evaluate("bojJa.set('"+jm+"');renderBoj()");await klid(pl,2500);await pl.evaluate("mmPopX()")
        return pl,err
    pl,err=await hrac("Zkouska")
    ciste="mmPopX();document.querySelectorAll('.mmhlas').forEach(x=>x.remove())"
    hp="kartaStav('rysy-bojovnik').hp??kHPmax(KARTBY['rysy-bojovnik'])"
    # 1 Know Your Enemy: z telefonu k vypravěči a zpět
    await pl.locator("[data-btkye]").first.click();await klid(pl,2000)
    await puls(g,od=pl);await klid(g,2500);await puls(pl,od=g);await klid(pl,2000)
    note=await pl.evaluate("[...document.querySelectorAll('.bdmnote')].map(e=>e.textContent).join(' ')")
    chk("Imunní" in note,"Know Your Enemy ukáže imunity cíle: "+note[-120:])
    # 2 hlášky jsou pod sebou
    await pl.evaluate(ciste+";mmHlas('první hláška',9000);mmHlas('druhá hláška',9000)");await pl.wait_for_timeout(500)  # pevně: doběh animace
    r=await pl.evaluate("[...document.querySelectorAll('.mmhlas')].map(e=>{const q=e.getBoundingClientRect();return [q.top,q.bottom]})")
    chk(len(r)==2 and r[0][1]<=r[1][0]+0.5,"dvě hlášky se nepřekrývají "+str(r))
    # 3 útok s vlastními kostkami, typ zranění vybraný ve formuláři -> žádné další okno
    await pl.evaluate(ciste)
    await pl.locator('[data-bdmsh="utok"]').first.click();await klid(pl,1500)
    await pl.locator(".bdmlist .bphruc summary").click();await klid(pl,300)
    for k,v in (("d20","13"),("d6","3"),("dmg","7")): await pl.fill('.bdmlist [data-bruc$="|%s"]'%k,v)
    await pl.locator("button:has-text('Hodit!')").first.click();await klid(pl,2000)
    chk(not await pl.locator(".mmpop:visible button[data-bjsik]").count(),"typ zranění se neptá podruhé")
    s=await pl.evaluate("JSON.stringify((BJU.serie||[]).map(x=>[x.d,x.dmg]))")
    chk(s=="[[13,11]]","útok počítá s ručně zadanými kostkami "+s)
    await pl.keyboard.press("Escape");await pl.evaluate(ciste);await klid(pl,600)
    # 4 plošný zásah zapsaný ručně: výzva zmizí, podruhé se neodečte; Shield Master vrátí zranění
    await g.evaluate("mmPopX()");await g.click("[data-bplosnew]");await klid(g,1000)
    await g.fill(".bplos [name=pz]","20");await g.select_option(".bplos [name=pa]","DEX");await g.fill(".bplos [name=pdc]","15")
    await g.locator(".bplos [name=ppol]").check();await g.locator('.bplos [data-bplc="h1"]').check();await klid(g,300)
    await g.click("[data-bploshod]");await klid(g,1500)
    ceka="vyzvyNacti().then(()=>VYZVY.filter(v=>!v.zavrena&&v.data.typ==='zach'&&!(v.odpovedi||{})['rysy-bojovnik']).length)"
    await puls(pl,od=g);await klid(pl,1500)
    chk(await pl.evaluate(ceka)==1,"hráč má výzvu k záchraně")
    plne=await g.evaluate(hp)
    await g.locator('.bplos [data-bpcz="h1"][data-sv]').click();await klid(g,2500)
    await puls(pl,od=g);await klid(pl,2500);await pl.evaluate("kartyNacti(true)");await klid(pl,1500)
    chk(await pl.evaluate(hp)==plne-10,"ruční zápis odečte polovinu")
    chk(await pl.evaluate(ceka)==0,"výzva na telefonu zmizí")
    sm=pl.locator("button:has-text('Shield Master')")
    chk(await sm.count()>0,"po úspěšné záchraně DEX se nabídne Shield Master")
    chk(not await pl.locator("[data-reak] button:has-text('Shield (')").count() and not await pl.locator("button:has-text('Shield (+5')").count(),"po záchraně se nenabízí Shield")
    if await sm.count(): await sm.first.click();await klid(pl,2500)
    chk(await pl.evaluate(hp)==plne,"Shield Master vrátí zranění")
    await puls(g,od=pl);await klid(g,2000);await g.evaluate("kartyNacti(true)");await klid(g,1500)
    await g.locator('.bplos [data-bpcz="h1"][data-sv]').click();await klid(g,1500)
    chk(await g.evaluate(hp)==plne,"druhé klepnutí na tentýž zásah jen upozorní")
    await g.click("[data-bploszav]");await klid(g,300)
    # 5 Zealous Presence: výhoda spojencům, s koncem boje zmizí
    bp,err2=await hrac("Barbar")
    await g.evaluate("bojZmen(z=>{const ix=z.sloty.map((x,i)=>[x,i]).filter(q=>z.obsazeni[q[1]]==='h2').map(q=>q[1]);z.tah=ix[0]})");await puls(bp,od=g);await klid(bp,2000)
    await bp.locator('[data-btfeat="zeal"]').first.click();await klid(bp,2500);await puls(g,od=bp);await klid(g,2500)
    adv="JSON.stringify(kBufAdvUt(KARTBY['rysy-bojovnik']))"
    chk("Zealous" in await g.evaluate(adv),"spojenec má výhodu ze Zealous Presence")
    await konec_boje()
    chk(await g.evaluate(adv)=="[]","s koncem boje výhoda skončí")
    for i in ("rysy-bojovnik","rysy-barbar"): await g.evaluate("MMDB.kartaSmaz&&MMDB.kartaSmaz('"+i+"')")
    chk(not err and not err2 and not gerr,"bez chyb v prohlížeči "+str((err+err2+gerr)[:5]))
    await b.close()
asyncio.run(main())
print("VŠE OK" if not fails else f"CHYBY: {fails}")
raise SystemExit(1 if fails else 0)
