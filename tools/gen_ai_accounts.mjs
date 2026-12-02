import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { AI_ACCOUNTS } from "../server/ranking-vercel/api/_ai_accounts.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const outPath = path.resolve(__dirname, "../scripts/AiAccountsCatalog.gd");

const lines = [
  "extends RefCounted",
  "# Auto-generated dari server/ranking-vercel/api/_ai_accounts.js (@faker-js/faker seeded).",
  "# 100 akun AI ranked dengan gaya gamertag Faker yang identik dengan pemain human.",
  "",
  "const ACCOUNTS: Array = [",
];

for (const acc of AI_ACCOUNTS) {
  const nick = JSON.stringify(acc.nickname);
  const pid = JSON.stringify(acc.player_id);
  const av = JSON.stringify(acc.avatar_id);
  const fr = JSON.stringify(acc.frame_id);
  lines.push(
    `\t{"player_id": ${pid}, "nickname": ${nick}, "avatar_id": ${av}, "frame_id": ${fr}, "avatar_color": ${acc.avatar_color}, "initial_rp": ${acc.initial_rp}},`
  );
}

lines.push("]", "");
fs.writeFileSync(outPath, lines.join("\n"), "utf8");
console.log(`Generated ${AI_ACCOUNTS.length} AI accounts -> ${outPath}`);
