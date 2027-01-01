// Draws every country's flag into one picture. Usage: node flags.js FLAG_ICONS_PACKAGE ISO3_TO_ISO2.json OUT_DIR
// The SVG files only ever reach the browser as images, so nothing in them runs.
const fs = require('fs'), path = require('path'), { chromium } = require('playwright');
const [pkg, codes, out] = process.argv.slice(2);
const W = 120, H = 90, COLS = 14, map = JSON.parse(fs.readFileSync(codes)), ids = Object.keys(map).sort();
(async () => {
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: W * COLS, height: H * Math.ceil(ids.length / COLS) } });
  await p.setContent('<style>body{margin:0;line-height:0;font-size:0}img{width:' + W + 'px;height:' + H + 'px}</style>' + ids.map(i =>
    '<img src="data:image/svg+xml;base64,' + fs.readFileSync(path.join(pkg, 'flags/4x3', map[i].toLowerCase() + '.svg')).toString('base64') + '">').join(''));
  await p.waitForFunction(() => [...document.images].every(i => i.complete && i.naturalWidth > 0));
  await p.screenshot({ path: path.join(out, 'flags.png') });
  fs.writeFileSync(path.join(out, 'flags.json'), JSON.stringify({ source: 'flag-icons 7.10.0, MIT', size: [W, H], columns: COLS, ids }));
  await b.close();
})();
