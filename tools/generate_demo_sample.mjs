// Builds the gateway's trusted text fixture for each bundled fictional
// sample PDF in services/report_ai/demo_samples/, with page references.
//
//   node tools/generate_demo_sample.mjs           write <sampleId>.json
//   node tools/generate_demo_sample.mjs --check   fail if a fixture does not
//                                                 match its PDF (CI, Docker)
//   --dir <folder>                                another folder (tests)
//
// Needs pdfjs-dist (the version the app bundles):
//   npm ci --prefix services/report_ai/demo_samples --ignore-scripts --omit=optional

import { createHash } from 'node:crypto';
import { readFileSync, readdirSync, writeFileSync, existsSync } from 'node:fs';
import { basename, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import {
  SAMPLE_REPORT_PARSER_VERSION, parseSampleReport, readPdfLines,
} from '../services/report_ai/demo_samples/sample_report.mjs';

const defaultDir = fileURLToPath(new URL('../services/report_ai/demo_samples/', import.meta.url));
export const SAMPLE_ID = /^[a-z0-9][a-z0-9-]{2,63}$/;

async function loadPdfjs() {
  const path = join(defaultDir, 'node_modules/pdfjs-dist/legacy/build/pdf.mjs');
  if (!existsSync(path)) {
    throw new Error('Install pdfjs-dist first: npm ci --prefix services/report_ai/demo_samples --ignore-scripts --omit=optional');
  }
  return import(pathToFileURL(path).href);
}

/** The fixture for one PDF's bytes. */
export async function buildFixture(pdfjs, bytes, file) {
  const sampleId = basename(file, '.pdf');
  if (!SAMPLE_ID.test(sampleId)) throw new Error(`${file}: use a lowercase file name (letters, digits, hyphens).`);
  const doc = await pdfjs.getDocument({
    data: new Uint8Array(bytes), isEvalSupported: false, disableFontFace: true, useSystemFonts: false, verbosity: 0,
  }).promise;
  try {
    const pages = await readPdfLines(doc);
    const report = parseSampleReport(pages);
    if (!report.title || !report.results.length) throw new Error(`${file}: no report title or result rows were found.`);
    return {
      schema: 1,
      parser: SAMPLE_REPORT_PARSER_VERSION,
      sampleId,
      file,
      sha256: createHash('sha256').update(bytes).digest('hex'),
      fictional: true,
      pageCount: pages.length,
      pages: pages.map(p => ({ page: p.page, lines: p.lines.map(l => l.text) })),
      report,
    };
  } finally {
    await doc.destroy();
  }
}

export async function generate({ dir = defaultDir, check = false } = {}) {
  const pdfjs = await loadPdfjs();
  const pdfs = readdirSync(dir).filter(f => f.endsWith('.pdf')).sort();
  if (!pdfs.length) throw new Error(`No sample PDFs in ${dir}.`);
  const results = [];
  for (const file of pdfs) {
    const fixture = await buildFixture(pdfjs, readFileSync(join(dir, file)), file);
    const target = join(dir, `${fixture.sampleId}.json`);
    const text = JSON.stringify(fixture, null, 2) + '\n';
    if (check) {
      const current = existsSync(target) ? readFileSync(target, 'utf8').replace(/\r\n/g, '\n') : '';
      if (current !== text) throw new Error(`${basename(target)} does not match ${file}. Run node tools/generate_demo_sample.mjs and commit the result.`);
    } else {
      writeFileSync(target, text);
    }
    results.push({ file, sampleId: fixture.sampleId, results: fixture.report.results.length, pages: fixture.pageCount });
  }
  return results;
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const args = process.argv.slice(2);
  const dirIndex = args.indexOf('--dir');
  const dir = dirIndex >= 0 ? resolve(args[dirIndex + 1]) : defaultDir;
  const check = args.includes('--check');
  try {
    for (const r of await generate({ dir, check })) {
      console.log(`${check ? 'Matches' : 'Wrote'} ${r.sampleId}.json from ${r.file}: ${r.results} result row(s), ${r.pages} page(s).`);
    }
  } catch (error) {
    console.error('Demo sample fixture: ' + error.message);
    process.exitCode = 1;
  }
}
