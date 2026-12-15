import { common } from '@kit.AbilityKit';
import { HomeLetter, HomeLetterAction, homeLetterAccessibleTitle } from '../../business/HomeLetter';
import { JourneyNotificationBlock, journeyNotificationBlocks } from '../../business/JourneyNotificationContent';
import { LegacyRichBlock } from '../../business/LegacyRichContent';
import { HomeLettersViewModel } from '../../features/HomeLettersViewModel';
import { StarwardHomeLetterPanel } from './StarwardHomeLetterPanel';
import { STARWARD_GLASS_DIALOG_FADE, StarwardGlassDialog } from './StarwardGlassDialog';
import { HomeLetterVideoPlayback } from '../media/StarwardHomeLetterVideo';
import { StarwardImageViewerCover } from '../media/StarwardImageViewer';
import { StarwardRichMediaHost } from '../media/StarwardRichMediaHost';
import { StarwardVideoViewer } from '../media/StarwardVideoViewer';

@ComponentV2
struct HomeLetterPresentation {
  @Require @Param model: HomeLettersViewModel;
  @Require @Param letter: HomeLetter;
  @Require @Param presentationId: number;
  @Require @Param widthVp: number;
  @Require @Param maxHeight: number;
  @Param eligible: boolean = false;
  @Param appTheme: 'dark' | 'light' = 'light';
  @Param reducedMotion: boolean = true;
  @Param narrativeFont: string = 'serif';
  @Event openLink: (href: string) => void = () => {};
  @Local private media: StarwardRichMediaHost = new StarwardRichMediaHost(() => this.model.owner, true);
  @Local private playback: HomeLetterVideoPlayback = new HomeLetterVideoPlayback();
  @Local private viewerMuted: boolean = false;
  @Local private anchorReady: boolean = false;

  @Computed
  get blocks(): JourneyNotificationBlock[] { return journeyNotificationBlocks(this.letter.content); }

  aboutToAppear(): void { this.playback.muted = this.letter.template === 'immersive'; }

  aboutToDisappear(): void { this.releaseMedia(); }

  @Monitor('eligible', 'model.closing', 'model.owner')
  private visibilityChanged(): void {
    if (!this.current()) {
      this.playback.detachPlayer();
      this.media.clearMedia();
    }
  }

  private releaseMedia(): void {
    this.playback.dispose();
    this.media.clearMedia();
  }

  private current(): boolean { return this.eligible && this.model.isCurrent(this.presentationId); }

  private uncovered(): boolean {
    return this.current() && !this.media.image.visible && !this.media.image.closing && !this.media.video.visible &&
      !this.media.video.closing;
  }

  @Monitor('media.image.visible', 'media.image.closing', 'media.video.visible', 'media.video.closing')
  private syncMediaCover(): void {
    if (this.current()) { this.model.setMediaCovered(this.presentationId, !this.uncovered()); }
  }

  private mode(): ThemeColorMode {
    const mode: string = this.letter.themeMode === 'auto' ? this.appTheme : this.letter.themeMode;
    return mode === 'dark' ? ThemeColorMode.DARK : ThemeColorMode.LIGHT;
  }

  private accept(action: HomeLetterAction): void {
    if (!this.current() || !this.model.acknowledge(this.presentationId, action)) { return; }
    this.releaseMedia();
    if (action === 'cta' && this.letter.actionUrl.length > 0) { this.openLink(this.letter.actionUrl); }
  }

  private handleBack(): void {
    if (!this.media.handleBack() && this.letter.dismissible) { this.accept('dismiss'); }
  }

  private coverOptions(): ContentCoverOptions {
    return {
      backgroundColor: Color.Transparent, enableSafeArea: false,
      transition: this.reducedMotion ? TransitionEffect.IDENTITY :
        TransitionEffect.OPACITY.animation({ duration: STARWARD_GLASS_DIALOG_FADE, curve: Curve.Ease }),
      onWillDismiss: () => this.handleBack(),
      onDisappear: () => {
        if (this.model.closing) { this.model.finishPresentation(this.presentationId); }
      }
    };
  }

  private cacheDir(): string {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    return context?.cacheDir ?? '';
  }

  private resumeAfterFailedHandoff(): void {
    if (this.letter.heroType === 'video' && this.uncovered()) {
      void this.playback.resume(this.letter.heroUrl, this.cacheDir(), () => this.uncovered());
    }
  }

  private viewImage(index: number): void {
    if (!this.uncovered()) { return; }
    this.playback.pause();
    if (!this.media.openRichImage(this.blocks, index, () => this.current())) { this.resumeAfterFailedHandoff(); }
  }

