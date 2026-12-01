(function () {
  const KEY = "ev_chargeflow_user";
  const getUser = () => { try { return JSON.parse(localStorage.getItem(KEY) || "null"); } catch (_) { return null; } };
  const setUser = (user) => localStorage.setItem(KEY, JSON.stringify(user));
  const clearUser = () => localStorage.removeItem(KEY);
  const showAuthMode = (register) => { document.getElementById("login-form").classList.toggle("hidden", register); document.getElementById("register-form").classList.toggle("hidden", !register); document.getElementById("auth-title").textContent = register ? "Create your workspace account" : "Sign in to your workspace"; document.getElementById("auth-subtitle").textContent = register ? "Register through the Flask API to start managing your charging network." : "Use an API-registered account to access live operations."; document.getElementById("auth-switch-label").textContent = register ? "Already have an account?" : "New to ChargeFlow?"; document.getElementById("auth-switch").textContent = register ? "Sign in" : "Create an account"; };
  const showLogin = () => { document.getElementById("auth-screen").classList.remove("hidden"); document.getElementById("app-shell").classList.add("hidden"); showAuthMode(false); };
  const showApp = (user) => { document.getElementById("auth-screen").classList.add("hidden"); document.getElementById("app-shell").classList.remove("hidden"); window.startApp(user); };
  function init() {
    document.getElementById("auth-switch").addEventListener("click", () => showAuthMode(!document.getElementById("register-form").classList.contains("hidden")));
    document.getElementById("login-form").addEventListener("submit", async (event) => { event.preventDefault(); const button = event.currentTarget.querySelector("button[type=submit]"); button.disabled = true; try { const data = await apiPost("/auth/login", UI.formData(event.currentTarget)); setUser(data); showApp(data); UI.notify("Welcome back to ChargeFlow"); } catch (error) { UI.notify(error.message, "error"); } finally { button.disabled = false; } });
    document.getElementById("register-form").addEventListener("submit", async (event) => { event.preventDefault(); const button = event.currentTarget.querySelector("button[type=submit]"); button.disabled = true; try { await apiPost("/auth/register", UI.formData(event.currentTarget)); UI.notify("Account created. You can sign in now."); event.currentTarget.reset(); showAuthMode(false); } catch (error) { UI.notify(error.message, "error"); } finally { button.disabled = false; } });
    document.getElementById("demo-button").addEventListener("click", () => { const demo = { user_id: 13, full_name: "Demo Operator", email: "demo@chargeflow.local", role: "operator", status: "active" }; setUser(demo); showApp(demo); UI.notify("Demo dashboard opened", "info"); });
  }
  window.Auth = { getUser, setUser, clearUser, showLogin, showApp, init };
})();
