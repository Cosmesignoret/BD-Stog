function getSeedData() {
  const productos = [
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
    },
    {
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
    }
  ];

  const clientes = [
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
  ];

  const ventas = [
    {
      venta_id: "VEN001",
      cliente_id: "CLI001",
      sede: "STOG Santiago Centro",
      vendedor: "Camila Fuentes",
      fecha_venta: new Date("2026-10-15T15:30:00Z").toISOString(),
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
      fecha_venta: new Date("2026-10-18T18:10:00Z").toISOString(),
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
      fecha_venta: new Date("2026-11-20T12:00:00Z").toISOString(),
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
  ];

  return {
    productos: JSON.parse(JSON.stringify(productos)),
    clientes: JSON.parse(JSON.stringify(clientes)),
    ventas: JSON.parse(JSON.stringify(ventas))
  };
}

module.exports = { getSeedData };
