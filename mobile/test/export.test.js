import assert from "node:assert/strict";
import { test } from "node:test";
import { exportFile } from "../src/export.js";

const columns = [["kcal", "Energy", "kcal"], ["protein_g", "Protein", "g"], ["fat_g", "Fat", "g"], ["carbs_g", "Carbs", "g"], ["fiber_g", "Fiber", "g"], ["iron_mg", "Iron", "mg"]]
  .map(([key, label, unit]) => ({ key, label, unit }));
const values = { kcal: 340.5, protein_g: 14, fat_g: 10, carbs_g: 48, fiber_g: 3, iron_mg: 1.25 };
const week = {
  from: "28 Dec 2026", to: "3 Jan 2027", start: "2026-12-28", note: "Values are estimates.", columns,
  goals: [{ label: "Protein", unit: "g", average: 60, eaten: 40, goal: 80 }], more: [{ label: "Vitamin B12", unit: "µg", average: null }],
  days: Array.from({ length: 7 }, (_, i) => ({
    date: "2026-12-" + (28 + i), name: "Day " + i, water: i ? 0 : 1500, planned: values, eaten: i ? null : values,
    meals: ["Breakfast", "Lunch", "Snack", "Dinner"].map(slot => ({ slot, title: i ? "Vegane Maultaschen in Brühe (groß)" : '=Dal, "hot"', eaten: !i, values })),
  })),
};

test("spreadsheet keeps numbers, commas and formulas safe", () => {
  const english = exportFile(week, "csv", ".").text.split("\r\n"), german = exportFile(week, "csv", ",").text.split("\r\n");
  assert.equal(english.length, 1 + 28 + 1 + 1);
  assert.equal(english[1], '2026-12-28,Day 0,Breakfast,"\'=Dal, ""hot""",yes,340.5,14,10,48,3,1.25,');
  assert.ok(german[1].includes(";340,5;14;"));
  assert.ok(english[5].endsWith(",1500"));
});

test("PDF has a correct index and text", () => {
  const file = exportFile(week, "pdf"), pdf = atob(file.base64);
  assert.equal(file.name, "ProTeen-nutrition-2026-12-28.pdf");
  const start = Number(pdf.match(/startxref\n(\d+)/)[1]);
  assert.ok(pdf.startsWith("xref", start));
  [...pdf.slice(start).matchAll(/(\d{10}) 00000 n/g)].forEach(([, at], i) => assert.ok(pdf.startsWith(i + 1 + " 0 obj", Number(at))));
  for (const [, length, body] of pdf.matchAll(/<<\/Length (\d+)>>\nstream\n([\s\S]*?)\nendstream/g)) assert.equal(body.length, Number(length));
  assert.ok(pdf.includes("Br\xfche \\(gro\xdf\\)"));
});

test("text lists eaten and planned meals", () => {
  const { text } = exportFile(week, "txt");
  assert.ok(text.includes("[eaten] Breakfast") && text.includes("[planned] Dinner") && text.includes("Water: 1500 ml") && text.includes("Vitamin B12: planned –"));
});
