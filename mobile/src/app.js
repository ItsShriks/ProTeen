// The native side of the ProTeen app. planner.html looks for window.PROTEEN_APP
// and uses it instead of the Python server and browser downloads.

import { Capacitor, registerPlugin } from "@capacitor/core";
import { App } from "@capacitor/app";
import { Directory, Encoding, Filesystem } from "@capacitor/filesystem";
import { Haptics, ImpactStyle } from "@capacitor/haptics";
import { Preferences } from "@capacitor/preferences";
import { Share } from "@capacitor/share";
import { exportFile } from "./export.js";
import { readOffers } from "./offers.js";
import { nutritionReport } from "./report.js";

// Native code: ProTeenCalendarPlugin (.swift and .java), ProTeenHealthPlugin (.swift and .kt), ProTeenTabsPlugin.swift
const ProTeenCalendar = registerPlugin("ProTeenCalendar");
const ProTeenHealth = registerPlugin("ProTeenHealth");
const ProTeenTabs = registerPlugin("ProTeenTabs");
const ProTeenLoading = registerPlugin("ProTeenLoading");

const STATE_KEY = "proteen-planner-v1"; // STORAGE_KEY in planner.html
const OFFERS_KEY = "proteen-offers-v1";

async function share(files) {
  // Shared files have to exist on disk first; the cache folder is cleaned up by the system
  const uris = [];
  for (const file of files) {
    const { uri } = await Filesystem.writeFile({
      path: "share/" + file.name, data: file.base64 || file.text, directory: Directory.Cache,
      encoding: file.base64 ? undefined : Encoding.UTF8, recursive: true, // without an encoding, data is base64
    });
    uris.push(uri);
  }
  try {
    await Share.share({ title: "ProTeen", files: uris, dialogTitle: "Share" });
  } catch (e) {
    if (!/cancel/i.test(e.message || "")) throw e; // closing the share sheet isn't an error
  }
}

function button(label, onclick) {
  const node = document.createElement("button");
  node.textContent = label;
  node.onclick = onclick;
  return node;
}

async function importOffers(file) {
  try {
    const offers = readOffers(await file.text());
    await Preferences.set({ key: OFFERS_KEY, value: JSON.stringify(offers) });
    location.reload();
  } catch (e) {
    alert(e.message);
  }
}

function offerControls(hasOffers) {
  const input = document.createElement("input");
  Object.assign(input, { type: "file", accept: ".json,application/json", hidden: true });
  input.onchange = () => { if (input.files[0]) importOffers(input.files[0]); };
  const row = document.createElement("div");
  row.className = "offer-actions";
  row.append(button(hasOffers ? "Replace offers" : "Import offers", () => input.click()), input);
  if (hasOffers) {
    row.append(button("Remove", async () => {
      await Preferences.remove({ key: OFFERS_KEY });
      location.reload();
    }));
    return [row];
  }
  return ["No offers yet. Make discounts.json on your computer, send it to this device, then import it.", row];
}

const ios = Capacitor.getPlatform() === "ios";

window.PROTEEN_APP = {
  share,
  platform: Capacitor.getPlatform(),
  // iPhone: Apple-style sheet for a calendar ("event") or list ("reminder"). Resolves to {id, title} or null.
  choose: ios ? async (type, selected) => {
    const choice = await ProTeenCalendar.choose({ type, selected });
    return choice.id == null ? null : choice;
  } : null,
  // Android: calendars the user can add to, [{id, title, account}]
  calendars: async () => (await ProTeenCalendar.calendars()).calendars,
  // Replaces ProTeen's own events between two dates. events: [{title, notes, start, end}]
  replaceEvents: (from, to, events, calendar) => ProTeenCalendar.replaceEvents({
    from: from.getTime(), to: to.getTime(), calendar,
    events: events.map(e => ({ ...e, start: e.start.getTime(), end: e.end.getTime() })),
  }),
  // iPhone: {items, list} with everything still to buy. Android: {items, week, due} for one week.
  syncShopping: options => ProTeenCalendar.syncShopping(options),
  // Apple Health on iPhone, Health Connect on Android
  healthName: ios ? "Apple Health" : "Health Connect",
  logMeal: ({ at, ...meal }) => ProTeenHealth.logMeal({ ...meal, at: at.getTime() }),
  // Water. Reading gives what other apps saved: [{at, ml, source}]
  logWater: drink => ProTeenHealth.logWater(drink),
  readWater: async (from, to) => (await ProTeenHealth.readWater({ from: from.getTime(), to: to.getTime() })).drinks,
  // Nutrition of a period: [{at, own, key, value}], own if ProTeen saved it. Only asks for access if `ask` is true.
  readNutrition: async (from, to, ask) =>
    (await ProTeenHealth.readNutrition({ from: from.getTime(), to: to.getTime(), ask })).entries,
  openHealth: () => ProTeenHealth.openNutrition(),
  // Apple's Liquid Glass tab bar. show() resolves to false before iOS 26, where the web one stays.
  tabs: ios ? {
    show: async (tabs, onSelect) => {
      await ProTeenTabs.addListener("select", ({ id }) => onSelect(id));
      return (await ProTeenTabs.show({ tabs })).native;
    },
    select: id => { ProTeenTabs.select({ id }).catch(() => {}); },
    hide: hidden => { ProTeenTabs.hide({ hidden }).catch(() => {}); },
  } : null,
  // Shares a week's nutrition as "pdf", "csv" or "txt"
  exportNutrition: (week, format) => window.PROTEEN_APP.share([exportFile(week, format)]),
  offerControls,
  report: nutritionReport,
  storeState: (key, value) => { Preferences.set({ key, value }).catch(() => {}); },
  feedback: kind => {
    if (kind === "tick") {
      Haptics.selectionStart().then(() => Haptics.selectionChanged()).catch(() => {});
      return;
    }
    Haptics.impact({ style: kind === "lift" ? ImpactStyle.Medium : ImpactStyle.Light }).catch(() => {});
  },
};

// Android's back button closes what's open before it leaves the app
if (Capacitor.getPlatform() === "android") {
  App.addListener("backButton", () => {
    const dialog = document.querySelector("dialog[open]");
    if (dialog) dialog.close();
    else if (document.querySelector(".pickbar.show")) document.getElementById("pickCancel").click();
    else App.minimizeApp();
  });
}

function doneLoading() {
  const loading = document.getElementById("loading");
  if (ios) { // the native loading screen is on top of this one
    loading.remove();
    ProTeenLoading.done().catch(() => {});
    return;
  }
  setTimeout(() => {
    loading.classList.add("done");
    setTimeout(() => loading.remove(), 400);
  }, Math.max(0, 1200 - performance.now()));
}

async function start() {
  try {
    // The system may clear web storage when space is low, so restore the plan from native storage
    if (!localStorage.getItem(STATE_KEY)) {
      const { value } = await Preferences.get({ key: STATE_KEY });
      if (value) localStorage.setItem(STATE_KEY, value);
    }
    const { value } = await Preferences.get({ key: OFFERS_KEY });
    if (value) window.PROTEEN_DATA.discounts = JSON.parse(value);
  } catch (e) {
    console.error("Could not restore saved data", e);
  }
  const script = document.createElement("script");
  script.src = "planner.js";
  // Two frames later the plan has been drawn, so the loading screen can go
  script.onload = script.onerror = () => requestAnimationFrame(() => requestAnimationFrame(doneLoading));
  document.body.append(script);
}
start();
