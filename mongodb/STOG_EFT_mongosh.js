// ============================================================================
// BDY1103 - TALLER DE BASE DE DATOS
// EVALUACION PARCIAL N° 3 - BASES DE DATOS NO RELACIONALES (MONGODB)
// CASO: STOG - TIENDA DE VIDEOJUEGOS
// ============================================================================
// Ejecucion completa por archivo:
//   mongosh --file STOG_EFT_mongosh.js
// O paso a paso dentro de mongosh (si prefieres en consola: use stog_nosql)
// ============================================================================

// Seleccionar base de datos de trabajo (equivalente programatico a `use stog_nosql`)
db = db.getSiblingDB("stog_nosql");
print("=== BASE DE DATOS ACTIVA: " + db.getName() + " ===");

// Limpieza previa para ejecuciones repetibles y deterministas
db.productos.drop();
db.clientes.drop();
db.ventas.drop();

// ============================================================================
// 1. CREATE - POBLADO INICIAL DEL MODELO DOCUMENTAL (3 COLECCIONES)
// ============================================================================
// Coleccion 1: productos
// Demuestra:
//  - Esquema flexible (JUEGO, ACCESORIO, CONSOLA, GIFT_CARD con campos propios)
//  - Documentos embebidos (proveedor, promocion)
//  - Arrays de subdocumentos (inventario_sedes para modelo multisede)
//  - Arrays simples (plataformas / compatibilidad, etiquetas)
// ============================================================================

db.productos.insertMany([
  {
    codigo: "PRD001",
    nombre: "The Witcher 3: Wild Hunt",
    tipo: "JUEGO",
    categoria: "RPG",
    precio: 29990,
    activo: true,
    plataformas: ["PC", "PS5"],
    desarrolladora: "CD Projekt Red",
    clasificacion_edad: "M (+17)",
    modo_multijugador: false,
    proveedor: {
      rut: "76.111.111-1",
      nombre: "Distribuidora GameHouse",
      contacto: "+56221111111"
    },
    promocion: {
      descripcion: "Descuento lanzamiento",
      porcentaje: 10,
      vigente: true
    },
    inventario_sedes: [
      { sede: "STOG Santiago Centro", region: "Metropolitana", stock: 40, stock_minimo: 5 },
      { sede: "STOG Providencia", region: "Metropolitana", stock: 12, stock_minimo: 4 }
    ],
    etiquetas: ["RPG", "Mundo Abierto", "Historia"]
  },
  {
    codigo: "PRD002",
    nombre: "The Legend of Zelda: TOTK",
    tipo: "JUEGO",
    categoria: "RPG",
    precio: 54990,
    activo: true,
    plataformas: ["SWITCH"],
    desarrolladora: "Nintendo",
    clasificacion_edad: "E10+",
    modo_multijugador: false,
    proveedor: {
      rut: "76.222.222-2",
      nombre: "Importadora PixelPlay",
      contacto: "+56222222222"
    },
    promocion: null,
    inventario_sedes: [
      { sede: "STOG Santiago Centro", region: "Metropolitana", stock: 5, stock_minimo: 5 },
      { sede: "STOG Vina del Mar", region: "Valparaiso", stock: 3, stock_minimo: 4 }
    ],
    etiquetas: ["RPG", "Aventura", "Exclusivo Nintendo"]
  },
  {
    codigo: "PRD003",
    nombre: "Elden Ring",
    tipo: "JUEGO",
    categoria: "RPG",
    precio: 49990,
    activo: true,
    plataformas: ["PC", "PS5", "XBOX"],
    desarrolladora: "FromSoftware",
    clasificacion_edad: "M (+17)",
    modo_multijugador: true,
    proveedor: {
      rut: "76.111.111-1",
      nombre: "Distribuidora GameHouse",
      contacto: "+56221111111"
    },
    promocion: {
      descripcion: "Cyberday gamer",
      porcentaje: 20,
      vigente: false
    },
    inventario_sedes: [
      { sede: "STOG Providencia", region: "Metropolitana", stock: 25, stock_minimo: 3 },
      { sede: "STOG Vina del Mar", region: "Valparaiso", stock: 14, stock_minimo: 3 }
    ],
    etiquetas: ["RPG", "Souls-like", "Accion"]
  },
  {
    codigo: "PRD004",
    nombre: "Control DualSense PS5",
    tipo: "ACCESORIO",
    categoria: "ACCESORIOS",
    precio: 59990,
    activo: true,
    compatibilidad: ["PS5", "PC"],
    conectividad: "Bluetooth / USB-C",
    bateria_horas: 12,
    color: "Blanco",
    proveedor: {
      rut: "76.222.222-2",
      nombre: "Importadora PixelPlay",
      contacto: "+56222222222"
    },
    promocion: {
      descripcion: "Liquidacion accesorios",
      porcentaje: 15,
      vigente: true
    },
    inventario_sedes: [
      { sede: "STOG Santiago Centro", region: "Metropolitana", stock: 60, stock_minimo: 10 },
      { sede: "STOG Vina del Mar", region: "Valparaiso", stock: 18, stock_minimo: 5 }
    ],
    etiquetas: ["Accesorio", "Inalambrico", "Haptico"]
  },
  {
    codigo: "PRD005",
    nombre: "PlayStation 5 Slim",
    tipo: "CONSOLA",
    categoria: "CONSOLAS",
    precio: 549990,
    activo: true,
    almacenamiento_gb: 1000,
    resolucion_maxima: "4K 120Hz",
    controles_incluidos: 1,
    garantia_meses: 12,
    proveedor: {
      rut: "76.333.333-3",
      nombre: "ChileGames Import",
      contacto: "+56223333333"
    },
    promocion: null,
    inventario_sedes: [
      { sede: "STOG Santiago Centro", region: "Metropolitana", stock: 8, stock_minimo: 2 },
      { sede: "STOG Providencia", region: "Metropolitana", stock: 6, stock_minimo: 2 }
    ],
    etiquetas: ["Consola", "Next-Gen", "4K"]
  },
  {
    codigo: "PRD006",
    nombre: "Gift Card PlayStation Store $20 USD",
    tipo: "GIFT_CARD",
    categoria: "DIGITAL",
    precio: 19990,
    activo: true,
    entrega_digital: true,
    region_cuenta: "CL / LATAM",
    monto_usd: 20,
    proveedor: {
      rut: "76.333.333-3",
      nombre: "ChileGames Import",
      contacto: "+56223333333"
    },
    promocion: null,
    inventario_sedes: [
      { sede: "Tienda Online STOG", region: "Metropolitana", stock: 150, stock_minimo: 20 }
    ],
    etiquetas: ["Digital", "Regalo", "Saldo PSN"]
  }
]);

