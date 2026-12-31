// The nutrition of a week as a file for a nutrition or fitness advisor: PDF, CSV or text.
// week: {from, to (texts), start: "2026-12-28", note, goals: [{label, unit, average, eaten, goal}], more: [{label, unit, average}],
//        columns: [{key, label, unit}], days: [{date, name, water, planned: {key: value}, eaten: {...} or null,
//        meals: [{slot, title, eaten, values: {key: value}}]}]}

export function exportFile(week, format, decimal = (1.5).toLocaleString().charAt(1)) {
  const name = "ProTeen-nutrition-" + week.start;
  if (format === "csv") return { name: name + ".csv", text: csv(week, decimal) };
  if (format === "txt") return { name: name + ".txt", text: text(week) };
  return { name: name + ".pdf", base64: btoa(pdf(week)) };
}

const show = v => v == null ? "–" : String(Math.abs(v) < 10 ? Math.round(v * 10) / 10 : Math.round(v));

// Countries that write 1,5 have spreadsheets that expect semicolons between the columns
function csv(week, decimal) {
  const separator = decimal === "," ? ";" : ",";
  const cell = v => {
    if (v == null) return "";
    if (typeof v === "number") return String(Math.round(v * 100) / 100).replace(".", decimal);
    const safe = /^[=+\-@\t\r]/.test(v) ? "'" + v : v; // never run as a formula
    return /[",;\n]/.test(safe) ? '"' + safe.replace(/"/g, '""') + '"' : safe;
  };
  const rows = [["Date", "Day", "Mealtime", "Meal", "Eaten", ...week.columns.map(c => c.label + " (" + c.unit + ")"), "Water (ml)"]];
  for (const day of week.days) {
    for (const m of day.meals) rows.push([day.date, day.name, m.slot, m.title, m.eaten ? "yes" : "no", ...week.columns.map(c => m.values[c.key]), null]);
    if (day.water) rows.push([day.date, day.name, "Water", "", "", ...week.columns.map(() => null), day.water]);
  }
  return "\uFEFF" + rows.map(r => r.map(cell).join(separator)).join("\r\n") + "\r\n";
}

function text(week) {
  const main = week.columns.slice(0, 6), line = values => main.map(c => c.label + " " + show(values[c.key]) + " " + c.unit).join(", ");
  const out = ["NUTRITION REPORT", week.from + " to " + week.to, "", "DAILY AVERAGE"];
  for (const g of week.goals) {
    out.push(g.label + ": planned " + show(g.average) + " " + g.unit + (g.eaten == null ? "" : ", eaten " + show(g.eaten) + " " + g.unit) + ", goal " + show(g.goal) + " " + g.unit);
  }
  for (const n of week.more) out.push(n.label + ": planned " + show(n.average) + " " + n.unit);
  for (const day of week.days) {
    out.push("", day.name.toUpperCase());
    for (const m of day.meals) out.push((m.eaten ? "[eaten] " : "[planned] ") + m.slot + ": " + m.title, "  " + line(m.values));
    if (day.meals.length) out.push("Planned: " + line(day.planned));
    if (day.eaten) out.push("Eaten: " + line(day.eaten));
    if (day.water) out.push("Water: " + day.water + " ml");
  }
  return out.concat("", week.note, "").join("\n");
}

// ----------------------------------------------------------------
// PDF, A4, with the fonts every PDF reader has
// ----------------------------------------------------------------

const WIDTHS = [278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278, 556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556,
  1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556,
  333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556, 556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584];
const SPECIAL = { "€": 128, "…": 133, "‘": 145, "’": 146, "“": 147, "”": 148, "•": 149, "–": 150, "—": 151 };
// One byte per character, as the PDF's fonts expect
const encode = s => [...s.normalize("NFC")].map(ch => {
  const code = SPECIAL[ch] || ch.codePointAt(0);
  return code < 32 ? " " : code < 256 ? String.fromCharCode(code) : "?";
}).join("");
const width = (s, size, bold) => [...s].reduce((sum, ch) => sum + (WIDTHS[ch.charCodeAt(0) - 32] || 556), 0) * size / 1000 * (bold ? 1.07 : 1);

function pdf(week) {
  const W = 595, H = 842, M = 44, GREEN = ".18 .48 .31", GREY = ".42 .45 .43", BLACK = ".1 .12 .11";
  const pages = [];
  let ops, y;
  const newPage = () => { ops = []; pages.push(ops); y = H - M; };
  const need = height => { if (y - height < M + 20) newPage(); };
  const write = (value, x, at, { size = 9, bold, color = BLACK, right, max } = {}) => {
    let s = encode(String(value));
    if (max && width(s, size, bold) > max) {
      while (s && width(s + "\x85", size, bold) > max) s = s.slice(0, -1);
      s = s.trimEnd() + "\x85";
    }
    if (right) x -= width(s, size, bold);
    ops.push(`BT /F${bold ? 2 : 1} ${size} Tf ${color} rg ${x.toFixed(1)} ${at.toFixed(1)} Td (${s.replace(/[\\()]/g, "\\$&")}) Tj ET`);
  };
  const box = (x, at, w, h, color) => ops.push(`${color} rg ${x} ${at.toFixed(1)} ${w} ${h} re f`);
  const heading = value => { need(60); y -= 26; write(value, M, y, { size: 13, bold: true, color: GREEN }); y -= 8; };
  // columns: [{label, x, right, max}], rows: [{cells, bold, color, keep: rows to keep on one page}]
  const table = (columns, rows) => {
    const head = () => {
      y -= 14;
      columns.forEach(c => write(c.label, c.x, y, { size: 8, color: GREY, right: c.right }));
      y -= 5; box(M, y, W - 2 * M, .7, GREY);
    };
    need(40); head();
    for (const row of rows) {
      if (y - 16 * (row.keep || 1) < M + 20) { newPage(); head(); }
      y -= 13;
      if (row.bold) box(M, y - 4, W - 2 * M, 14, ".93 .97 .94");
      row.cells.forEach((v, i) => v !== "" && write(v, columns[i].x, y, { bold: row.bold, color: row.color, right: columns[i].right, max: columns[i].max }));
      y -= 3;
    }
  };

  newPage();
  y -= 16; write("Nutrition report", M, y, { size: 22, bold: true });
  y -= 18; write(week.from + " \u2013 " + week.to, M, y, { size: 11, color: GREY });
  write("ProTeen", W - M, y, { size: 11, bold: true, color: GREEN, right: true });
  y -= 14; write(week.note, M, y, { size: 8, color: GREY, max: W - 2 * M });

  heading("Daily average");
  const some = week.goals.some(g => g.eaten != null);
  table([{ label: "Nutrient", x: M }, { label: "Planned", x: 260, right: true }, { label: some ? "Eaten" : "", x: 350, right: true },
    { label: "Goal", x: 440, right: true }, { label: "Planned of goal", x: W - M, right: true }],
  week.goals.map(g => ({ cells: [g.label, show(g.average) + " " + g.unit, g.eaten == null ? "" : show(g.eaten) + " " + g.unit,
    g.goal ? show(g.goal) + " " + g.unit : "–", g.goal ? Math.round(g.average / g.goal * 100) + " %" : "–"] }))
    .concat(week.more.map(n => ({ color: GREY, cells: [n.label, show(n.average) + " " + n.unit, "", "", ""] }))));

  const main = week.columns.slice(0, 6), numbers = main.map((c, i) => ({ label: c.label + " " + c.unit, x: 321 + i * 46, right: true }));
  const cells = values => main.map(c => show(values[c.key]));
  heading("Each day");
  const dayRows = week.days.flatMap(day => [
    ...(day.meals.length ? [{ cells: [day.name, "Planned", ...cells(day.planned)] }] : []),
    ...(day.eaten ? [{ cells: [day.meals.length ? "" : day.name, "Eaten", ...cells(day.eaten)] }] : []),
    ...(day.water ? [{ cells: [day.meals.length ? "" : day.name, "Water " + day.water + " ml", "", "", "", "", "", ""] }] : []),
  ]);
  table([{ label: "Day", x: M, max: 120 }, { label: "", x: 170, max: 110 }, ...numbers], dayRows);

  if (week.days.some(d => d.meals.length)) {
    heading("Meals");
    table([{ label: "Mealtime", x: M }, { label: "Meal", x: 104, max: 170 }, ...numbers], week.days.filter(d => d.meals.length).flatMap(day => [
      { bold: true, keep: day.meals.length + 1, cells: [day.name] },
      ...day.meals.map(m => ({ color: m.eaten ? BLACK : GREY, cells: [m.slot, (m.eaten ? "Eaten: " : "") + m.title, ...cells(m.values)] })),
    ]));
  }
  pages.forEach((page, i) => { ops = page; write("Page " + (i + 1) + " of " + pages.length, W - M, 28, { size: 8, color: GREY, right: true }); });

  const objects = ["<</Type/Catalog/Pages 2 0 R>>",
    `<</Type/Pages/Count ${pages.length}/Kids[${pages.map((_, i) => 6 + i * 2 + " 0 R").join(" ")}]>>`,
    "<</Type/Font/Subtype/Type1/BaseFont/Helvetica/Encoding/WinAnsiEncoding>>",
    "<</Type/Font/Subtype/Type1/BaseFont/Helvetica-Bold/Encoding/WinAnsiEncoding>>",
    "<</Title(Nutrition report)/Creator(ProTeen)>>"];
  for (const page of pages) {
    const content = page.join("\n");
    objects.push(`<</Type/Page/Parent 2 0 R/MediaBox[0 0 ${W} ${H}]/Resources<</Font<</F1 3 0 R/F2 4 0 R>>>>/Contents ${objects.length + 2} 0 R>>`,
      `<</Length ${content.length}>>\nstream\n${content}\nendstream`);
  }
  let file = "%PDF-1.4\n";
  const at = objects.map((o, i) => { const start = file.length; file += `${i + 1} 0 obj\n${o}\nendobj\n`; return start; });
  const xref = file.length;
  file += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n` + at.map(a => String(a).padStart(10, "0") + " 00000 n \n").join("");
  return file + `trailer\n<</Size ${objects.length + 1}/Root 1 0 R/Info 5 0 R>>\nstartxref\n${xref}\n%%EOF\n`;
}
