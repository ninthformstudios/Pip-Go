// Run with Node and playwright-core. EDGE_PATH can point to a local Chromium binary.
const { chromium } = require("playwright-core");
const assert = require("node:assert/strict");
const path = require("node:path");
const { pathToFileURL } = require("node:url");

// The source-mode pass exercises JSON module MIME types and the shared registry URL.
async function sourcePreview() {
  const {spawn} = require("node:child_process");
  const proc = spawn(process.execPath,[path.resolve(__dirname,"../Prototype/scripts/serve.mjs")],{
    env:{...process.env,PORT:"0"},windowsHide:true,stdio:["ignore","pipe","pipe"]
  });
  try {
    const url = await new Promise((resolve,reject)=>{
      proc.once("error",reject);
      proc.once("exit",code=>reject(new Error("Preview server stopped: "+code)));
      proc.stdout.on("data",chunk=>{
        const match=String(chunk).match(/http:\/\/127\.0\.0\.1:\d+/);
        if(match)resolve(match[0]);
      });
    });
    return {url,close:()=>proc.kill()};
  } catch (e) {proc.kill();throw e;}
}

async function main() {
  const browser = await chromium.launch({
    executablePath: process.env.EDGE_PATH || "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
    headless: true
  });
  let server;
  try {
    if(process.argv.includes("--served")) server=await sourcePreview();
    const page = await browser.newPage({ viewport: { width: 324, height: 394 } });
    const errors = [], external = [];
    page.on("pageerror", error => errors.push(error.message));
    page.on("request", req => {if (/^https?:/.test(req.url()) && (!server || new URL(req.url()).origin!==server.url)) external.push(req.url());});
    const tab = name => page.getByRole("tab", {name, exact: true}).click();
    await page.goto(server?.url || pathToFileURL(path.resolve(__dirname, "../PIP-GO Preview.html")).href);
    await page.waitForFunction(() => {
      const expected = new Date().toLocaleTimeString([], {hour:"2-digit", minute:"2-digit"});
      return document.querySelector("#bigclock")?.textContent === expected;
    });
    await page.getByRole("button",{name:"Enter terminal"}).click();
    const frames = page.locator(".walking img");
    assert.equal(await frames.count(), 8);
    await page.waitForFunction(() => [...document.querySelectorAll(".walking img")].every(i => i.complete && i.naturalWidth));
    const checkClip = async (label, folder, expected) => {
      const clip = page.getByRole("img", {name: label, exact: true});
      const frames = clip.locator("img");
      assert.equal(await frames.count(), expected);
      const seen = await frames.evaluateAll(async images => {
        const visible = new Set();
        const end = performance.now() + 2800;
        while (performance.now() < end && visible.size < images.length) {
          images.forEach((img, i) => {
            if (img.complete && img.naturalWidth && Number(getComputedStyle(img).opacity) === 1) visible.add(i);
          });
          await new Promise(resolve => setTimeout(resolve, 25));
        }
        return visible.size;
      });
      assert.equal(seen, expected, label);
      const sources = await frames.evaluateAll(images => images.map(img => img.currentSrc));
      for (const [i, src] of sources.entries()) {
        const bytes = src.startsWith("data:") ? Buffer.from(src.split(",")[1],"base64") : await (await page.request.get(src)).body();
        const fixture = path.join(__dirname,"../Prototype/reference",folder,i+".png");
        assert.ok(bytes.equals(require("node:fs").readFileSync(fixture)), label+" frame "+i);
      }
    };
    await checkClip("Vault Boy walking", "walk", 8);
    await page.emulateMedia({reducedMotion:"reduce"});
    assert.equal(await frames.first().evaluate(i => getComputedStyle(i).animationName), "none");
    assert.equal(await frames.first().evaluate(i => getComputedStyle(i).opacity), "1");
    await page.getByText("Activity tools",{exact:true}).click();
    await page.getByLabel("Jump-rope timer").check();
    await page.getByRole("button",{name:"Start stopwatch"}).click();
    await page.emulateMedia({reducedMotion:"no-preference"});
    await checkClip("Vault Boy jumping rope", "endurance", 4);
    await page.emulateMedia({reducedMotion:"reduce"});
    await tab("INV");
    await page.getByRole("button",{name:"My app names"}).click();
    const apps = page.getByRole("list",{name:"Saved watch apps"});
    assert.equal(await page.locator("#subs").isVisible(), false);
    assert.equal(await page.getByText("No apps added yet.").isVisible(), true);
    await page.getByRole("button",{name:"+ Add apps"}).click();
    await page.getByLabel("App names").fill("Zulu Test\nAtlas Test\natlas test");
    await page.getByRole("button",{name:"Save",exact:true}).click();
    assert.deepEqual(await apps.getByRole("button").allTextContents(), ["Atlas Test","Zulu Test"]);
    await page.reload();
    await apps.getByRole("button",{name:"Zulu Test"}).click();
    await page.getByLabel("App name",{exact:true}).fill("Beacon Test");
    await page.getByRole("button",{name:"Save",exact:true}).click();
    assert.deepEqual(await apps.getByRole("button").allTextContents(), ["Atlas Test","Beacon Test"]);
    await apps.getByRole("button",{name:"Beacon Test"}).click();
    await page.getByRole("button",{name:"Remove from list"}).click();
    await apps.getByRole("button",{name:"Atlas Test"}).click();
    await page.getByRole("button",{name:"Remove from list"}).click();
    await tab("STAT");
    await page.getByText("Activity tools",{exact:true}).click();
    await page.getByRole("button",{name:"Stop stopwatch"}).click();
    await tab("STAT");
    assert.equal(await frames.count(), 8);
    await tab("DATA");
    await page.getByRole("button",{name:"Logs",exact:true}).click();
    await page.getByLabel("Personal log").fill("Offline acceptance fixture");
    await page.reload();
    assert.equal(await page.getByLabel("Personal log").inputValue(), "Offline acceptance fixture");
    await tab("MAP");
    await page.getByLabel("Destination").fill("Union Square");
    const target = await page.locator("form").evaluate(f => f.action + "?" + new URLSearchParams(new FormData(f)));
    assert.equal(target, "https://maps.apple.com/?q=Union+Square");
    await tab("RADIO");
    // Supply one second of silent PCM to exercise the local audio control.
    const wav = Buffer.alloc(44 + 8000,128);
    wav.write("RIFF"); wav.writeUInt32LE(wav.length-8,4); wav.write("WAVEfmt ",8);
    wav.writeUInt32LE(16,16); wav.writeUInt16LE(1,20); wav.writeUInt16LE(1,22);
    wav.writeUInt32LE(8000,24); wav.writeUInt32LE(8000,28); wav.writeUInt16LE(1,32);
    wav.writeUInt16LE(8,34); wav.write("data",36); wav.writeUInt32LE(8000,40);
    await page.locator("input[type=file]").setInputFiles({name:"test.wav",mimeType:"audio/wav",buffer:wav});
    await page.waitForFunction(() => document.querySelector("audio")?.currentTime > 0);
    await tab("STAT");
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true);
    const directory = path.resolve(__dirname,"../Design/References/13_PIP_GO_Original_Mockups");
    const capture = async (name)=>server ? undefined : page.locator("#watch").screenshot({path:path.join(directory,name+".png")});
    const registry = require("../Apps/PipGoWatch/Resources/module-registry.json");
    let modulesChecked = 0;
    for (const name of ["STAT","INV","DATA","MAP","RADIO"]) {
      await tab(name);
      for (const section of await page.locator("#subs button").allTextContents()) {
        await page.locator("#subs button").filter({hasText:new RegExp("^"+section+"$")}).click();
        assert.ok((await page.locator("#panel").innerText()).trim());
        await capture(name+"-"+section.replaceAll(" ","_"));
      }
      if (name==="INV") await capture("INV-Watch_Apps");
      const entries=registry.filter(m=>m.tab===name);
      assert.equal(await page.locator("[data-action^='module:']").count(),entries.length);
      for(const m of entries) {
        await page.locator('[data-action="module:'+m.id+'"]').click();
        assert.equal(await page.locator("#panel h1").textContent(),m.appleApp);
        if(m.appleApp==="Calculator") {
          for(const key of ["9","÷","3","="]) await page.locator('[data-action="calc:'+key+'"]').click();
          assert.equal(await page.locator("#calc-result").textContent(),"3");
          await capture("INV-Calculator");
        }
        if(m.appleApp==="Timers"){
          await page.getByLabel("Duration in seconds").fill("60");
          await page.getByRole("button",{name:"Start countdown"}).click();
          await page.reload();
          assert.match(await page.locator("#countdown").textContent(),/(1:00|0:59)/);
          await page.getByRole("button",{name:"Clear timer"}).click();
        }
        if(m.appleApp==="World Clock"){
          await page.getByLabel("Time zone").selectOption("Asia/Tokyo");
          await page.reload();
          assert.equal(await page.getByLabel("Time zone").inputValue(),"Asia/Tokyo");
          await capture("INV-World_Time");
        }
        if(m.appleApp==="ECG") await capture("STAT-ECG");
        await page.locator('[data-action="module-back"]').click();
        modulesChecked++;
      }
    }
    assert.equal(modulesChecked,52);
    await page.getByLabel("Open field clock").click();
    await capture("Clock");
    await page.getByRole("button",{name:"Enter terminal"}).click();
    await tab("DATA");
    await page.getByRole("button",{name:"Quests",exact:true}).click();
    await page.getByRole("button",{name:"+ New quest",exact:true}).click();
    await page.getByLabel("Quest title").fill("Acceptance walk");
    await page.getByLabel("Repeat").selectOption("weekly");
    await page.getByRole("button",{name:"Save quest"}).click();
    await page.getByRole("button",{name:"Complete",exact:true}).click();
    await page.reload();
    await tab("STAT");
    await page.getByRole("button",{name:"Perks",exact:true}).click();
    assert.match(await page.locator("#panel").innerText(),/1\/1/);
    assert.deepEqual(external, []);
    assert.deepEqual(errors, []);
    console.log((server ? "PASS served preview" : "PASS offline file")+": 52 module routes, calculator, countdown and world clock restoration, watch-app directory editing; all 5 tabs, 8 walk frames, Reduce Motion, activity tools, quest persistence, Apple Maps destination and local audio at 324px.");
  } finally { server?.close(); await browser.close(); }
}
main().catch(e => {console.error(e);process.exitCode = 1;});
