// Runs a public intake invitation against the compiled release bundle.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const http = require('node:http');
const path = require('node:path');
const playwright = require('playwright');
const createServer = require('./server.cjs');

const title = 'Public cookbook intake';
const frenchTitle = 'Envoyer une recette au livre de cuisine';
const publicOrigin = 'https://intake.example.test';
const formUrl = `${publicOrigin}/api/v1/intake/forms/cookbook`;
const form = {
  form_ref: 'cookbook', version: 1, accepting: true, operational_status: 'open',
  snapshot: {
    format: 'ociserve-intake-form/1', title, purposes: ['Recipes'],
    privacy_text: 'Store recipes for up to one year.',
    retention: {draft_days: 30, submitted_days: 365},
    correction_policy: {allowed: true},
    definition: {
      format: 'ocideck-form/1',
      markdown: ['<!-- form id=cookbook version=1 lang=en -->', '# Cookbook',
        '<!-- field id=dish type=text required -->', '**Recipe name**',
        '<!-- answer -->', '<!-- /field id=dish -->', ''].join('\n'),
      translations: {fr: {title: frenchTitle}},
    },
  },
};

const articleFormUrl = `${publicOrigin}/api/v1/intake/forms/article`;
const articleForm = {
  ...form,
  form_ref: 'article',
  snapshot: {
    ...form.snapshot,
    title: 'Public article intake',
    purposes: ['Articles'],
    privacy_text: 'Keep article submissions for up to one year.',
    definition: {
      ...form.snapshot.definition,
      markdown: form.snapshot.definition.markdown.replace('id=cookbook', 'id=article'),
    },
  },
};
const aliases = new Map([
  ['/indoit-koken/', {url: formUrl, form}],
  ['/artikel-inzenden/', {url: articleFormUrl, form: articleForm}],
]);

async function observeForms(page, appUrl, invitations, {editorial = false} = {}) {
  const reads = [];
  for (const [url, publicForm] of invitations) {
    await page.route(url, async route => {
      const request = route.request();
      reads.push({url: request.url(), method: request.method(), headers: await request.allHeaders()});
      return route.fulfill({
        json: publicForm,
        headers: {
          'access-control-allow-origin': new URL(appUrl).origin,
          'cross-origin-resource-policy': 'cross-origin',
          'access-control-expose-headers': 'etag, x-ociserve-editorial',
          ...(editorial ? {'x-ociserve-editorial': 'true'} : {}),
          etag: `"${'a'.repeat(64)}"`,
        },
      });
    });
  }
  return reads;
}

async function enableSemantics(page) {
  const semantics = page.locator('flt-semantics-placeholder');
  await semantics.waitFor({state: 'attached', timeout: 120000});
  await semantics.dispatchEvent('click');
}

async function assertSplashRemoved(page) {
  // Flutter can expose the title and semantics before the first raster event.
  await page.locator('#splash').waitFor({state: 'detached', timeout: 12000});
  assert.equal(await page.evaluate(() => performance.getEntriesByName('ocideck:first-frame').length), 1);
}

async function assertPublicStart(page, publicForm) {
  const {title, privacy_text: privacyText} = publicForm.snapshot;
  await page.getByText(title, {exact: true}).waitFor();
  await page.waitForFunction(title => document.title === title, title);
  await assertSplashRemoved(page);
  await page.getByRole('textbox', {name: /e-?mail/i}).waitFor();
  await page.getByRole('button', {name: 'Request code', exact: true}).waitFor();
  await page.getByText(privacyText, {exact: true}).waitFor();
  assert.equal(await page.getByRole('button', {name: 'Agree', exact: true}).count(), 0);
  assert.equal(await page.getByRole('checkbox').count(), 0);
  assert.equal(await page.getByRole('button', {name: 'Fill in form', exact: true}).count(), 0);
  assert.equal(await page.getByText('My submissions', {exact: true}).count(), 0);
  assert.equal(await page.getByText('Recipe name', {exact: true}).count(), 0);
  await page.getByText('See what you can submit', {exact: true}).click();
  await page.getByText('Recipe name', {exact: true}).waitFor();
  assert.equal(await page.getByRole('textbox').count(), 1, 'the preview is read-only');
}

function assertPublicRead(read, url) {
  assert.equal(read.url, url);
  assert.equal(read.method, 'GET');
  for (const header of ['authorization', 'cookie', 'referer']) {
    assert.equal(read.headers[header], undefined);
  }
}

async function verify(browser, appUrl, invitation, viewport) {
  const mobile = viewport.width < 500;
  const context = await browser.newContext({locale: 'en-GB', viewport, isMobile: mobile, hasTouch: mobile});
  try {
    const page = await context.newPage();
    page.setDefaultTimeout(30000);
    const reads = await observeForms(page, appUrl, [[formUrl, form]]);
    for (const expectedReads of [1, 2]) {
      await page.goto(invitation);
      await enableSemantics(page);
      await assertPublicStart(page, form);
      assert.equal(reads.length, expectedReads);
      assertPublicRead(reads.at(-1), formUrl);
    }
  } finally {
    await context.close();
  }
}

