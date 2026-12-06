// Rulebook edits (4.3): once a week, and a change applies 24 hours later,
// so rules can never be loosened in the middle of a session.
import type { ModeRules, Rulebook } from "./rulebook";
import { parseRulebook } from "./rulebook";
import { parseUtc } from "./time";
import type { RiskMode } from "./types";

const HOUR = 3_600_000;
const WEEK = 7 * 24 * HOUR;

export interface RulebookEdit {
  proposedAtUtc: string;
  effectiveAtUtc: string;
  mode: RiskMode;
  changes: Partial<ModeRules>;
}

export function canProposeEdit(
  edits: RulebookEdit[],
  nowIso: string,
): { allowed: true } | { allowed: false; reason: string; nextAllowedUtc: string } {
  const now = parseUtc(nowIso).getTime();
  const last = edits
    .map((e) => parseUtc(e.proposedAtUtc).getTime())
    .filter((t) => t <= now)
    .sort((a, b) => b - a)[0];
  if (last !== undefined && now - last < WEEK) {
    const next = new Date(last + WEEK).toISOString();
    return { allowed: false, reason: "The Rulebook can be edited once a week", nextAllowedUtc: next };
  }
  return { allowed: true };
}

/** Create an edit. It only takes effect after the Rulebook's delay (24 hours). Throws if not allowed. */
export function proposeEdit(
  rb: Rulebook,
  edits: RulebookEdit[],
  nowIso: string,
  mode: RiskMode,
  changes: Partial<ModeRules>,
): RulebookEdit {
  const ok = canProposeEdit(edits, nowIso);
  if (!ok.allowed) throw new Error(`${ok.reason}. Next edit from ${ok.nextAllowedUtc}`);
  // The edited Rulebook must still pass every safety check (risk within its cap, etc).
  applyChanges(rb, mode, changes);
  const now = parseUtc(nowIso).getTime();
  return {
    proposedAtUtc: new Date(now).toISOString(),
    effectiveAtUtc: new Date(now + rb.behavior.rulebook_edit.apply_delay_hours * HOUR).toISOString(),
    mode,
    changes,
  };
}

function applyChanges(rb: Rulebook, mode: RiskMode, changes: Partial<ModeRules>): Rulebook {
  const next = structuredClone(rb);
  next.modes[mode] = { ...next.modes[mode], ...changes };
  return parseRulebook(next);
}

/** The Rulebook in force at a moment: base plus every edit whose effective time has passed. */
export function rulebookAt(base: Rulebook, edits: RulebookEdit[], nowIso: string): Rulebook {
  const now = parseUtc(nowIso).getTime();
  return edits
    .filter((e) => parseUtc(e.effectiveAtUtc).getTime() <= now)
    .sort((a, b) => parseUtc(a.effectiveAtUtc).getTime() - parseUtc(b.effectiveAtUtc).getTime())
    .reduce((rb, e) => applyChanges(rb, e.mode, e.changes), base);
}
