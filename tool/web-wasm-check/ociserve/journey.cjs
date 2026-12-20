'use strict';

const assert = require('node:assert/strict');
const { chromium, webkit } = require('playwright');
const [origin, issuer, org, id, original, deckID, folderID] = process.argv.slice(2);
const lines = require('node:readline').createInterface({ input: process.stdin });
const codes = lines[Symbol.asyncIterator]();
const engine = { chromium, webkit }[process.env.ENGINE];
const folder = 'Lesmateriaal';
const file = 'Werkboek.md';
const recipient = 'reader@example.test';
const step = name => console.log('journey ' + name);
const button = (page, name) => page.getByRole('button', { name, exact: true });
const save = page => page.getByRole('button', { name: /Opslaan in OciServe/ }).first();

async function run(browser) {
  assert.match(origin, /^https:\/\/127\.0\.0\.1:\d+$/);
  assert.match(issuer, /^http:\/\/127\.0\.0\.1:\d+$/);
  const puts = [];
  let downloads = 0;
  async function profile(author) {
    const context = await browser.newContext({
      serviceWorkers: 'block', ignoreHTTPSErrors: true, locale: 'nl-NL',
      extraHTTPHeaders: { 'Accept-Language': 'nl' }, viewport: { width: 1250, height: 840 },
    });
    context.setDefaultTimeout(30000);
    await context.route('**/*', route => {
      const url = new URL(route.request().url());
      if (url.origin === origin || (author && url.origin === issuer && url.pathname === '/authorize')) {
        return route.continue();
      }
      return route.abort();
    });
    context.on('request', r => {
      if (r.method() === 'PUT' && r.url().endsWith('/content')) puts.push(r);
    });
    context.on('page', tab => tab.on('download', () => downloads++));
    const page = await context.newPage();
    await page.goto(origin + '/files/');
    return page;
  }

  const owner = await profile(true);
  const guest = await profile(false);
  const catalog = '/api/v1/organizations/' + org + '/files/' + id + '/content';
  async function share(name, write) {
    await owner.click('[title="Delen ' + name + '"]');
    await owner.fill('#recipient', recipient);
    if (write) await owner.check('#canWrite');
    const [response] = await Promise.all([
      owner.waitForResponse(r => r.request().method() === 'POST' && r.url().endsWith('/file-shares')),
      owner.click('#create button'),
    ]);
    assert.equal(response.status(), 201);
    const grant = await response.json();
    assert.equal(grant.can_write, write);
    await owner.waitForSelector('#link:visible');
    await owner.click('#close');
    return grant.id;
  }

  async function open(page, path, text, writable, name = file) {
    step('check-link');
    const link = page.getByRole('link', { name, exact: true });
    assert.equal(new URL(await link.getAttribute('href'), origin).searchParams.get('deck'), origin + path);
    step('open-tab');
    const ctx = page.context();
    const response = ctx.waitForEvent('response', r => r.url() === origin + path);
    const [tab] = await Promise.all([ctx.waitForEvent('page'), link.click()]);
    await tab.waitForFunction(() => performance.getEntriesByName('ocideck:first-frame').length > 0);
    const placeholder = tab.locator('flt-semantics-placeholder');
    if (await placeholder.count()) await placeholder.first().dispatchEvent('click');
    if (!await tab.evaluate(() => localStorage.getItem('flutter.app_consent_accepted'))) {
      await tab.getByRole('checkbox').first().dispatchEvent('click');
      await tab.getByRole('button', { name: /^(Akkoord gaan|Accept|I agree|Agree)$/i, disabled: false }).dispatchEvent('click');
    }
    step('document-ready');
    assert.equal((await response).status(), 200);
    if (writable && name === file) await button(tab, 'Bron').waitFor();
    await visible(tab, text);
    if (writable) await save(tab).waitFor();
    else {
      await visible(tab, 'Alleen-lezen');
      assert.equal(await save(tab).count(), 0);
    }
    return tab;
  }

  async function edit(tab, marker) {
    step('edit');
    await button(tab, 'Bron').dispatchEvent('click');
    const box = tab.getByRole('textbox').first();
    await box.waitFor();
    await visible(tab, 'Werkboek test');
    const bounds = await box.boundingBox();
    await tab.mouse.click(bounds.x + bounds.width * 0.4, bounds.y + Math.min(175, bounds.height / 2));
    await tab.waitForFunction(() => {
      const field = document.querySelector('flutter-view')?.shadowRoot?.activeElement || document.activeElement;
      return ['INPUT', 'TEXTAREA'].includes(field?.tagName) && field.value.includes('Werkboek test');
    });
    await tab.keyboard.press('ControlOrMeta+End');
    await tab.keyboard.press('End');
    await tab.keyboard.press('Enter');
    await tab.keyboard.insertText(marker);
    await visible(tab, marker);
  }

  async function write(tab, path, shortcut, expected) {
    step(shortcut ? 'keyboard' : 'button');
    const before = puts.length;
    const pending = tab.waitForResponse(r => r.request().method() === 'PUT' && r.url() === origin + path);
    if (shortcut) await tab.keyboard.press('ControlOrMeta+s');
    else {
      const action = save(tab);
      await action.waitFor();
      const bounds = await action.boundingBox();
      assert(await action.isEnabled());
      await tab.mouse.click(bounds.x + bounds.width/2, bounds.y + bounds.height/2);
    }
    const response = await pending;
    assert.equal(response.status(), expected);
    assert.equal(puts.length, before + 1);
    assert(response.request().headers()['if-match']);
    return response.request().postDataBuffer().toString('utf8');
  }

  async function read(path, expected) {
    const response = await owner.request.get(origin + path, { maxRedirects: 0 });
    assert.equal(response.status(), 200);
    assert.equal(await response.text(), expected);
  }

  step('account-login');
  await owner.click('a[href$="=files"]');
  await button(owner, folder).click();
  // The account must use the parent of the document, even on a fresh tab.
  const files = origin + '/api/v1/organizations/' + org + '/files';
  const detail = files + '/' + deckID;
  for (const phase of ['first-open', 'second-open']) {
    step(phase);
    const ctx = owner.context();
    const [metadata, listing, tab] = await Promise.all([
      ctx.waitForEvent('response', r => r.url() === detail),
      ctx.waitForEvent('response', r => r.url() === files + '?folder_id=' + folderID),
      open(owner, catalog.replace(id, deckID), 'Proefpresentatie', true, 'Presentatie.md'),
    ]);
    step('document-folder');
    assert.equal(metadata.status(), 200);
    assert.equal((await metadata.json()).parent_id, folderID);
    assert.equal(listing.status(), 200);
    assert.equal((await listing.json()).folder.id, folderID);
    await tab.close();
  }
  step('empty-mailbox');
  await guest.click('#emailLogin');
  await guest.fill('#email', recipient);
  await guest.click('#request button');
  await guest.waitForSelector('#verify:visible');
  const { value } = await codes.next();
  assert.match(value, /^\d{6}$/);
  await guest.fill('#code', value);
  await guest.click('#verify button.primary');
  await guest.locator('#status').filter({ hasText: 'nog geen bestanden' }).waitFor();
  step('refresh-read-only');
  const ro = await share(file, false);
  step('refresh');
  await guest.click('#refresh');
  const path = grant => '/files/shared/' + grant + '/nodes/' + id + '/content';
  const readOnly = await open(guest, path(ro), 'Werkboek test', false);
  assert(await readOnly.getByRole('button', { name: /Alleen-lezen/ }).first().isDisabled());
  await readOnly.close();
  assert.equal(puts.length, 0);
  step('share-folder');
  await owner.click('#crumbs button');
  const grant = await share(folder, true);
  step('refresh');
  await guest.click('#refresh');
  await button(guest, folder).click();
  const rw = path(grant);
  const g = await open(guest, rw, 'Werkboek test', true);
  step('save-button');
  await edit(g, 'Eerste wijziging');
  const first = await write(g, rw, false, 204);
  assert(first.includes('Eerste wijziging') && first.includes('café.'));
  await read(catalog, first);
  await g.close();
  step('reopen-and-shortcut');
  const reopened = await open(guest, rw, 'Eerste wijziging', true);
  await edit(reopened, 'Tweede wijziging');
  const second = await write(reopened, rw, true, 204);
  assert(second.includes('Tweede wijziging') && second.includes('Eerste wijziging'));
  await read(catalog, second);
  await reopened.close();
  step('concurrent-edit');
  const stale = await open(guest, rw, 'Tweede wijziging', true);
  await edit(stale, 'Lokale tekst');
  await button(owner, folder).click();
  const author = await open(owner, catalog, 'Tweede wijziging', true);
  await edit(author, 'Nieuwste versie');
  const latest = await write(author, catalog, false, 204);
  await author.close();
  step('conflict');
  await stale.bringToFront();
  await write(stale, rw, true, 412);
  await visible(stale, 'Actuele versie bekijken');
  await button(stale, 'Annuleren').dispatchEvent('click');
  await button(stale, 'Serverversie laden').waitFor({ state: 'hidden' });
  await visible(stale, 'Lokale tekst');
  await read(catalog, latest);
  step('revoke');
  await owner.bringToFront();
  await owner.click('#crumbs button');
  await owner.click('[title="Delen ' + folder + '"]');
  await owner.click('#manageShares');
  owner.once('dialog', dialog => dialog.accept());
  const [revoked] = await Promise.all([
    owner.waitForResponse(r => r.request().method() === 'DELETE' && r.url().endsWith('/file-shares/' + grant)),
    owner.locator('#managedList').getByRole('button', { name: 'Toegang intrekken' }).click(),
  ]);
  assert.equal(revoked.status(), 204);
  await stale.bringToFront();
  await write(stale, rw, false, 404);
  await visible(stale, 'Alleen-lezen');
  await visible(stale, 'Lokale tekst');
  await read(catalog, latest);
  const snapshot = await guest.request.get(origin + path(ro), { maxRedirects: 0 });
  assert.equal(await snapshot.text(), original);
  assert.equal(puts.length, 5);
  assert.equal(downloads, 0);
  step('passed');
}

// Flutter paints on a canvas. Wait for its accessible representation to change.
async function visible(tab, text) {
  const end = Date.now() + 30000;
  while (Date.now() < end) {
    if ((await tab.locator('body').ariaSnapshot()).includes(text)) return;
    await tab.evaluate(() => new Promise(resolve => requestAnimationFrame(() => resolve())));
  }
  throw new Error('Expected content did not appear');
}

(async () => {
  step('launch');
  const browser = await engine.launch();
  try { await run(browser); } finally { await browser.close(); lines.close(); }
})().catch(() => {
  // Playwright errors can include the complete current URL.
  process.exit(1);
});
