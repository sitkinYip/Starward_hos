import { GameFailure } from '../business/Models';
import { JsonReader } from './JsonReader';

export const HOME_LETTER_LOTTIE_MAX_BYTES: number = 10 * 1024 * 1024;

function invalidAnimation(): GameFailure {
  return new GameFailure('CONTRACT_ERROR', '首页信动画数据无效。');
}

const reader: JsonReader = new JsonReader(invalidAnimation);

function frame(value: Object): number {
  if (typeof value !== 'number' || !Number.isFinite(value)) { throw invalidAnimation(); }
  return value;
}

function validateProperties(value: Object, depth: number): void {
  if (depth > 64 || (typeof value === 'number' && !Number.isFinite(value))) { throw invalidAnimation(); }
  if (Array.isArray(value)) {
    for (const part of value as Object[]) { validateProperties(part, depth + 1); }
  } else if (value !== null && typeof value === 'object') {
    const record: Record<string, Object> = value as Record<string, Object>;
    for (const key of Object.keys(record)) {
      const property: Object = record[key];
      if (key === '__proto__' || key === 'constructor' || key === 'prototype' ||
        (key === 'x' && typeof property === 'string')) { throw invalidAnimation(); }
      validateProperties(property, depth + 1);
    }
  }
}

function compositionSize(layers: Object[], assets: Map<string, Object[]>, stack: Set<string>, depth: number): number {
  if (depth > 16) { throw invalidAnimation(); }
  let size: number = layers.length;
  const parents: Map<number, number> = new Map();
  for (const item of layers) {
    const layer: Record<string, Object> = reader.record(item);
    const kind: number = reader.integer(layer['ty'], 4);
    if (kind === 2) { throw invalidAnimation(); }
    reader.record(layer['ks']);
    const index: number = reader.integer(layer['ind']);
    if (parents.has(index)) { throw invalidAnimation(); }
    parents.set(index, layer['parent'] === undefined ? -1 : reader.integer(layer['parent']));
    if (kind === 0) {
      const id: string = reader.text(layer['refId'], true);
      const nested: Object[] | undefined = assets.get(id);
      if (nested === undefined || stack.has(id)) { throw invalidAnimation(); }
      stack.add(id);
      size += compositionSize(nested, assets, stack, depth + 1);
      stack.delete(id);
    } else if (kind === 4) {
      reader.array(layer['shapes']);
    }
    if (size > 512) { throw invalidAnimation(); }
  }
  parents.forEach((_parent: number, index: number) => {
    let current: number = index;
    let steps: number = 0;
    while (current >= 0) {
      const parent: number | undefined = parents.get(current);
      if (parent === undefined || ++steps > parents.size) { throw invalidAnimation(); }
      current = parent;
    }
  });
  return size;
}

export function decodeHomeLetterLottie(text: string, byteLength: number): Record<string, Object> {
  if (byteLength <= 0 || byteLength > HOME_LETTER_LOTTIE_MAX_BYTES || text.length > byteLength) { throw invalidAnimation(); }
  const animation: Record<string, Object> = reader.parse(text);
  reader.text(animation['v'], true, 32);
  reader.integer(animation['w'], 4096, 1);
  reader.integer(animation['h'], 4096, 1);
  const rate: number = frame(animation['fr']);
  const frames: number = frame(animation['op']) - frame(animation['ip']);
  if (rate < 1 || rate > 120 || !Number.isFinite(frames) || frames < 1) { throw invalidAnimation(); }
  const layers: Object[] = reader.array(animation['layers'], 512, 1);
  // 只交给播放器独立矢量合成，远端资源、表达式和分段下载都由此边界拒绝。
  if (animation['segments'] !== undefined) { reader.array(animation['segments'], 0); }
  if (animation['chars'] !== undefined) { reader.array(animation['chars'], 0); }
  if (animation['fonts'] !== undefined) { reader.array(reader.record(animation['fonts'])['list'], 0); }
  const assets: Map<string, Object[]> = new Map();
  if (animation['assets'] !== undefined) {
    for (const item of reader.array(animation['assets'], 512)) {
      const asset: Record<string, Object> = reader.record(item);
      const id: string = reader.text(asset['id'], true);
      if (asset['p'] !== undefined || asset['u'] !== undefined || assets.has(id)) { throw invalidAnimation(); }
      assets.set(id, reader.array(asset['layers'], 512));
    }
  }
  validateProperties(animation, 0);
  compositionSize(layers, assets, new Set<string>(), 0);
  return animation;
}
