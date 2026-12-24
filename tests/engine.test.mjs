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

test("the demo file runs from start to finish", () => {
  const [head, ...rows] = E.parseCsv(E.sampleCsv()), r = E.toOrders(rows, E.guessColumns(head), ...none), t = E.testModel(r.orders);
  assert.ok(E.ratio(E.rate(E.settled(r.orders, "cod")), E.rate(E.settled(r.orders, "prepaid"))).lo > 1);
  assert.ok(t.ok && t.useful, JSON.stringify([t.auc, t.lo]));
  const call = E.toCall(r.orders, t);
  assert.ok(call.length > 10 && call.every((o) => o.status === "open" && o.risk > 0 && o.risk < 1));
});
