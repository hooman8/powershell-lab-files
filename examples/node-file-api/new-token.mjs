import { createHash, randomBytes } from 'node:crypto';
import { mkdirSync, renameSync, unlinkSync, writeFileSync } from 'node:fs';

const dataDirectory = new URL('./.lab/', import.meta.url);
const digestFile = new URL('token.sha256', dataDirectory);
const args = process.argv.slice(2);
const rotate = args.length === 1 && args[0] === '--rotate';
if (args.length && !rotate) throw new Error('Usage: node new-token.mjs [--rotate]');

const token = randomBytes(32).toString('base64url');
const digest = createHash('sha256').update(token).digest('hex');

mkdirSync(dataDirectory, { recursive: true, mode: 0o700 });
const temporary = new URL(randomBytes(16).toString('hex') + '.tmp', dataDirectory);
const output = rotate ? temporary : digestFile;
try {
  writeFileSync(output, digest + '\n', { flag: 'wx', mode: 0o600 });
} catch (error) {
  if (error.code !== 'EEXIST' || rotate) throw error;
  console.error('A token is already initialized. See the lab for rotation.');
  process.exit(1);
}
if (rotate) {
  try {
    renameSync(temporary, digestFile);
  } catch (error) {
    unlinkSync(temporary);
    throw error;
  }
}
console.log(token);
