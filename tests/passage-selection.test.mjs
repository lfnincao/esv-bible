import assert from 'node:assert/strict';
import test from 'node:test';
import { chromium } from 'playwright-core';

test('the OBS browser dock keeps passage controls and output in sync', { timeout: 45_000 }, async () => {
  const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH || undefined });
  try {
    const page = await browser.newPage();
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(new URL('../esv_control.html', import.meta.url).href);
    const book = page.locator('#selBook');
    const fromChapter = page.locator('#selChFrom');
    const toChapter = page.locator('#selChTo');
    const fromVerse = page.locator('#numFrom');
    const toVerse = page.locator('#numTo');
    const preview = page.locator('#preview');
    const show = page.getByRole('button', { name: 'Show', exact: true });
    const reference = async () => (await preview.innerText()).split('\n')[0];
    const enter = async (locator, value) => {
      await locator.fill(value);
      await locator.press('Tab');
    };

    assert.equal(await toVerse.inputValue(), '0');
    await book.selectOption('Joshua');
    await fromChapter.selectOption('17');
    assert.equal(await toChapter.inputValue(), '17');
    assert.equal(await fromVerse.inputValue(), '1');
    assert.equal(await toVerse.inputValue(), '0');
    assert.equal(await toChapter.locator('option').first().getAttribute('value'), '17');
    assert.equal(await reference(), 'Joshua 17:1-18 (ESV)');

    await enter(fromVerse, '12');
    await enter(toVerse, '2');
    assert.equal(await toVerse.inputValue(), '12');
    assert.equal(await reference(), 'Joshua 17:12 (ESV)');
    await show.click();
    const message = await page.evaluate(() => JSON.parse(localStorage.getItem('esv_overlay_cmd')));
    assert.equal(message.reference, await reference());
    assert.deepEqual([...new Set(message.verses.map(verse => verse.num))], ['12']);

    await enter(fromVerse, '999');
    assert.equal(await fromVerse.inputValue(), '18');
    assert.equal(await reference(), 'Joshua 17:18 (ESV)');
    await enter(fromVerse, '16');
    await toChapter.selectOption('18');
    assert.equal(await toVerse.inputValue(), '0');
    assert.equal(await reference(), 'Joshua 17:16 - 18:28 (ESV)');
    await enter(toVerse, '3');
    assert.equal(await reference(), 'Joshua 17:16 - 18:3 (ESV)');

    await page.reload();
    assert.equal(await toChapter.inputValue(), '18');
    assert.equal(await toVerse.inputValue(), '3');
    assert.equal(await reference(), 'Joshua 17:16 - 18:3 (ESV)');
    await fromChapter.selectOption('16');
    assert.equal(await toChapter.inputValue(), '16');
    assert.equal(await fromVerse.inputValue(), '1');
    assert.equal(await toVerse.inputValue(), '0');

    await book.selectOption('Jude');
    assert.equal(await fromChapter.inputValue(), '1');
    assert.equal(await toChapter.inputValue(), '1');
    assert.equal(await toVerse.inputValue(), '0');
    assert.equal(await reference(), 'Jude 1:1-25 (ESV)');
    assert.deepEqual(errors, []);
  } finally {
    await browser.close();
  }
});
