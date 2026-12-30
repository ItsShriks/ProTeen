// Same text as write_nutrition_report() in ../scheduler.py.
// test/report.test.js compares the two.

const ROWS = [
  ["Protein:  ", "protein_g", 1, "g  ", "g"],
  ["Calories: ", "kcal", 0, "    ", ""],
  ["Fat:      ", "fat_g", 1, "g  ", "g"],
  ["Carbs:    ", "carbs_g", 1, "g  ", "g"],
  ["Iron:     ", "iron_mg", 1, "mg ", "mg"],
  ["Fiber:    ", "fiber_g", 1, "g  ", "g"],
];
const LINE = "=".repeat(60), THIN = "-".repeat(60);

// toFixed, but exact ties go to the even digit as in Python
function fixed(value, digits) {
  const doubled = value * (digits ? 4 : 2);
  const isTie = Number.isInteger(doubled) && Math.abs(doubled % 2) === 1;
  if (!isTie) return value.toFixed(digits);
  const scale = 10 ** digits, low = Math.floor(value * scale);
  return ((low % 2 === 0 ? low : low + 1) / scale).toFixed(digits);
}

const rows = (totals, goals) => ROWS.map(([label, key, digits, unit, goalUnit]) =>
  "  " + label + fixed(totals[key], digits).padStart(6) + unit +
  "(Goal: " + fixed(goals[key], 0) + goalUnit + ")\n").join("");

const longDate = iso => new Intl.DateTimeFormat("en-US", {
  weekday: "long", month: "long", day: "2-digit", year: "numeric", timeZone: "UTC",
}).format(new Date(iso + "T00:00:00Z"));

/**
 * plan: [{date: "2026-10-19", slot, title}], goals: {protein_g, ...},
 * meals: Map of title -> meal
 */
export function nutritionReport(plan, goals, meals) {
  const zero = () => Object.fromEntries(ROWS.map(r => [r[1], 0]));
  const days = new Map();
  for (const entry of plan) {
    const meal = meals.get(entry.title);
    if (!meal) continue;
    if (!days.has(entry.date)) days.set(entry.date, zero());
    const totals = days.get(entry.date);
    for (const key in totals) totals[key] += meal.nutrition[key] || 0;
  }

  let text = LINE + "\nNUTRITIONAL REPORT\n" + LINE + "\n\nDAILY BREAKDOWN:\n" + THIN + "\n";
  const average = zero();
  for (const date of [...days.keys()].sort()) {
    const totals = days.get(date);
    text += "\n" + longDate(date) + ":\n" + rows(totals, goals);
    for (const key in average) average[key] += totals[key];
  }
  if (days.size) {
    for (const key in average) average[key] /= days.size;
    text += "\n" + LINE + "\nWEEKLY AVERAGES:\n" + THIN + "\n\nAverage over " + days.size + " days:\n" +
      rows(average, goals) + "\n" + LINE + "\n";
  }
  return text;
}
