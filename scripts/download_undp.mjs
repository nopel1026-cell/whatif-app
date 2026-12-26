import { mkdir, writeFile, rename, unlink } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const folder = join(root, 'data', 'raw');
const target = join(folder, 'undp_composite_2026.csv');
const temporary = target + '.download';
const url = 'https://hdr.undp.org/sites/default/files/2026_HDR/HDR26_Composite_indices_complete_time_series.csv';
try {
  const response = await fetch(url, { signal: AbortSignal.timeout(30000), redirect: 'follow' });
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const content = await response.text();
  if (content.length < 1000 || /^\s*<(?:!doctype|html)/i.test(content) || !content.slice(0, 2000).includes(',')) throw new Error('Unexpected response: expected a nonempty CSV');
  await mkdir(folder, { recursive: true });
  await writeFile(temporary, content, 'utf8');
  await rename(temporary, target);
  console.log(`Saved ${target}; inspect its schema and license before importing.`);
} catch (error) {
  await unlink(temporary).catch(() => {});
  console.error(`Download failed; existing database unchanged: ${error.message}`);
  process.exitCode = 1;
}
