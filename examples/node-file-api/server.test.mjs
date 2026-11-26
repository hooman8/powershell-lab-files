import assert from 'node:assert/strict';
import { createHash, randomBytes } from 'node:crypto';
import { once } from 'node:events';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { MAX_FILE_BYTES, openFileApi } from './server.mjs';

const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');

test('bearer CRUD, binary limits, and idempotent uploads survive a restart', async () => {
  const folder = await mkdtemp(join(tmpdir(), 'file-api-test-'));
  const databasePath = join(folder, 'test.sqlite');
  const token = randomBytes(32).toString('base64url');
  const tokenDigest = sha256(token);
  let server;
  let origin;

  async function start() {
    server = openFileApi({ databasePath, tokenDigest });
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    origin = 'http://127.0.0.1:' + server.address().port;
  }

  async function stop() {
    if (server?.listening) {
      await new Promise((resolve, reject) => {
        server.close(error => error ? reject(error) : resolve());
      });
    }
  }

  function call(path, { method = 'GET', type, body, bearer = token } = {}) {
    const headers = {};
    if (bearer) headers.authorization = 'Bearer ' + bearer;
    if (type) headers['content-type'] = type;
    return fetch(origin + path, { method, headers, body });
  }

  try {
    await start();
    assert.equal((await call('/health', { bearer: null })).status, 200);
    for (const bearer of [null, randomBytes(32).toString('base64url')]) {
      const denied = await call('/api/files', { bearer });
      assert.equal(denied.status, 401);
      assert.equal(denied.headers.get('www-authenticate'), 'Bearer');
      await denied.json();
    }
    const records = '/api/files';
    const create = { method: 'POST', type: 'application/json' };
    assert.equal((await call(records, { ...create, body: '{' })).status, 400);
    assert.equal((await call(records, { ...create, body: '{"name":"../bad.csv"}' })).status, 400);
    const created = await call(records, { ...create, body: '{"name":"inventory.csv"}' });
    assert.equal(created.status, 201);
    const row = await created.json();
    const item = records + '/' + row.id;
    assert.equal(await (await call(item)).json().then(data => data.name), 'inventory.csv');
    assert.equal((await call(item + '/content')).status, 404);
    const renamed = await call(item, { ...create, method: 'PATCH', body: '{"name":"checked.csv"}' });
    assert.equal((await renamed.json()).name, 'checked.csv');

    const bytes = Buffer.from('AssetId,Status\nLAB-42,Active\n');
    const upload = { method: 'PUT', type: 'application/octet-stream', body: bytes };
    assert.equal((await call(item + '/content', { ...upload, type: 'text/plain' })).status, 415);
    assert.equal((await call(item + '/content', { ...upload, body: Buffer.alloc(MAX_FILE_BYTES + 1) })).status, 413);
    const manual = await call(item + '/content', upload);
    assert.equal((await manual.json()).sha256, sha256(bytes));
    const downloaded = await call(item + '/content');
    assert.deepEqual(Buffer.from(await downloaded.arrayBuffer()), bytes);
    assert.equal((await call(item, { method: 'DELETE' })).status, 204);
    assert.equal((await call(item)).status, 404);

    const inbox = '/api/inbox/' + sha256(bytes) + '?name=delivery.csv';
    assert.equal((await call(inbox, { ...upload, body: 'wrong bytes' })).status, 422);
    const results = await Promise.all([call(inbox, upload), call(inbox, upload)]);
    assert.deepEqual(results.map(response => response.status).sort(), [200, 201]);
    const saved = await Promise.all(results.map(response => response.json()));
    assert.equal(saved[0].id, saved[1].id);
    await stop();
    await start();
    assert.equal((await call(inbox, upload)).status, 200);
    const listing = await (await call(records)).json();
    assert.equal(listing.files.length, 1);
    assert.equal(listing.files[0].byteLength, bytes.length);
    assert.equal((await call(records + '/' + saved[0].id + '/content', upload)).status, 409);
  } finally {
    await stop();
    await rm(folder, { recursive: true, force: true });
  }
});