async function verifyAliases(browser, appUrl) {
  const context = await browser.newContext({locale: 'en-GB'});
  try {
    const page = await context.newPage();
    page.setDefaultTimeout(30000);
    const documents = [];
    page.on('request', request => {
      if (request.isNavigationRequest() && request.frame() === page.mainFrame()) {
        documents.push(new URL(request.url()).pathname);
      }
    });
    const invitations = [...aliases.values()].map(({url, form}) => [url, form]);
    const reads = await observeForms(page, appUrl, invitations, {editorial: true});

    async function verifyAlias(pathname, navigate) {
      const {url, form} = aliases.get(pathname);
      const canonical = new URL(pathname, appUrl).href;
      const count = reads.length;
      const navigationCount = documents.length;
      const response = await navigate(canonical);
      assert.equal(response.status(), 200);
      await enableSemantics(page);
      await assertPublicStart(page, form);
      await page.getByRole('button', {name: 'Have you submitted before?', exact: true}).waitFor();
      assert.equal(page.url(), canonical, 'the alias stays in the address bar');
      assert.deepEqual(documents.slice(navigationCount), [pathname], 'the alias serves the document directly');
      assert.equal(reads.length, count + 1);
      assertPublicRead(reads.at(-1), url);
    }

    for (const pathname of aliases.keys()) {
      await verifyAlias(pathname, canonical => page.goto(canonical));
      await verifyAlias(pathname, () => page.reload());
    }
    await verifyAlias('/indoit-koken/', canonical =>
      page.goto(`${canonical}#intake=${encodeURIComponent(articleFormUrl)}`));

    await page.goto(appUrl);
    await enableSemantics(page);
    const agree = page.getByRole('button', {name: 'Agree', exact: true});
    await agree.waitFor();
    assert.equal(await page.title(), 'OciDeck', 'the editor keeps its original title');
    await assertSplashRemoved(page);
    assert.equal(await agree.isEnabled(), false, 'opening public forms does not accept the app licence');
  } finally {
    await context.close();
  }
}

async function verifyTranslatedTitle(browser, appUrl) {
  const context = await browser.newContext({locale: 'fr-FR'});
  try {
    const page = await context.newPage();
    await observeForms(page, appUrl, [[formUrl, form]]);
    await page.goto(new URL('/indoit-koken/', appUrl).href);
    await enableSemantics(page);
    await page.getByRole('heading', {name: frenchTitle, exact: true}).waitFor();
    await page.waitForFunction(title => document.title === title, frenchTitle);
    await assertSplashRemoved(page);
  } finally {
    await context.close();
  }
}

async function main() {
  const bundle = path.resolve(process.argv[2] || 'build/web');
  const names = (process.argv[3] || 'chromium,webkit').split(',');
  const index = fs.readFileSync(path.join(bundle, 'index.html'), 'utf8');
  assert(index.includes('<base href="./">'));
  const aliasPages = new Map([...aliases].map(([pathname, {url}]) => [
    pathname,
    index.replace('<base href="./">',
      `<base href="/ocideck/">\n  <meta name="ocideck-intake-invitation" content="${url}">`),
  ]));
  const server = createServer(bundle, 'auto', aliasPages);
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}/ocideck/`;
  const landing = http.createServer((request, response) => {
    if (request.method !== 'GET' || request.url !== '/public/cookbook') {
      response.writeHead(404).end();
      return;
    }
    response.writeHead(303, {location: `${url}#intake=${encodeURIComponent(formUrl)}`}).end();
  });
  await new Promise(resolve => landing.listen(0, '127.0.0.1', resolve));
  try {
    const invitation = `http://127.0.0.1:${landing.address().port}/public/cookbook`;
    for (const name of names) {
      const browser = await playwright[name].launch({headless: true});
      try {
        for (const viewport of [{width: 1440, height: 900}, {width: 430, height: 932}]) {
          await verify(browser, url, invitation, viewport);
        }
        console.log(`${name} ${browser.version()}: published invitation opens directly at email verification in fresh and returning profiles at both widths`);
        await verifyAliases(browser, url);
        console.log(`${name} ${browser.version()}: direct aliases retain their paths through reload and reject a conflicting fragment`);
        await verifyTranslatedTitle(browser, url);
        console.log(`${name} ${browser.version()}: public tab titles follow the published locale, and the startup splash is removed`);
      } finally {
        await browser.close();
      }
    }
  } finally {
    await Promise.all([server, landing].map(listener =>
      new Promise(resolve => listener.close(resolve))));
  }
}

main().catch(error => {console.error(error); process.exitCode = 1;});
