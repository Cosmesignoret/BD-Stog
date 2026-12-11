require("dotenv").config();
const path = require("path");
const express = require("express");
const cors = require("cors");
const { MongoClient } = require("mongodb");
const { getSeedData } = require("./seed_data");

const PORT = Number(process.env.PORT) || 3000;
const MONGODB_URI = process.env.MONGODB_URI || "mongodb://127.0.0.1:27017";
const MONGODB_DB = process.env.MONGODB_DB || "stog_nosql";

const app = express();
app.use(cors());
app.use(express.json({ limit: "1mb" }));
app.use(express.static(path.join(__dirname, "public")));

let mongoClient = null;
let mongoDb = null;
let lastMongoError = null;
let memoryStore = getSeedData();

function sanitizeUri(uri) {
  try {
    return uri.replace(/\/\/([^:@/]+):([^@/]+)@/, "//***:***@");
  } catch {
    return "mongodb://<configured>";
  }
}

function getMode() {
  return mongoDb ? "mongodb" : "fallback";
}

function parseArrayField(val) {
  if (Array.isArray(val)) {
    return val.map((item) => String(item).trim()).filter(Boolean);
  }
  if (typeof val === "string") {
    return val
      .split(",")
      .map((item) => item.trim())
      .filter(Boolean);
  }
  return [];
}

function buildProductPayload(body, existing = null) {
  const codigo = String(body.codigo || existing?.codigo || "").trim().toUpperCase();
  const nombre = String(body.nombre ?? existing?.nombre ?? "").trim();
  const tipo = String(body.tipo ?? existing?.tipo ?? "JUEGO").trim().toUpperCase();
  const categoria = String(body.categoria ?? existing?.categoria ?? tipo).trim().toUpperCase();
  const precio = Number(body.precio ?? existing?.precio);
  const activo = body.activo !== undefined ? Boolean(body.activo) : existing ? existing.activo : true;

  if (!codigo || !nombre || Number.isNaN(precio) || precio < 0) {
    throw new Error("Codigo, nombre y precio valido (>= 0) son obligatorios.");
  }

  const base = {
    codigo,
    nombre,
    tipo,
    categoria,
    precio,
    activo
  };

  // Atributos dinamicos por tipo (Esquema Flexible)
  if (tipo === "JUEGO") {
    base.plataformas = parseArrayField(body.plataformas ?? existing?.plataformas ?? ["PC"]);
    base.desarrolladora = String(body.desarrolladora ?? existing?.desarrolladora ?? "Estudio Independiente").trim();
    base.clasificacion_edad = String(body.clasificacion_edad ?? existing?.clasificacion_edad ?? "T (+13)").trim();
    base.modo_multijugador =
      body.modo_multijugador !== undefined
        ? Boolean(body.modo_multijugador)
        : Boolean(existing?.modo_multijugador);
  } else if (tipo === "ACCESORIO") {
    base.compatibilidad = parseArrayField(body.compatibilidad ?? existing?.compatibilidad ?? ["PC", "PS5"]);
    base.conectividad = String(body.conectividad ?? existing?.conectividad ?? "USB-C / Bluetooth").trim();
    base.bateria_horas = Number(body.bateria_horas ?? existing?.bateria_horas ?? 10);
    base.color = String(body.color ?? existing?.color ?? "Negro").trim();
  } else if (tipo === "CONSOLA") {
    base.almacenamiento_gb = Number(body.almacenamiento_gb ?? existing?.almacenamiento_gb ?? 1000);
    base.resolucion_maxima = String(body.resolucion_maxima ?? existing?.resolucion_maxima ?? "4K 60Hz").trim();
    base.controles_incluidos = Number(body.controles_incluidos ?? existing?.controles_incluidos ?? 1);
    base.garantia_meses = Number(body.garantia_meses ?? existing?.garantia_meses ?? 12);
  } else if (tipo === "GIFT_CARD") {
    base.entrega_digital =
      body.entrega_digital !== undefined ? Boolean(body.entrega_digital) : true;
    base.region_cuenta = String(body.region_cuenta ?? existing?.region_cuenta ?? "CL / LATAM").trim();
    base.monto_usd = Number(body.monto_usd ?? existing?.monto_usd ?? 20);
  }

  // Documento embebido: proveedor
  const provNombre = String(
    body.proveedor?.nombre ?? body.proveedor_nombre ?? existing?.proveedor?.nombre ?? "Distribuidora GameHouse"
  ).trim();
  const provRut = String(
    body.proveedor?.rut ?? body.proveedor_rut ?? existing?.proveedor?.rut ?? "76.111.111-1"
  ).trim();
  const provContacto = String(
    body.proveedor?.contacto ?? body.proveedor_contacto ?? existing?.proveedor?.contacto ?? "+56221111111"
  ).trim();
  base.proveedor = {
    rut: provRut,
    nombre: provNombre,
    contacto: provContacto
  };

  // Documento embebido: promocion (opcional / nullable)
  const promoPct =
    body.promocion?.porcentaje !== undefined
      ? Number(body.promocion.porcentaje)
      : body.promocion_porcentaje !== undefined && body.promocion_porcentaje !== ""
      ? Number(body.promocion_porcentaje)
      : existing?.promocion?.porcentaje ?? 0;

  if (body.promocion === null || promoPct <= 0) {
    base.promocion = null;
  } else {
    base.promocion = {
      descripcion: String(
        body.promocion?.descripcion ??
          body.promocion_descripcion ??
          existing?.promocion?.descripcion ??
          "Promocion vigente"
      ).trim(),
      porcentaje: promoPct,
      vigente:
        body.promocion?.vigente !== undefined
          ? Boolean(body.promocion.vigente)
          : body.promocion_vigente !== undefined
          ? Boolean(body.promocion_vigente)
          : existing?.promocion?.vigente ?? true
    };
  }

  // Array de subdocumentos: inventario_sedes
  if (Array.isArray(body.inventario_sedes) && body.inventario_sedes.length > 0) {
    base.inventario_sedes = body.inventario_sedes.map((s) => ({
      sede: String(s.sede).trim(),
      region: String(s.region || "Metropolitana").trim(),
      stock: Math.max(0, Number(s.stock) || 0),
      stock_minimo: Math.max(0, Number(s.stock_minimo) || 3)
    }));
  } else if (existing?.inventario_sedes) {
    base.inventario_sedes = existing.inventario_sedes;
  } else {
    const sede = String(body.sede || "STOG Santiago Centro").trim();
    const region = String(body.region || (sede.includes("Vina") ? "Valparaiso" : "Metropolitana")).trim();
    const stock = Math.max(0, Number(body.stock ?? 10));
    const stockMin = Math.max(0, Number(body.stock_minimo ?? 3));
    base.inventario_sedes = [{ sede, region, stock, stock_minimo: stockMin }];
  }

  // Array simple: etiquetas
  const tags = parseArrayField(body.etiquetas ?? existing?.etiquetas ?? [categoria]);
  base.etiquetas = tags.length > 0 ? tags : [tipo];

  return base;
}