// ============================================================================
// Coleccion 2: clientes
// ============================================================================
db.clientes.insertMany([
  {
    cliente_id: "CLI001",
    rut: "20.111.111-1",
    nombre: "Ana Torres Lopez",
    email: "ana.torres@duoc.cl",
    direccion: {
      calle: "Calle Uno 100",
      comuna: "Santiago",
      region: "Metropolitana"
    },
    plataformas_favoritas: ["PC", "PS5"],
    intereses: ["RPG", "Mundo Abierto"],
    activo: true
  },
  {
    cliente_id: "CLI002",
    rut: "20.222.222-2",
    nombre: "Bruno Diaz Soto",
    email: "bruno.diaz@gmail.com",
    direccion: {
      calle: "Calle Dos 200",
      comuna: "Providencia",
      region: "Metropolitana"
    },
    plataformas_favoritas: ["SWITCH", "PC"],
    intereses: ["Aventura", "Accion"],
    activo: true
  },
  {
    cliente_id: "CLI003",
    rut: "20.333.333-3",
    nombre: "Carla Soto",
    email: "carla.soto@gmail.com",
    direccion: {
      calle: "Av. Libertad 450",
      comuna: "Vina del Mar",
      region: "Valparaiso"
    },
    plataformas_favoritas: ["PS5"],
    intereses: ["Souls-like", "Accion"],
    activo: true
  }
]);

// ============================================================================
// Coleccion 3: ventas (Referencias logicas a cliente_id y producto_codigo)
// ============================================================================
db.ventas.insertMany([
  {
    venta_id: "VEN001",
    cliente_id: "CLI001",
    sede: "STOG Santiago Centro",
    vendedor: "Camila Fuentes",
    fecha_venta: new Date("2026-10-15T15:30:00Z"),
    metodo_pago: "DEBITO",
    items: [
      {
        producto_codigo: "PRD001",
        nombre_producto: "The Witcher 3: Wild Hunt",
        cantidad: 1,
        precio_unitario: 26991,
        descuento_pct: 10,
        subtotal: 26991
      }
    ],
    total: 26991,
    estado: "CONFIRMADA"
  },
  {
    venta_id: "VEN002",
    cliente_id: "CLI002",
    sede: "STOG Santiago Centro",
    vendedor: "Matias Vergara",
    fecha_venta: new Date("2026-10-18T18:10:00Z"),
    metodo_pago: "CREDITO",
    items: [
      {
        producto_codigo: "PRD002",
        nombre_producto: "The Legend of Zelda: TOTK",
        cantidad: 1,
        precio_unitario: 54990,
        descuento_pct: 0,
        subtotal: 54990
      },
      {
        producto_codigo: "PRD004",
        nombre_producto: "Control DualSense PS5",
        cantidad: 1,
        precio_unitario: 50991.5,
        descuento_pct: 15,
        subtotal: 50991.5
      }
    ],
    total: 105981.5,
    estado: "CONFIRMADA"
  },
  {
    venta_id: "VEN003",
    cliente_id: "CLI003",
    sede: "STOG Providencia",
    vendedor: "Josefa Munoz",
    fecha_venta: new Date("2026-11-20T12:00:00Z"),
    metodo_pago: "TRANSFERENCIA",
    items: [
      {
        producto_codigo: "PRD003",
        nombre_producto: "Elden Ring",
        cantidad: 1,
        precio_unitario: 49990,
        descuento_pct: 0,
        subtotal: 49990
      }
    ],
    total: 49990,
    estado: "PENDIENTE"
  }
]);

