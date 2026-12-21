export type StarwardPopupSurface = 'immersive' | 'blur' | 'solid';

// 能力查询失败时不能推断系统允许模糊。
export function popupSurface(blurAllowed: boolean, immersive: boolean | undefined): StarwardPopupSurface {
  if (!blurAllowed || immersive === undefined) { return 'solid'; }
  return immersive ? 'immersive' : 'blur';
}

export type StarwardPosterFit = 'cover' | 'contain';

export function videoPosterFit(option: boolean): StarwardPosterFit {
  return option ? 'cover' : 'contain';
}
