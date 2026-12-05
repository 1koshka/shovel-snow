const { chromium } = require('playwright');
(async () => {
  const [url, w, h, out] = process.argv.slice(2);
  const b = await chromium.launch({args:['--use-gl=swiftshader','--enable-unsafe-swiftshader']});
  const p = await b.newPage({viewport:{width:+w,height:+h}});
  p.on('console', m => console.log('console:', m.text())); p.on('pageerror', e => console.log('err:', e.message));
  await p.goto(url);
  await p.waitForFunction('window.DONE === true', null, {timeout: 30000});
  await p.locator('#wrap').screenshot({path: out});
  await b.close();
})();