// Insertar un nuevo producto (GTA VI del proyecto web Fullstack) usando insertOne
db.productos.insertOne({
  codigo: "PRD007",
  nombre: "GTA VI",
  tipo: "JUEGO",
  categoria: "ACCION",
  precio: 89990,
  activo: true,
  plataformas: ["PS5", "XBOX"],
  desarrolladora: "Rockstar Games",
  clasificacion_edad: "M (+18)",
  modo_multijugador: true,
  proveedor: {
    rut: "76.333.333-3",
    nombre: "ChileGames Import",
    contacto: "+56223333333"
  },
  promocion: {
    descripcion: "Preventa Cyber STOG",
    porcentaje: 20,
    vigente: true
  },
  inventario_sedes: [
    { sede: "STOG Santiago Centro", region: "Metropolitana", stock: 30, stock_minimo: 5 },
    { sede: "STOG Vina del Mar", region: "Valparaiso", stock: 15, stock_minimo: 3 }
  ],
  etiquetas: ["Mundo Abierto", "Accion", "Preventa"]
});

// Insertar una venta nueva VEN004 y un producto temporal PRD_TEST para demostrar DELETE
db.ventas.insertOne({
  venta_id: "VEN004",
  cliente_id: "CLI001",
  sede: "STOG Santiago Centro",
  vendedor: "Camila Fuentes",
  fecha_venta: new Date(),
  metodo_pago: "DEBITO",
  items: [
    {
      producto_codigo: "PRD001",
      nombre_producto: "The Witcher 3: Wild Hunt",
      cantidad: 2,
      precio_unitario: 26991,
      descuento_pct: 10,
      subtotal: 53982
    }
  ],
  total: 53982,
  estado: "CONFIRMADA"
});

db.productos.insertOne({
  codigo: "PRD_TEST",
  nombre: "Producto Temporal de Prueba CRUD",
  tipo: "ACCESORIO",
  categoria: "PRUEBAS",
  precio: 9990,
  activo: false,
  compatibilidad: ["PC"],
  conectividad: "USB",
  bateria_horas: 0,
  color: "Negro",
  proveedor: {
    rut: "76.111.111-1",
    nombre: "Distribuidora GameHouse",
    contacto: "+56221111111"
  },
  promocion: null,
  inventario_sedes: [
    { sede: "STOG Santiago Centro", region: "Metropolitana", stock: 1, stock_minimo: 1 }
  ],
  etiquetas: ["Prueba"]
});

print("\n=== RESUMEN DE COLECCIONES CARGADAS ===");
print("Colecciones:", db.getCollectionNames().join(", "));
print("Total productos:", db.productos.countDocuments());
print("Total clientes :", db.clientes.countDocuments());
print("Total ventas   :", db.ventas.countDocuments());

// ============================================================================
// 2. READ - CONSULTAS SIMPLES, OPERADORES, SUBDOCUMENTOS Y ARRAYS
// ============================================================================

print("\n--- READ 1: Productos de tipo JUEGO ---");
printjson(db.productos.find({ tipo: "JUEGO" }, { _id: 0, codigo: 1, nombre: 1, precio: 1 }).toArray());

print("\n--- READ 2: Consulta combinada (tipo JUEGO y precio menor a $55.000) ---");
printjson(
  db.productos.find(
    { tipo: "JUEGO", precio: { $lt: 55000 } },
    { _id: 0, codigo: 1, nombre: 1, precio: 1 }
  ).toArray()
);

print("\n--- READ 3: Consulta en subdocumento embebido (proveedor y region de sede) ---");
printjson(
  db.productos.find(
    { "proveedor.nombre": "Distribuidora GameHouse" },
    { _id: 0, codigo: 1, nombre: 1, "proveedor.nombre": 1 }
  ).toArray()
);
printjson(
  db.productos.find(
    { "inventario_sedes.region": "Valparaiso" },
    { _id: 0, codigo: 1, nombre: 1, inventario_sedes: 1 }
  ).toArray()
);

