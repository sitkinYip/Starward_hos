import { util } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';

// Read only the bounded, atomically replaced file opened by this caller.
/** @throws {Error} The store must handle missing, damaged or oversized data. */
export function readBoundedText(path: string, limit: number): string {
  const file = fileIo.openSync(path, fileIo.OpenMode.READ_ONLY | fileIo.OpenMode.NOFOLLOW | fileIo.OpenMode.NONBLOCK);
  try {
    const stat = fileIo.statSync(file.fd);
    if (!stat.isFile() || stat.size <= 0 || stat.size > limit) { throw new Error('Invalid store size'); }
    const bytes = new ArrayBuffer(stat.size);
    if (fileIo.readSync(file.fd, bytes) !== bytes.byteLength) { throw new Error('Incomplete store'); }
    return util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(new Uint8Array(bytes));
  } finally {
    fileIo.closeSync(file);
  }
}
