import express from 'express';
import { randomUUID, timingSafeEqual, webcrypto } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath, pathToFileURL } from 'node:url';

export const MAX_FILE_BYTES = 1024 * 1024;
const UUID = /^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/;
const SHA256 = /^[a-f0-9]{64}$/;
const octetStream = 'application/octet-stream';

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

async function sha256(bytes) {
  const digest = await webcrypto.subtle.digest('SHA-256', bytes);
  return Buffer.from(digest);
}

function requireType(type, parser) {
  return (request, response, next) => {
    const header = request.get('content-type') ?? '';
    const contentType = header.split(';')[0].trim().toLowerCase();
    if (contentType !== type) {
      return next(new HttpError(415, `Use Content-Type: ${type}`));
    }
    parser(request, response, next);
  };
}

function checkedName(value) {
  const name = typeof value === 'string' ? value.trim() : '';
  if (!name || name.length > 120 || name === '.' || name === '..' ||
      /[/\\\x00-\x1f\x7f]/.test(name)) {
    throw new HttpError(400, 'Use a file name of 1 to 120 characters.');
  }
  return name;
}

function fileBytes(request) {
  if (!Buffer.isBuffer(request.body) || !request.body.length) {
    throw new HttpError(400, 'The file is empty.');
  }
  return request.body;
}

export function openFileApi({ databasePath, tokenDigest }) {
  if (!SHA256.test(tokenDigest)) throw new Error('The token digest is invalid.');
  const expectedDigest = Buffer.from(tokenDigest, 'hex');
  const db = new DatabaseSync(databasePath);
  db.exec(`
    CREATE TABLE IF NOT EXISTS files (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      created_at TEXT NOT NULL,
      sha256 TEXT,
      content BLOB
    ) STRICT;
  `);
  const metadata = [
    'id', 'name', 'created_at AS createdAt', 'sha256',
    'length(content) AS byteLength',
  ].join(', ');
  const queries = {
    list: db.prepare(`SELECT ${metadata} FROM files ORDER BY created_at, id`),
    get: db.prepare(`SELECT ${metadata} FROM files WHERE id = ?`),
    create: db.prepare('INSERT INTO files (id, name, created_at) VALUES (?, ?, ?)'),
    rename: db.prepare('UPDATE files SET name = ? WHERE id = ?'),
    remove: db.prepare('DELETE FROM files WHERE id = ?'),
    upload: db.prepare('UPDATE files SET sha256 = ?, content = ? WHERE id = ?'),
    download: db.prepare('SELECT content FROM files WHERE id = ?'),
    ingest: db.prepare(`
      INSERT INTO files (id, name, created_at, sha256, content)
      VALUES (?, ?, ?, ?, ?) ON CONFLICT(id) DO NOTHING
    `),
  };

  function record(id) {
    const row = queries.get.get(id);
    if (!row) throw new HttpError(404, 'File record not found.');
    return row;
  }

  const app = express();
  app.disable('x-powered-by');
  app.disable('etag');
  const parseJson = requireType('application/json', express.json({
    limit: 4096,
    inflate: false,
  }));
  const parseUpload = requireType(octetStream, express.raw({
    limit: MAX_FILE_BYTES,
    inflate: false,
  }));

  app.use((request, response, next) => {
    response.set('Cache-Control', 'no-store');
    next();
  });

  app.get('/health', (request, response) => response.json({ status: 'ok' }));

  app.use('/api', async (request, response, next) => {
    const header = request.get('authorization') ?? '';
    const match = /^Bearer ([A-Za-z0-9_-]{43})$/i.exec(header);
    if (match) {
      const presented = await sha256(Buffer.from(match[1], 'ascii'));
      if (timingSafeEqual(presented, expectedDigest)) return next();
    }
    response.set('WWW-Authenticate', 'Bearer');
    response.status(401).json({ error: 'A valid bearer token is required.' });
  });

  app.param('id', (request, response, next, id) => {
    if (!UUID.test(id) && !SHA256.test(id)) {
      return next(new HttpError(404, 'File record not found.'));
    }
    next();
  });

  app.get('/api/files', (request, response) => {
    response.json({ files: queries.list.all() });
  });

  app.post('/api/files', parseJson, (request, response) => {
    const name = checkedName(request.body?.name);
    const id = randomUUID();
    queries.create.run(id, name, new Date().toISOString());
    response.location(`/api/files/${id}`).status(201).json(record(id));
  });

  app.get('/api/files/:id', (request, response) => {
    response.json(record(request.params.id));
  });

  app.patch('/api/files/:id', parseJson, (request, response) => {
    const { id } = request.params;
    queries.rename.run(checkedName(request.body?.name), id);
    response.json(record(id));
  });

  app.delete('/api/files/:id', (request, response) => {
    if (!queries.remove.run(request.params.id).changes) {
      throw new HttpError(404, 'File record not found.');
    }
    response.status(204).end();
  });

  app.put('/api/files/:id/content', parseUpload, async (request, response) => {
    const { id } = request.params;
    if (!UUID.test(id)) throw new HttpError(409, 'Inbox file content is immutable.');
    const bytes = fileBytes(request);
    const digest = (await sha256(bytes)).toString('hex');
    queries.upload.run(digest, bytes, id);
    response.json(record(id));
  });

  app.get('/api/files/:id/content', (request, response) => {
    const row = queries.download.get(request.params.id);
    if (!row?.content) throw new HttpError(404, 'File content not found.');
    response.type(octetStream).send(Buffer.from(row.content));
  });

  app.put('/api/inbox/:digest', parseUpload, async (request, response) => {
    const { digest } = request.params;
    if (!SHA256.test(digest)) {
      throw new HttpError(400, 'Use a SHA-256 digest in the URL.');
    }
    const name = checkedName(request.query.name);
    const bytes = fileBytes(request);
    const actual = (await sha256(bytes)).toString('hex');
    if (actual !== digest) throw new HttpError(422, 'The SHA-256 does not match.');
    const now = new Date().toISOString();
    const result = queries.ingest.run(digest, name, now, digest, bytes);
    response.status(result.changes ? 201 : 200).json(record(digest));
  });

  app.use((request, response) => {
    response.status(404).json({ error: 'Route not found.' });
  });
  app.use((error, request, response, next) => {
    if (response.headersSent) return next(error);
    if (request.aborted) return;
    if (error instanceof HttpError) {
      return response.status(error.status).json({ error: error.message });
    }
    const parserMessages = {
      400: 'The request body could not be parsed.',
      413: 'The request body is too large.',
      415: 'The request encoding is unsupported.',
    };
    const message = parserMessages[error.status];
    if (message) return response.status(error.status).json({ error: message });
    console.error('The API could not complete a request.', error);
    response.status(500).json({ error: 'Internal server error.' });
  });

  const server = createServer({ requestTimeout: 20_000 }, app);
  server.once('close', () => db.close());
  return server;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const digestFile = new URL('./.lab/token.sha256', import.meta.url);
  const tokenDigest = (await readFile(digestFile, 'utf8')).trim();
  const databasePath = fileURLToPath(new URL('./.lab/files.sqlite', import.meta.url));
  const server = openFileApi({ databasePath, tokenDigest });
  const host = process.env.FILE_API_HOST ?? '127.0.0.1';
  server.listen(8766, host, () => console.log('File API listening on port 8766.'));
}
