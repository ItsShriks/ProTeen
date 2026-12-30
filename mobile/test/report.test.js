// The in-app report must match the one from scheduler.py, character for character.
import assert from "node:assert";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import test from "node:test";
import { readOffers } from "../src/offers.js";
import { nutritionReport } from "../src/report.js";

const ROOT = fileURLToPath(new URL("../..", import.meta.url));
const python = (code, input) => execFileSync("python3", ["-B", "-c", code], {
  cwd: ROOT, input: input && JSON.stringify(input), encoding: "utf8", env: { ...process.env, PYTHONIOENCODING: "utf8" },
});
const meals = JSON.parse(python("import json, planner; print(json.dumps(planner.load_meals('Meals.csv')))"));
const SLOTS = ["Breakfast", "Lunch", "Snack", "Dinner"];

test("report matches scheduler.py", () => {
  let seed = 7;
  const random = n => (seed = (seed * 48271) % 2147483647) % n;
  const cases = Array.from({ length: 300 }, (_, week) => {
    const plan = [];
    for (let d = 0; d < 7; d++) for (const slot of SLOTS) {
      if (random(4) === 0) continue;
      const date = new Date(Date.UTC(2026, 0, 1 + week * 7 + d)).toISOString().slice(0, 10);
      plan.push({ date, slot, title: meals[random(meals.length)].title });
    }
    const goals = { protein_g: 60 + random(80), kcal: 2000.5, fat_g: 61.5, carbs_g: 250, iron_mg: 18, fiber_g: 25 };
    return { plan, goals };
  });
  const expected = JSON.parse(python(
    "import json, sys, planner\n" +
    "print(json.dumps([planner.save_plan(c['plan'], c['goals'], 'Meals.csv', False)['report'] for c in json.load(sys.stdin)]))",
    cases));
  const byTitle = new Map(meals.map(m => [m.title, m]));
  cases.forEach((c, i) => assert.equal(nutritionReport(c.plan, c.goals, byTitle), expected[i]));
});

test("offers file is checked", () => {
  const good = { offers: [{ store: "A", title: "Paneer", price: 2.49, regularPrice: null }], byIngredient: { Paneer: [0, 9, "x"], Rice: [4] } };
  const result = readOffers(JSON.stringify(good));
  assert.deepEqual(result.byIngredient, { Paneer: [0] });
  assert.equal(result.offers[0].price, 2.49);
  for (const bad of ["nope", "null", "[]", "{}", '{"offers":[],"byIngredient":{}}', '{"offers":{},"byIngredient":{}}']) {
    assert.throws(() => readOffers(bad));
  }
});
