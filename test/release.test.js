import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

const root = new URL('../', import.meta.url);
const read = (file) => fs.readFileSync(new URL(file, root), 'utf8');

// The defaults are in the program: the repository has no settings.json, a file here could
// replace saved settings.
function noSettingsFile() {
  assert.equal(fs.existsSync(new URL('settings.json', root)), false, 'no settings.json in the repository');
}

const plan = (settings) => JSON.parse(execFileSync('bash', [new URL('bin/mos-userscripts', root).pathname, 'plan'],
  { env: { ...process.env, SETTINGS: settings }, encoding: 'utf8' }));

test('no settings file is the default folder, and a saved one is read', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'us-'));
  const file = path.join(dir, 'settings.json');
  assert.equal(plan(file).source, '/boot/optional/user.scripts');
  const mine = JSON.stringify({ source: path.join(dir, 'copied') });
  fs.writeFileSync(file, mine);
  noSettingsFile();
  assert.equal(plan(file).source, path.join(dir, 'copied'));
});

test('homepage, support and author are written once, in the listing', () => {
  const listing = JSON.parse(read('plugins/userscripts.json'));
  for (const key of ['homepage', 'support', 'author']) assert.ok(listing[key], key);
  assert.doesNotMatch(read('page/plugin.config.js'), /^\s*(homepage|author|support|donate):/m);
  assert.ok(read('page/vite.config.js').includes('plugins/${config.name}.json'));
});
