// Снимает каждую иконку из icons.html в PNG 256x256 с прозрачным фоном
// и сводный лист sheet.png. Запуск: node tools/icons/render.js <папка>
const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const outDir = process.argv[2] || path.join(__dirname, 'png');
  require('fs').mkdirSync(outDir, { recursive: true });
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 256 * 6, height: 256 * 5 } });
  await p.goto('file://' + path.join(__dirname, 'icons.html'));
  await p.waitForFunction('window.DONE === true');
  const names = await p.evaluate('window.ICON_NAMES');
  for (const n of names) {
    await p.locator('#icon-' + n).screenshot({ path: path.join(outDir, n + '.png'), omitBackground: true });
  }
  await p.evaluate(() => { document.body.style.background = '#3b4a6b'; });
  await p.screenshot({ path: path.join(outDir, 'sheet.png') });
  console.log(names.length + ' icons');
  await b.close();
})();
