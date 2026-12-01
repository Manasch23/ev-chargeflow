(function () {
  async function request(path, options = {}) {
    const response = await fetch(`${window.EV_CONFIG.API_BASE_URL}${path}`, {
      headers: { "Content-Type": "application/json", ...(options.headers || {}) },
      ...options
    });
    let payload;
    try { payload = await response.json(); } catch (_) { payload = null; }
    if (!response.ok || !payload || payload.success === false) {
      const message = payload && payload.error ? payload.error : `API request failed (${response.status})`;
      const error = new Error(message);
      error.status = response.status;
      throw error;
    }
    return payload.data;
  }
  window.apiGet = (path) => request(path);
  window.apiPost = (path, body) => request(path, { method: "POST", body: JSON.stringify(body) });
  window.apiRequest = request;
})();
