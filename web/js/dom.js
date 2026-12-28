// Safe DOM helpers (never interpolate untrusted strings into innerHTML).

import { formatClock } from "./money.js";

const SVG_NS = "http://www.w3.org/2000/svg";

export function h(tag, props = null, ...children) {
  const el = document.createElement(tag);
  if (props) applyProps(el, props);
  appendChildren(el, children);
  return el;
}

export function svgEl(tag, attrs = null, ...children) {
  const el = document.createElementNS(SVG_NS, tag);
  if (attrs) {
    for (const [key, value] of Object.entries(attrs)) {
      if (value === null || value === undefined || value === false) continue;
      el.setAttribute(key, String(value));
    }
  }
  appendChildren(el, children);
  return el;
}

function applyProps(el, props) {
  for (const [key, value] of Object.entries(props)) {
    if (value === null || value === undefined || value === false) continue;
    if (key === "class" || key === "className") {
      el.className = String(value);
    } else if (key === "dataset" && typeof value === "object") {
      for (const [dKey, dVal] of Object.entries(value)) {
        if (dVal !== null && dVal !== undefined) {
          el.dataset[dKey] = String(dVal);
        }
      }
    } else if (key === "style" && typeof value === "object") {
      for (const [name, text] of Object.entries(value)) {
        if (name.startsWith("--")) el.style.setProperty(name, text);
        else el.style[name] = text;
      }
    } else if (key.startsWith("on") && typeof value === "function") {
      el.addEventListener(key.slice(2).toLowerCase(), value);
    } else if (key === "value" || key === "checked" || key === "disabled" || key === "selected") {
      el[key] = value;
    } else if (value === true) {
      el.setAttribute(key, "");
    } else {
      el.setAttribute(key, String(value));
    }
  }
}

function appendChildren(parent, children) {
  for (const child of children) {
    if (child === null || child === undefined || child === false) continue;
    if (Array.isArray(child)) {
      appendChildren(parent, child);
    } else if (child instanceof Node) {
      parent.appendChild(child);
    } else {
      parent.appendChild(document.createTextNode(String(child)));
    }
  }
}

export function setChildren(container, ...children) {
  container.replaceChildren();
  appendChildren(container, children);
}

/**
 * Replaces the content only when it would look different. A finger that is already on a button
 * never loses it, and images do not blink. Whatever a handler needs and the eye cannot see
 * (an offer version, for instance) has to be written in a data attribute.
 */
export function patch(container, ...children) {
  const next = container.cloneNode(false);
  appendChildren(next, children);
  if (container.isEqualNode(next)) return false;
  container.replaceChildren(...next.childNodes);
  return true;
}

export function prefersStillness() {
  return window.matchMedia("(prefers-reduced-motion: reduce)").matches;
}

const LAST_MINUTE_MS = 60_000;

/**
 * Creates a countdown pill backed by a wall-clock deadline (`end`, in `Date.now()` time).
 * The global ticker updates its text without rebuilding surrounding UI. With `frozenAt`, the
 * pill shows what was left at that instant and stands still: the match is paused.
 */
export function countdownSpan(end, format = "clock", frozenAt = null) {
  const left = end - (frozenAt ?? Date.now());
  return h("span", {
    class: `timer-pill ${isLow(left, format) ? "is-low" : ""}`,
    dataset: frozenAt === null ? { countdownEnd: Math.round(end), countdownFmt: format } : {},
  }, formatRemaining(left, format));
}

function isLow(ms, format) {
  return format === "clock" && ms <= LAST_MINUTE_MS;
}

function formatRemaining(ms, format) {
  const clamped = Math.max(0, ms);
  return format === "seconds" ? `${Math.ceil(clamped / 1000)}s` : formatClock(clamped);
}

let tickerStarted = false;

export function startCountdownTicker() {
  if (tickerStarted) return;
  tickerStarted = true;
  window.setInterval(() => {
    const now = Date.now();
    for (const node of document.querySelectorAll("[data-countdown-end]")) {
      const left = Number(node.dataset.countdownEnd) - now;
      const format = node.dataset.countdownFmt || "clock";
      const text = formatRemaining(left, format);
      if (node.textContent !== text) {
        node.textContent = text;
        node.classList.toggle("is-low", isLow(left, format));
      }
    }
  }, 250);
}