async function seedDatabase(targetDb) {
  const { productos, clientes, ventas } = getSeedData();
  if (targetDb) {
    await targetDb.collection("productos").deleteMany({});
    await targetDb.collection("clientes").deleteMany({});
    await targetDb.collection("ventas").deleteMany({});
    await targetDb.collection("productos").insertMany(productos);
    await targetDb.collection("clientes").insertMany(clientes);
    await targetDb.collection("ventas").insertMany(ventas);
    await targetDb.collection("productos").createIndex({ codigo: 1 }, { unique: true });
    await targetDb.collection("clientes").createIndex({ cliente_id: 1 }, { unique: true });
    await targetDb.collection("ventas").createIndex({ venta_id: 1 }, { unique: true });
  } else {
    memoryStore = getSeedData();
  }
}

async function connectMongo() {
  try {
    if (mongoClient) {
      await mongoClient.close().catch(() => {});
    }
    const client = new MongoClient(MONGODB_URI, {
      serverSelectionTimeoutMS: 2500,
      connectTimeoutMS: 2500
    });
    await client.connect();
    const db = client.db(MONGODB_DB);
    await db.command({ ping: 1 });

    const [pCount, cCount, vCount] = await Promise.all([
      db.collection("productos").countDocuments(),
      db.collection("clientes").countDocuments(),
      db.collection("ventas").countDocuments()
    ]);

    if (pCount === 0 && cCount === 0 && vCount === 0) {
      await seedDatabase(db);
    }

    mongoClient = client;
    mongoDb = db;
    lastMongoError = null;
    return true;
  } catch (err) {
    mongoDb = null;
    lastMongoError = err.message;
    return false;
  }
}

async function getCounts() {
  if (mongoDb) {
    const [productos, clientes, ventas] = await Promise.all([
      mongoDb.collection("productos").countDocuments(),
      mongoDb.collection("clientes").countDocuments(),
      mongoDb.collection("ventas").countDocuments()
    ]);
    return { productos, clientes, ventas };
  }
  return {
    productos: memoryStore.productos.length,
    clientes: memoryStore.clientes.length,
    ventas: memoryStore.ventas.length
  };
}

// ============================================================================
// ENDPOINTS DE ESTADO Y SEED
// ============================================================================

app.get("/api/status", async (req, res) => {
  try {
    const counts = await getCounts();
    res.json({
      ok: true,
      mode: getMode(),
      db: MONGODB_DB,
      uri: sanitizeUri(MONGODB_URI),
      lastError: lastMongoError,
      counts
    });
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message });
  }
});

app.post("/api/reconnect", async (req, res) => {
  const connected = await connectMongo();
  const counts = await getCounts();
  res.json({
    ok: connected,
    mode: getMode(),
    db: MONGODB_DB,
    uri: sanitizeUri(MONGODB_URI),
    lastError: lastMongoError,
    counts,
    mongosh: `use ${MONGODB_DB}`
  });
});