print("\n--- READ 4: Consulta en arrays (etiquetas: 'RPG' y plataformas: 'PS5') ---");
printjson(db.productos.find({ etiquetas: "RPG" }, { _id: 0, codigo: 1, nombre: 1, etiquetas: 1 }).toArray());
printjson(db.productos.find({ plataformas: "PS5" }, { _id: 0, codigo: 1, nombre: 1, plataformas: 1 }).toArray());

print("\n--- READ 5: Ventas del cliente CLI001 y ventas en estado PENDIENTE ---");
printjson(db.ventas.find({ cliente_id: "CLI001" }, { _id: 0, venta_id: 1, total: 1, estado: 1 }).toArray());
printjson(db.ventas.find({ estado: "PENDIENTE" }, { _id: 0, venta_id: 1, cliente_id: 1, total: 1 }).toArray());

// ============================================================================
// 3. UPDATE - $set, $inc, $push, $pull Y CANCELACION LOGICA
// ============================================================================

print("\n--- UPDATE 1 ($set): Confirmar venta VEN003 y actualizar precio de PRD002 ---");
db.ventas.updateOne(
  { venta_id: "VEN003" },
  { $set: { estado: "CONFIRMADA" } }
);
db.productos.updateOne(
  { codigo: "PRD002" },
  { $set: { precio: 52990 } }
);
printjson(db.ventas.findOne({ venta_id: "VEN003" }, { _id: 0, venta_id: 1, estado: 1 }));
printjson(db.productos.findOne({ codigo: "PRD002" }, { _id: 0, codigo: 1, nombre: 1, precio: 1 }));

print("\n--- UPDATE 2 ($inc): Descontar 2 unidades de stock de PRD001 en STOG Santiago Centro ---");
print("Stock antes:");
printjson(db.productos.findOne({ codigo: "PRD001" }, { _id: 0, codigo: 1, inventario_sedes: 1 }));

db.productos.updateOne(
  { codigo: "PRD001", "inventario_sedes.sede": "STOG Santiago Centro" },
  { $inc: { "inventario_sedes.$.stock": -2 } }
);

print("Stock despues (baja de 40 a 38):");
printjson(db.productos.findOne({ codigo: "PRD001" }, { _id: 0, codigo: 1, inventario_sedes: 1 }));

print("\n--- UPDATE 3 ($push y $pull): Agregar y quitar etiquetas en un array ---");
db.productos.updateOne(
  { codigo: "PRD001" },
  { $push: { etiquetas: "Oferta Destacada" } }
);
print("Despues de $push:");
printjson(db.productos.findOne({ codigo: "PRD001" }, { _id: 0, codigo: 1, etiquetas: 1 }));

db.productos.updateOne(
  { codigo: "PRD001" },
  { $pull: { etiquetas: "Historia" } }
);
print("Despues de $pull:");
printjson(db.productos.findOne({ codigo: "PRD001" }, { _id: 0, codigo: 1, etiquetas: 1 }));

print("\n--- UPDATE 4 (Cancelacion logica de VEN004 + devolucion de stock con $inc) ---");
// Por regla profesional de trazabilidad y auditoria, una venta NO se elimina fisicamente con deleteOne;
// se cambia su estado a CANCELADA mediante $set y se devuelven las unidades al inventario con $inc.
db.ventas.updateOne(
  { venta_id: "VEN004" },
  {
    $set: {
      estado: "CANCELADA",
      motivo_cancelacion: "Solicitud de anulacion de prueba por cliente",
      fecha_cancelacion: new Date()
    }
  }
);
db.productos.updateOne(
  { codigo: "PRD001", "inventario_sedes.sede": "STOG Santiago Centro" },
  { $inc: { "inventario_sedes.$.stock": 2 } }
);
printjson(db.ventas.findOne({ venta_id: "VEN004" }, { _id: 0, venta_id: 1, estado: 1, motivo_cancelacion: 1 }));
printjson(db.productos.findOne({ codigo: "PRD001" }, { _id: 0, codigo: 1, inventario_sedes: 1 }));

// ============================================================================
// 4. DELETE - VERIFICAR CON find(), ELIMINAR CON deleteOne() Y COMPROBAR
// ============================================================================

print("\n--- DELETE: Verificacion previa -> deleteOne -> Comprobacion posterior ---");
print("1) Verificacion previa:");
printjson(db.productos.find({ codigo: "PRD_TEST" }, { _id: 0, codigo: 1, nombre: 1 }).toArray());

print("2) Eliminacion:");
var resDelete = db.productos.deleteOne({ codigo: "PRD_TEST" });
printjson(resDelete);

print("3) Comprobacion posterior (debe retornar []):");
printjson(db.productos.find({ codigo: "PRD_TEST" }).toArray());
