import { cp, copyFile, mkdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

const modules = new URL('./node_modules/', import.meta.url);
const assets = new URL('../../web/ocr-assets/', import.meta.url);
for (const subdirectory of ['', 'core/', 'lang/']) {
  await mkdir(fileURLToPath(new URL(subdirectory, assets)), { recursive: true });
}

const copy = (source, destination) =>
  copyFile(new URL(source, modules), new URL(destination, assets));
await Promise.all([
  copy('pdfjs-dist/build/pdf.min.mjs', 'pdf.mjs'),
  copy('pdfjs-dist/build/pdf.worker.min.mjs', 'pdf.worker.mjs'),
  copy('pdfjs-dist/LICENSE', 'pdfjs-LICENSE.txt'),
  cp(new URL('pdfjs-dist/standard_fonts/', modules), new URL('standard_fonts/', assets), { recursive: true }),
  cp(new URL('pdfjs-dist/cmaps/', modules), new URL('cmaps/', assets), { recursive: true }),
  copy('tesseract.js/dist/tesseract.min.js', 'tesseract.min.js'),
  copy('tesseract.js/dist/worker.min.js', 'worker.min.js'),
  copy('tesseract.js/dist/tesseract.min.js.LICENSE.txt', 'tesseract.min.js.LICENSE.txt'),
  copy('tesseract.js/dist/worker.min.js.LICENSE.txt', 'worker.min.js.LICENSE.txt'),
  copy('tesseract.js-core/LICENSE', 'core/LICENSE'),
  ...['tesseract-core-lstm.wasm.js', 'tesseract-core-simd-lstm.wasm.js']
    .map(name => copy(`tesseract.js-core/${name}`, `core/${name}`)),
  ...['eng', 'ara'].map(lang =>
    copy(`@tesseract.js-data/${lang}/4.0.0_best_int/${lang}.traineddata.gz`, `lang/${lang}.traineddata.gz`)),
]);
