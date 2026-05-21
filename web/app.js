const statusBadge = document.querySelector("#statusBadge");
const scenarioSummary = document.querySelector("#scenarioSummary");
const devicesBody = document.querySelector("#devices");
const results = document.querySelector("#results");
const form = document.querySelector("#runForm");
const runButton = document.querySelector("#runButton");

function setStatus(text) {
  statusBadge.textContent = text;
}

function renderScenario(scenario) {
  scenarioSummary.innerHTML = "";
  const rows = [
    ["Name", scenario.name],
    ["VPN", scenario.vpn.url],
    ["CSV", scenario.sessionDetailsCsv],
    ["Devices", scenario.devices.length]
  ];

  for (const [label, value] of rows) {
    const dt = document.createElement("dt");
    const dd = document.createElement("dd");
    dt.textContent = label;
    dd.textContent = value;
    scenarioSummary.append(dt, dd);
  }

  devicesBody.innerHTML = "";
  for (const device of scenario.devices) {
    const tr = document.createElement("tr");
    for (const key of ["name", "host", "protocol", "user"]) {
      const td = document.createElement("td");
      td.textContent = device[key] || "";
      tr.appendChild(td);
    }
    devicesBody.appendChild(tr);
  }
}

function renderResults(run) {
  if (!run.connectivity || run.connectivity.length === 0) {
    results.className = "results empty";
    results.textContent = "Connectivity checks were skipped.";
    return;
  }

  results.className = "results";
  results.innerHTML = "";
  for (const item of run.connectivity) {
    const row = document.createElement("div");
    row.className = "result";

    const detail = document.createElement("div");
    const title = document.createElement("strong");
    const meta = document.createElement("span");
    title.textContent = item.name;
    meta.textContent = `${item.host} · ${item.protocol}`;
    detail.append(title, meta);

    const pill = document.createElement("div");
    pill.className = `pill ${item.reachable ? "ok" : "fail"}`;
    pill.textContent = item.reachable ? "Reachable" : "No reply";

    row.append(detail, pill);
    results.appendChild(row);
  }
}

async function loadScenario() {
  const response = await fetch("/api/scenario");
  if (!response.ok) {
    throw new Error(`Scenario load failed: ${response.status}`);
  }
  const scenario = await response.json();
  renderScenario(scenario);
  setStatus("Ready");
}

form.addEventListener("submit", async (event) => {
  event.preventDefault();
  const payload = {
    podId: document.querySelector("#podId").value.trim(),
    connectVpn: document.querySelector("#connectVpn").checked,
    cleanPutty: document.querySelector("#cleanPutty").checked,
    importPuttySessions: document.querySelector("#importPuttySessions").checked,
    skipConnectivity: document.querySelector("#skipConnectivity").checked
  };

  runButton.disabled = true;
  setStatus("Running scenario");
  results.className = "results empty";
  results.textContent = "Running...";

  try {
    const response = await fetch("/api/run", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(payload)
    });
    const body = await response.json();
    if (!response.ok) {
      throw new Error(body.error || `Run failed: ${response.status}`);
    }
    renderResults(body);
    setStatus(`Completed pod ${body.podId}`);
  } catch (error) {
    results.className = "results empty";
    results.textContent = error.message;
    setStatus("Run failed");
  } finally {
    runButton.disabled = false;
  }
});

loadScenario().catch((error) => {
  setStatus("Scenario unavailable");
  scenarioSummary.innerHTML = `<dt>Error</dt><dd>${error.message}</dd>`;
});
