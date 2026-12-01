(function () {
  const esc = (value) => String(value ?? "").replace(/[&<>'"]/g, (char) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", "'": "&#39;", '"': "&quot;" }[char]));
  const money = (value) => `₹${Number(value || 0).toLocaleString("en-IN", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  const number = (value, digits = 1) => Number(value || 0).toLocaleString("en-IN", { maximumFractionDigits: digits });
  const date = (value) => value ? new Date(String(value).replace(" ", "T")).toLocaleString([], { dateStyle: "medium", timeStyle: "short" }) : "—";
  const time = (value) => value ? new Date(String(value).replace(" ", "T")).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "—";
  const shortDate = (value) => value ? new Date(String(value).replace(" ", "T")).toLocaleDateString([], { month: "short", day: "numeric", year: "numeric" }) : "—";
  const status = (value) => `<span class="status-badge status-${String(value || "unknown").toLowerCase().replace(/[^a-z0-9]+/g, "-")}">${esc(String(value || "Unknown").replaceAll("_", " "))}</span>`;
  const empty = (title, copy = "There is nothing to show here yet.") => `<div class="empty-state"><div class="empty-icon">⌁</div><h3>${esc(title)}</h3><p>${esc(copy)}</p></div>`;
  const loading = (label = "Loading live data…") => `<div class="loading-state"><span class="spinner"></span><span>${esc(label)}</span></div>`;
  const notify = (message, kind = "success") => { const region = document.getElementById("toast-region"); const item = document.createElement("div"); item.className = `toast toast-${kind}`; item.innerHTML = `<span>${kind === "success" ? "✓" : "!"}</span><p>${esc(message)}</p>`; region.appendChild(item); setTimeout(() => item.remove(), 4200); };
  const downloadCsv = (filename, rows) => { if (!rows || !rows.length) return notify("There is no data to export", "error"); const headers = [...new Set(rows.flatMap((row) => Object.keys(row)))]; const cell = (value) => `"${String(value ?? "").replaceAll('"', '""')}"`; const csv = [headers.map(cell).join(","), ...rows.map((row) => headers.map((header) => cell(row[header])).join(","))].join("\n"); const blob = new Blob([csv], { type: "text/csv;charset=utf-8" }); const link = document.createElement("a"); link.href = URL.createObjectURL(blob); link.download = filename; link.click(); URL.revokeObjectURL(link.href); };
  const formData = (form) => Object.fromEntries(new FormData(form).entries());
  const query = (params) => { const search = new URLSearchParams(); Object.entries(params).forEach(([key, value]) => { if (value !== undefined && value !== null && value !== "") search.set(key, value); }); return search.toString(); };
  window.UI = { esc, money, number, date, time, shortDate, status, empty, loading, notify, downloadCsv, formData, query };
})();
