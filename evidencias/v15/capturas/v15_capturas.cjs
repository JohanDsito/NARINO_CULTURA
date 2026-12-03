// V-0026: capturas del panel de administración de la 1.10.0 (local, seed_demo + datos de demostración), 1366 px, tema claro.
const { chromium } = require('@playwright/test');
const WEB = 'http://127.0.0.1:4173';
const OUT = process.argv[2];
(async () => {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 1366, height: 900 }, colorScheme: 'light', locale: 'es-CO', timezoneId: 'America/Bogota' });
  await ctx.addInitScript(() => localStorage.setItem('nc-theme-store', JSON.stringify({ state: { theme: 'light' }, version: 0 })));
  const p = await ctx.newPage();
  const errores = [];
  p.on('console', (m) => m.type() === 'error' && errores.push(`${p.url()} :: ${m.text().slice(0, 160)}`));
  await p.goto(WEB + '/login');
  await p.getByLabel('Correo electrónico').fill('admin@demo.test');
  await p.getByLabel('Contraseña', { exact: true }).fill('Demo1234!');
  await p.getByRole('button', { name: 'Iniciar sesión' }).click();
  await p.waitForURL((u) => !u.pathname.startsWith('/login'));
  const ir = async (ruta) => { await p.goto(WEB + ruta); await p.waitForLoadState('networkidle'); await p.waitForTimeout(1200); };
  const foto = (nombre, opciones = {}) => p.screenshot({ path: `${OUT}/${nombre}`, fullPage: true, ...opciones });

  await ir('/admin/dashboard');
  await foto('31_admin_resumen.png');

  await ir('/admin/users');
  // Columna Correo difuminada (cabecera visible, valores ilegibles)
  await p.addStyleTag({ content: 'tbody tr > td:nth-child(2) { filter: blur(5px); }' });
  await foto('32_admin_usuarios.png');

  await ir('/admin/artworks');
  await p.getByRole('button', { name: 'Rechazar' }).first().click();
  await p.getByLabel('Motivo del rechazo').fill('Las fotos no muestran la obra completa; súbelas de nuevo con buena luz.');
  await p.waitForTimeout(400);
  await foto('33_admin_obras.png', { fullPage: false });
  await p.getByRole('button', { name: 'Cancelar' }).click();

  await ir('/admin/events');
  await foto('34_admin_eventos.png');

  await ir('/admin/transactions');
  await foto('35_admin_transacciones.png');

  await ir('/admin/payouts');
  await foto('admin_pagos_artistas.png');

  await ir('/admin/pilot');
  if (!(await p.getByText('P90', { exact: false }).count())) {
    await p.getByLabel('Código del participante').fill('P90');
    await p.getByLabel('Observador').fill('Observador de prueba');
    await p.getByLabel('Perfil').selectOption({ index: 0 });
    await p.getByLabel('Cliente que usará').selectOption('Web');
    await p.locator('form').getByRole('button').click();
    await p.waitForTimeout(1500);
  }
  await p.getByRole('button', { name: /P90/ }).first().click();
  await p.waitForTimeout(1500);
  await foto('admin_monitoreo_piloto.png');

  console.log(errores.length ? errores.join('\n') : 'sin errores de consola');
  await b.close();
})();
