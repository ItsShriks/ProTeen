// Checks a discounts.json made by ../discounts.py and keeps only what the planner uses.

const text = v => (typeof v === "string" ? v.slice(0, 300) : "");
const price = v => (typeof v === "number" && Number.isFinite(v) ? v : null);

export function readOffers(json) {
  let raw;
  try { raw = JSON.parse(json); } catch (e) { throw new Error("This isn't a discounts.json file."); }
  if (!raw || !Array.isArray(raw.offers) || !raw.byIngredient || typeof raw.byIngredient !== "object") {
    throw new Error("This isn't a discounts.json file.");
  }
  if (!raw.offers.length) throw new Error("This file has no offers in it.");

  const offers = raw.offers.map(o => ({
    store: text(o && o.store), title: text(o && o.title), subtitle: text(o && o.subtitle),
    price: price(o && o.price), regularPrice: price(o && o.regularPrice),
  }));
  const byIngredient = {};
  for (const [name, indices] of Object.entries(raw.byIngredient)) {
    const valid = Array.isArray(indices) ? indices.filter(i => Number.isInteger(i) && i >= 0 && i < offers.length) : [];
    if (valid.length) byIngredient[name] = valid;
  }
  return { validFrom: text(raw.validFrom), validUntil: text(raw.validUntil), offers, byIngredient };
}
