// The conditions of victory in Portuguese (client/scripts/text/goals_text.gd).

import { shortMoney } from "./money.js";

const MINUTE_MS = 60_000;

function neighborhoods(count) {
  return count === 1 ? "1 bairro" : `${count} bairros`;
}

/** One line for the match, where the clock already tells the time limit. */
export function goalsReminder(goals) {
  const parts = [goals.net_worth ? shortMoney(goals.net_worth) : null, goals.neighborhoods ? neighborhoods(goals.neighborhoods) : null].filter(Boolean);
  if (parts.length) return `Meta: ${parts.join(" ou ")}`;
  return goals.time_limit_ms ? "" : "Vence quem sobrar";
}

/** `[icon, text]` of each way to win. */
export function goalsList(goals) {
  return [
    goals.time_limit_ms ? ["history", `Tiver mais patrimônio em ${Math.round(goals.time_limit_ms / MINUTE_MS)} min`] : null,
    goals.net_worth ? ["bag", `Juntar ${shortMoney(goals.net_worth)} de patrimônio`] : null,
    goals.neighborhoods ? ["home", `Completar ${neighborhoods(goals.neighborhoods)}`] : null,
    ["crown", "Ficar sozinho na mesa sempre vence"],
  ].filter(Boolean);
}
