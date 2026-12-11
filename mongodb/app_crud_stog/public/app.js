const state = {
  productos: [],
  clientes: [],
  ventas: [],
  mode: "loading",
  lastCmd: "",
  pendingDelete: null
};

function escapeHtml(str) {
  return String(str ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function formatCLP(value) {
  return "$" + Number(value || 0).toLocaleString("es-CL");
}

function showToast(msg, isError = false) {
  const area = document.getElementById("toastArea");
  const el = document.createElement("div");
  el.className = "toast" + (isError ? " toast-error" : "");
  el.textContent = msg;
  area.appendChild(el);
  setTimeout(() => el.remove(), 4000);
}

function logMongosh(cmd) {
  if (!cmd) return;
  state.lastCmd = cmd;
  const log = document.getElementById("mongoshLog");
  const row = document.createElement("div");
  row.className = "log-entry";
  const time = new Date().toLocaleTimeString("es-CL", { hour12: false });
  row.innerHTML = `<span class="log-time">[${escapeHtml(time)}]</span>${escapeHtml(cmd)}`;
  log.prepend(row);
}

async function apiFetch(url, options = {}) {
  const opts = {
    headers: { "Content-Type": "application/json" },
    ...options
  };
  const res = await fetch(url, opts);
  const payload = await res.json();
  if (payload.mode) updateStatusMode(payload.mode);
  if (payload.mongosh) logMongosh(payload.mongosh);
  if (!res.ok || payload.ok === false) {
    throw new Error(payload.error || `Error HTTP ${res.status}`);
  }
  return payload;
}

function updateStatusMode(mode, uri = "localhost:27017", db = "stog_nosql") {
  state.mode = mode;
  const badge = document.getElementById("dbStatusBadge");
  const text = document.getElementById("dbStatusText");
  const banner = document.getElementById("fallbackBanner");

  badge.classList.remove("status-mongo", "status-fallback", "status-loading");
  if (mode === "mongodb") {
    badge.classList.add("status-mongo");
    text.textContent = `MongoDB conectado (${db})`;
    banner.classList.add("hidden");
  } else {
    badge.classList.add("status-fallback");
    text.textContent = "Modo respaldo local (en memoria)";
    banner.classList.remove("hidden");
    const bannerUri = document.getElementById("bannerUri");
    if (bannerUri) bannerUri.textContent = uri;
  }
}

// ==================== TABS ====================
document.querySelectorAll(".nav-tab").forEach((btn) => {
  btn.addEventListener("click", () => {
    document.querySelectorAll(".nav-tab").forEach((b) => b.classList.remove("active"));
    document.querySelectorAll(".tab-panel").forEach((p) => p.classList.remove("active"));
    btn.classList.add("active");
    document.getElementById(`tab-${btn.dataset.tab}`).classList.add("active");
  });
});

// ==================== MODALS ====================
function openModal(id) {
  document.getElementById(id).classList.remove("hidden");
}
function closeModal(id) {
  document.getElementById(id).classList.add("hidden");
}
document.querySelectorAll("[data-close]").forEach((btn) => {
  btn.addEventListener("click", () => closeModal(btn.dataset.close));
});

function showJsonModal(title, obj) {
  document.getElementById("modalJsonTitle").textContent = title;
  document.getElementById("modalJsonContent").textContent = JSON.stringify(obj, null, 2);
  openModal("modalJson");
}

function openDeleteConfirm(type, id, previewDoc, warning) {
  state.pendingDelete = { type, id };
  document.getElementById("deleteWarningText").textContent = warning;
  document.getElementById("deletePreviewJson").textContent = JSON.stringify(previewDoc, null, 2);
  openModal("modalDelete");
}

document.getElementById("btnConfirmDelete").addEventListener("click", async () => {
  if (!state.pendingDelete) return;
  const { type, id } = state.pendingDelete;
  try {
    await apiFetch(`/api/${type}/${encodeURIComponent(id)}`, { method: "DELETE" });
    closeModal("modalDelete");
    showToast(`Documento ${id} eliminado correctamente.`);
    await loadAll();
  } catch (err) {
    showToast(err.message, true);
  }
});

// ==================== LOAD DATA ====================
async function refreshStatus() {
  try {
    const res = await fetch("/api/status");
    const data = await res.json();
    updateStatusMode(data.mode, data.uri, data.db);
  } catch (err) {
    showToast("No fue posible consultar /api/status", true);
  }
}

async function loadProductos() {
  const params = new URLSearchParams();
  const q = document.getElementById("filtroQ").value.trim();
  const tipo = document.getElementById("filtroTipo").value;
  const region = document.getElementById("filtroRegion").value;
  const etiqueta = document.getElementById("filtroEtiqueta").value.trim();
  const precioMax = document.getElementById("filtroPrecioMax").value.trim();

  if (q) params.set("q", q);
  if (tipo) params.set("tipo", tipo);
  if (region) params.set("region", region);
  if (etiqueta) params.set("etiqueta", etiqueta);
  if (precioMax) params.set("precioMax", precioMax);

  const query = params.toString() ? `?${params.toString()}` : "";
  const res = await apiFetch(`/api/productos${query}`);
  state.productos = res.data || [];
  renderProductos();
  populateVentaSelects();
}

async function loadClientes() {
  const res = await apiFetch("/api/clientes");
  state.clientes = res.data || [];
  renderClientes();
  populateVentaSelects();
}

async function loadVentas() {
  const estado = document.getElementById("filtroEstadoVenta").value;
  const query = estado ? `?estado=${encodeURIComponent(estado)}` : "";
  const res = await apiFetch(`/api/ventas${query}`);
  state.ventas = res.data || [];
  renderVentas();
}

async function loadAll() {
  await refreshStatus();
  await Promise.all([loadProductos(), loadClientes(), loadVentas()]);
}

// ==================== RENDER PRODUCTOS ====================
function renderSpecificAttributes(p) {
  if (p.tipo === "JUEGO") {
    return `
      <div class="kv-item"><span>Plataformas:</span> ${escapeHtml((p.plataformas || []).join(", "))}</div>
      <div class="kv-item"><span>Desarrolladora:</span> ${escapeHtml(p.desarrolladora)}</div>
      <div class="kv-item"><span>Clasificación:</span> ${escapeHtml(p.clasificacion_edad)}</div>
      <div class="kv-item"><span>Multijugador:</span> ${p.modo_multijugador ? "Sí" : "No"}</div>
    `;
  }
  if (p.tipo === "ACCESORIO") {
    return `
      <div class="kv-item"><span>Compatibilidad:</span> ${escapeHtml((p.compatibilidad || []).join(", "))}</div>
      <div class="kv-item"><span>Conectividad:</span> ${escapeHtml(p.conectividad)}</div>
      <div class="kv-item"><span>Batería:</span> ${escapeHtml(p.bateria_horas)} hrs</div>
      <div class="kv-item"><span>Color:</span> ${escapeHtml(p.color)}</div>
    `;
  }
  if (p.tipo === "CONSOLA") {
    return `
      <div class="kv-item"><span>Almacenamiento:</span> ${escapeHtml(p.almacenamiento_gb)} GB</div>
      <div class="kv-item"><span>Resolución máx:</span> ${escapeHtml(p.resolucion_maxima)}</div>
      <div class="kv-item"><span>Controles incl.:</span> ${escapeHtml(p.controles_incluidos)}</div>
      <div class="kv-item"><span>Garantía:</span> ${escapeHtml(p.garantia_meses)} meses</div>
    `;
  }
  if (p.tipo === "GIFT_CARD") {
    return `
      <div class="kv-item"><span>Entrega digital:</span> ${p.entrega_digital ? "Inmediata" : "Física"}</div>
      <div class="kv-item"><span>Región cuenta:</span> ${escapeHtml(p.region_cuenta)}</div>
      <div class="kv-item"><span>Monto USD:</span> $${escapeHtml(p.monto_usd)} USD</div>
    `;
  }
  return `<div class="kv-item"><span>Categoría:</span> ${escapeHtml(p.categoria)}</div>`;
}

function renderProductos() {
  const grid = document.getElementById("productosGrid");
  if (state.productos.length === 0) {
    grid.innerHTML = `<div class="surface-box">No se encontraron productos con los filtros actuales.</div>`;
    return;
  }

  grid.innerHTML = state.productos
    .map((p) => {
      const hasPromo = p.promocion && p.promocion.porcentaje > 0;
      const promoVigente = hasPromo && p.promocion.vigente;
      const finalPrice = promoVigente
        ? Math.round(p.precio * (1 - p.promocion.porcentaje / 100) * 100) / 100
        : p.precio;

      const sedesHtml = (p.inventario_sedes || [])
        .map((s) => {
          const isLow = s.stock <= s.stock_minimo;
          return `
            <div class="sede-row">
              <div>
                <strong>${escapeHtml(s.sede)}</strong>
                <span class="small-label">(${escapeHtml(s.region)})</span>
              </div>
              <div class="stock-controls">
                <span class="${isLow ? "sede-stock-crit" : ""}">
                  Stock: ${escapeHtml(s.stock)} ${isLow ? "⚠ Bajo" : ""}
                </span>
                <button class="btn btn-ghost btn-xs" data-stock-delta="-1" data-codigo="${escapeHtml(p.codigo)}" data-sede="${escapeHtml(s.sede)}">-1</button>
                <button class="btn btn-ghost btn-xs" data-stock-delta="1" data-codigo="${escapeHtml(p.codigo)}" data-sede="${escapeHtml(s.sede)}">+1</button>
              </div>
            </div>
          `;
        })
        .join("");

      const tagsHtml = (p.etiquetas || [])
        .map(
          (t) => `
          <span class="tag-chip">
            ${escapeHtml(t)}
            <button title="Quitar con $pull" data-pull-tag="${escapeHtml(t)}" data-codigo="${escapeHtml(p.codigo)}">&times;</button>
          </span>`
        )
        .join("");

      return `
        <article class="doc-card">
          <div class="doc-head">
            <div>
              <div class="doc-code">${escapeHtml(p.codigo)} · ${escapeHtml(p.categoria)}</div>
              <h3 class="doc-title">${escapeHtml(p.nombre)}</h3>
            </div>
            <span class="type-pill type-${escapeHtml(p.tipo)}">${escapeHtml(p.tipo)}</span>
          </div>

          <div class="price-row">
            <span class="price-main">${formatCLP(finalPrice)}</span>
            ${promoVigente ? `<span class="price-strike">${formatCLP(p.precio)}</span>` : ""}
            ${
              hasPromo
                ? `<span class="promo-badge ${promoVigente ? "" : "promo-expired"}">
                    ${promoVigente ? `-${escapeHtml(p.promocion.porcentaje)}% ` : "Expirada: "}
                    ${escapeHtml(p.promocion.descripcion)}
                   </span>`
                : ""
            }
          </div>

          <div class="schema-box">
            <div class="schema-box-title">Atributos dinámicos (${escapeHtml(p.tipo)}) y proveedor embebido</div>
            <div class="kv-grid">
              ${renderSpecificAttributes(p)}
              <div class="kv-item"><span>Proveedor:</span> ${escapeHtml(p.proveedor?.nombre || "-")}</div>
              <div class="kv-item"><span>Contacto:</span> ${escapeHtml(p.proveedor?.contacto || "-")}</div>
            </div>
          </div>

          <div>
            <div class="small-label" style="margin-bottom:4px;">Inventario multisede (<code>$inc</code> directo por sucursal):</div>
            <div class="sede-list">${sedesHtml}</div>
          </div>

          <div class="tags-row">
            ${tagsHtml}
            <div class="inline-add">
              <input type="text" placeholder="+ etiqueta" data-tag-input="${escapeHtml(p.codigo)}" />
              <button class="btn btn-ghost btn-xs" data-push-tag="${escapeHtml(p.codigo)}">$push</button>
            </div>
          </div>

          <div class="card-actions">
            <button class="btn btn-ghost btn-sm" data-json-prod="${escapeHtml(p.codigo)}">Ver JSON</button>
            <button class="btn btn-secondary btn-sm" data-edit-prod="${escapeHtml(p.codigo)}">Editar ($set)</button>
            <button class="btn btn-danger btn-sm" data-del-prod="${escapeHtml(p.codigo)}">Eliminar</button>
          </div>
        </article>
      `;
    })
    .join("");
}

// Delegated product actions
document.getElementById("productosGrid").addEventListener("click", async (e) => {
  const btn = e.target.closest("button");
  if (!btn) return;

  if (btn.dataset.stockDelta) {
    const codigo = btn.dataset.codigo;
    const sede = btn.dataset.sede;
    const delta = Number(btn.dataset.stockDelta);
    try {
      await apiFetch(`/api/productos/${encodeURIComponent(codigo)}/stock`, {
        method: "PATCH",
        body: JSON.stringify({ sede, delta })
      });
      await loadProductos();
    } catch (err) {
      showToast(err.message, true);
    }
  } else if (btn.dataset.pullTag) {
    const codigo = btn.dataset.codigo;
    const etiqueta = btn.dataset.pullTag;
    try {
      await apiFetch(`/api/productos/${encodeURIComponent(codigo)}/etiquetas`, {
        method: "PATCH",
        body: JSON.stringify({ action: "pull", etiqueta })
      });
      await loadProductos();
    } catch (err) {
      showToast(err.message, true);
    }
  } else if (btn.dataset.pushTag) {
    const codigo = btn.dataset.pushTag;
    const input = document.querySelector(`[data-tag-input="${codigo}"]`);
    const etiqueta = input ? input.value.trim() : "";
    if (!etiqueta) return showToast("Escribe una etiqueta para agregar.", true);
    try {
      await apiFetch(`/api/productos/${encodeURIComponent(codigo)}/etiquetas`, {
        method: "PATCH",
        body: JSON.stringify({ action: "push", etiqueta })
      });
      await loadProductos();
    } catch (err) {
      showToast(err.message, true);
    }
  } else if (btn.dataset.jsonProd) {
    const prod = state.productos.find((p) => p.codigo === btn.dataset.jsonProd);
    if (prod) showJsonModal(`Documento MongoDB — ${prod.codigo}`, prod);
  } else if (btn.dataset.editProd) {
    const prod = state.productos.find((p) => p.codigo === btn.dataset.editProd);
    if (prod) openProductModal(prod);
  } else if (btn.dataset.delProd) {
    const prod = state.productos.find((p) => p.codigo === btn.dataset.delProd);
    if (prod) {
      openDeleteConfirm(
        "productos",
        prod.codigo,
        prod,
        `¿Seguro que deseas eliminar permanentemente el producto ${prod.codigo} (${prod.nombre})?`
      );
    }
  }
});

// ==================== FORM PRODUCTO DINAMICO ====================
function renderDynamicProductFields(tipo, existing = null) {
  const box = document.getElementById("camposDinamicos");
  if (tipo === "JUEGO") {
    box.innerHTML = `
      <div class="small-label" style="margin-bottom:6px; color: var(--accent-cyan);">Atributos exclusivos para JUEGO</div>
      <div class="form-row-2">
        <label>Plataformas (separadas por coma)
          <input type="text" id="dynPlataformas" value="${escapeHtml((existing?.plataformas || ["PC", "PS5"]).join(", "))}" />
        </label>
        <label>Desarrolladora
          <input type="text" id="dynDesarrolladora" value="${escapeHtml(existing?.desarrolladora || "CD Projekt Red")}" />
        </label>
      </div>
      <div class="form-row-2" style="margin-top:8px;">
        <label>Clasificación edad
          <input type="text" id="dynEdad" value="${escapeHtml(existing?.clasificacion_edad || "M (+17)")}" />
        </label>
        <label class="checkbox-inline">
          <input type="checkbox" id="dynMulti" ${existing?.modo_multijugador ? "checked" : ""} />
          Soporta modo multijugador
        </label>
      </div>
    `;
  } else if (tipo === "ACCESORIO") {
    box.innerHTML = `
      <div class="small-label" style="margin-bottom:6px; color: var(--accent-cyan);">Atributos exclusivos para ACCESORIO</div>
      <div class="form-row-2">
        <label>Compatibilidad (coma)
          <input type="text" id="dynCompat" value="${escapeHtml((existing?.compatibilidad || ["PS5", "PC"]).join(", "))}" />
        </label>
        <label>Conectividad
          <input type="text" id="dynConect" value="${escapeHtml(existing?.conectividad || "Bluetooth / USB-C")}" />
        </label>
      </div>
      <div class="form-row-2" style="margin-top:8px;">
        <label>Autonomía batería (horas)
          <input type="number" id="dynBateria" min="0" value="${escapeHtml(existing?.bateria_horas ?? 12)}" />
        </label>
        <label>Color
          <input type="text" id="dynColor" value="${escapeHtml(existing?.color || "Negro")}" />
        </label>
      </div>
    `;
  } else if (tipo === "CONSOLA") {
    box.innerHTML = `
      <div class="small-label" style="margin-bottom:6px; color: var(--accent-cyan);">Atributos exclusivos para CONSOLA</div>
      <div class="form-row-2">
        <label>Almacenamiento (GB)
          <input type="number" id="dynStorage" min="0" value="${escapeHtml(existing?.almacenamiento_gb ?? 1000)}" />
        </label>
        <label>Resolución máxima
          <input type="text" id="dynRes" value="${escapeHtml(existing?.resolucion_maxima || "4K 120Hz")}" />
        </label>
      </div>
      <div class="form-row-2" style="margin-top:8px;">
        <label>Controles incluidos
          <input type="number" id="dynControles" min="0" value="${escapeHtml(existing?.controles_incluidos ?? 1)}" />
        </label>
        <label>Garantía (meses)
          <input type="number" id="dynGarantia" min="0" value="${escapeHtml(existing?.garantia_meses ?? 12)}" />
        </label>
      </div>
    `;
  } else if (tipo === "GIFT_CARD") {
    box.innerHTML = `
      <div class="small-label" style="margin-bottom:6px; color: var(--accent-cyan);">Atributos exclusivos para GIFT_CARD</div>
      <div class="form-row-3">
        <label>Región de cuenta
          <input type="text" id="dynRegionCuenta" value="${escapeHtml(existing?.region_cuenta || "CL / LATAM")}" />
        </label>
        <label>Monto USD
          <input type="number" id="dynMontoUsd" min="1" value="${escapeHtml(existing?.monto_usd ?? 20)}" />
        </label>
        <label class="checkbox-inline">
          <input type="checkbox" id="dynDigital" ${existing?.entrega_digital !== false ? "checked" : ""} />
          Entrega digital
        </label>
      </div>
    `;
  }
}

document.getElementById("prodTipo").addEventListener("change", (e) => {
  renderDynamicProductFields(e.target.value);
});

function openProductModal(existing = null) {
  const isEdit = Boolean(existing);
  document.getElementById("prodEditMode").value = isEdit ? "edit" : "create";
  document.getElementById("modalProductoTitle").textContent = isEdit
    ? `Editar producto ${existing.codigo}`
    : "Nuevo producto en colección productos";

  const codeInput = document.getElementById("prodCodigo");
  codeInput.value = existing ? existing.codigo : "";
  codeInput.disabled = isEdit;

  const tipoSelect = document.getElementById("prodTipo");
  tipoSelect.value = existing ? existing.tipo : "JUEGO";

  document.getElementById("prodCategoria").value = existing ? existing.categoria : "ACCION";
  document.getElementById("prodNombre").value = existing ? existing.nombre : "";
  document.getElementById("prodPrecio").value = existing ? existing.precio : 39990;
  document.getElementById("prodProvNombre").value = existing?.proveedor?.nombre || "Distribuidora GameHouse";
  document.getElementById("prodProvContacto").value = existing?.proveedor?.contacto || "+56221111111";
  document.getElementById("prodPromoPct").value = existing?.promocion?.porcentaje ?? 0;
  document.getElementById("prodPromoDesc").value = existing?.promocion?.descripcion || "";
  document.getElementById("prodPromoVigente").checked = existing?.promocion ? Boolean(existing.promocion.vigente) : true;
  document.getElementById("prodEtiquetas").value = existing ? (existing.etiquetas || []).join(", ") : "";

  document.getElementById("fieldsetSedeInicial").classList.toggle("hidden", isEdit);
  renderDynamicProductFields(tipoSelect.value, existing);
  openModal("modalProducto");
}

document.getElementById("btnNuevoProducto").addEventListener("click", () => openProductModal(null));

document.getElementById("formProducto").addEventListener("submit", async (e) => {
  e.preventDefault();
  const isEdit = document.getElementById("prodEditMode").value === "edit";
  const codigo = document.getElementById("prodCodigo").value.trim().toUpperCase();
  const tipo = document.getElementById("prodTipo").value;

  const body = {
    codigo,
    tipo,
    categoria: document.getElementById("prodCategoria").value.trim().toUpperCase(),
    nombre: document.getElementById("prodNombre").value.trim(),
    precio: Number(document.getElementById("prodPrecio").value),
    proveedor_nombre: document.getElementById("prodProvNombre").value.trim(),
    proveedor_contacto: document.getElementById("prodProvContacto").value.trim(),
    promocion_porcentaje: Number(document.getElementById("prodPromoPct").value) || 0,
    promocion_descripcion: document.getElementById("prodPromoDesc").value.trim(),
    promocion_vigente: document.getElementById("prodPromoVigente").checked,
    etiquetas: document.getElementById("prodEtiquetas").value
  };

  if (tipo === "JUEGO") {
    body.plataformas = document.getElementById("dynPlataformas").value;
    body.desarrolladora = document.getElementById("dynDesarrolladora").value;
    body.clasificacion_edad = document.getElementById("dynEdad").value;
    body.modo_multijugador = document.getElementById("dynMulti").checked;
  } else if (tipo === "ACCESORIO") {
    body.compatibilidad = document.getElementById("dynCompat").value;
    body.conectividad = document.getElementById("dynConect").value;
    body.bateria_horas = Number(document.getElementById("dynBateria").value);
    body.color = document.getElementById("dynColor").value;
  } else if (tipo === "CONSOLA") {
    body.almacenamiento_gb = Number(document.getElementById("dynStorage").value);
    body.resolucion_maxima = document.getElementById("dynRes").value;
    body.controles_incluidos = Number(document.getElementById("dynControles").value);
    body.garantia_meses = Number(document.getElementById("dynGarantia").value);
  } else if (tipo === "GIFT_CARD") {
    body.region_cuenta = document.getElementById("dynRegionCuenta").value;
    body.monto_usd = Number(document.getElementById("dynMontoUsd").value);
    body.entrega_digital = document.getElementById("dynDigital").checked;
  }

  if (!isEdit) {
    body.sede = document.getElementById("prodSedeInicial").value;
    body.stock = Number(document.getElementById("prodStockInicial").value);
    body.stock_minimo = Number(document.getElementById("prodStockMin").value);
  }

  try {
    if (isEdit) {
      await apiFetch(`/api/productos/${encodeURIComponent(codigo)}`, {
        method: "PUT",
        body: JSON.stringify(body)
      });
      showToast(`Producto ${codigo} actualizado ($set).`);
    } else {
      await apiFetch("/api/productos", {
        method: "POST",
        body: JSON.stringify(body)
      });
      showToast(`Producto ${codigo} creado (insertOne).`);
    }
    closeModal("modalProducto");
    await loadProductos();
  } catch (err) {
    showToast(err.message, true);
  }
});

// Filters
document.getElementById("btnFiltrarProductos").addEventListener("click", () => loadProductos());
document.getElementById("btnLimpiarFiltros").addEventListener("click", () => {
  document.getElementById("filtroQ").value = "";
  document.getElementById("filtroTipo").value = "";
  document.getElementById("filtroRegion").value = "";
  document.getElementById("filtroEtiqueta").value = "";
  document.getElementById("filtroPrecioMax").value = "";
  loadProductos();
});

// ==================== CLIENTES ====================
function renderClientes() {
  const grid = document.getElementById("clientesGrid");
  if (state.clientes.length === 0) {
    grid.innerHTML = `<div class="surface-box">No hay clientes registrados.</div>`;
    return;
  }

  grid.innerHTML = state.clientes
    .map((c) => {
      const interesesHtml = (c.intereses || [])
        .map(
          (i) => `
          <span class="tag-chip">
            ${escapeHtml(i)}
            <button title="Quitar interés ($pull)" data-pull-int="${escapeHtml(i)}" data-cli="${escapeHtml(c.cliente_id)}">&times;</button>
          </span>`
        )
        .join("");

      return `
        <article class="doc-card">
          <div class="doc-head">
            <div>
              <div class="doc-code">${escapeHtml(c.cliente_id)} · RUT ${escapeHtml(c.rut)}</div>
              <h3 class="doc-title">${escapeHtml(c.nombre)}</h3>
            </div>
            <span class="type-pill">${c.activo ? "ACTIVO" : "INACTIVO"}</span>
          </div>

          <div class="schema-box">
            <div class="kv-grid">
              <div class="kv-item"><span>Email:</span> ${escapeHtml(c.email)}</div>
              <div class="kv-item"><span>Comuna / Región:</span> ${escapeHtml(c.direccion?.comuna)}, ${escapeHtml(c.direccion?.region)}</div>
              <div class="kv-item"><span>Dirección:</span> ${escapeHtml(c.direccion?.calle || "-")}</div>
              <div class="kv-item"><span>Plataformas:</span> ${escapeHtml((c.plataformas_favoritas || []).join(", "))}</div>
            </div>
          </div>

          <div class="tags-row">
            <span class="small-label">Intereses:</span>
            ${interesesHtml}
            <div class="inline-add">
              <input type="text" placeholder="+ interés" data-int-input="${escapeHtml(c.cliente_id)}" />
              <button class="btn btn-ghost btn-xs" data-push-int="${escapeHtml(c.cliente_id)}">$push</button>
            </div>
          </div>

          <div class="card-actions">
            <button class="btn btn-ghost btn-sm" data-json-cli="${escapeHtml(c.cliente_id)}">Ver JSON</button>
            <button class="btn btn-secondary btn-sm" data-edit-cli="${escapeHtml(c.cliente_id)}">Editar ($set)</button>
            <button class="btn btn-danger btn-sm" data-del-cli="${escapeHtml(c.cliente_id)}">Eliminar</button>
          </div>
        </article>
      `;
    })
    .join("");
}

document.getElementById("clientesGrid").addEventListener("click", async (e) => {
  const btn = e.target.closest("button");
  if (!btn) return;

  if (btn.dataset.pullInt) {
    try {
      await apiFetch(`/api/clientes/${encodeURIComponent(btn.dataset.cli)}/intereses`, {
        method: "PATCH",
        body: JSON.stringify({ action: "pull", interes: btn.dataset.pullInt })
      });
      await loadClientes();
    } catch (err) {
      showToast(err.message, true);
    }
  } else if (btn.dataset.pushInt) {
    const cliId = btn.dataset.pushInt;
    const input = document.querySelector(`[data-int-input="${cliId}"]`);
    const interes = input ? input.value.trim() : "";
    if (!interes) return showToast("Escribe un interés para agregar.", true);
    try {
      await apiFetch(`/api/clientes/${encodeURIComponent(cliId)}/intereses`, {
        method: "PATCH",
        body: JSON.stringify({ action: "push", interes })
      });
      await loadClientes();
    } catch (err) {
      showToast(err.message, true);
    }
  } else if (btn.dataset.jsonCli) {
    const cli = state.clientes.find((c) => c.cliente_id === btn.dataset.jsonCli);
    if (cli) showJsonModal(`Documento Cliente — ${cli.cliente_id}`, cli);
  } else if (btn.dataset.editCli) {
    const cli = state.clientes.find((c) => c.cliente_id === btn.dataset.editCli);
    if (cli) openClientModal(cli);
  } else if (btn.dataset.delCli) {
    const cli = state.clientes.find((c) => c.cliente_id === btn.dataset.delCli);
    if (cli) {
      openDeleteConfirm(
        "clientes",
        cli.cliente_id,
        cli,
        `¿Seguro que deseas eliminar al cliente ${cli.cliente_id} (${cli.nombre})?`
      );
    }
  }
});

function openClientModal(existing = null) {
  const isEdit = Boolean(existing);
  document.getElementById("cliEditMode").value = isEdit ? "edit" : "create";
  document.getElementById("modalClienteTitle").textContent = isEdit
    ? `Editar cliente ${existing.cliente_id}`
    : "Nuevo cliente en colección clientes";

  const idInput = document.getElementById("cliId");
  idInput.value = existing ? existing.cliente_id : "";
  idInput.disabled = isEdit;

  document.getElementById("cliRut").value = existing ? existing.rut : "";
  document.getElementById("cliNombre").value = existing ? existing.nombre : "";
  document.getElementById("cliEmail").value = existing ? existing.email : "";
  document.getElementById("cliCalle").value = existing?.direccion?.calle || "";
  document.getElementById("cliComuna").value = existing?.direccion?.comuna || "Santiago";
  document.getElementById("cliRegion").value = existing?.direccion?.region || "Metropolitana";
  document.getElementById("cliPlataformas").value = existing ? (existing.plataformas_favoritas || []).join(", ") : "PC";
  document.getElementById("cliIntereses").value = existing ? (existing.intereses || []).join(", ") : "RPG";
  openModal("modalCliente");
}

document.getElementById("btnNuevoCliente").addEventListener("click", () => openClientModal(null));

document.getElementById("formCliente").addEventListener("submit", async (e) => {
  e.preventDefault();
  const isEdit = document.getElementById("cliEditMode").value === "edit";
  const cliente_id = document.getElementById("cliId").value.trim().toUpperCase();
  const body = {
    cliente_id,
    rut: document.getElementById("cliRut").value.trim(),
    nombre: document.getElementById("cliNombre").value.trim(),
    email: document.getElementById("cliEmail").value.trim(),
    calle: document.getElementById("cliCalle").value.trim(),
    comuna: document.getElementById("cliComuna").value.trim(),
    region: document.getElementById("cliRegion").value,
    plataformas_favoritas: document.getElementById("cliPlataformas").value,
    intereses: document.getElementById("cliIntereses").value
  };
  try {
    if (isEdit) {
      await apiFetch(`/api/clientes/${encodeURIComponent(cliente_id)}`, {
        method: "PUT",
        body: JSON.stringify(body)
      });
      showToast(`Cliente ${cliente_id} actualizado.`);
    } else {
      await apiFetch("/api/clientes", {
        method: "POST",
        body: JSON.stringify(body)
      });
      showToast(`Cliente ${cliente_id} creado.`);
    }
    closeModal("modalCliente");
    await loadClientes();
  } catch (err) {
    showToast(err.message, true);
  }
});

// ==================== VENTAS ====================
function populateVentaSelects() {
  const cliSel = document.getElementById("ventaCliente");
  const prodSel = document.getElementById("ventaProducto");
  const prevCli = cliSel.value;
  const prevProd = prodSel.value;

  cliSel.innerHTML = state.clientes
    .map((c) => `<option value="${escapeHtml(c.cliente_id)}">${escapeHtml(c.cliente_id)} — ${escapeHtml(c.nombre)}</option>`)
    .join("");
  if (prevCli && state.clientes.some((c) => c.cliente_id === prevCli)) cliSel.value = prevCli;

  prodSel.innerHTML = state.productos
    .map((p) => `<option value="${escapeHtml(p.codigo)}">${escapeHtml(p.codigo)} — ${escapeHtml(p.nombre)} (${formatCLP(p.precio)})</option>`)
    .join("");
  if (prevProd && state.productos.some((p) => p.codigo === prevProd)) prodSel.value = prevProd;

  updateVentaSedeSelect();
  updateVentaPreview();
}

function updateVentaSedeSelect() {
  const prodCode = document.getElementById("ventaProducto").value;
  const prod = state.productos.find((p) => p.codigo === prodCode);
  const sedeSel = document.getElementById("ventaSede");
  if (!prod || !prod.inventario_sedes) {
    sedeSel.innerHTML = "";
    return;
  }
  sedeSel.innerHTML = prod.inventario_sedes
    .map((s) => `<option value="${escapeHtml(s.sede)}">${escapeHtml(s.sede)} (Stock: ${escapeHtml(s.stock)})</option>`)
    .join("");
}

function updateVentaPreview() {
  const prodCode = document.getElementById("ventaProducto").value;
  const cant = Number(document.getElementById("ventaCantidad").value) || 0;
  const prod = state.productos.find((p) => p.codigo === prodCode);
  const preview = document.getElementById("ventaPreview");
  if (!prod || cant <= 0) {
    preview.textContent = "Selecciona producto y cantidad válida.";
    return;
  }
  const promoVig = prod.promocion && prod.promocion.vigente;
  const pct = promoVig ? prod.promocion.porcentaje : 0;
  const bruto = prod.precio * cant;
  const total = Math.round(bruto * (1 - pct / 100) * 100) / 100;
  preview.innerHTML = `
    Subtotal bruto: <strong>${formatCLP(bruto)}</strong> · Descuento: <strong>${escapeHtml(pct)}%</strong><br/>
    Total a cobrar: <strong style="color: var(--accent-mongo);">${formatCLP(total)}</strong>
  `;
}

document.getElementById("ventaProducto").addEventListener("change", () => {
  updateVentaSedeSelect();
  updateVentaPreview();
});
document.getElementById("ventaCantidad").addEventListener("input", updateVentaPreview);
document.getElementById("filtroEstadoVenta").addEventListener("change", () => loadVentas());

document.getElementById("formNuevaVenta").addEventListener("submit", async (e) => {
  e.preventDefault();
  const body = {
    cliente_id: document.getElementById("ventaCliente").value,
    producto_codigo: document.getElementById("ventaProducto").value,
    sede: document.getElementById("ventaSede").value,
    cantidad: Number(document.getElementById("ventaCantidad").value),
    metodo_pago: document.getElementById("ventaMetodoPago").value,
    vendedor: document.getElementById("ventaVendedor").value.trim()
  };
  try {
    const res = await apiFetch("/api/ventas", {
      method: "POST",
      body: JSON.stringify(body)
    });
    showToast(`Venta ${res.data.venta_id} registrada y stock descontado ($inc).`);
    await Promise.all([loadProductos(), loadVentas()]);
  } catch (err) {
    showToast(err.message, true);
  }
});

function renderVentas() {
  const list = document.getElementById("ventasList");
  if (state.ventas.length === 0) {
    list.innerHTML = `<div class="small-label">No hay ventas para mostrar.</div>`;
    return;
  }

  list.innerHTML = state.ventas
    .map((v) => {
      const itemsSummary = (v.items || [])
        .map((it) => `${escapeHtml(it.cantidad)}x ${escapeHtml(it.nombre_producto)} [${escapeHtml(it.producto_codigo)}]`)
        .join(" + ");

      return `
        <div class="venta-card">
          <div class="doc-head">
            <div>
              <span class="doc-code">${escapeHtml(v.venta_id)}</span> ·
              Ref cliente: <code>${escapeHtml(v.cliente_id)}</code> ·
              Sede: <strong>${escapeHtml(v.sede)}</strong>
            </div>
            <span class="type-pill estado-${escapeHtml(v.estado)}">${escapeHtml(v.estado)}</span>
          </div>
          <div style="font-size:0.88rem;">${itemsSummary}</div>
          <div class="kv-grid" style="font-size:0.82rem;">
            <div class="kv-item"><span>Total:</span> <strong style="color:var(--accent-mongo);">${formatCLP(v.total)}</strong></div>
            <div class="kv-item"><span>Pago / Vendedor:</span> ${escapeHtml(v.metodo_pago)} · ${escapeHtml(v.vendedor)}</div>
          </div>
          ${
            v.motivo_cancelacion
              ? `<div class="small-label" style="color:#FCA5A5;">Cancelación: ${escapeHtml(v.motivo_cancelacion)}</div>`
              : ""
          }
          <div class="card-actions" style="padding-top:6px;">
            <button class="btn btn-ghost btn-xs" data-json-venta="${escapeHtml(v.venta_id)}">Ver JSON</button>
            ${
              v.estado === "PENDIENTE"
                ? `<button class="btn btn-primary btn-xs" data-confirm-venta="${escapeHtml(v.venta_id)}">Confirmar ($set)</button>`
                : ""
            }
            ${
              v.estado !== "CANCELADA"
                ? `<button class="btn btn-warn btn-xs" data-cancel-venta="${escapeHtml(v.venta_id)}">Cancelar lógicamente ($set + $inc)</button>`
                : ""
            }
          </div>
        </div>
      `;
    })
    .join("");
}

document.getElementById("ventasList").addEventListener("click", async (e) => {
  const btn = e.target.closest("button");
  if (!btn) return;

  if (btn.dataset.jsonVenta) {
    const v = state.ventas.find((x) => x.venta_id === btn.dataset.jsonVenta);
    if (v) showJsonModal(`Documento Venta — ${v.venta_id}`, v);
  } else if (btn.dataset.confirmVenta) {
    try {
      await apiFetch(`/api/ventas/${encodeURIComponent(btn.dataset.confirmVenta)}/estado`, {
        method: "PATCH",
        body: JSON.stringify({ estado: "CONFIRMADA" })
      });
      showToast(`Venta ${btn.dataset.confirmVenta} confirmada.`);
      await loadVentas();
    } catch (err) {
      showToast(err.message, true);
    }
  } else if (btn.dataset.cancelVenta) {
    try {
      await apiFetch(`/api/ventas/${encodeURIComponent(btn.dataset.cancelVenta)}/estado`, {
        method: "PATCH",
        body: JSON.stringify({
          estado: "CANCELADA",
          motivo_cancelacion: "Anulación registrada en sistema preservando trazabilidad"
        })
      });
      showToast(`Venta ${btn.dataset.cancelVenta} cancelada lógicamente y stock restaurado ($inc).`);
      await Promise.all([loadProductos(), loadVentas()]);
    } catch (err) {
      showToast(err.message, true);
    }
  }
});

// ==================== GLOBAL ACTIONS & DRAWER ====================
document.getElementById("btnReconnect").addEventListener("click", async () => {
  try {
    const res = await apiFetch("/api/reconnect", { method: "POST" });
    if (res.ok) {
      showToast("Conectado a MongoDB exitosamente.");
      await loadAll();
    } else {
      showToast("MongoDB sigue sin responder. Revisa Docker o MONGODB_URI.", true);
    }
  } catch (err) {
    showToast(err.message, true);
  }
});

document.getElementById("btnSeed").addEventListener("click", async () => {
  try {
    await apiFetch("/api/seed", { method: "POST" });
    showToast("Base de datos restaurada con el dataset inicial STOG.");
    await loadAll();
  } catch (err) {
    showToast(err.message, true);
  }
});

document.getElementById("btnToggleDrawer").addEventListener("click", (e) => {
  const drawer = document.getElementById("mongoshDrawer");
  drawer.classList.toggle("minimized");
  e.target.textContent = drawer.classList.contains("minimized") ? "Expandir" : "Minimizar";
});

document.getElementById("btnClearLog").addEventListener("click", () => {
  document.getElementById("mongoshLog").innerHTML = "";
});

document.getElementById("btnCopyLastCmd").addEventListener("click", async () => {
  if (!state.lastCmd) return showToast("Aún no hay comandos registrados.", true);
  try {
    await navigator.clipboard.writeText(state.lastCmd);
    showToast("Comando copiado al portapapeles.");
  } catch {
    showToast("No se pudo copiar automáticamente.", true);
  }
});

// Initial load
loadAll();
