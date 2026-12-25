// How often does "Did your change work?" see a change on dates when the shop changed nothing we know of?
// Runs changeCheck() from site/engine.js on the study's own orders, for pretend change dates every 15 days,
// comparing 60 days after each date with the time before it. Once on all orders, and on 20 random 2% samples,
// which are closer to the size of a small shop.
//
// Input : data/clean/clean_orders.csv (written by run_all.sh)
// Output: dashboard/data/pretend_dates.csv
// Usage : node verify/pretend_dates.mjs
import { readFileSync, writeFileSync } from "node:fs";
import { changeCheck, day, parseCsv } from "../site/engine.js";

const STATUS = { Delivered: "delivered", "Returned/refunded": "returned", Open: "open" };
const [head, ...rows] = parseCsv(readFileSync("data/clean/clean_orders.csv", "utf8"));
const at = (name) => head.indexOf(name), [DATE, PAY, OUTCOME, CATEGORY] = ["order_date", "payment_type", "outcome", "main_category"].map(at);
const orders = rows.filter((r) => r[PAY] !== "Internal" && STATUS[r[OUTCOME]]).map((r) => ({ day: day(r[DATE]), payment: r[PAY] === "COD" ? "cod" : "prepaid", status: STATUS[r[OUTCOME]], category: r[CATEGORY] }));
const first = orders.reduce((m, o) => Math.min(m, o.day), Infinity), last = orders.reduce((m, o) => Math.max(m, o.day), -Infinity);

let seed = 1;
const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 32);
const out = [["orders", "compared_with", "dates_checked", "cod_interval_alone", "after_all_checks"]];
for (const [label, share, draws] of [["all", 1, 1], ["2% samples", 0.02, 20]])
  for (const sameLength of [true, false]) {
    let checked = 0, alone = 0, all = 0;
    for (let d = 0; d < draws; d++) {
      const some = share === 1 ? orders : orders.filter(() => rnd() < share);
      for (let change = first + 180; change + 89 <= last; change += 15) {
        const r = changeCheck(some.filter((o) => o.day <= change + 89), change, { sameLength });
        if (!r.cod?.enough) continue;
        checked++; alone += r.move !== "unclear"; all += r.verdict === "fell" || r.verdict === "rose";
      }
    }
    out.push([label, sameLength ? "same number of days before" : "all earlier orders", checked, (alone / checked).toFixed(3), (all / checked).toFixed(3)]);
  }
writeFileSync("dashboard/data/pretend_dates.csv", out.map((r) => r.join(",")).join("\n") + "\n");
console.log(out.map((r) => r.join("  ")).join("\n"));
