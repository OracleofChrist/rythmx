// Pulse's comment on a verdict. Fixed wording; the tone changes the words only, never the verdict.
// Pulse never: softens a BLOCK, works out size or risk, hints at outcomes,
// encourages chasing or revenge trading, or acts more sure than it is.
import { decidingCheck } from "./engine";
import type { EngineResult } from "./types";

export type Tone = "gentle" | "coach" | "commander";

type Lines = Record<Tone, string>;

const TWO_LOSS: Lines = {
  gentle:
    "That's two losses in a row, so your Rulebook has paused trading for this session. Step away, look back over both trades, and come back fresh at the next session.",
  coach: "Two losses, session over. Log both trades now and note what you'd change.",
  commander: "Locked. Two losses in a row means you're done for this session. Close the charts and write up the trades.",
};

const BLOCK: Lines = {
  gentle: "Your Rulebook says no to this one, and that's final for now. It's not a missed chance; it's the plan doing its job.",
  coach: "Blocked. Read the reason, note it in your journal, and look for the next clean setup.",
  commander: "Blocked. No override. Move on.",
};

const WAIT: Lines = {
  gentle: "Not yet. Something on the list can still happen, so let the setup come to you. There's no need to chase it.",
  coach: "Wait. Fix or watch the item marked WAIT, then check again.",
  commander: "Wait. The setup isn't complete. Don't enter.",
};

const GO: Lines = {
  gentle:
    "Every check passed. Place the order exactly as planned, with the stop and target as shown. Whatever happens next, following the plan is the win.",
  coach: "All gates passed. Place it as planned, don't move the stop, and journal it.",
  commander: "Cleared. Place it exactly as written. No changes.",
};

export function pulseComment(result: EngineResult, tone: Tone = "gentle"): string {
  if (result.verdict === "GO") return GO[tone];
  const c = decidingCheck(result);
  if (result.verdict === "BLOCK") return c?.id === "two_loss_lock" ? TWO_LOSS[tone] : BLOCK[tone];
  return WAIT[tone];
}
