// Shared script: navbar, footer, data loading, and the code for each page.
const PAGES = [["index.html", "Home"], ["database.html", "Database"], ["analysis.html", "Analysis"], ["team.html", "Team"]];
const $ = (id) => document.getElementById(id);
const load = (name) => fetch(`data/${name}.json`).then((r) => r.json());
const money = (n) => "₹" + Number(n).toLocaleString("en-IN");
const page = document.body.dataset.page;

// ---------- navbar + footer ----------
$("nav").innerHTML = `
<nav class="bg-slate-900 text-white sticky top-0 z-10">
  <div class="max-w-6xl mx-auto px-4 py-3 flex flex-wrap items-center justify-between gap-2">
    <a href="index.html" class="font-bold text-lg">🍽️ Canteen Management System</a>
    <div class="flex gap-4 text-sm">${PAGES.map(([h, t]) =>
      `<a href="${h}" class="px-2 py-1 rounded ${h === page + ".html" ? "bg-orange-500" : "hover:text-orange-300"}">${t}</a>`).join("")}</div>
  </div>
</nav>`;
$("foot").innerHTML = `<footer class="text-center text-sm text-slate-500 py-6 mt-10 border-t">
  Integrated project: DBMS + EDA + FSD · Canteen Management System · Data: 50,000 orders (Jul–Nov 2026)</footer>`;

// ---------- helpers ----------
function table(cols, rows) {
  return `<div class="overflow-x-auto"><table class="w-full text-sm text-left">
  <thead class="bg-slate-100"><tr>${cols.map((c) => `<th class="px-3 py-2 font-semibold">${c}</th>`).join("")}</tr></thead>
  <tbody>${rows.map((r) => `<tr class="border-t">${r.map((v) => `<td class="px-3 py-2">${v ?? ""}</td>`).join("")}</tr>`).join("")}</tbody>
  </table></div>`;
}
const card = (label, value) => `<div class="bg-white rounded-xl shadow p-4 text-center">
  <div class="text-2xl font-bold text-orange-600">${value}</div><div class="text-xs text-slate-500 mt-1">${label}</div></div>`;
const COLORS = ["#f97316", "#0ea5e9", "#22c55e", "#a855f7", "#eab308", "#ef4444", "#14b8a6", "#64748b"];
function chart(id, type, labels, data, label) {
  const circle = type === "doughnut";
  new Chart($(id), {
    type, data: { labels, datasets: [{ label, data, backgroundColor: circle ? COLORS : COLORS[0], borderColor: COLORS[0], tension: 0.3 }] },
    options: { responsive: true, plugins: { legend: { display: circle } } },
  });
}

// ---------- HOME ----------
async function home() {
  const k = await load("kpis");
  $("kpis").innerHTML = [
    card("Total orders", k.total_orders.toLocaleString("en-IN")), card("Completed orders", k.completed.toLocaleString("en-IN")),
    card("Revenue (completed)", money(k.revenue)), card("Average bill", money(k.avg_order)),
    card("Average rating", k.avg_rating + " / 5"), card("Cancellation rate", (100 * k.cancelled / k.total_orders).toFixed(1) + "%"),
  ].join("");
}

// ---------- DATABASE ----------
async function database() {
  const [menu, inv, queries, er] = await Promise.all([load("menu"), load("inventory"), load("queries"), fetch("data/er.mmd").then((r) => r.text())]);
  // ER diagram (mermaid)
  const pre = $("er"); pre.textContent = er;
  mermaid.initialize({ startOnLoad: false, theme: "neutral" });
  mermaid.run({ nodes: [pre] });
  // menu table with search + category filter
  const cats = [...new Set(menu.map((m) => m.category))];
  $("cat").innerHTML = `<option value="">All categories</option>` + cats.map((c) => `<option>${c}</option>`).join("");
  const drawMenu = () => {
    const s = $("search").value.toLowerCase(), c = $("cat").value;
    const rows = menu.filter((m) => m.item_name.toLowerCase().includes(s) && (!c || m.category === c));
    $("menu").innerHTML = table(["ID", "Item", "Category", "Price", "Type", "Available"], rows.map((m) => [m.menu_id, m.item_name, m.category, "₹" + m.price, m.type, m.available]));
  };
  $("search").oninput = drawMenu; $("cat").onchange = drawMenu; drawMenu();
  // inventory with status badge
  $("inv").innerHTML = table(["Item", "Category", "Closing stock", "Reorder level", "Supplier", "Status"],
    inv.map((i) => [i.item_name, i.category, i.closing_stock, i.reorder_level, i.supplier,
      `<span class="px-2 py-0.5 rounded text-xs ${i.status === "Reorder" ? "bg-red-100 text-red-700" : "bg-green-100 text-green-700"}">${i.status}</span>`]));
  // SQL queries + results
  $("queries").innerHTML = queries.map((q) => `<details class="bg-white rounded-xl shadow mb-3 p-4">
    <summary class="cursor-pointer font-semibold">${q.title}</summary>
    <pre class="bg-slate-900 text-green-300 text-xs p-3 rounded my-3 overflow-x-auto">${q.sql.replace(/</g, "&lt;")}</pre>
    ${table(q.cols, q.rows)}</details>`).join("");
}

// ---------- ANALYSIS ----------
async function analysis() {
  const [monthly, hourly, category, payment, top, ratings, weekday] =
    await Promise.all(["monthly", "hourly", "category", "payment", "top_items", "ratings", "weekday"].map(load));
  const days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
  chart("c_month", "line", monthly.map((m) => m.month), monthly.map((m) => m.revenue), "Revenue (₹)");
  chart("c_hour", "bar", hourly.map((h) => h.hour + ":00"), hourly.map((h) => h.orders), "Orders");
  chart("c_cat", "doughnut", category.map((c) => c.name), category.map((c) => c.revenue), "Revenue");
  chart("c_pay", "doughnut", payment.map((p) => p.name), payment.map((p) => p.orders), "Orders");
  chart("c_top", "bar", top.map((t) => t.name), top.map((t) => t.revenue), "Revenue (₹)");
  chart("c_rate", "bar", ratings.map((r) => r.rating + " ★"), ratings.map((r) => r.n), "Ratings");
  chart("c_day", "bar", weekday.map((w) => days[+w.d]), weekday.map((w) => w.revenue), "Avg daily revenue (₹)");
}

({ home, database, analysis }[page] || (() => {}))();
