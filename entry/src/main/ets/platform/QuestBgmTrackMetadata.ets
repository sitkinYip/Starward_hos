import { image } from '@kit.ImageKit';
import { media } from '@kit.MediaKit';

const MAX_TAG_CHARACTERS: number = 160;

export interface QuestBgmTrackMetadata {
  title?: string;
  artist?: string;
  album?: string;
  artwork?: image.PixelMap;
}

function trackText(value?: string): string | undefined {
  const text: string = value?.replace(/[\u0000-\u001f\u007f-\u009f]/g, ' ').trim() ?? '';
  if (text.length === 0) { return undefined; }
  return Array.from(text.slice(0, MAX_TAG_CHARACTERS * 2)).slice(0, MAX_TAG_CHARACTERS).join('');
}

export async function releaseBgmArtwork(artwork?: image.PixelMap): Promise<void> {
  try { await artwork?.release(); } catch { /* The native image may already be released. */ }
}

async function readArtwork(extractor: media.AVMetadataExtractor): Promise<image.PixelMap | undefined> {
  let artwork: image.PixelMap | undefined;
  try {
    artwork = await extractor.fetchAlbumCover();
    const info: image.ImageInfo = await artwork.getImageInfo();
    const edge: number = Math.max(info.size.width, info.size.height);
    if (edge > 800) { await artwork.applyScale(800 / edge, 800 / edge); }
    return artwork;
  } catch {
    await releaseBgmArtwork(artwork);
    return undefined;
  }
}

/** Reads optional embedded tags without reopening the network source or delaying playback. */
export async function readQuestBgmTrack(source: media.AVDataSrcDescriptor,
  isCurrent: () => boolean): Promise<QuestBgmTrackMetadata | undefined> {
  let extractor: media.AVMetadataExtractor | undefined;
  try {
    extractor = await media.createAVMetadataExtractor();
    if (!isCurrent()) { return undefined; }
    extractor.dataSrc = source;
    let metadata: media.AVMetadata | undefined;
    try { metadata = await extractor.fetchMetadataWithTimeout(1500); } catch { /* Tags are optional. */ }
    if (!isCurrent()) { return undefined; }
    const title: string | undefined = trackText(metadata?.title);
    const artist: string | undefined = trackText(metadata?.artist) ?? trackText(metadata?.albumArtist);
    const album: string | undefined = trackText(metadata?.album);
    const artwork: image.PixelMap | undefined = await readArtwork(extractor);
    return title || artist || album || artwork ? { title, artist, album, artwork } : undefined;
  } catch {
    return undefined;
  } finally {
    try { await extractor?.release(); } catch { /* Optional metadata does not own the player. */ }
  }
}
