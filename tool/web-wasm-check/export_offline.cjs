const assert = require('node:assert/strict');
const {resolve} = require('node:path');
const {pathToFileURL} = require('node:url');
const {chromium} = require('playwright');

async function checkExport(browser, mode) {
  const context = await browser.newContext({offline: true});
  try {
    const page = await context.newPage();
    const file = pathToFileURL(resolve('build/html-offline', mode + '.html')).href;
    const outside = [];
    const errors = [];
    context.on('request', request => {
      const address = request.url();
      if (address !== file && !address.startsWith('data:')) outside.push(address);
    });
    page.on('pageerror', error => errors.push(error.message));
    await page.addInitScript(() => {
      window.ocideckPolicyViolations = [];
      document.addEventListener('securitypolicyviolation', event => {
        window.ocideckPolicyViolations.push(event.effectiveDirective);
      });
    });
    await page.goto(file);

    const section = mode === 'slides' ? 'section.slide' : 'section.document';
    await page.locator(section).getByRole('heading', {name: 'Offline workshop'}).waitFor();
    await page.locator(section + ' .mermaid svg').waitFor({state: 'visible'});
    await page.locator(section + ' mjx-container svg').waitFor({state: 'visible'});
    const image = page.getByRole('img', {name: 'Workshop illustration'});
    await image.waitFor({state: 'visible'});
    assert.equal(await image.evaluate(async element => {
      await element.decode();
      return element.naturalWidth;
    }), 1);
    if (mode === 'slides') {
      const background = await page.locator(section).evaluate(
        element => getComputedStyle(element).backgroundImage,
      );
      assert.match(background, /^url\("data:image\/png;base64,/);
    }
    assert.deepEqual(await page.evaluate(() => window.ocideckPolicyViolations), []);
    assert.deepEqual(errors, []);
    assert.deepEqual(outside, []);
    console.log('Offline HTML ' + mode + ': Chromium ' + browser.version() + ' on ' + process.platform);
  } finally {
    await context.close();
  }
}

async function main() {
  const browser = await chromium.launch();
  try {
    for (const mode of ['slides', 'document']) {
      await checkExport(browser, mode);
    }
  } finally {
    await browser.close();
  }
}

main().catch(error => {
  console.error(error);
  process.exitCode = 1;
});
