// node tools/world_view/shot.js "<url>" out.png  (url вида http://localhost:8765/view.html?cam=...)
const { chromium } = require('playwright');
(async () => {
  const [url, out] = process.argv.slice(2);
  const b = await chromium.launch({args: ['--use-gl=swiftshader', '--enable-unsafe-swiftshader']});
  const p = await b.newPage({viewport: {width: 1600, height: 1000}});
  p.on('pageerror', e => console.log('err:', e.message));
  await p.goto(url);
  await p.waitForFunction('window.DONE === true', null, {timeout: 120000});
  await p.locator('#wrap').screenshot({path: out, timeout: 120000});
  await b.close();
})();
