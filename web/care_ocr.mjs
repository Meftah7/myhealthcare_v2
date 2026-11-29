// PDF bytes and page images stay inside this browser. All dependencies come
// from the same-origin build assets, including both language models.
const assets = new URL('./ocr-assets/', import.meta.url);
const active = new Map();
const asset = (path) => new URL(path, assets).href;

globalThis.myhealthCancelPdfOcr = (id) => active.get(id)?.cancel();

globalThis.myhealthReadScannedPages = async (bytes, pages, id, progress) => {
  let cancel;
  const done = new Promise(resolve => { cancel = resolve; });
  active.set(id, { cancel });
  let cancelled = false;
  let worker;
  let arabicWorker;
  let document;
  const perform = async () => {
    const pdf = await import(asset('pdf.mjs'));
    pdf.GlobalWorkerOptions.workerSrc = asset('pdf.worker.mjs');
    document = await pdf.getDocument({
      data: bytes,
      isEvalSupported: false,
      enableXfa: false,
      standardFontDataUrl: asset('standard_fonts/'),
      cMapUrl: asset('cmaps/'),
      cMapPacked: true,
    }).promise;
    if (cancelled) return [];
    await import(asset('tesseract.min.js'));
    if (cancelled) return [];
    const workerOptions = {
      workerPath: asset('worker.min.js'),
      workerBlobURL: false,
      langPath: asset('lang'),
      corePath: asset('core'),
      cacheMethod: 'none',
    };
    worker = await globalThis.Tesseract.createWorker(['eng', 'ara'], 1, workerOptions);
    await worker.setParameters({ tessedit_pageseg_mode: '11' });
    const results = [];
    for (const number of pages.slice(0, 20)) {
      if (cancelled) break;
      progress(number, document.numPages);
      let page;
      try {
        page = await document.getPage(number);
        const initial = page.getViewport({ scale: 1 });
        const scale = Math.min(2.5, Math.sqrt(3000000 / (initial.width * initial.height)));
        let best = { text: '', confidence: 0 };
        for (const angle of [0, 90, 270, 180]) {
          if (cancelled) break;
          const viewport = page.getViewport({ scale, rotation: (page.rotate + angle) % 360 });
          const canvas = globalThis.document.createElement('canvas');
          canvas.width = Math.ceil(viewport.width);
          canvas.height = Math.ceil(viewport.height);
          const context = canvas.getContext('2d', { willReadFrequently: true });
          try {
            await page.render({ canvasContext: context, viewport }).promise;
            if (cancelled) break;
            const { data } = await worker.recognize(canvas);
            if (score(data) > score(best)) best = data;
            if (angle === 0 && score(best) < 65) {
              const image = context.getImageData(0, 0, canvas.width, canvas.height);
              stretchContrast(image.data);
              context.putImageData(image, 0, 0);
              const { data: enhanced } = await worker.recognize(canvas);
              if (score(enhanced) > score(best)) best = enhanced;
            }
            if (score(best) < 73 && !cancelled) {
              if (!arabicWorker) {
                arabicWorker = await globalThis.Tesseract.createWorker('ara', 1, workerOptions);
                await arabicWorker.setParameters({ tessedit_pageseg_mode: '6' });
              }
              if (cancelled) break;
              const { data: arabic } = await arabicWorker.recognize(canvas);
              if (score(arabic) > score(best)) best = arabic;
            }
            if (score(best) >= 78) break;
          } finally {
            canvas.width = canvas.height = 0;
          }
        }
        if (!cancelled && score(best) >= 55) {
          results.push({ page: number, text: best.text.trim().slice(0, 12000) });
        }
      } catch {
        // The caller still has the page number and any results from other pages.
      } finally {
        page?.cleanup();
      }
    }
    return results;
  };
  const work = perform().finally(async () => {
    await worker?.terminate().catch(() => {});
    await arabicWorker?.terminate().catch(() => {});
    await document?.destroy().catch(() => {});
  });
  try {
    return await Promise.race([
      work,
      done.then(() => {
        cancelled = true;
        void worker?.terminate().catch(() => {});
        void arabicWorker?.terminate().catch(() => {});
        void document?.destroy().catch(() => {});
        return [];
      }),
    ]);
  } finally {
    active.delete(id);
  }
};

function score({ text, confidence }) {
  const words = text.match(/[A-Za-zÀ-ÿ\u0621-\u064A]{2,}/g) || [];
  return words.length >= 2 ? confidence : 0;
}

function stretchContrast(pixels) {
  const histogram = new Uint32Array(256);
  for (let i = 0; i < pixels.length; i += 4) {
    histogram[Math.round(0.299 * pixels[i] + 0.587 * pixels[i + 1] + 0.114 * pixels[i + 2])]++;
  }
  const threshold = Math.max(1, (pixels.length / 4) * 0.002);
  let low = 0, high = 255, dark = 0, light = 0;
  while (low < 254 && (dark += histogram[low]) < threshold) low++;
  while (high > low + 1 && (light += histogram[high]) < threshold) high--;
  if (high > low) {
    for (let i = 0; i < pixels.length; i += 4) {
      const grey = 0.299 * pixels[i] + 0.587 * pixels[i + 1] + 0.114 * pixels[i + 2];
      pixels[i] = pixels[i + 1] = pixels[i + 2] = (grey - low) * 255 / (high - low);
    }
  }
}
