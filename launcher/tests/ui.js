'use strict';
// Run the real home screen and sandbox preload without showing a window or starting the game.
const { app, BrowserWindow, ipcMain } = require('electron');
const assert = require('node:assert/strict');
const path = require('node:path');
const fs = require('node:fs');
const os = require('node:os');
const config = require('../config.json');
const feed = require('../feed.json');
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'czl-ui-'));
const graphics = require('../src/graphics');
const videoFile = path.join(dir, 'test-video.cfg');
app.setPath('userData', dir);
app.commandLine.appendSwitch('mute-audio');
const status = { installed: true, engineReady: true, onChannel: true, channels: config.channels, channel: config.channels[0], head: '1234567' };
const ok = value => ({ ok: true, value });
// Simulate a player on the previous build receiving a newer feed before checkout.
const previousFeed = { ...feed, news: feed.news.filter(n => n.id !== 'winter-skies') };
ipcMain.handle('boot', () => ok({ config, feed: previousFeed, status, settings: { autoCheck: false }, version: 'test' }));
ipcMain.handle('status', () => ok(status));
ipcMain.handle('getGraphics', () => ok(graphics.load(videoFile)));
ipcMain.handle('setGraphics', (_, patch) => ok(graphics.save(videoFile, patch)));
ipcMain.handle('patchNotes', () => ok({ incoming: [], recent: [] }));
let launch;
ipcMain.handle('play', (_, opts) => { launch = opts; return { ok: false, error: 'test response' }; });
let checks = 0;
ipcMain.handle('check', () => { checks++; status.remote = '7654321'; status.updateAvailable = true; return ok({ feed }); });
ipcMain.handle('feed', () => ok(feed));
ipcMain.handle('update', () => {
  status.head = status.remote;
  status.updateAvailable = false;
  return ok({});
});
async function test() {
  const w = new BrowserWindow({ width: 1080, height: 660, show: false,
    webPreferences: { preload: path.join(__dirname, '../preload.js'), sandbox: true, contextIsolation: true } });
  const run = code => w.webContents.executeJavaScript(code);
  // Model a launcher built before the new art. The file becomes readable on update.
  w.webContents.session.webRequest.onBeforeRequest((req, done) => {
    done({ cancel: req.url.endsWith('/winter_night.png') && status.head === '1234567' });
  });
  await w.loadFile(path.join(__dirname, '../renderer/index.html'));
  const wait = async condition => {
    for (let i = 0; i < 100; i++) {
      if (await run(condition)) return;
      await new Promise(resolve => setTimeout(resolve, 40));
    }
    throw Error(condition);
  };
  await wait("document.querySelectorAll('.film').length > 0");
  assert.equal(await run("$('heroTitle').textContent"), 'The Crash Trail');
  assert.equal(await run("$('heroPause').getBoundingClientRect().right < document.querySelector('.home-right').getBoundingClientRect().left"), true);
  await run("$('heroNext').click()");
  assert.equal(await run("$('heroCount').textContent.startsWith('02')"), true);
  await run("$('buildsTab').click()");
  assert.equal(await run("$('recentBuilds').hidden"), false);
  await run("$('playBtn').click()");
  await wait("!$('playBtn').disabled");
  assert.deepEqual(launch, { safe: false });
  await run("Object.defineProperty(document, 'hidden', { configurable: true, value: false }); checkIfDue()");
  assert.equal(checks, 0, 'respects manual-only checks');
  await run("S.settings.autoCheck = true; lastCheck = Date.now(); checkIfDue()");
  assert.equal(checks, 0, 'no repeated fetch on focus');
  await run("lastCheck = 0; checkIfDue()");
  assert.equal(checks, 1, 'refreshes a stale launcher');
  await wait("!$('checkBtn').disabled && $('playText').textContent === 'UPDATE'");
  assert.match(await run("$('progDetail').textContent"), /1234567.*7654321/);
  await run("$('newsTab').click()");
  assert.equal(await run("$('newsList').firstElementChild.querySelector('.t').textContent"), 'Winter Skies');
  assert.equal(await run("$('heroTitle').textContent"), 'Winter Skies');
  await wait("$('newsList').querySelector('.thumb').style.backgroundImage.includes('map00_crossroads.png')");
  await run("$('newsList').firstElementChild.click()");
  await wait("!$('article').hidden && $('articleStrip').children.length === 2");
  assert.equal(await run("$('articleTitle').textContent"), 'Winter skies over Crossroads');
  await run("$('articleNext').click()");
  assert.match(await run("$('articleCaption').textContent"), /frost and wear/);
  await run("$('article').querySelector('.modal-x').click(); $('heroNext').click()");
  assert.equal(await run("$('heroTitle').textContent"), 'The Crash Trail');
  await run("$('checkBtn').click()");
  await wait("!$('checkBtn').disabled");
  assert.equal(checks, 2, 'manual refresh always available');
  assert.equal(await run("$('heroTitle').textContent"), 'The Crash Trail', 'same feed preserves the selected slide');
  await wait("$('playText').textContent === 'UPDATE'");
  await run("$('playBtn').click()");
  await wait("$('playText').textContent === 'PLAY' && $('newsList').querySelector('.thumb').style.backgroundImage.includes('winter_night.png')");
  await run("go('settings')");
  await wait("!$('setGraphics').disabled && $('setGraphics').value === 'auto'");
  await run("$('setGraphics').value = 'performance'; $('setGraphics').dispatchEvent(new Event('change'))");
  await wait("!$('setGraphics').disabled");
  assert.equal(graphics.load(videoFile).preset, 'performance');
  await run("$('setFrameCap').value = '60'; $('setFrameCap').dispatchEvent(new Event('change'))");
  await wait("!$('setFrameCap').disabled && $('setGraphics').value === 'custom'");
  assert.equal(graphics.load(videoFile).fps, 60);
  graphics.save(videoFile, { preset: 'ultra' });
  await run("window.dispatchEvent(new Event('focus'))");
  await wait("$('setGraphics').value === 'ultra' && $('setFrameCap').value === '60'");
  console.log('Home, carousel, build history, Play IPC, video sync and update detection passed.');
  w.destroy();
}
app.whenReady().then(test).then(() => app.exit(0)).catch(e => { console.error(e); app.exit(1); });
