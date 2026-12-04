// Builds the gateway's trusted registry of FICTIONAL MyHealth-issued demo
// documents (services/report_ai/verified_documents/).
//
//   node tools/verified_documents.mjs prepare   write render-input.json (the
//                                               frozen wording the app's
//                                               renderer receives)
//   flutter test tool/verified_documents/render_test.dart
//                                               render each PDF with the app's
//                                               own IssuedSickLeavePdf
//   node tools/verified_documents.mjs seal      record each PDF's SHA-256 in
//                                               documents.json
//   node tools/verified_documents.mjs --check   fail when a PDF, its
//                                               fingerprint or the wording
//                                               differ (CI, Docker)
//   --copy <dir>                                also copy the website's PDFs
//                                               (documents with "website")

import { createHash } from 'node:crypto';
import { copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { prepareStore, renderInput } from '../services/report_ai/verified_documents.mjs';

const dir = fileURLToPath(new URL('../services/report_ai/verified_documents/', import.meta.url));
const registryFile = join(dir, 'documents.json');
const inputFile = join(dir, 'render-input.json');
const filesDir = join(dir, 'files');
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const json = value => JSON.stringify(value, null, 2) + '\n';

function load() {
  const raw = JSON.parse(readFileSync(registryFile, 'utf8'));
  return { raw, store: prepareStore(raw, { requireHashes: false }) };
}

function renderInputs(store) {
  return { schema: 1, documents: [...store.byId.values()].map(doc => ({ ...renderInput(store, doc), file: doc.artifacts.find(a => a.format === 'pdf').file })) };
}

export function prepare() {
  const { store } = load();
  writeFileSync(inputFile, json(renderInputs(store)));
  return store.byId.size;
}

export function seal() {
  const { raw } = load();
  for (const doc of raw.documents) {
    for (const a of doc.artifacts) {
      const path = join(filesDir, a.file);
      if (!existsSync(path)) throw new Error(`${a.file} is missing: run flutter test tool/verified_documents/render_test.dart first.`);
      a.sha256 = sha(readFileSync(path));
    }
  }
  writeFileSync(registryFile, json(raw));
  prepareStore(raw); // every fingerprint present and unique
  return raw.documents.length;
}

export function check() {
  const { raw, store } = load();
  const problems = [];
  const expected = json(renderInputs(store));
  if (!existsSync(inputFile) || readFileSync(inputFile, 'utf8').replace(/\r\n/g, '\n') !== expected) problems.push('render-input.json is out of date (run prepare, render, seal)');
  for (const doc of raw.documents) {
    for (const a of doc.artifacts) {
      const path = join(filesDir, a.file);
      if (!existsSync(path)) problems.push(`${a.file} missing`);
      else if (sha(readFileSync(path)) !== a.sha256) problems.push(`${a.file} does not match its recorded SHA-256`);
    }
  }
  try { prepareStore(raw); } catch (error) { problems.push(error.message); }
  if (problems.length) throw new Error(problems.join('; '));
  return raw.documents.length;
}

export function copyWebsite(target) {
  const { raw } = load();
  mkdirSync(target, { recursive: true });
  const copied = [];
  for (const doc of raw.documents.filter(d => d.website)) {
    const a = doc.artifacts.find(x => x.format === 'pdf');
    copyFileSync(join(filesDir, a.file), join(target, a.file));
    copied.push(a.file);
  }
  return copied;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const args = process.argv.slice(2);
  try {
    if (args[0] === 'prepare') console.log(`Wrote render input for ${prepare()} documents.`);
    else if (args[0] === 'seal') console.log(`Sealed ${seal()} documents.`);
    else if (args[0] === '--check' || args[0] === 'check') console.log(`Verified registry: ${check()} documents match their PDFs.`);
    else throw new Error('Use prepare, seal or --check [--copy <dir>].');
    const copy = args.indexOf('--copy');
    if (copy !== -1) console.log(`Copied ${copyWebsite(args[copy + 1]).length} website PDFs.`);
  } catch (error) {
    console.error(error.message);
    process.exit(1);
  }
}
