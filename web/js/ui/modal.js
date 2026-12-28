// The sheet that comes from the foot of the screen (one at a time) and the short notices.

import { h, patch, setChildren } from "../dom.js";
import { key } from "./kit.js";

/** How far down the head has to be dragged for the sheet to go away. */
const DRAG_TO_CLOSE = 90;

let modalRoot = null;
let toastRoot = null;
/** The open sheet: how to write it again, where, and who had the focus before. */
let open = null;

export function initUiRoots() {
  modalRoot = document.getElementById("modal-root");
  toastRoot = document.getElementById("toast-root");
  document.addEventListener("keydown", (ev) => {
    if (ev.key === "Escape") closeModal();
  });
  // The keyboard of the phone covers the foot of the page: sheets and defences stand on it.
  const view = window.visualViewport;
  const measure = () => {
    const hidden = Math.max(0, window.innerHeight - view.height - view.offsetTop);
    document.body.style.setProperty("--keys-h", `${Math.round(hidden)}px`);
  };
  view?.addEventListener("resize", measure);
  view?.addEventListener("scroll", measure);
}

export function closeModal() {
  if (!open) return;
  const { opener, onClose } = open;
  open = null;
  modalRoot.replaceChildren();
  document.body.classList.remove("has-sheet");
  if (opener?.isConnected) opener.focus({ preventScroll: true });
  onClose?.();
}

/** The table changed: sheets that show it are written again, or leave when they lost their reason. */
export function refreshModal() {
  if (open?.isOver?.()) closeModal();
  if (!open?.live) return;
  const next = open.live();
  if (next === null) closeModal();
  else patch(open.body, next);
}

/**
 * `body` is fixed; `live` is a function that writes the content again at each change of the table
 * and gives `null` when there is nothing more to show. A fixed sheet may say by itself, in
 * `isOver`, that the moment it was made for has passed.
 */
export function openSheet({ title, subtitle = "", body = null, live = null, tone = "red", nav = null, onClose = null, isOver = null }) {
  if (!modalRoot) return;
  const content = live ? live() : body;
  if (content === null) return;
  const opener = open?.opener || document.activeElement;
  const bodyHost = h("div", { class: "sheet-body" }, content);
  const close = h("button", { class: "square-key", type: "button", "aria-label": "Fechar", onClick: closeModal }, "×");
  const headEl = h(
    "div",
    { class: "sheet-head" },
    h("h2", { class: `sheet-title sheet-title--${tone}`, id: "sheet-title" }, title),
    nav,
    close
  );
  const sheet = h(
    "div",
    { class: "sheet", role: "dialog", "aria-modal": "true", "aria-labelledby": "sheet-title" },
    h("div", { class: "sheet-grip", "aria-hidden": "true" }),
    headEl,
    subtitle ? h("p", { class: "sheet-sub" }, subtitle) : null,
    bodyHost
  );
  const backdrop = h("div", { class: "backdrop", onClick: (ev) => { if (ev.target === backdrop) closeModal(); } }, sheet);
  if (open) {
    // One sheet gives place to another: it does not rise again.
    sheet.classList.add("is-still");
    open.onClose?.();
  }
  open = { live, isOver, onClose, opener, body: bodyHost };
  dragToClose(sheet, [sheet.firstChild, headEl]);
  setChildren(modalRoot, backdrop);
  document.body.classList.add("has-sheet");
  close.focus({ preventScroll: true });
}

function dragToClose(sheet, handles) {
  let from = null;
  for (const handle of handles) {
    handle.addEventListener("pointerdown", (ev) => {
      if (ev.target.closest("button")) return;
      from = ev.clientY;
      sheet.classList.add("is-still");
      handle.setPointerCapture(ev.pointerId);
    });
    handle.addEventListener("pointermove", (ev) => {
      if (from !== null) sheet.style.transform = `translateY(${Math.max(0, ev.clientY - from)}px)`;
    });
    const drop = (ev) => {
      if (from === null) return;
      const far = ev.clientY - from;
      from = null;
      sheet.style.transform = "";
      if (ev.type === "pointerup" && far > DRAG_TO_CLOSE) closeModal();
    };
    handle.addEventListener("pointerup", drop);
    handle.addEventListener("pointercancel", drop);
  }
}

export function confirmSheet({ title, message, confirmText = "Confirmar", danger = false, onConfirm }) {
  openSheet({
    title,
    tone: danger ? "debt" : "red",
    body: [
      h("p", { class: "lead" }, message),
      h(
        "div",
        { class: "keys" },
        key("Cancelar", closeModal, { tone: "paper", ico: "back" }),
        key(confirmText, () => {
          closeModal();
          onConfirm();
        }, { tone: danger ? "red" : "gold" })
      ),
    ],
  });
}

export function showToast(text, kind = "error", ms = 3600) {
  if (!toastRoot || !text) return;
  // The same refusal twice does not pile up.
  for (const old of toastRoot.children) if (old.textContent === text) old.remove();
  const node = h("div", { class: `toast toast--${kind}` }, text);
  toastRoot.appendChild(node);
  window.setTimeout(() => node.remove(), ms);
}
