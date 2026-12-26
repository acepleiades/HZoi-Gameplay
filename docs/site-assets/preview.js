"use strict";

(() => {
  const get = id => document.getElementById(id);
  const all = selector => Array.from(document.querySelectorAll(selector));
  const shot = document.querySelector("#features dialog");
  if (shot.showModal) {
    document.querySelector(".zoom").addEventListener("click", event => {
      if (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return;
      event.preventDefault();
      shot.showModal();
    });
    shot.addEventListener("click", event => {
      if (event.target === shot) shot.close();
    });
  }

  const checks = all(".checklist input");
  const count = document.querySelector(".checklist output");
  function countSteps() {
    const done = checks.filter(input => input.checked).length;
    count.value = done + " / " + checks.length;
    count.classList.toggle("complete", done === checks.length);
  }
  checks.forEach(input => input.addEventListener("change", countSteps));
  window.addEventListener("pageshow", countSteps);
  countSteps();
  count.hidden = false;

  // Four reachable rooms. Each occupied room has a stranger looking at the couple.
  const spots = all(".spots button");
  let last = null;
  let next = null;
  let blocked = false;

  function showRooms() {
    get("previous").hidden = !last;
    get("next").hidden = !next;
    get("blocked").hidden = !blocked;
    for (const [id, spot] of [["previous", last], ["next", next]]) {
      get(id).querySelector("strong").textContent = spot?.querySelector("strong").textContent || "";
    }
    for (const spot of spots) spot.classList.toggle("chosen", spot === next);
  }

  function pickRoom() {
    // As in VenueInvite, save a repeat for last, prefer a bed, then weight by type.
    const available = spots.filter(button => button.getAttribute("aria-pressed") === "false");
    const alternatives = available.filter(button => button !== last);
    if (!alternatives.length) return available[0] || null;
    if (alternatives.includes(spots[0])) return spots[0];
    let roll = Math.random() * alternatives.reduce((sum, button) => sum + Number(button.dataset.weight), 0);
    for (const button of alternatives) {
      roll -= Number(button.dataset.weight);
      if (roll < 0) return button;
    }
    return alternatives.at(-1);
  }

  function advance() {
    if (next) last = next;
    next = pickRoom();
    blocked = !next;
    showRooms();
  }
  for (const spot of spots) {
    spot.addEventListener("click", () => {
      spot.setAttribute("aria-pressed", String(spot.getAttribute("aria-pressed") === "false"));
      if (next) last = next;
      next = null;
      blocked = false;
      showRooms();
    });
  }
  document.addEventListener("site-language-change", showRooms);
  get("find").addEventListener("click", advance);
  advance();
  document.querySelector(".venue-demo").hidden = false;

  // Keep the feature descriptions available if the example catalog fails to load.
  if (typeof inGameExamples === "undefined") return;
  const stages = all("[data-stage]");
  const choices = all("#options button");
  let stage = "before";
  let reply = null;
  let owner = null;

  function write(node, value, language) {
    node.lang = language;
    node.textContent = value;
  }

  function render() {
    const locale = document.documentElement.lang;
    const sample = inGameExamples[locale] || siteExamples[locale] || inGameExamples["en-US"];
    const language = sample === inGameExamples["en-US"] ? "en-US" : locale;
    get("web-notice").textContent = sample.notice || "";
    get("web-notice").parentElement.hidden = !sample.notice;
    const dialogue = sample[stage];
    const during = stage === "during";
    const before = stage === "before";
    const answered = reply !== null;
    const log = owner !== null;

    for (const button of stages) {
      button.setAttribute("aria-pressed", String(button.dataset.stage === stage));
    }
    for (const explanation of all("[data-step]")) {
      explanation.hidden = explanation.dataset.step !== stage;
    }
    document.querySelector(".phone").classList.toggle("live", during);
    get("exchange").hidden = log;
    get("diary").hidden = !log;
    get("options").hidden = during || answered;
    get("reset").hidden = !answered;
    get("memories").hidden = !during;
    get("switch").hidden = !log;
    get("answer").hidden = !during && !answered;
    get("closing").hidden = get("outcome").hidden = !answered;

    if (during) {
      get("memories").querySelector('[data-i18n="showLog"]').hidden = log;
      get("memories").querySelector('[data-i18n="showTalk"]').hidden = !log;
      if (log) {
        const by = get("diary").querySelector(".log-by");
        by.firstElementChild.className = "avatar " + (owner ? "him" : "her");
        by.lastElementChild.textContent = owner ? "Jaewoo Kwon" : "Xinyu Yang";
        write(get("diary").querySelector("p"), sample.memories[owner], language);
      } else {
        write(get("opener"), dialogue[0], language);
        write(get("answer"), dialogue[1], language);
      }
      return;
    }

    write(get("opener"), dialogue.open, language);
    if (!answered) {
      choices.forEach((button, i) => {
        button.children[0].hidden = !before;
        button.children[1].hidden = before;
        write(button.querySelector(".line"), dialogue.choices[i].reply, language);
      });
      return;
    }

    write(get("answer"), dialogue.choices[reply].reply, language);
    write(get("closing"), dialogue.choices[reply].close, language);
    get("effects").hidden = !before;
    get("reaction").hidden = before;
    all("#effects span").forEach((text, i) => text.hidden = i !== reply);
    all("#reaction strong").forEach((text, i) => text.hidden = i !== reply);
  }

  stages.forEach(button => button.addEventListener("click", () => {
    stage = button.dataset.stage;
    reply = owner = null;
    render();
  }));
  choices.forEach((button, i) => button.addEventListener("click", () => {
    reply = i;
    render();
    get("reset").focus({preventScroll: true});
  }));
  get("reset").addEventListener("click", () => {
    const previous = reply;
    reply = null;
    render();
    choices[previous].focus({preventScroll: true});
  });
  get("memories").addEventListener("click", () => {
    owner = owner === null ? 0 : null;
    render();
  });
  get("switch").addEventListener("click", () => {
    owner = 1 - owner;
    render();
  });
  document.addEventListener("site-language-change", render);
  render();
  document.querySelector(".stages").hidden = false;
  document.querySelector(".phone").hidden = false;
})();