app.post("/api/seed", async (req, res) => {
  try {
    await seedDatabase(mongoDb);
    const counts = await getCounts();
    res.json({
      ok: true,
      mode: getMode(),
      counts,
      mongosh: `db.productos.insertMany([...]); db.clientes.insertMany([...]); db.ventas.insertMany([...]);`
    });
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

// ============================================================================
// CRUD PRODUCTOS
// ============================================================================

app.get("/api/productos", async (req, res) => {
  try {
    const { tipo, region, etiqueta, precioMax, q } = req.query;
    const filter = {};
    if (tipo) filter.tipo = String(tipo).trim().toUpperCase();
    if (region) filter["inventario_sedes.region"] = String(region).trim();
    if (etiqueta) filter.etiquetas = String(etiqueta).trim();
    if (precioMax !== undefined && precioMax !== "") {
      const num = Number(precioMax);
      if (!Number.isNaN(num)) filter.precio = { $lte: num };
    }
    if (q) {
      const regex = new RegExp(String(q).trim().replace(/[.*+?^${}()|[\]\\]/g, "\\$&"), "i");
      filter.$or = [{ nombre: regex }, { codigo: regex }, { desarrolladora: regex }];
    }

    let data;
    if (mongoDb) {
      data = await mongoDb.collection("productos").find(filter).sort({ codigo: 1 }).toArray();
    } else {
      data = memoryStore.productos
        .filter((p) => {
          if (filter.tipo && p.tipo !== filter.tipo) return false;
          if (filter["inventario_sedes.region"]) {
            const match = (p.inventario_sedes || []).some(
              (s) => s.region.toLowerCase() === filter["inventario_sedes.region"].toLowerCase()
            );
            if (!match) return false;
          }
          if (filter.etiquetas) {
            const matchTag = (p.etiquetas || []).some(
              (t) => t.toLowerCase() === filter.etiquetas.toLowerCase()
            );
            if (!matchTag) return false;
          }
          if (filter.precio && !(p.precio <= filter.precio.$lte)) return false;
          if (q) {
            const term = String(q).trim().toLowerCase();
            const haystack = `${p.codigo} ${p.nombre} ${p.desarrolladora || ""}`.toLowerCase();
            if (!haystack.includes(term)) return false;
          }
          return true;
        })
        .sort((a, b) => a.codigo.localeCompare(b.codigo));
    }

    const displayFilter = { ...filter };
    if (displayFilter.$or) delete displayFilter.$or;
    const mongosh = `db.productos.find(${JSON.stringify(displayFilter)})`;

    res.json({ ok: true, mode: getMode(), data, mongosh });
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.get("/api/productos/:codigo", async (req, res) => {
  try {
    const codigo = String(req.params.codigo).trim().toUpperCase();
    const doc = mongoDb
      ? await mongoDb.collection("productos").findOne({ codigo })
      : memoryStore.productos.find((p) => p.codigo === codigo);

    if (!doc) {
      return res.status(404).json({ ok: false, error: `Producto ${codigo} no encontrado.`, mode: getMode() });
    }
    res.json({
      ok: true,
      mode: getMode(),
      data: doc,
      mongosh: `db.productos.findOne({ codigo: "${codigo}" })`
    });
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.post("/api/productos", async (req, res) => {
  try {
    const nuevo = buildProductPayload(req.body);
    if (mongoDb) {
      const exists = await mongoDb.collection("productos").findOne({ codigo: nuevo.codigo });
      if (exists) {
        return res.status(409).json({ ok: false, error: `Ya existe un producto con codigo ${nuevo.codigo}.`, mode: getMode() });
      }
      await mongoDb.collection("productos").insertOne(nuevo);
    } else {
      if (memoryStore.productos.some((p) => p.codigo === nuevo.codigo)) {
        return res.status(409).json({ ok: false, error: `Ya existe un producto con codigo ${nuevo.codigo}.`, mode: getMode() });
      }
      memoryStore.productos.push(nuevo);
    }
    res.status(201).json({
      ok: true,
      mode: getMode(),
      data: nuevo,
      mongosh: `db.productos.insertOne(${JSON.stringify(nuevo)})`
    });
  } catch (err) {
    res.status(400).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.put("/api/productos/:codigo", async (req, res) => {
  try {
    const codigo = String(req.params.codigo).trim().toUpperCase();
    const existing = mongoDb
      ? await mongoDb.collection("productos").findOne({ codigo })
      : memoryStore.productos.find((p) => p.codigo === codigo);

    if (!existing) {
      return res.status(404).json({ ok: false, error: `Producto ${codigo} no encontrado.`, mode: getMode() });
    }

    const updatedPayload = buildProductPayload({ ...req.body, codigo }, existing);
    const { codigo: _c, ...setFields } = updatedPayload;

    if (mongoDb) {
      await mongoDb.collection("productos").updateOne({ codigo }, { $set: setFields });
      const refreshed = await mongoDb.collection("productos").findOne({ codigo });
      return res.json({
        ok: true,
        mode: getMode(),
        data: refreshed,
        mongosh: `db.productos.updateOne({ codigo: "${codigo}" }, { $set: ${JSON.stringify(setFields)} })`
      });
    } else {
      const idx = memoryStore.productos.findIndex((p) => p.codigo === codigo);
      memoryStore.productos[idx] = { ...existing, ...setFields, codigo };
      return res.json({
        ok: true,
        mode: getMode(),
        data: memoryStore.productos[idx],
        mongosh: `db.productos.updateOne({ codigo: "${codigo}" }, { $set: ${JSON.stringify(setFields)} })`
      });
    }
  } catch (err) {
    res.status(400).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.patch("/api/productos/:codigo/stock", async (req, res) => {
  try {
    const codigo = String(req.params.codigo).trim().toUpperCase();
    const sede = String(req.body.sede || "").trim();
    const delta = Number(req.body.delta);

    if (!sede || Number.isNaN(delta) || delta === 0 || !Number.isInteger(delta)) {
      return res.status(400).json({ ok: false, error: "Sede y delta entero distinto de cero son requeridos.", mode: getMode() });
    }

    const doc = mongoDb
      ? await mongoDb.collection("productos").findOne({ codigo })
      : memoryStore.productos.find((p) => p.codigo === codigo);

    if (!doc) {
      return res.status(404).json({ ok: false, error: `Producto ${codigo} no encontrado.`, mode: getMode() });
    }

    const sedeObj = (doc.inventario_sedes || []).find((s) => s.sede === sede);
    if (!sedeObj) {
      return res.status(404).json({ ok: false, error: `Sede "${sede}" no encontrada en el producto ${codigo}.`, mode: getMode() });
    }

    if (sedeObj.stock + delta < 0) {
      return res.status(400).json({
        ok: false,
        error: `Stock insuficiente en ${sede} (actual: ${sedeObj.stock}). No puede quedar negativo.`,
        mode: getMode()
      });
    }

    if (mongoDb) {
      await mongoDb
        .collection("productos")
        .updateOne({ codigo, "inventario_sedes.sede": sede }, { $inc: { "inventario_sedes.$.stock": delta } });
      const refreshed = await mongoDb.collection("productos").findOne({ codigo });
      return res.json({
        ok: true,
        mode: getMode(),
        data: refreshed,
        mongosh: `db.productos.updateOne({ codigo: "${codigo}", "inventario_sedes.sede": "${sede}" }, { $inc: { "inventario_sedes.$.stock": ${delta} } })`
      });
    } else {
      sedeObj.stock += delta;
      return res.json({
        ok: true,
        mode: getMode(),
        data: doc,
        mongosh: `db.productos.updateOne({ codigo: "${codigo}", "inventario_sedes.sede": "${sede}" }, { $inc: { "inventario_sedes.$.stock": ${delta} } })`
      });
    }
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.patch("/api/productos/:codigo/etiquetas", async (req, res) => {
  try {
    const codigo = String(req.params.codigo).trim().toUpperCase();
    const action = String(req.body.action || "").trim().toLowerCase();
    const etiqueta = String(req.body.etiqueta || "").trim();

    if (!etiqueta || !["push", "pull"].includes(action)) {
      return res.status(400).json({ ok: false, error: "Se requiere action ('push' o 'pull') y etiqueta.", mode: getMode() });
    }

    const doc = mongoDb
      ? await mongoDb.collection("productos").findOne({ codigo })
      : memoryStore.productos.find((p) => p.codigo === codigo);

    if (!doc) {
      return res.status(404).json({ ok: false, error: `Producto ${codigo} no encontrado.`, mode: getMode() });
    }

    const op = action === "push" ? { $addToSet: { etiquetas: etiqueta } } : { $pull: { etiquetas: etiqueta } };
    const mongoshOp = action === "push" ? `{ $addToSet: { etiquetas: "${etiqueta}" } }` : `{ $pull: { etiquetas: "${etiqueta}" } }`;

    if (mongoDb) {
      await mongoDb.collection("productos").updateOne({ codigo }, op);
      const refreshed = await mongoDb.collection("productos").findOne({ codigo });
      return res.json({
        ok: true,
        mode: getMode(),
        data: refreshed,
        mongosh: `db.productos.updateOne({ codigo: "${codigo}" }, ${mongoshOp})`
      });
    } else {
      doc.etiquetas = doc.etiquetas || [];
      if (action === "push") {
        if (!doc.etiquetas.includes(etiqueta)) doc.etiquetas.push(etiqueta);
      } else {
        doc.etiquetas = doc.etiquetas.filter((t) => t !== etiqueta);
      }
      return res.json({
        ok: true,
        mode: getMode(),
        data: doc,
        mongosh: `db.productos.updateOne({ codigo: "${codigo}" }, ${mongoshOp})`
      });
    }
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.delete("/api/productos/:codigo", async (req, res) => {
  try {
    const codigo = String(req.params.codigo).trim().toUpperCase();
    if (mongoDb) {
      const existing = await mongoDb.collection("productos").findOne({ codigo });
      if (!existing) {
        return res.status(404).json({ ok: false, error: `Producto ${codigo} no encontrado.`, mode: getMode() });
      }
      const delRes = await mongoDb.collection("productos").deleteOne({ codigo });
      return res.json({
        ok: true,
        mode: getMode(),
        data: { deletedCount: delRes.deletedCount, deletedDoc: existing },
        mongosh: `db.productos.find({ codigo: "${codigo}" }); db.productos.deleteOne({ codigo: "${codigo}" });`
      });
    } else {
      const idx = memoryStore.productos.findIndex((p) => p.codigo === codigo);
      if (idx === -1) {
        return res.status(404).json({ ok: false, error: `Producto ${codigo} no encontrado.`, mode: getMode() });
      }
      const [deletedDoc] = memoryStore.productos.splice(idx, 1);
      return res.json({
        ok: true,
        mode: getMode(),
        data: { deletedCount: 1, deletedDoc },
        mongosh: `db.productos.find({ codigo: "${codigo}" }); db.productos.deleteOne({ codigo: "${codigo}" });`
      });
    }
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

// ============================================================================
// CRUD CLIENTES
// ============================================================================

app.get("/api/clientes", async (req, res) => {
  try {
    const data = mongoDb
      ? await mongoDb.collection("clientes").find({}).sort({ cliente_id: 1 }).toArray()
      : [...memoryStore.clientes].sort((a, b) => a.cliente_id.localeCompare(b.cliente_id));

    res.json({
      ok: true,
      mode: getMode(),
      data,
      mongosh: `db.clientes.find({})`
    });
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.post("/api/clientes", async (req, res) => {
  try {
    const cliente_id = String(req.body.cliente_id || "").trim().toUpperCase();
    const rut = String(req.body.rut || "").trim();
    const nombre = String(req.body.nombre || "").trim();
    const email = String(req.body.email || "").trim().toLowerCase();

    if (!cliente_id || !rut || !nombre || !email) {
      return res.status(400).json({ ok: false, error: "cliente_id, rut, nombre y email son obligatorios.", mode: getMode() });
    }

    const nuevo = {
      cliente_id,
      rut,
      nombre,
      email,
      direccion: {
        calle: String(req.body.direccion?.calle ?? req.body.calle ?? "").trim(),
        comuna: String(req.body.direccion?.comuna ?? req.body.comuna ?? "Santiago").trim(),
        region: String(req.body.direccion?.region ?? req.body.region ?? "Metropolitana").trim()
      },
      plataformas_favoritas: parseArrayField(req.body.plataformas_favoritas ?? ["PC"]),
      intereses: parseArrayField(req.body.intereses ?? ["RPG"]),
      activo: req.body.activo !== undefined ? Boolean(req.body.activo) : true
    };

    if (mongoDb) {
      const exists = await mongoDb.collection("clientes").findOne({ cliente_id });
      if (exists) {
        return res.status(409).json({ ok: false, error: `Ya existe el cliente ${cliente_id}.`, mode: getMode() });
      }
      await mongoDb.collection("clientes").insertOne(nuevo);
    } else {
      if (memoryStore.clientes.some((c) => c.cliente_id === cliente_id)) {
        return res.status(409).json({ ok: false, error: `Ya existe el cliente ${cliente_id}.`, mode: getMode() });
      }
      memoryStore.clientes.push(nuevo);
    }

    res.status(201).json({
      ok: true,
      mode: getMode(),
      data: nuevo,
      mongosh: `db.clientes.insertOne(${JSON.stringify(nuevo)})`
    });
  } catch (err) {
    res.status(400).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.put("/api/clientes/:cliente_id", async (req, res) => {
  try {
    const cliente_id = String(req.params.cliente_id).trim().toUpperCase();
    const existing = mongoDb
      ? await mongoDb.collection("clientes").findOne({ cliente_id })
      : memoryStore.clientes.find((c) => c.cliente_id === cliente_id);

    if (!existing) {
      return res.status(404).json({ ok: false, error: `Cliente ${cliente_id} no encontrado.`, mode: getMode() });
    }

    const setFields = {
      rut: String(req.body.rut ?? existing.rut).trim(),
      nombre: String(req.body.nombre ?? existing.nombre).trim(),
      email: String(req.body.email ?? existing.email).trim().toLowerCase(),
      direccion: {
        calle: String(req.body.direccion?.calle ?? req.body.calle ?? existing.direccion?.calle ?? "").trim(),
        comuna: String(req.body.direccion?.comuna ?? req.body.comuna ?? existing.direccion?.comuna ?? "").trim(),
        region: String(req.body.direccion?.region ?? req.body.region ?? existing.direccion?.region ?? "").trim()
      },
      plataformas_favoritas: parseArrayField(req.body.plataformas_favoritas ?? existing.plataformas_favoritas),
      intereses: parseArrayField(req.body.intereses ?? existing.intereses),
      activo: req.body.activo !== undefined ? Boolean(req.body.activo) : existing.activo
    };

    if (mongoDb) {
      await mongoDb.collection("clientes").updateOne({ cliente_id }, { $set: setFields });
      const refreshed = await mongoDb.collection("clientes").findOne({ cliente_id });
      return res.json({
        ok: true,
        mode: getMode(),
        data: refreshed,
        mongosh: `db.clientes.updateOne({ cliente_id: "${cliente_id}" }, { $set: ${JSON.stringify(setFields)} })`
      });
    } else {
      const idx = memoryStore.clientes.findIndex((c) => c.cliente_id === cliente_id);
      memoryStore.clientes[idx] = { ...existing, ...setFields, cliente_id };
      return res.json({
        ok: true,
        mode: getMode(),
        data: memoryStore.clientes[idx],
        mongosh: `db.clientes.updateOne({ cliente_id: "${cliente_id}" }, { $set: ${JSON.stringify(setFields)} })`
      });
    }
  } catch (err) {
    res.status(400).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.patch("/api/clientes/:cliente_id/intereses", async (req, res) => {
  try {
    const cliente_id = String(req.params.cliente_id).trim().toUpperCase();
    const action = String(req.body.action || "").trim().toLowerCase();
    const interes = String(req.body.interes || "").trim();

    if (!interes || !["push", "pull"].includes(action)) {
      return res.status(400).json({ ok: false, error: "Se requiere action ('push' o 'pull') e interes.", mode: getMode() });
    }

    const doc = mongoDb
      ? await mongoDb.collection("clientes").findOne({ cliente_id })
      : memoryStore.clientes.find((c) => c.cliente_id === cliente_id);

    if (!doc) {
      return res.status(404).json({ ok: false, error: `Cliente ${cliente_id} no encontrado.`, mode: getMode() });
    }

    const op = action === "push" ? { $addToSet: { intereses: interes } } : { $pull: { intereses: interes } };
    const mongoshOp = action === "push" ? `{ $addToSet: { intereses: "${interes}" } }` : `{ $pull: { intereses: "${interes}" } }`;

    if (mongoDb) {
      await mongoDb.collection("clientes").updateOne({ cliente_id }, op);
      const refreshed = await mongoDb.collection("clientes").findOne({ cliente_id });
      return res.json({
        ok: true,
        mode: getMode(),
        data: refreshed,
        mongosh: `db.clientes.updateOne({ cliente_id: "${cliente_id}" }, ${mongoshOp})`
      });
    } else {
      doc.intereses = doc.intereses || [];
      if (action === "push") {
        if (!doc.intereses.includes(interes)) doc.intereses.push(interes);
      } else {
        doc.intereses = doc.intereses.filter((i) => i !== interes);
      }
      return res.json({
        ok: true,
        mode: getMode(),
        data: doc,
        mongosh: `db.clientes.updateOne({ cliente_id: "${cliente_id}" }, ${mongoshOp})`
      });
    }
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.delete("/api/clientes/:cliente_id", async (req, res) => {
  try {
    const cliente_id = String(req.params.cliente_id).trim().toUpperCase();
    if (mongoDb) {
      const existing = await mongoDb.collection("clientes").findOne({ cliente_id });
      if (!existing) {
        return res.status(404).json({ ok: false, error: `Cliente ${cliente_id} no encontrado.`, mode: getMode() });
      }
      const delRes = await mongoDb.collection("clientes").deleteOne({ cliente_id });
      return res.json({
        ok: true,
        mode: getMode(),
        data: { deletedCount: delRes.deletedCount, deletedDoc: existing },
        mongosh: `db.clientes.find({ cliente_id: "${cliente_id}" }); db.clientes.deleteOne({ cliente_id: "${cliente_id}" });`
      });
    } else {
      const idx = memoryStore.clientes.findIndex((c) => c.cliente_id === cliente_id);
      if (idx === -1) {
        return res.status(404).json({ ok: false, error: `Cliente ${cliente_id} no encontrado.`, mode: getMode() });
      }
      const [deletedDoc] = memoryStore.clientes.splice(idx, 1);
      return res.json({
        ok: true,
        mode: getMode(),
        data: { deletedCount: 1, deletedDoc },
        mongosh: `db.clientes.find({ cliente_id: "${cliente_id}" }); db.clientes.deleteOne({ cliente_id: "${cliente_id}" });`
      });
    }
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

// ============================================================================
// CRUD VENTAS (REFERENCIAS LOGICAS + DESCUENTO AUTOMATICO + CANCELACION LOGICA)
// ============================================================================

app.get("/api/ventas", async (req, res) => {
  try {
    const { estado, cliente_id } = req.query;
    const filter = {};
    if (estado) filter.estado = String(estado).trim().toUpperCase();
    if (cliente_id) filter.cliente_id = String(cliente_id).trim().toUpperCase();

    const data = mongoDb
      ? await mongoDb.collection("ventas").find(filter).sort({ venta_id: -1 }).toArray()
      : memoryStore.ventas
          .filter((v) => {
            if (filter.estado && v.estado !== filter.estado) return false;
            if (filter.cliente_id && v.cliente_id !== filter.cliente_id) return false;
            return true;
          })
          .sort((a, b) => b.venta_id.localeCompare(a.venta_id));

    res.json({
      ok: true,
      mode: getMode(),
      data,
      mongosh: `db.ventas.find(${JSON.stringify(filter)})`
    });
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.post("/api/ventas", async (req, res) => {
  try {
    const cliente_id = String(req.body.cliente_id || "").trim().toUpperCase();
    const producto_codigo = String(req.body.producto_codigo || "").trim().toUpperCase();
    const sede = String(req.body.sede || "").trim();
    const vendedor = String(req.body.vendedor || "Camila Fuentes").trim();
    const metodo_pago = String(req.body.metodo_pago || "DEBITO").trim().toUpperCase();
    const cantidad = Number(req.body.cantidad);
    const estadoInicial = String(req.body.estado || "CONFIRMADA").trim().toUpperCase();

    if (!cliente_id || !producto_codigo || !sede || !Number.isInteger(cantidad) || cantidad <= 0) {
      return res.status(400).json({
        ok: false,
        error: "cliente_id, producto_codigo, sede y cantidad entera > 0 son obligatorios.",
        mode: getMode()
      });
    }

    if (!["EFECTIVO", "DEBITO", "CREDITO", "TRANSFERENCIA"].includes(metodo_pago)) {
      return res.status(400).json({ ok: false, error: "Metodo de pago invalido.", mode: getMode() });
    }

    const cliente = mongoDb
      ? await mongoDb.collection("clientes").findOne({ cliente_id })
      : memoryStore.clientes.find((c) => c.cliente_id === cliente_id);
    if (!cliente) {
      return res.status(404).json({ ok: false, error: `Referencia logica invalida: cliente ${cliente_id} no existe.`, mode: getMode() });
    }

    const producto = mongoDb
      ? await mongoDb.collection("productos").findOne({ codigo: producto_codigo })
      : memoryStore.productos.find((p) => p.codigo === producto_codigo);
    if (!producto) {
      return res.status(404).json({ ok: false, error: `Referencia logica invalida: producto ${producto_codigo} no existe.`, mode: getMode() });
    }

    const sedeObj = (producto.inventario_sedes || []).find((s) => s.sede === sede);
    if (!sedeObj) {
      return res.status(400).json({ ok: false, error: `El producto ${producto_codigo} no tiene inventario en ${sede}.`, mode: getMode() });
    }
    if (sedeObj.stock < cantidad) {
      return res.status(400).json({
        ok: false,
        error: `Stock insuficiente en ${sede} (disponible: ${sedeObj.stock}, solicitado: ${cantidad}).`,
        mode: getMode()
      });
    }

    const descuentoPct = producto.promocion && producto.promocion.vigente ? Number(producto.promocion.porcentaje) || 0 : 0;
    const subtotalBruto = producto.precio * cantidad;
    const descuentoMonto = Math.round(subtotalBruto * (descuentoPct / 100) * 100) / 100;
    const total = Math.round((subtotalBruto - descuentoMonto) * 100) / 100;
    const precioUnitFinal = Math.round((total / cantidad) * 100) / 100;

    let venta_id = req.body.venta_id ? String(req.body.venta_id).trim().toUpperCase() : "";
    if (!venta_id) {
      const allVentas = mongoDb
        ? await mongoDb.collection("ventas").find({}, { projection: { venta_id: 1 } }).toArray()
        : memoryStore.ventas;
      const maxNum = allVentas.reduce((max, v) => {
        const m = /^VEN(\d+)$/.exec(v.venta_id);
        return m ? Math.max(max, Number(m[1])) : max;
      }, 0);
      venta_id = `VEN${String(maxNum + 1).padStart(3, "0")}`;
    }

    const nuevaVenta = {
      venta_id,
      cliente_id,
      sede,
      vendedor,
      fecha_venta: new Date().toISOString(),
      metodo_pago,
      items: [
        {
          producto_codigo,
          nombre_producto: producto.nombre,
          cantidad,
          precio_unitario: precioUnitFinal,
          descuento_pct: descuentoPct,
          subtotal: total
        }
      ],
      total,
      estado: ["CONFIRMADA", "PENDIENTE"].includes(estadoInicial) ? estadoInicial : "CONFIRMADA"
    };

    if (mongoDb) {
      await mongoDb.collection("ventas").insertOne(nuevaVenta);
      await mongoDb
        .collection("productos")
        .updateOne({ codigo: producto_codigo, "inventario_sedes.sede": sede }, { $inc: { "inventario_sedes.$.stock": -cantidad } });
    } else {
      memoryStore.ventas.push(nuevaVenta);
      sedeObj.stock -= cantidad;
    }

    res.status(201).json({
      ok: true,
      mode: getMode(),
      data: nuevaVenta,
      mongosh: `db.ventas.insertOne(${JSON.stringify(nuevaVenta)}); db.productos.updateOne({ codigo: "${producto_codigo}", "inventario_sedes.sede": "${sede}" }, { $inc: { "inventario_sedes.$.stock": -${cantidad} } });`
    });
  } catch (err) {
    res.status(400).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.patch("/api/ventas/:venta_id/estado", async (req, res) => {
  try {
    const venta_id = String(req.params.venta_id).trim().toUpperCase();
    const estado = String(req.body.estado || "").trim().toUpperCase();
    const motivo = String(req.body.motivo_cancelacion || "Cancelacion solicitada en sistema").trim();

    if (!["CONFIRMADA", "PENDIENTE", "CANCELADA"].includes(estado)) {
      return res.status(400).json({ ok: false, error: "Estado debe ser CONFIRMADA, PENDIENTE o CANCELADA.", mode: getMode() });
    }

    const venta = mongoDb
      ? await mongoDb.collection("ventas").findOne({ venta_id })
      : memoryStore.ventas.find((v) => v.venta_id === venta_id);

    if (!venta) {
      return res.status(404).json({ ok: false, error: `Venta ${venta_id} no encontrada.`, mode: getMode() });
    }

    // Regla de negocio: una venta CANCELADA es un estado final.
    // Su stock ya fue devuelto al inventario; reactivarla inflaria el stock.
    if (venta.estado === "CANCELADA" && estado !== "CANCELADA") {
      return res.status(400).json({
        ok: false,
        error: `La venta ${venta_id} ya fue cancelada y no puede reactivarse. Registre una venta nueva.`,
        mode: getMode()
      });
    }

    const setFields = { estado };
    let restoredStock = false;
    const extraCmds = [];

    if (estado === "CANCELADA" && venta.estado !== "CANCELADA") {
      setFields.motivo_cancelacion = motivo;
      setFields.fecha_cancelacion = new Date().toISOString();
      restoredStock = true;
    }

    if (mongoDb) {
      await mongoDb.collection("ventas").updateOne({ venta_id }, { $set: setFields });
      if (restoredStock) {
        for (const item of venta.items || []) {
          await mongoDb.collection("productos").updateOne(
            { codigo: item.producto_codigo, "inventario_sedes.sede": venta.sede },
            { $inc: { "inventario_sedes.$.stock": item.cantidad } }
          );
          extraCmds.push(
            `db.productos.updateOne({ codigo: "${item.producto_codigo}", "inventario_sedes.sede": "${venta.sede}" }, { $inc: { "inventario_sedes.$.stock": ${item.cantidad} } });`
          );
        }
      }
      const refreshed = await mongoDb.collection("ventas").findOne({ venta_id });
      return res.json({
        ok: true,
        mode: getMode(),
        data: refreshed,
        mongosh: `db.ventas.updateOne({ venta_id: "${venta_id}" }, { $set: ${JSON.stringify(setFields)} }); ${extraCmds.join(" ")}`
      });
    } else {
      Object.assign(venta, setFields);
      if (restoredStock) {
        for (const item of venta.items || []) {
          const prod = memoryStore.productos.find((p) => p.codigo === item.producto_codigo);
          const sedeObj = prod?.inventario_sedes?.find((s) => s.sede === venta.sede);
          if (sedeObj) sedeObj.stock += item.cantidad;
          extraCmds.push(
            `db.productos.updateOne({ codigo: "${item.producto_codigo}", "inventario_sedes.sede": "${venta.sede}" }, { $inc: { "inventario_sedes.$.stock": ${item.cantidad} } });`
          );
        }
      }
      return res.json({
        ok: true,
        mode: getMode(),
        data: venta,
        mongosh: `db.ventas.updateOne({ venta_id: "${venta_id}" }, { $set: ${JSON.stringify(setFields)} }); ${extraCmds.join(" ")}`
      });
    }
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

app.delete("/api/ventas/:venta_id", async (req, res) => {
  try {
    const venta_id = String(req.params.venta_id).trim().toUpperCase();
    if (mongoDb) {
      const existing = await mongoDb.collection("ventas").findOne({ venta_id });
      if (!existing) {
        return res.status(404).json({ ok: false, error: `Venta ${venta_id} no encontrada.`, mode: getMode() });
      }
      const delRes = await mongoDb.collection("ventas").deleteOne({ venta_id });
      return res.json({
        ok: true,
        mode: getMode(),
        data: { deletedCount: delRes.deletedCount, deletedDoc: existing },
        mongosh: `db.ventas.find({ venta_id: "${venta_id}" }); db.ventas.deleteOne({ venta_id: "${venta_id}" });`
      });
    } else {
      const idx = memoryStore.ventas.findIndex((v) => v.venta_id === venta_id);
      if (idx === -1) {
        return res.status(404).json({ ok: false, error: `Venta ${venta_id} no encontrada.`, mode: getMode() });
      }
      const [deletedDoc] = memoryStore.ventas.splice(idx, 1);
      return res.json({
        ok: true,
        mode: getMode(),
        data: { deletedCount: 1, deletedDoc },
        mongosh: `db.ventas.find({ venta_id: "${venta_id}" }); db.ventas.deleteOne({ venta_id: "${venta_id}" });`
      });
    }
  } catch (err) {
    res.status(500).json({ ok: false, error: err.message, mode: getMode() });
  }
});

// ============================================================================
// ARRANQUE DEL SERVIDOR
// ============================================================================
async function startServer() {
  const connected = await connectMongo();
  app.listen(PORT, () => {
    console.log(`STOG NoSQL CRUD activo en http://localhost:${PORT}`);
    console.log(`Modo de base de datos: ${connected ? `MongoDB conectado (${MONGODB_DB})` : `Fallback en memoria (${lastMongoError})`}`);
  });
}

startServer();