  private viewVideo(block: JourneyNotificationBlock, hero: boolean): void {
    if (!this.uncovered() || block.kind !== 'video') { return; }
    this.playback.pause();
    this.viewerMuted = hero && this.playback.muted;
    if (!this.media.openRichVideo(block, '', this.cacheDir(), () => this.current())) { this.resumeAfterFailedHandoff(); }
  }

  @Builder
  private videoCover() {
    StarwardVideoViewer({ model: this.media.video, sessionId: this.media.video.sessionId, muted: this.viewerMuted,
      reducedMotion: this.reducedMotion, motionEnabled: this.current() && !this.reducedMotion &&
        this.media.video.visible && !this.media.video.closing })
  }

  @Builder
  private dialogContent() {
    Stack() {
      WithTheme({ colorMode: this.mode() }) {
        StarwardHomeLetterPanel({ letter: this.letter, blocks: this.blocks, widthVp: this.widthVp, maxHeight: this.maxHeight,
          owner: this.model.owner, motion: this.model.motion,
          accessibleTitle: homeLetterAccessibleTitle(this.letter.title, this.model.queueIndex, this.model.queueTotal),
          active: this.current(), heroActive: this.uncovered(), current: () => this.current(), imageCache: this.media.imageCache,
          playback: this.playback, narrativeFont: this.narrativeFont, reducedMotion: this.reducedMotion,
          dismiss: () => { if (this.uncovered() && this.model.closeButton(this.presentationId)) { this.releaseMedia(); } },
          acknowledge: () => { if (this.uncovered()) { this.accept('cta'); } },
          previewHero: () => {
            if (this.uncovered()) { this.media.image.open([this.letter.heroUrl], 0, () => this.current()); }
          },
          fullscreen: () => this.viewVideo(new LegacyRichBlock('video', [], this.letter.heroUrl, this.letter.heroPosterUrl), true),
          openImage: (index: number) => this.viewImage(index), openVideo: (index: number) => {
            const block: JourneyNotificationBlock | undefined = this.blocks[index];
            if (block !== undefined) { this.viewVideo(block, false); }
          }, openLink: (href: string) => { if (this.uncovered()) { this.openLink(href); } } })
      }
      StarwardImageViewerCover({ model: this.media.image, acceptsPresentation: this.current(), active: this.current(),
        reducedMotion: this.reducedMotion })
      Column() {}.width(0).height(0).bindContentCover(this.current() && this.media.video.visible,
        this.videoCover(), this.media.videoCoverOptions(this.reducedMotion))
    }
  }

  build() {
    if (this.letter.template === 'immersive') {
      // 冷启动续登时先挂载锚点，再打开全屏层，避免原生窗口先于内容树出现。
      Column() {}.width(0).height(0).onAppear(() => { this.anchorReady = true; })
        .bindContentCover(this.anchorReady && this.current(), this.dialogContent(), this.coverOptions())
    } else {
      StarwardGlassDialog({ visible: this.current(), panelWidth: this.widthVp, lowerPriority: true,
        dismissOnTapOutside: this.letter.dismissible, reducedMotion: this.reducedMotion,
        content: () => { this.dialogContent() }, back: () => this.handleBack(),
        failed: () => this.model.finishPresentation(this.presentationId), dismissed: () => {
          if (this.model.closing) { this.model.finishPresentation(this.presentationId); }
        } })
    }
  }
}

@ComponentV2
export struct StarwardHomeLetterDialog {
  @Require @Param model: HomeLettersViewModel;
  @Param widthVp: number = 0;
  @Param maxHeight: number = 0;
  @Param eligible: boolean = false;
  @Param appTheme: 'dark' | 'light' = 'light';
  @Param reducedMotion: boolean = true;
  @Param narrativeFont: string = 'serif';
  @Event openLink: (href: string) => void = () => {};

  aboutToAppear(): void { this.syncEligibility(); }

  aboutToDisappear(): void { this.model.setEligible(false); }

  private canPresent(): boolean { return this.eligible && this.widthVp > 80 && this.maxHeight > 140; }

  @Monitor('eligible', 'model.owner', 'widthVp', 'maxHeight')
  private syncEligibility(): void { this.model.setEligible(this.canPresent()); }

  build() {
    if (this.model.current !== null) {
      ForEach([this.model.current], (letter: HomeLetter) => {
        HomeLetterPresentation({ model: this.model, letter: letter, presentationId: this.model.presentationId,
          widthVp: this.widthVp, maxHeight: this.maxHeight, eligible: this.canPresent(),
          appTheme: this.appTheme, reducedMotion: this.reducedMotion, narrativeFont: this.narrativeFont,
          openLink: (href: string) => this.openLink(href) })
      }, (_letter: HomeLetter) => this.model.presentationId.toString())
    }
  }
}
