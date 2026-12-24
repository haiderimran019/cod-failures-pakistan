import assert from "node:assert/strict";
import test from "node:test";
import * as E from "../site/engine.js";

const none = [{}, {}];

test("CSV: quotes, line breaks, BOM, semicolons and blank lines", () => {
  assert.deepEqual(E.parseCsv('\uFEFFa,b\r\n"x, ""y""","1\n2"\r\n\r\n,\r\nlast,row'), [["a", "b"], ['x, "y"', "1\n2"], ["last", "row"]]);
  assert.deepEqual(E.parseCsv("a;b\n1,5;2"), [["a", "b"], ["1,5", "2"]]);
});

test("money in the forms shops export", () => {
  for (const [t, v] of [["Rs. 1,250.00", 1250], ["PKR 1,250", 1250], ["12,50,000", 1250000], ["1250,50", 1250.5], ["(300)", -300], ["-20", -20], ["7", 7], ["Rs. 1,250/-", 1250], ["PKR 1,250 /-", 1250]]) assert.equal(E.number(t), v, t);
  for (const t of ["", "free", null]) assert.ok(Number.isNaN(E.number(t)));
});

test("dates: the column decides whether the day or the month comes first", () => {
  const d = (s) => Date.parse(s) / 864e5;
  assert.equal(E.dayFirst(["03/04/2026", "25/04/2026"]), true);
  assert.equal(E.dayFirst(["03/04/2026", "04/25/2026"]), false);
  assert.equal(E.day("03/04/2026", true), d("2026-04-03"));
  assert.equal(E.day("03/04/2026", false), d("2026-03-04"));
  assert.equal(E.day("2026-04-03 10:22:01 +0500"), d("2026-04-03"));
  assert.equal(E.day("3-Apr-26"), d("2026-04-03"));
  assert.equal(E.day("April 3, 2026"), d("2026-04-03"));
  for (const bad of ["31/02/2026", "soon", ""]) assert.equal(E.day(bad), null);
});

test("statuses from couriers and shop platforms", () => {
  for (const [s, k] of [["Delivered", "delivered"], ["Out for delivery", "open"], ["Undelivered", "returned"], ["RTO", "returned"], ["Return to shipper", "returned"], ["order_refunded", "returned"],
    ["In Transit", "open"], ["complete", "delivered"], ["Cancelled", "ignore"], ["fulfilled", "delivered"], ["unfulfilled", "open"], ["", "ignore"],
    ["out_for_delivery", "open"], ["not_delivered", "returned"], ["RTO_DELIVERED", "returned"], ["Unpaid", "open"], ["Incomplete", "open"], ["payment_failed", "ignore"], ["Delivery failed", "returned"]]) assert.equal(E.guessStatus(s), k, s);
  assert.equal(E.guessPayment("Cash on Delivery (COD)"), "cod");
  for (const w of ["JazzCash", "Jazz Cash", "Easypaisa", "Credit Card"]) assert.equal(E.guessPayment(w), "prepaid", w);
  for (const c of ["Cash", "COD", "cash_on_delivery", "cashondelivery", "cashatdoorstep"]) assert.equal(E.guessPayment(c), "cod", c);
  for (const w of ["Non-COD", "Non COD"]) assert.equal(E.guessPayment(w), "prepaid", w);
});

test("columns are recognised in common exports", () => {
  const names = (h) => Object.fromEntries(Object.entries(E.guessColumns(h)).map(([f, i]) => [f, h[i]]));
  assert.deepEqual(names(["Name", "Email", "Fulfillment Status", "Created at", "Payment Method", "Total"]),
    { order: "Name", value: "Total", payment: "Payment Method", status: "Fulfillment Status", date: "Created at", customer: "Email", category: undefined });
  assert.equal(names(["order_id", "order_value", "payment_method", "outcome", "order_date", "customer_id", "main_category"]).category, "main_category");
});

