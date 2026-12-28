// The door: who I am, with whom I play and the password, if there is one.

import { h } from "../dom.js";
import { castFace, field, head, key, note } from "./kit.js";
import { showToast } from "./modal.js";

const NAME_MOST = 16;
const SECRET_TAPS = 5;

export function buildCharacterGrid({ store, selected, takenIds = new Set(), onSelect }) {
  const people = (store.catalog.cast.people || []).filter((p) => !p.secret || store.prefs.secret || p.id === selected);
  return h("div", { class: "cast" }, people.map((p) => {
    const isTaken = takenIds.has(p.id);
    const isOn = p.id === selected;
    return h("button", { class: `cast-tile ${isOn ? "is-on" : ""}`, type: "button", disabled: isTaken, "aria-pressed": String(isOn), onClick: () => onSelect(p.id) },
      castFace(store, p.id),
      h("span", null, isTaken ? "Em uso" : p.short));
  }));
}

export function renderJoinScreen({ store, net, onJoined }) {
  let chosen = store.prefs.character || 0;
  let taps = 0;
  const input = (props) => h("input", { class: "input", autocapitalize: "off", ...props });
  const nameInput = input({ type: "text", maxLength: NAME_MOST, autocomplete: "nickname", placeholder: "Seu apelido na mesa", value: store.prefs.name || "" });
  const passInput = input({ type: "password", maxLength: 64, autocomplete: "off", placeholder: "Só se a sala pedir" });

  const stage = h("div", { class: "stage" });
  const grid = h("div");
  const draw = () => {
    const person = store.person(chosen);
    stage.style.setProperty("--owner", person.color);
    stage.replaceChildren(
      h("img", { src: store.portraitUrl(chosen, "calm"), alt: "" }),
      h("div", { class: "stage-text" }, h("q", null, person.says || ""), h("strong", null, person.short), h("small", null, person.tag || "")));
    grid.replaceChildren(buildCharacterGrid({
      store,
      selected: chosen,
      onSelect: (id) => {
        chosen = id;
        store.savePrefs({ character: id });
        draw();
      },
    }));
  };
  draw();

  const submit = (ev) => {
    ev.preventDefault();
    const name = nameInput.value.trim();
    if (name.length < 1 || name.length > NAME_MOST) {
      showToast(`Use um nome de 1 a ${NAME_MOST} caracteres.`);
      nameInput.focus();
      return;
    }
    store.savePrefs({ name, character: chosen });
    onJoined();
    net.join(name, passInput.value, chosen);
  };

  const crest = h("img", {
    class: "crest",
    src: "/icons/icon-192.png",
    alt: "Brasão de Santo André em Jogo",
    onClick: () => {
      taps += 1;
      if (store.prefs.secret || taps < SECRET_TAPS) return;
      store.savePrefs({ secret: true });
      showToast("Elenco secreto liberado!", "ok");
      draw();
    },
  });

  return h(
    "main",
    { class: "screen screen--foot" },
    h("div", { class: "screen-head" }, crest, h("div", { class: "grow" }, h("h1", { class: "logo" }, "Santo André", h("span", null, "em jogo ", h("b", { class: "tag tag--gold" }, "beta"))))),
    store.statusText ? h("div", { class: "card card--hot", role: "alert" }, h("strong", null, store.statusText)) : null,
    net.hasSavedSession()
      ? h("div", { class: "card" },
          head("Seu lugar está guardado", "home", "green"),
          note("Dá para voltar para a mesma partida sem perder a vez."),
          key("Voltar para a sala", () => { onJoined(); net.resume(); }, { ico: "back" }))
      : null,
    h("form", { class: "card", id: "door", onSubmit: submit },
      head("Quem é você?", "person", "red"),
      field("Seu nome", nameInput),
      stage,
      grid,
      field("Senha da sala", passInput)),
    window.navigator.standalone === false
      ? h("p", { class: "tip" }, "Para jogar em tela cheia, toque em Compartilhar e depois em Adicionar à Tela de Início.")
      : null,
    h("div", { class: "thumb-bar" }, h("button", { class: "key key--gold key--main", type: "submit", form: "door" }, h("span", { class: "key-word" }, "Entrar na sala")))
  );
}
