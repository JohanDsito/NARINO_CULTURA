const { chromium } = require('@playwright/test');
(async () => {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 1366, height: 900 }, colorScheme: 'light', locale: 'es-CO', timezoneId: 'America/Bogota' });
  await ctx.addInitScript(() => localStorage.setItem('nc-theme-store', JSON.stringify({ state: { theme: 'light' }, version: 0 })));
  const p = await ctx.newPage();
  await p.goto('http://127.0.0.1:4173/login');
  await p.getByLabel('Correo electrónico').fill('admin@demo.test');
  await p.getByLabel('Contraseña', { exact: true }).fill('Demo1234!');
  await p.getByRole('button', { name: 'Iniciar sesión' }).click();
  await p.waitForURL((u) => !u.pathname.startsWith('/login'));
  await p.goto('http://127.0.0.1:4173/admin/payouts'); await p.waitForLoadState('networkidle');
  await p.getByRole('button', { name: 'Todas' }).click(); await p.waitForLoadState('networkidle'); await p.waitForTimeout(1200);
  console.log(await p.getByText(/Por pagar:/).innerText());
  await p.screenshot({ path: `${process.argv[2]}/admin_pagos_artistas.png`, fullPage: true });
  await b.close();
})();