test("item lines of one order are merged, and unusable rows are counted", () => {
  const rows = [["#1", "500", "COD", "Delivered"], ["#1", "", "", ""], ["#2", "", "COD", "Returned"], ["#3", "90", "Card", "Cancelled"]];
  const r = E.toOrders(rows, { order: 0, value: 1, payment: 2, status: 3, date: -1, customer: -1, category: -1 }, ...none);
  assert.equal(r.orders.length, 1);
  assert.deepEqual([r.lines, r.found, r.noValue], [4, 3, 1]);
});

test("no comparison is made from a handful of orders", () => {
  const some = (n, x) => E.rate(Array.from({ length: n }, (_, i) => ({ status: i < x ? "returned" : "delivered" })));
  assert.equal(E.ratio(some(29, 10), some(500, 50)), null);
  assert.equal(E.ratio(some(500, 100), some(500, 2)), null);
  const r = E.ratio(some(1000, 200), some(1000, 100));
  assert.ok(r.ratio === 2 && r.lo > 1.5 && r.hi < 2.6);
});

test("a customer's result is not used until 30 days after the order", () => {
  const o = (id, d, status) => ({ id, day: d, status, customer: "x", payment: "cod", value: 1, category: "c" });
  const h = E.withHistory([o("a", 0, "returned"), o("b", 29, "delivered"), o("c", 30, "delivered"), o("d", 60, "open")]);
  assert.deepEqual(h.map((x) => [x.known, x.knownReturned]), [[0, 0], [0, 0], [1, 1], [3, 1]]);
  // The order of rows in the file must not matter.
  const back = E.withHistory([o("d", 60, "open"), o("c", 30, "delivered"), o("b", 29, "delivered"), o("a", 0, "returned")]);
  assert.deepEqual(back.map((x) => [x.known, x.knownReturned]), [[3, 1], [1, 1], [0, 0], [0, 0]]);
});

test("the model is refused on noise and accepted on a real pattern", () => {
  const make = (p) => {
    let s = 3; const rnd = () => ((s = (s * 1664525 + 1013904223) >>> 0) / 2 ** 32);
    return Array.from({ length: 3000 }, (_, i) => { const value = 100 + rnd() * 9900; return { id: String(i), day: Math.floor(i / 8), customer: "", payment: "cod", category: "c", value, status: rnd() < p(value) ? "returned" : "delivered" }; });
  };
  assert.equal(E.testModel(make(() => 0.2)).useful, false);
  const byValue = E.testModel(make((v) => v / 15000));
  assert.ok(byValue.lo > 0.5 && byValue.auc <= byValue.valueAuc + 0.02);          // only value matters here, so it adds nothing
  assert.equal(E.testModel(make(() => 0.2).slice(0, 200)).ok, false);
});

// n COD or prepaid orders spread evenly over some days, with an exact number of returns.
const batch = (n, bad, from, days, o = {}) => Array.from({ length: n }, (_, i) => ({ id: "", value: 1, customer: "", category: "a", payment: "cod",
  day: from + Math.floor((i / n) * days), status: Math.floor(((i + 1) * bad) / n) > Math.floor((i * bad) / n) ? "returned" : "delivered", ...o }));
const near = (a, b, d = 5e-4) => assert.ok(Math.abs(a - b) < d, `${a} is not ${b}`);

test("the interval for a difference matches Newcombe's published example", () => {
  const d = E.minus(E.rate(batch(70, 56, 0, 1)), E.rate(batch(80, 48, 0, 1)));      // 56/70 against 48/80
  near(d.rate, 0.2); near(d.lo, 0.0524); near(d.hi, 0.3339);
});

test("a change in what people buy is not mistaken for a change in returns", () => {
  const phones = { category: "phones" }, shoes = { category: "shoes" };
  const orders = [...batch(600, 240, 0, 100, phones), ...batch(200, 20, 0, 100, shoes), ...batch(200, 80, 100, 100, phones), ...batch(600, 60, 100, 100, shoes)];
  const r = E.changeCheck(orders, 100, { wait: 0 });
  assert.ok(r.cod.raw.hi < -0.1);                                 // the plain rates drop from 32.5% to 17.5%
  assert.equal(r.verdict, "unclear"); near(r.cod.diff.rate, 0);
  assert.equal(E.sameMix(batch(50, 5, 0, 1), batch(50, 5, 0, 1)), null);                       // one category
  assert.equal(E.sameMix([...batch(50, 5, 0, 1, phones), ...batch(5, 1, 0, 1, shoes)], batch(50, 5, 0, 1, shoes)), null);   // too few earlier shoes
});

