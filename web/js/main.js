// Entry point: loads catalogs, registers Service Worker, wires NetClient -> Store -> UI.

import { h, setChildren, startCountdownTicker } from "./dom.js";
import { NetClient } from "./net.js";
import { Orders } from "./orders.js";
import { Store } from "./store.js";
import { renderJoinScreen } from "./ui/join_screen.js";
import { renderLobbyScreen } from "./ui/lobby_screen.js";
import { MatchScreen } from "./ui/match_screen.js";
import { key } from "./ui/kit.js";
import { closeModal, confirmSheet, initUiRoots, showToast } from "./ui/modal.js";
import { openResultModal } from "./ui/result_modal.js";

const appRoot = document.getElementById("app");
const overlayRoot = document.getElementById("overlay-root");

initUiRoots();
startCountdownTicker();

const store = new Store();
let hadResultShown = false;

const net = new NetClient({
  onWelcome: (msg) => {
    hadResultShown = false;
    store.onWelcome(msg);
  },
  onRoomChanged: (room) => store.onRoomChanged(room),
  onMatchStarted: (start) => {
    hadResultShown = false;
    closeModal();
    store.onMatchStarted(start);
  },
  onMatchUpdated: (events, view) => {
    const before = store.view;
    store.onMatchUpdated(events, view);
    matchScreen.perform(events, before);
    if (store.result && !hadResultShown) {
      hadResultShown = true;
      openResultModal({ store, onBackToLobby });
    }
  },
  onRefused: (code) => {
    showToast(store.messageOf(code), "error");
    matchScreen.release();
  },
  onEnded: (code) => {
    closeModal();
    hadResultShown = false;
    store.resetToJoin(code ? store.messageOf(code) : "");
  },
  onReconnecting: (active) => {
    store.reconnecting = active;
    renderOverlay();
  },
});

const orders = new Orders(net);

function onBackToLobby() {
  store.result = null;
  if (store.room?.stage === "lobby") {
    store.screen = "lobby";
    store.emit();
  }
}

function askLeave() {
  if (store.screen === "match" && !store.result) {
    confirmSheet({
      title: "Sair da partida?",
      message: "Você sai de vez: seu dinheiro e suas ruas voltam para o banco. Se só bloquear a tela ou trocar de app, seu lugar fica salvo.",
      confirmText: "Sair de vez",
      danger: true,
      onConfirm: () => net.leaveExplicitly(),
    });
    return;
  }
  net.leaveExplicitly();
}

const matchScreen = new MatchScreen({
  store,
  orders,
  onLeave: askLeave,
  onBackToLobby,
});

function renderOverlay() {
  if (!store.reconnecting) {
    overlayRoot.replaceChildren();
    return;
  }
  setChildren(
    overlayRoot,
    h(
      "div",
      { class: "overlay", role: "alertdialog", "aria-label": "A conexão caiu" },
      h(
        "div",
        { class: "card" },
        h("h2", { class: "sheet-title sheet-title--debt" }, "A conexão caiu"),
        h("p", { class: "lead" }, "Voltando para o seu lugar. A mesa espera até 60 segundos."),
        h("div", { class: "waiting", "aria-hidden": "true" }, h("i"), h("i"), h("i")),
        key("Desistir e sair", () => net.abortReconnect(), { tone: "paper", ico: "exit" })
      )
    )
  );
}

let shownMatch = null;

function renderApp() {
  document.body.dataset.screen = store.screen;
  if (store.screen === "match") {
    // The shell of the match stays in the page: only its parts are written again.
    if (appRoot.firstChild !== matchScreen.element) setChildren(appRoot, matchScreen.element);
    if (shownMatch !== store.matchStart) {
      shownMatch = store.matchStart;
      matchScreen.reset();
    }
    matchScreen.update();
  } else {
    if (shownMatch) matchScreen.stop();
    shownMatch = null;
    document.body.classList.remove("has-urgent");
    setChildren(
      appRoot,
      store.screen === "lobby"
        ? renderLobbyScreen({ store, orders, onLeave: askLeave })
        : renderJoinScreen({ store, net, onJoined: () => showToast("Conectando à sala…", "info", 1800) })
    );
  }
  renderOverlay();
}

store.subscribe(renderApp);

async function boot() {
  try {
    if ("serviceWorker" in navigator) {
      navigator.serviceWorker.register("/sw.js").catch(() => {});
    }
  } catch {
    // Service worker registration is optional.
  }

  try {
    await store.loadCatalogs();
  } catch {
    setChildren(
      appRoot,
      h(
        "main",
        { class: "boot-screen" },
        h("div", { class: "card card--hot" },
          h("strong", null, "Não foi possível carregar os dados do jogo."),
          key("Tentar de novo", () => window.location.reload(), { tone: "paper", ico: "sync" })
        )
      )
    );
    return;
  }

  renderApp();
  if (net.hasSavedSession()) {
    net.resume();
  }
}

boot();
