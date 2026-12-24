// The calculations behind "Check your own orders". No page code, so the tests can run it in Node.
// Definitions match the SQL and model/return_risk.py. tests/test_engine.py compares the two.

/** CSV text to rows of strings. Handles quotes, line breaks inside quotes, a BOM, and ; or tab separators. */
export function parseCsv(text) {
  text = text.replace(/^\uFEFF/, "");
  const head = text.slice(0, (text.indexOf("\n") + 1 || text.length + 1) - 1);
  const sep = [",", ";", "\t"].sort((a, b) => head.split(b).length - head.split(a).length)[0];
  const rows = [];
  let row = [], cell = "", quoted = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c !== '"') cell += c;
      else if (text[i + 1] === '"') { cell += '"'; i++; } else quoted = false;
    } else if (c === '"' && cell === "") quoted = true;
    else if (c === sep) { row.push(cell); cell = ""; }
    else if (c === "\n" || c === "\r") {
      if (c === "\r" && text[i + 1] === "\n") i++;
      row.push(cell); cell = "";
      if (row.some((x) => x.trim() !== "")) rows.push(row);
      row = [];
    } else cell += c;
  }
  row.push(cell);
  if (row.some((x) => x.trim() !== "")) rows.push(row);
  return rows;
}

const FIELDS = {
  order: [/^(order|increment)[ _-]?(id|no|number|name|#)?$/i, /^name$/i, /order.*(id|no|number)/i, /^id$/i],
  value: [/^(grand|order)[ _-]?(total|value|amount)$/i, /^total([ _-]?(price|amount))?$/i, /^(cod[ _-]?)?amount$/i, /total|value|amount|price/i],
  payment: [/^payment[ _-]?(method|mode|type|group)$/i, /payment|gateway/i],
  status: [/^(delivery|order|shipment|parcel)?[ _-]?status$/i, /^outcome$/i, /fulfil+ment[ _-]?status/i, /status|outcome/i],
  date: [/^(order|created|booking)[ _-]?(date|at|on)?$/i, /date|created/i],
  customer: [/^customer[ _-]?(id|phone|mobile|email)$/i, /phone|mobile|email|customer/i],
  category: [/^(main[ _-]?)?category/i, /categor|product[ _-]?type|vendor/i],
};

/** Best guess at which column holds what. Each column is used once. */
export function guessColumns(header) {
  const names = header.map((h) => h.trim()), used = new Set(), out = {};
  for (const [field, patterns] of Object.entries(FIELDS)) {
    out[field] = -1;
    for (const p of patterns) {
      const i = names.findIndex((n, k) => !used.has(k) && p.test(n));
      if (i >= 0) { out[field] = i; used.add(i); break; }
    }
  }
  return out;
}

const words = (v) => v.replace(/[_-]+/g, " ");

/** JazzCash is a wallet, so "cash" only counts as a word of its own. Couriers also write "Non-COD". */
export const guessPayment = (v) => (!v ? "ignore" : /\bcod\b|\bcash\b|cash ?(on|at) ?d/i.test(words(v).replace(/jazz ?cash|\bnon ?cod\b/gi, "")) ? "cod" : "prepaid");

/** "Out for delivery" is still open and "undelivered" is a return, so the order of these checks matters. */
export function guessStatus(v) {
  if (!v) return "ignore";
  v = words(v);
  // A payment that failed at checkout never became a parcel, so it isn't a return.
  if (/cancel|void|fraud|duplicate|payment (fail|declin)|failed payment/i.test(v)) return "ignore";
  if (/return|refund|\brto\b|refus|reject|undeliver|not deliver|fail/i.test(v)) return "returned";
  if (/out for|pending|process|transit|dispatch|ship|book|confirm|attempt|hold|new|open|unfulfil|partial|unpaid|incomplet|not (paid|complet)/i.test(v)) return "open";
  if (/deliver|complete|fulfil|received|closed|success|paid/i.test(v)) return "delivered";
  return "ignore";
}

export function number(text) {
  const s = String(text ?? "").replace(/[^\d.,()-]/g, "").replace(/^[.,]+|-+$/g, "");      // "Rs. 1,250/-" ends in a dash
  if (!/\d/.test(s)) return NaN;
  const n = Number((/,\d{1,2}$/.test(s) && !s.includes(".") ? s.replace(/,(\d{1,2})$/, ".$1") : s).replace(/[,()]/g, ""));
  return s.startsWith("(") ? -n : n;
}

const DAY = 864e5, MONTHS = "jan feb mar apr may jun jul aug sep oct nov dec".split(" ");
/** Is a date like 03/04/2026 day first? Decided by the whole column. Day first when nothing settles it. */
export const dayFirst = (values) => !values.some((v) => /^\s*\d{1,2}[/.-](1[3-9]|2\d|3[01])[/.-]\d{2,4}/.test(v));
/** Days since 1970, or null. */
export function day(text, dmy = true) {
  const s = String(text ?? "").trim();
  let m, y, mo, d;
  if ((m = s.match(/^(\d{4})[/.-](\d{1,2})[/.-](\d{1,2})/))) [y, mo, d] = [m[1], m[2], m[3]];
  else if ((m = s.match(/^(\d{1,2})[/.-](\d{1,2})[/.-](\d{2,4})/))) [y, mo, d] = dmy ? [m[3], m[2], m[1]] : [m[3], m[1], m[2]];
  else if ((m = s.match(/^(\d{1,2})[ -]([a-z]{3})[a-z]*[ ,-]+(\d{2,4})/i))) [y, mo, d] = [m[3], MONTHS.indexOf(m[2].toLowerCase()) + 1, m[1]];
  else if ((m = s.match(/^([a-z]{3})[a-z]* (\d{1,2}),? (\d{4})/i))) [y, mo, d] = [m[3], MONTHS.indexOf(m[1].toLowerCase()) + 1, m[2]];
  else return null;
  y = +y < 100 ? 2000 + +y : +y;
  const t = Date.UTC(y, mo - 1, d), back = new Date(t);
  return back.getUTCMonth() === mo - 1 && back.getUTCDate() === +d ? t / DAY : null;
}

/** Rows to orders. Exports with one line per item repeat the order number, so those lines are merged. */
export function toOrders(rows, col, paymentMap, statusMap) {
  const get = (r, f) => (col[f] >= 0 ? (r[col[f]] ?? "").trim() : "");
  const merged = new Map();
  rows.forEach((r, i) => {
    const key = get(r, "order") || `row ${i + 2}`, o = merged.get(key);
    if (!o) merged.set(key, Object.fromEntries(Object.keys(col).map((f) => [f, f === "order" ? key : get(r, f)])));
    else for (const f of Object.keys(col)) if (!o[f]) o[f] = get(r, f);
  });
  const list = [...merged.values()], dmy = dayFirst(list.map((o) => o.date));
  let noValue = 0;
  const orders = [];
  for (const o of list) {
    const value = number(o.value), payment = paymentMap[o.payment] ?? guessPayment(o.payment), status = statusMap[o.status] ?? guessStatus(o.status);
    if (payment === "ignore" || status === "ignore") continue;
    if (!(value >= 0)) { noValue++; continue; }
    orders.push({ id: o.order, value, payment, status, day: day(o.date, dmy), customer: o.customer, category: o.category || "Unknown" });
  }
  return { orders, lines: rows.length, found: list.length, noValue, dayFirst: dmy };
}

export const settled = (orders, payment) => orders.filter((o) => o.payment === payment && o.status !== "open");
const returned = (o) => (o.status === "returned" ? 1 : 0), sum = (a, f) => a.reduce((t, x) => t + f(x), 0);
const groupBy = (list, key) => {
  const groups = new Map();
  for (const x of list) { const k = key(x), g = groups.get(k); if (g) g.push(x); else groups.set(k, [x]); }
  return groups;
};

/** Return rate with a 95% Wilson interval. */
export function rate(orders) {
  const n = orders.length, x = sum(orders, returned), z = 1.96;
  if (!n) return { n: 0, returned: 0, rate: NaN, lo: NaN, hi: NaN };
  const p = x / n, mid = (p + z * z / (2 * n)) / (1 + z * z / n), half = z * Math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / (1 + z * z / n);
  return { n, returned: x, rate: p, lo: Math.max(0, mid - half), hi: Math.min(1, mid + half) };
}

/** How many times as often COD orders come back, with a 95% interval. Null when there is too little to compare. */
export function ratio(cod, prepaid) {
  if (cod.n < 30 || prepaid.n < 30 || cod.returned < 5 || prepaid.returned < 5) return null;
  const r = cod.rate / prepaid.rate, se = Math.sqrt(1 / cod.returned - 1 / cod.n + 1 / prepaid.returned - 1 / prepaid.n);
  return { ratio: r, lo: r * Math.exp(-1.96 * se), hi: r * Math.exp(1.96 * se) };
}

/** a minus b, with a 95% interval, for two values that each have one (Newcombe's method). The answer has the
 *  same shape as rate(), so a difference can be compared with another difference. */
export const minus = (a, b) => ({ rate: a.rate - b.rate, lo: a.rate - b.rate - Math.hypot(a.rate - a.lo, b.hi - b.rate), hi: a.rate - b.rate + Math.hypot(a.hi - a.rate, b.rate - b.lo) });

/** What the earlier return rate would have been with the later orders' category mix, as in sql/11. Categories
 *  with fewer than 20 earlier orders are left out of both sides. Null when that leaves under half of the later
 *  orders, or when there is only one category. */
export function sameMix(before, after, min = 20) {
  const then = groupBy(before, (o) => o.category), now = groupBy(after, (o) => o.category);
  const used = [...now].filter(([c]) => then.get(c)?.length >= min), kept = used.flatMap(([, list]) => list), coverage = kept.length / after.length;
  if (new Set([...then.keys(), ...now.keys()]).size < 2 || !(coverage >= 0.5)) return null;
  const parts = used.map(([c, list]) => ({ w: list.length / kept.length, ...rate(then.get(c)) })), p = sum(parts, (r) => r.w * r.rate);
  const margin = (side) => Math.sqrt(sum(parts, (r) => (r.w * (r.rate - r[side])) ** 2));
  return { before: { rate: p, lo: Math.max(0, p - margin("lo")), hi: Math.min(1, p + margin("hi")) }, after: rate(kept), coverage };
}

/** Did the COD return rate move after the shop changed something on day `change`? It is compared with the same
 *  number of days before the change, or with every earlier order.
 *  Orders placed in the last `wait` days of the file are ignored, because many of them can't have a result yet.
 *  Prepaid orders over the same days are the comparison group when there are enough of them.
 *  The verdict is "fell" or "rose" only when the interval, the prepaid orders and the usual swing all allow it.
 *  Return rates move by themselves: verify/pretend_dates.mjs counts the false alarms on dates when nothing changed. */
export function changeCheck(orders, change, { wait = 30, sameLength = true } = {}) {
  const dated = orders.filter((o) => o.day !== null);
  if (!dated.length) return { verdict: "none" };
  const first = dated.reduce((m, o) => Math.min(m, o.day), Infinity), last = dated.reduce((m, o) => Math.max(m, o.day), -Infinity), until = last - wait;
  const recent = dated.filter((o) => o.payment === "cod" && o.day > until).length, info = { first, last, until, recent, undated: orders.length - dated.length };
  if (!Number.isFinite(change)) return { verdict: "none", ...info };
  if (change <= first || change > last) return { verdict: "outside", ...info };
  if (change > until) return { verdict: "early", ...info };
  const length = until - change + 1, from = sameLength ? change - length : first;
  const group = (payment) => {
    const mine = dated.filter((o) => o.payment === payment && o.day >= from && o.day <= until), early = mine.filter((o) => o.day < change), late = mine.filter((o) => o.day >= change);
    const done = (list) => list.filter((o) => o.status !== "open"), a = done(early), b = done(late), before = rate(a), after = rate(b);
    const enough = before.n >= 30 && after.n >= 30 && before.returned + after.returned >= 10, mix = enough ? sameMix(a, b) : null;
    return { before, after, enough, mix, open: late.length - b.length, raw: enough ? minus(after, before) : null, diff: enough ? minus(mix?.after ?? after, mix?.before ?? before) : null };
  };
  const cod = group("cod"), prepaid = group("prepaid"), net = cod.enough && prepaid.enough ? minus(cod.diff, prepaid.diff) : null;
  const call = (d) => (d.hi < 0 ? "fell" : d.lo > 0 ? "rose" : "unclear");
  // How much did the rate move between earlier stretches of the same length, when nothing was changed?
  const settledCod = settled(dated, "cod"), stretches = [];
  for (let end = change; end - length >= first; end -= length) stretches.push(rate(settledCod.filter((o) => o.day >= end - length && o.day < end)));
  const usable = stretches.length > 1 && stretches.every((r) => r.n >= 30), swing = usable ? Math.max(...stretches.slice(1).map((r, i) => Math.abs(r.rate - stretches[i].rate))) : null;
  const move = cod.enough ? call(cod.diff) : "little", moved = move === "fell" || move === "rose";
  const doubts = moved ? { prepaid: !!net && call(net) !== move, swing: swing !== null && Math.abs(cod.raw.rate) <= swing } : {};
  return { ...info, from, length, cod, prepaid, net, swing, move, doubts, verdict: doubts.prepaid || doubts.swing ? "unsure" : move };
}

/** Same formula as sql/09, without the credit for orders bought again. */
export const returnCost = (orders, c) => sum(orders, (o) => (returned(o) ? c.forward + c.back + c.handling + o.value * (c.unsellable + c.margin) : 0));

/** Return rates for groups, largest first. Small groups are folded into one. */
export function byGroup(orders, key, min = 30) {
  const big = [], small = [];
  for (const [name, list] of groupBy(orders, key)) list.length >= min ? big.push({ name, ...rate(list), value: sum(list, (o) => o.value) }) : small.push(...list);
  big.sort((a, b) => b.n - a.n);
  if (small.length) big.push({ name: "Smaller groups", ...rate(small), value: sum(small, (o) => o.value) });
  return big;
}

/** Five equal-sized groups by order value, using this shop's own prices. */
export function valueBands(orders) {
  const v = orders.map((o) => o.value).sort((a, b) => a - b), cut = [...new Set([0.2, 0.4, 0.6, 0.8].map((q) => v[Math.floor(q * v.length)]))];
  const band = (x) => cut.filter((c) => x >= c).length;
  return cut.concat(Infinity).map((hi, i) => ({ from: i ? cut[i - 1] : 0, to: hi, ...rate(orders.filter((o) => band(o.value) === i)) })).filter((b) => b.n);
}

/** What asking the riskiest share of COD orders to prepay would have done. Same as policy() in model/return_risk.py. */
export function policy(orders, score, share, c) {
  const order = orders.map((_, i) => i).sort((a, b) => score[b] - score[a] || a - b);
  const flagged = order.slice(0, Math.round(share * orders.length)).map((i) => orders[i]);
  const bad = flagged.filter(returned), good = flagged.filter((o) => !returned(o)), all = orders.filter(returned), v = (a) => sum(a, (o) => o.value);
  const saved = bad.length * (c.forward + c.back + c.handling) + v(bad) * c.unsellable, atRisk = v(good) * c.margin;
  return { flagged: flagged.length, smallest: flagged.length ? Math.min(...flagged.map((o) => o.value)) : NaN, rate: bad.length / flagged.length,
    returnsCaught: bad.length / all.length, valueCaught: v(bad) / v(all), saved, atRisk, breakEven: atRisk > 0 ? Math.min(saved / atRisk, 1) : 1 };
}

/** Area under the ROC curve: how often a returned order scores above a delivered one. 0.5 is a coin flip. */
export function auc(score, y) {
  const idx = score.map((_, i) => i).sort((a, b) => score[a] - score[b]);
  let rankSum = 0, pos = 0;
  for (let i = 0; i < idx.length;) {
    let j = i;
    while (j < idx.length && score[idx[j]] === score[idx[i]]) j++;
    for (let k = i; k < j; k++) if (y[idx[k]]) { rankSum += (i + j + 1) / 2; pos++; }
    i = j;
  }
  const neg = y.length - pos;
  return pos && neg ? (rankSum - pos * (pos + 1) / 2) / (pos * neg) : NaN;
}

function aucInterval(score, y, n = 200) {
  let seed = 42;
  const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 32), out = [];
  for (let b = 0; b < n; b++) {
    const pick = y.map(() => Math.floor(rnd() * y.length));
    out.push(auc(pick.map((i) => score[i]), pick.map((i) => y[i])));
  }
  out.sort((a, b) => a - b);
  return [out[Math.floor(n * 0.025)], out[Math.floor(n * 0.975)]];
}

/** What the shop could know when each order was placed. A result only counts 30 days after its order,
 *  because exports rarely say when a parcel came back. */
export function withHistory(orders) {
  const past = groupBy(settled(orders, "cod").filter((o) => o.customer && o.day !== null), (o) => o.customer);
  for (const list of past.values()) {
    list.sort((a, b) => a.day - b.day);
    let bad = 0;
    list.returns = [0, ...list.map((o) => (bad += returned(o)))];      // returns among the first k orders
  }
  return orders.map((o) => {
    const list = past.get(o.customer);
    let known = 0;
    if (list && o.day !== null) for (let end = list.length; known < end;) { const m = (known + end) >> 1; if (o.day - list[m].day >= 30) known = m + 1; else end = m; }
    const bad = known ? list.returns[known] : 0;
    // Shrunk towards 25%: one return in one order is weaker evidence than ten in ten.
    return { ...o, known, knownReturned: bad, share: (bad + 1) / (known + 4) };
  });
}

/** Logistic regression with the same penalty as scikit-learn's default, solved with Newton's method. */
export function fitLogistic(X, y, C = 1) {
  const p = X[0].length + 1, w = new Array(p).fill(0);
  for (let it = 0; it < 50; it++) {
    const g = new Array(p).fill(0), H = Array.from({ length: p }, () => new Array(p).fill(0));
    for (let i = 0; i < X.length; i++) {
      const x = [1, ...X[i]], q = 1 / (1 + Math.exp(-sum(x.map((v, k) => v * w[k]), (v) => v))), s = q * (1 - q);
      for (let a = 0; a < p; a++) {
        if (!x[a]) continue;
        g[a] += C * (q - y[i]) * x[a];
        for (let b = 0; b <= a; b++) H[a][b] += C * s * x[a] * x[b];
      }
    }
    for (let a = 0; a < p; a++) {
      for (let b = 0; b < a; b++) H[b][a] = H[a][b];
      H[a][a] += a ? 1 : 1e-9;
      if (a) g[a] += w[a];
    }
    const step = solve(H, g);
    step.forEach((v, k) => (w[k] -= v));
    if (Math.max(...step.map(Math.abs)) < 1e-8) break;
  }
  return w;
}

function solve(A, b) {
  const n = b.length, M = A.map((r, i) => [...r, b[i]]);
  for (let i = 0; i < n; i++) {
    const p = M.reduce((best, r, k) => (k >= i && Math.abs(r[i]) > Math.abs(M[best][i]) ? k : best), i);
    [M[i], M[p]] = [M[p], M[i]];
    for (let r = i + 1; r < n; r++) {
      const f = M[r][i] / M[i][i];
      if (f) for (let c = i; c <= n; c++) M[r][c] -= f * M[i][c];
    }
  }
  const x = new Array(n).fill(0);
  for (let i = n - 1; i >= 0; i--) x[i] = (M[i][n] - sum(x.map((v, k) => (k > i ? v * M[i][k] : 0)), (v) => v)) / M[i][i];
  return x;
}

/** Learns which COD orders come back from order value, category and the customer's known history. */
export function trainModel(train) {
  const nums = (o) => [Math.log1p(o.value), o.share, o.known > 0 ? 1 : 0], rows = train.map(nums), n = train.length;
  const mean = rows[0].map((_, k) => sum(rows, (r) => r[k]) / n), sd = mean.map((m, k) => Math.sqrt(sum(rows, (r) => (r[k] - m) ** 2) / n) || 1);
  const count = new Map();
  for (const o of train) count.set(o.category, (count.get(o.category) ?? 0) + 1);
  const cats = [...count].filter(([, k]) => k >= 30).map(([c]) => c).sort();
  const features = (o) => [...nums(o).map((v, k) => (v - mean[k]) / sd[k]), ...cats.map((c) => (o.category === c ? 1 : 0))];
  const w = fitLogistic(train.map(features), train.map(returned));
  return { w, cats, score: (o) => 1 / (1 + Math.exp(-(w[0] + sum(features(o).map((v, k) => v * w[k + 1]), (v) => v)))) };
}

/** Trains on the older COD orders and tests on the newest quarter. Orders placed in the 30 days before the
 *  test starts are left out, because their results might not have been known yet. */
export function testModel(orders) {
  const all = withHistory(orders).filter((o) => o.payment === "cod" && o.day !== null), done = all.filter((o) => o.status !== "open").sort((a, b) => a.day - b.day);
  const start = done[Math.floor(done.length * 0.75)]?.day, train = done.filter((o) => o.day < start - 30), test = done.filter((o) => o.day >= start);
  if (train.length < 300 || sum(train, returned) < 30 || sum(test, returned) < 20 || sum(test, (o) => 1 - returned(o)) < 20)
    return { ok: false, train: train.length, test: test.length };
  const y = test.map(returned), model = trainModel(train), score = test.map(model.score), value = test.map((o) => o.value);
  const [lo, hi] = aucInterval(score, y), valueAuc = auc(value, y), area = auc(score, y);
  // Worth using only if it is clearly better than chance and better than sorting by price.
  return { ok: true, train: train.length, test: test.length, testOrders: test, score, auc: area, lo, hi, valueAuc, useful: lo > 0.5 && area > valueAuc, model };
}

/** Open COD orders, riskiest first: by the model if it proved itself, otherwise by value. */
export function toCall(orders, tested) {
  const list = withHistory(orders).filter((o) => o.payment === "cod" && o.status === "open");
  if (!tested.ok || !tested.useful) return list.sort((a, b) => b.value - a.value);
  const model = trainModel(withHistory(settled(orders, "cod").filter((o) => o.day !== null)));
  return list.map((o) => ({ ...o, risk: model.score(o) })).sort((a, b) => b.risk * b.value - a.risk * a.value);
}

/** Made-up orders for the demo button. COD returns are made to fall from DEMO_CHANGE on, so there is a change to find. */
export const DEMO_CHANGE = "2026-07-20";
export function sampleCsv(n = 2400) {
  let seed = 7;
  const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 32), pick = (a) => a[Math.floor(rnd() * a.length)];
  const cats = { "Mobile phones": [32000, 0.3], Clothing: [2800, 0.17], Shoes: [4200, 0.2], Beauty: [1500, 0.12], "Home and kitchen": [3500, 0.14] };
  const names = Object.keys(cats), start = Date.UTC(2026, 0, 1), out = ["Order ID,Order Date,Customer Phone,Category,Payment Method,Order Total,Status"];
  for (let i = 0; i < n; i++) {
    const c = pick(names), [price, risk] = cats[c], cod = rnd() < 0.72, who = Math.floor(rnd() * n * 0.15), value = Math.round((price * (0.4 + 1.6 * rnd() ** 2)) / 50) * 50;
    const placed = start / DAY + Math.floor((i / n) * 330), effect = cod ? (placed >= day(DEMO_CHANGE) ? 0.55 : 1) : 0.4;
    const p = (risk + (who % 5 === 0 ? 0.4 : 0) + (value > 1.4 * price ? 0.1 : 0)) * effect, late = i > n * 0.98;
    const status = rnd() < 0.06 ? "Cancelled" : late ? pick(["In transit", "Booked"]) : rnd() < p ? "Returned" : "Delivered";
    out.push([10001 + i, new Date(placed * DAY).toISOString().slice(0, 10), `0300-${String(1000000 + who)}`, c, cod ? "COD" : pick(["Card", "Easypaisa", "JazzCash"]), value, status].join(","));
  }
  return out.join("\n");
}
