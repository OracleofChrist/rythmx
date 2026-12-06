// Takes phone-size screenshots of the signal card and three verdicts (GO, WAIT, BLOCK).
// Usage: pnpm build && pnpm preview --port 4173  (in another terminal), then: node scripts/screenshots.mjs
import { chromium } from "playwright-core";
import { mkdirSync } from "node:fs";

const URL = process.env.RYTHMX_URL ?? "http://localhost:4173/";
const OUT = "docs/screenshots";
mkdirSync(OUT, { recursive: true });

// A complete gold buy during the London open (draft session times).
const base = {
  pair: "XAUUSD", style: "intraday", direction: "buy", time: "2026-12-03T08:00",
  timeframes: ["H4", "M15", "M5"], bias: "bullish", zoneType: "order_block", zoneLow: "2000", zoneHigh: "2004",
  priceInside: true, firstTap: true, isExtreme: true, expired: false, invalidated: false,
  swept: true, sweepExtreme: "2001.5", sharpReaction: true, confirmation: "market_shift",
  entryLow: "2002", entryHigh: "2003", target: "2010", currentPrice: "2005", stopVariant: "farther",
  spread: "0.3", slippage: "0.1", commission: "7", atr: "2", equity: "10000", riskMode: "default",
  startingEquity: "", closedTrades: [], news: [],
};

const shots = [
  { name: "1-signal-card", form: base, check: false },
  { name: "2-verdict-go", form: base, check: true },
  { name: "3-verdict-wait", form: { ...base, confirmation: "none", timeframes: ["H4", "M15"] }, check: true },
  {
    name: "4-verdict-block",
    form: { ...base, closedTrades: [{ time: "2026-12-03T07:20", value: "-50" }, { time: "2026-12-03T07:45", value: "-50" }] },
    check: true,
  },
];

const browser = await chromium.launch({ channel: "msedge" }); // uses the Edge already on Windows
// Pin the clock to UTC so the typed times match the draft UTC session table.
const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, timezoneId: "UTC" });
for (const s of shots) {
  const page = await ctx.newPage();
  await page.goto(URL);
  await page.evaluate((form) => localStorage.setItem("rythmx.slice1.state", JSON.stringify({ form, tone: "gentle" })), s.form);
  await page.reload();
  if (s.check) await page.getByRole("button", { name: "Check setup" }).click();
  await page.screenshot({ path: `${OUT}/${s.name}.png`, fullPage: true });
  await page.close();
}
await browser.close();
console.log("saved to", OUT);

