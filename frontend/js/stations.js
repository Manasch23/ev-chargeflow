(function () {
  const defaultStart = "2026-09-23T08:00";
  const defaultEnd = "2026-09-23T09:00";
  let stationMap;

  const connectorOptions = (includeAll = true) => `${includeAll ? '<option value="">All connectors</option>' : ""}<option>CCS2</option><option>Type2</option><option>CHAdeMO</option><option>CNG</option>`;
  const isCng = (station) => /cng/i.test(`${station.station_type || ""} ${station.connector_type || ""} ${station.station_name || ""}`);
  const tariffUnit = (connectorType) => connectorType === "CNG" ? "/unit" : "/kWh";
  const hasCoordinates = (station) => Number.isFinite(Number(station.latitude)) && Number.isFinite(Number(station.longitude));

  const stationCard = (station) => {
    const location = hasCoordinates(station) ? `${Number(station.latitude).toFixed(3)}°, ${Number(station.longitude).toFixed(3)}°` : "Coordinates unavailable";
    return `<article class="station-card"><div class="station-card-top"><div class="station-symbol">${isCng(station) ? "CNG" : "EV"}</div>${UI.status(station.operating_status)}</div><h3>${UI.esc(station.station_name)}</h3><p>${UI.esc(station.city)}${station.state_region ? ` &middot; ${UI.esc(station.state_region)}` : ""}</p><div class="station-meta"><span>Station #${station.station_id}</span><span>${location}</span></div><button class="button button-secondary button-wide" data-points="${station.station_id}">View charging points <span>&rarr;</span></button></article>`;
  };

  const pointRows = (points) => points.length ? `<div class="table-scroll"><table><thead><tr><th>Point</th><th>Connector</th><th>Power / service</th><th>Status</th><th>Tariff</th></tr></thead><tbody>${points.map((point) => `<tr><td><strong class="mono">${UI.esc(point.point_code)}</strong><small class="table-sub">#${point.charging_point_id}</small></td><td>${UI.esc(point.connector_type)}</td><td>${point.connector_type === "CNG" ? "CNG dispenser" : `${UI.number(point.power_kw, 0)} kW`}</td><td>${UI.status(point.point_status)}</td><td>${point.price_per_kwh !== undefined ? `${UI.money(point.price_per_kwh)}${tariffUnit(point.connector_type)}<small class="table-sub">+ ${UI.money(point.session_fee)} fee</small>` : "&mdash;"}</td></tr>`).join("")}</tbody></table></div>` : UI.empty("No charging points match", "Try another connector or point status filter.");

  function renderMap(stations) {
    const node = document.getElementById("station-map");
    if (!node) return;
    if (stationMap) {
      stationMap.remove();
      stationMap = null;
    }
    const located = stations.filter(hasCoordinates);
    if (!window.L) {
      node.innerHTML = UI.empty("Map unavailable", "Leaflet could not be loaded. Station cards remain available below.");
      return;
    }
    if (!located.length) {
      node.innerHTML = UI.empty("No mapped stations", "Add latitude and longitude values to display this network on a map.");
      return;
    }

    node.innerHTML = "";
    stationMap = window.L.map(node, { scrollWheelZoom: false });
    window.L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
    }).addTo(stationMap);

    const bounds = [];
    located.forEach((station) => {
      const latLng = [Number(station.latitude), Number(station.longitude)];
      const color = isCng(station) ? "#ffbd73" : "#52d6c2";
      const marker = window.L.circleMarker(latLng, {
        radius: 9,
        color,
        fillColor: color,
        fillOpacity: 0.85,
        weight: 2
      }).addTo(stationMap);
      marker.bindPopup(`<strong>${UI.esc(station.station_name)}</strong><br><span>${UI.esc(station.city)}</span><br><span>${UI.esc(station.address_line1)}</span><br><small>Station type: ${isCng(station) ? "CNG station" : "EV charging station"}</small>`);
      bounds.push(latLng);
    });

    stationMap.fitBounds(bounds, { padding: [28, 28], maxZoom: 10 });
    window.setTimeout(() => stationMap?.invalidateSize(), 0);
  }

  function availabilityMarkup() {
    return `<section class="panel availability-panel"><div class="panel-head"><div><p class="eyebrow">INTERVAL SEARCH</p><h3>Check live availability</h3><p class="panel-description">Availability uses the same reservation and maintenance overlap rules as the database.</p></div><span class="soft-badge">UTC timestamps</span></div><form id="availability-form" class="inline-form"><label>Station<select name="station_id" id="availability-station" required></select></label><label>Connector<select name="connector_type">${connectorOptions()}</select></label><label>Start<input name="start_at" type="datetime-local" value="${defaultStart}" required></label><label>End<input name="end_at" type="datetime-local" value="${defaultEnd}" required></label><button class="button button-primary" type="submit">Find open points <span>&rarr;</span></button></form><div id="availability-result" class="result-area"></div></section>`;
  }

  async function render() {
    const content = document.getElementById("page-content");
    content.innerHTML = UI.loading("Loading charging network...");
    const stations = await apiGet("/stations");
    content.innerHTML = `<div class="page-head"><div><p class="eyebrow">NETWORK DIRECTORY</p><h2>Charging stations</h2><p class="page-description">Explore EV charging hubs, CNG mobility stations, connector mix, and live point availability.</p></div><button class="button button-primary" data-page-link="smart-slot">Find a smart slot <span>&rarr;</span></button></div><section class="panel station-map-panel"><div class="panel-head"><div><p class="eyebrow">NETWORK MAP</p><h3>Stations near you</h3><p class="panel-description">Green markers indicate EV charging hubs; amber markers indicate CNG stations.</p></div><span class="soft-badge">OpenStreetMap</span></div><div id="station-map" class="station-map" aria-label="Charging station map"></div></section><div class="station-grid">${stations.map(stationCard).join("") || UI.empty("No stations found")}</div>${availabilityMarkup()}<section id="points-panel" class="panel hidden"></section>`;
    document.getElementById("availability-station").innerHTML = stations.map((station) => `<option value="${station.station_id}">${UI.esc(station.station_name)}</option>`).join("");
    renderMap(stations);
    bind();
  }

  function bind() {
    document.querySelectorAll("[data-points]").forEach((button) => button.addEventListener("click", () => loadPoints(button.dataset.points, button)));
    document.querySelectorAll("[data-page-link]").forEach((button) => button.addEventListener("click", () => navigateTo(button.dataset.pageLink)));
    document.getElementById("availability-form").addEventListener("submit", async (event) => {
      event.preventDefault();
      const result = document.getElementById("availability-result");
      result.innerHTML = UI.loading("Checking open points...");
      const data = UI.formData(event.currentTarget);
      try {
        const params = UI.query({ start_at: data.start_at, end_at: data.end_at, connector_type: data.connector_type });
        const rows = await apiGet(`/stations/${data.station_id}/availability?${params}`);
        result.innerHTML = rows.length ? `<div class="result-header"><strong>${rows.length} point${rows.length === 1 ? "" : "s"} available</strong><span>${UI.shortDate(data.start_at)}</span></div>${pointRows(rows)}` : UI.empty("No points available", "Try a different interval or connector type.");
      } catch (error) {
        result.innerHTML = UI.empty("Availability unavailable", error.message);
      }
    });
  }

  async function loadPoints(stationId, trigger) {
    const panel = document.getElementById("points-panel");
    panel.classList.remove("hidden");
    panel.innerHTML = UI.loading("Loading charging points...");
    document.querySelectorAll("[data-points]").forEach((button) => button.classList.remove("selected"));
    trigger?.classList.add("selected");
    try {
      const station = await apiGet(`/stations/${stationId}`);
      const points = await apiGet(`/stations/${stationId}/charging-points`);
      panel.innerHTML = `<div class="panel-head"><div><p class="eyebrow">POINT INVENTORY</p><h3>${UI.esc(station.station_name)}</h3><p class="panel-description">${UI.esc(station.address_line1)}, ${UI.esc(station.city)}</p></div><div class="filter-row"><select id="point-connector-filter">${connectorOptions()}</select><select id="point-status-filter"><option value="">All statuses</option><option>available</option><option>offline</option><option>maintenance</option></select></div></div><div id="point-table">${pointRows(points)}</div>`;
      const filter = () => {
        const connector = document.getElementById("point-connector-filter").value;
        const pointStatus = document.getElementById("point-status-filter").value;
        const filtered = points.filter((point) => (!connector || point.connector_type === connector) && (!pointStatus || point.point_status === pointStatus));
        document.getElementById("point-table").innerHTML = pointRows(filtered);
      };
      document.getElementById("point-connector-filter").addEventListener("change", filter);
      document.getElementById("point-status-filter").addEventListener("change", filter);
      panel.scrollIntoView({ behavior: "smooth", block: "start" });
    } catch (error) {
      panel.innerHTML = UI.empty("Could not load points", error.message);
    }
  }

  async function renderSmartSlot() {
    const content = document.getElementById("page-content");
    content.innerHTML = UI.loading("Preparing smart slot search...");
    const stations = await apiGet("/stations");
    content.innerHTML = `<div class="page-head"><div><p class="eyebrow">SQL-BASED RECOMMENDATION</p><h2>Find your best slot</h2><p class="page-description">A ranked recommendation built from live availability, tariffs, conflicts, maintenance windows, and historical utilization.</p></div></div><section class="panel recommendation-panel"><form id="recommendation-form" class="recommendation-form"><label>Station<select name="station_id" required>${stations.map((station) => `<option value="${station.station_id}">${UI.esc(station.station_name)}</option>`).join("")}</select></label><label>Connector<select name="connector_type" required>${connectorOptions(false)}</select></label><label>Start<input name="start_at" type="datetime-local" value="${defaultStart}" required></label><label>End<input name="end_at" type="datetime-local" value="${defaultEnd}" required></label><button class="button button-primary" type="submit">Recommend slots <span>&#10022;</span></button></form><div class="recommendation-note"><span>&#10022;</span><p>Recommendations are SQL-based and consider availability, tariff, reservation conflicts, maintenance, and historical utilization.</p></div><div id="recommendation-result" class="result-area"></div></section>`;
    document.getElementById("recommendation-form").addEventListener("submit", async (event) => {
      event.preventDefault();
      const result = document.getElementById("recommendation-result");
      result.innerHTML = UI.loading("Ranking suitable points...");
      const data = UI.formData(event.currentTarget);
      try {
        const rows = await apiGet(`/recommendations/slots?${UI.query(data)}`);
        result.innerHTML = rows.length ? `<div class="recommendation-list">${rows.map((row) => `<article class="recommendation-card ${Number(row.recommendation_rank) === 1 ? "recommended" : ""}"><div class="rank-pill">#${row.recommendation_rank}</div><div class="recommendation-main"><div class="recommendation-title"><h3>${UI.esc(row.point_code)}</h3>${Number(row.recommendation_rank) === 1 ? '<span class="recommended-label">Best match</span>' : ""}</div><p>${UI.esc(row.station_name)} &middot; ${UI.esc(row.connector_type)} &middot; ${row.connector_type === "CNG" ? "CNG dispenser" : `${UI.number(row.power_kw, 0)} kW`}</p></div><div class="recommendation-stat"><small>Tariff</small><strong>${UI.money(row.price_per_kwh)}<em>${tariffUnit(row.connector_type)}</em></strong></div><div class="recommendation-stat"><small>Session fee</small><strong>${UI.money(row.session_fee)}</strong></div><div class="recommendation-stat"><small>Historical use</small><strong>${UI.number(row.historical_utilization_percent, 1)}%</strong></div></article>`).join("")}</div>` : UI.empty("No suitable slots", "Try another time window, station, or connector type.");
      } catch (error) {
        result.innerHTML = UI.empty("Recommendation unavailable", error.message);
      }
    });
  }

  window.Stations = { render, renderSmartSlot };
})();
