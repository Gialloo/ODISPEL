"use strict";
// Scarica Godot (senza grafica) per l'arbitro autoritativo di Multiverse TCG.
// Gira da solo dopo "npm install" (postinstall), quindi anche nel build di Render.
// Se qualcosa va storto il server funziona lo stesso: le partite usano la stanza diretta.
const https = require("node:https");
const fs = require("node:fs");
const path = require("node:path");
const { execFileSync } = require("node:child_process");

const VERSION = "4.7.2"; // deve essere la stessa versione con cui è esportato referee/mvtcg.pck
const URL = `https://github.com/godotengine/godot/releases/download/${VERSION}-stable/Godot_v${VERSION}-stable_linux.x86_64.zip`;
const dir = path.join(__dirname, "referee");
const bin = path.join(dir, "godot");

if (process.platform !== "linux" || process.env.MVTCG_SKIP_REFEREE === "1") {
  console.log("arbitro: download saltato (non Linux o MVTCG_SKIP_REFEREE=1)");
  process.exit(0);
}
if (fs.existsSync(bin)) {
  console.log("arbitro: Godot già presente");
  process.exit(0);
}

function get(url, dest, hops = 0) {
  return new Promise((resolve, reject) => {
    https.get(url, (res) => {
      if (res.statusCode >= 300 && res.statusCode < 400 && res.headers.location && hops < 5) {
        res.resume();
        resolve(get(res.headers.location, dest, hops + 1));
        return;
      }
      if (res.statusCode !== 200) {
        reject(new Error("HTTP " + res.statusCode));
        return;
      }
      const out = fs.createWriteStream(dest);
      res.pipe(out);
      out.on("finish", () => out.close(resolve));
      out.on("error", reject);
    }).on("error", reject);
  });
}

(async () => {
  try {
    fs.mkdirSync(dir, { recursive: true });
    const zip = path.join(dir, "godot.zip");
    console.log("arbitro: scarico " + URL);
    await get(URL, zip);
    execFileSync("unzip", ["-o", "-q", zip, "-d", dir]);
    fs.unlinkSync(zip);
    const name = fs.readdirSync(dir).find((f) => f.startsWith("Godot_v") && f.endsWith("x86_64"));
    fs.renameSync(path.join(dir, name), bin);
    fs.chmodSync(bin, 0o755);
    console.log("arbitro: Godot pronto");
  } catch (e) {
    console.log("arbitro: Godot non scaricato (" + e.message + "): le partite useranno la stanza diretta");
  }
})();
