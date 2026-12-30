import assert from "node:assert/strict";
import { test } from "node:test";
import { loveNotes, MISSING_YOU, WITH_MEAL } from "../src/notes.js";

test("love notes come before meals and name them", () => {
  const now = new Date(2026, 11, 30, 11, 0), upcoming = [];
  for (let day = 0; day < 7; day++) for (const hour of [6, 11, 17, 20]) {
    upcoming.push({ at: new Date(2026, 11, 30 + day, hour), title: "Dal Rice $&" });
  }
  const notes = loveNotes(upcoming, now), meals = notes.slice(0, -MISSING_YOU.length);
  assert.equal(meals.length, 26); // today's breakfast and lunch are over
  assert.equal(meals[0].at, new Date(2026, 11, 30, 16, 30).getTime());
  assert.equal(meals[2].at, new Date(2026, 11, 31, 8).getTime());
  assert.ok(meals.every(n => (n.title + n.text).includes("Dal Rice $&") && !(n.title + n.text).includes("{meal}")));
  assert.equal(new Set(meals.map(n => n.title)).size, 26); // no repeats within a week
  assert.ok(notes.every((n, i) => !i || n.at > notes[i - 1].at));
  assert.ok(WITH_MEAL.length >= 28);
});
