// GRID BLAST - transforma ficha_tecnica.html em FICHA_TECNICA.pdf e PNGs das paginas
// uso (na pasta grid_blast):  node arte_fonte/ficha_para_pdf.js [pasta_dos_png]
const { chromium } = require('playwright');
const path = require('path');
(async () => {
  const raiz = path.resolve(__dirname, '..');
  const html = 'file://' + path.join(raiz, 'ficha_tecnica.html');
  const navegador = await chromium.launch();
  const pagina = await navegador.newPage();
  await pagina.goto(html, { waitUntil: 'networkidle' });
  await pagina.evaluate(() => document.fonts.ready);
  await pagina.pdf({ path: path.join(raiz, 'FICHA_TECNICA.pdf'), format: 'A4', printBackground: true, preferCSSPageSize: true });
  const pasta = process.argv[2];
  if (pasta) {
    const p2 = await navegador.newPage({ viewport: { width: 794, height: 1123 }, deviceScaleFactor: 2 });
    await p2.goto(html, { waitUntil: 'networkidle' });
    await p2.evaluate(() => document.fonts.ready);
    const secoes = await p2.$$('section');
    for (let i = 0; i < secoes.length; i++) {
      await secoes[i].screenshot({ path: path.join(pasta, `ficha_tecnica_${i + 1}.png`) });
    }
  }
  await navegador.close();
  console.log('ok');
})();