test("orders too recent to have a result are ignored", () => {
  const orders = [...batch(400, 120, 0, 100), ...batch(240, 24, 100, 60), ...batch(120, 0, 160, 30)];      // the last 30 days look perfect
  const r = E.changeCheck(orders, 100);
  assert.deepEqual([r.last, r.until, r.recent, r.cod.after.n, r.cod.after.returned], [189, 159, 120, 240, 24]);
  assert.equal(r.verdict, "fell");
  assert.equal(E.changeCheck(orders, 170).verdict, "early");
  assert.equal(E.changeCheck(orders, 400).verdict, "outside");
  assert.equal(E.changeCheck(orders, 0).verdict, "outside");
  assert.equal(E.changeCheck(orders, null).verdict, "none");
  assert.equal(E.changeCheck(orders, 158).verdict, "little");
});

test("before is the same number of days as after, unless every earlier order is asked for", () => {
  const orders = [...batch(1000, 100, 0, 100), ...batch(300, 90, 100, 30), ...batch(300, 90, 130, 31)];
  const same = E.changeCheck(orders, 130), all = E.changeCheck(orders, 130, { sameLength: false });
  assert.deepEqual([same.from, same.until, same.length], [129, 130, 1]);
  assert.equal(all.from, 0); assert.equal(all.cod.before.n, 1300);
  const wide = E.changeCheck(orders, 130, { wait: 0 });
  assert.equal(wide.cod.before.n, 310); near(wide.cod.diff.rate, 0, 0.02);
});

test("no verdict when prepaid moved the same way, or when the rate often moves that much", () => {
  const cod = [...batch(600, 180, 0, 100), ...batch(600, 90, 100, 100)], pre = { payment: "prepaid" };
  assert.equal(E.changeCheck(cod, 100, { wait: 0 }).verdict, "fell");
  const steady = E.changeCheck([...cod, ...batch(600, 60, 0, 200, pre)], 100, { wait: 0 });
  assert.equal(steady.verdict, "fell"); assert.ok(steady.net.hi < 0);
  const both = E.changeCheck([...cod, ...batch(600, 180, 0, 100, pre), ...batch(600, 90, 100, 100, pre)], 100, { wait: 0 });
  assert.equal(both.move, "fell"); assert.equal(both.verdict, "unsure"); assert.ok(both.doubts.prepaid); near(both.net.rate, 0);
  // Earlier stretches of the same length already moved from 10% to 30%.
  const jumpy = E.changeCheck([...batch(600, 60, -100, 100), ...cod], 100, { wait: 0 });
  assert.equal(jumpy.verdict, "unsure"); assert.ok(jumpy.doubts.swing); near(jumpy.swing, 0.2);
  assert.equal(E.changeCheck([...cod, ...batch(20, 2, 0, 200, pre)], 100, { wait: 0 }).net, null);   // too few prepaid orders
});

test("the demo file runs from start to finish", () => {
  const [head, ...rows] = E.parseCsv(E.sampleCsv()), r = E.toOrders(rows, E.guessColumns(head), ...none), t = E.testModel(r.orders);
  assert.ok(E.ratio(E.rate(E.settled(r.orders, "cod")), E.rate(E.settled(r.orders, "prepaid"))).lo > 1);
  assert.ok(t.ok && t.useful, JSON.stringify([t.auc, t.lo]));
  const call = E.toCall(r.orders, t);
  assert.ok(call.length > 10 && call.every((o) => o.status === "open" && o.risk > 0 && o.risk < 1));
  const change = E.changeCheck(r.orders, E.day(E.DEMO_CHANGE));
  assert.equal(change.verdict, "fell", JSON.stringify(change.cod.diff));
  assert.ok(change.cod.mix && change.net);
});
