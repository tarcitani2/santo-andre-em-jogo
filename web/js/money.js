// Whole-cent money helpers mirroring crates/domain/src/money.rs.
// Never uses floating-point arithmetic for amounts.

export const CENTS_PER_REAL = 100;
export const MAX_MONEY_CENTS = 100_000_000_000_000;

function groupThousands(digits) {
  let out = "";
  for (let i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 === 0) out += ".";
    out += digits[i];
  }
  return out;
}

/** Exact Brazilian form, e.g. `R$ 1.250.000,05`. */
export function formatMoney(cents) {
  const value = Math.trunc(Number(cents));
  if (!Number.isSafeInteger(value) || value < 0) return "?";
  const reais = Math.trunc(value / CENTS_PER_REAL);
  const rem = value % CENTS_PER_REAL;
  return `R$ ${groupThousands(String(reais))},${String(rem).padStart(2, "0")}`;
}

/** Exact form for narrow places: the cents only show up when there are any. */
export function trimMoney(cents) {
  return formatMoney(cents).replace(/,00$/, "");
}

/** Short Brazilian form, truncating just like Rust `Money::short`. */
export function shortMoney(cents) {
  const value = Math.trunc(Number(cents));
  if (!Number.isSafeInteger(value) || value < 0) return "?";
  const reais = Math.trunc(value / CENTS_PER_REAL);
  let unit = 1;
  let suffix = "";
  if (reais >= 1_000_000_000) {
    unit = 1_000_000_000;
    suffix = " bi";
  } else if (reais >= 1_000_000) {
    unit = 1_000_000;
    suffix = " mi";
  } else if (reais >= 1_000) {
    unit = 1_000;
    suffix = " mil";
  } else {
    return formatMoney(value);
  }
  const whole = Math.trunc(reais / unit);
  const hundredths = Math.trunc(((reais % unit) * 100) / unit);
  let decimals = "";
  if (hundredths !== 0) {
    decimals = hundredths % 10 === 0
      ? `,${Math.trunc(hundredths / 10)}`
      : `,${String(hundredths).padStart(2, "0")}`;
  }
  return `R$ ${whole}${decimals}${suffix}`;
}

/**
 * Parses human input such as "250000", "250.000", "120,50", "80 mil", "1,5 mi"
 * into non-negative whole cents without floating-point rounding bugs.
 * Returns `null` when invalid.
 */
export function parseMoneyInput(raw) {
  if (typeof raw !== "string") return null;
  let text = raw.trim().toLowerCase().replace(/^r\$\s*/, "");
  if (!text) return 0;

  let multiplier = 1;
  if (text.endsWith("bi")) {
    multiplier = 1_000_000_000;
    text = text.slice(0, -2).trim();
  } else if (text.endsWith("mi")) {
    multiplier = 1_000_000;
    text = text.slice(0, -2).trim();
  } else if (text.endsWith("mil")) {
    multiplier = 1_000;
    text = text.slice(0, -3).trim();
  } else if (text.endsWith("k")) {
    multiplier = 1_000;
    text = text.slice(0, -1).trim();
  }

  // Strip thousand dots when comma is decimal separator or dots group 3 digits.
  if (text.includes(",")) {
    text = text.replace(/\./g, "");
  } else if (/^\d{1,3}(\.\d{3})+$/.test(text)) {
    text = text.replace(/\./g, "");
  } else if (text.includes(".")) {
    text = text.replace(".", ",");
  }

  if (!/^\d+(,\d{1,6})?$/.test(text)) return null;
  const [intPart, fracPart = ""] = text.split(",");
  const scaleCents = multiplier * CENTS_PER_REAL;
  const fracDigits = fracPart.length;
  const divisor = 10 ** fracDigits;
  if (scaleCents % divisor !== 0 && fracDigits > 0) {
    return null;
  }

  const bigIntPart = BigInt(intPart) * BigInt(scaleCents);
  const bigFracPart = fracDigits > 0
    ? BigInt(fracPart) * (BigInt(scaleCents) / BigInt(divisor))
    : 0n;
  const total = bigIntPart + bigFracPart;
  if (total < 0n || total > BigInt(MAX_MONEY_CENTS)) return null;
  return Number(total);
}

/** Minutes and seconds rounded up, mirroring `GoalsText.clock`. */
export function formatClock(ms) {
  const seconds = Math.max(0, Math.ceil((Number(ms) || 0) / 1000));
  const min = Math.trunc(seconds / 60);
  const sec = seconds % 60;
  return `${min}:${String(sec).padStart(2, "0")}`;
}

/** Formats basis points (100 bps = 1%) cleanly in PT-BR. */
export function formatBps(bps) {
  const value = Math.trunc(Number(bps) || 0);
  const abs = Math.abs(value);
  const sign = value < 0 ? "-" : "";
  const whole = Math.trunc(abs / 100);
  const rem = abs % 100;
  if (rem === 0) return `${sign}${whole}%`;
  const dec = rem % 10 === 0 ? String(Math.trunc(rem / 10)) : String(rem).padStart(2, "0");
  return `${sign}${whole},${dec}%`;
}
