import { StarwardImageOrigins } from '../media/StarwardImageOrigins';
import { common } from '@kit.AbilityKit';
import { HomeLetter, HomeLetterAction, homeLetterAccessibleTitle } from '../../business/HomeLetter';
import { JourneyNotificationBlock, journeyNotificationBlocks } from '../../business/JourneyNotificationContent';
import { LegacyRichBlock } from '../../business/LegacyRichContent';
import { HomeLettersViewModel } from '../../features/HomeLettersViewModel';
import { AssignmentAtmosphereState } from '../../features/AssignmentAtmosphereState';
import { QuestBgmPlayer, QuestBgmState } from '../../platform/media/QuestBgmPlayer';
import { StarwardHomeLetterPanel } from './StarwardHomeLetterPanel';
import { STARWARD_GLASS_DIALOG_FADE, StarwardGlassDialog } from './StarwardGlassDialog';
import { HomeLetterVideoPlayback } from '../media/StarwardHomeLetterVideo';
import { StarwardMediaCover } from '../media/StarwardMediaCover';
import { StarwardRichMediaHost } from '../media/StarwardRichMediaHost';

@ComponentV2
struct HomeLetterPresentation {
  @Require @Param model: HomeLettersViewModel;
  @Require @Param atmosphere: AssignmentAtmosphereState;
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
  @Local private musicWanted: boolean = true;
  @Local private soundReady: boolean = false;
  private music?: QuestBgmPlayer;
  private audioRevision: number = 0;

  @Computed
  get blocks(): JourneyNotificationBlock[] { return journeyNotificationBlocks(this.letter.content); }

  aboutToAppear(): void {
    this.playback.muted = this.letter.bgmUrl.length > 0 || this.letter.heroMuted;
    if (this.letter.bgmUrl) {
      this.music = new QuestBgmPlayer((state: QuestBgmState) => {
        if (state === 'error') { this.musicWanted = false; }
      }, 'home-letter-music', () => { this.musicWanted = false; }, undefined, this.letter.bgmLoop);
    }
    this.syncSound();
  }

  aboutToDisappear(): void {
    this.releaseMedia();
    this.atmosphere.setHomeLetter(this.presentationId, false);
  }

  @Monitor('playback.muted', 'musicWanted')
  private syncSound(): void {
    const revision: number = ++this.audioRevision;
    if (!this.current()) {
      this.music?.release();
      this.soundReady = false;
      if (!this.model.closing) { this.atmosphere.setHomeLetter(this.presentationId, false); }
      return;
    }
    const needsSound: boolean = (!!this.music && this.musicWanted) ||
      (this.letter.heroType === 'video' && !this.playback.muted) || this.media.video.visible || this.media.video.closing;
    this.atmosphere.setHomeLetter(this.presentationId, needsSound);
    if (!this.uncovered() || !needsSound || !this.atmosphere.owner) {
      this.soundReady = true;
      this.updateMusic();
      return;
    }
    this.atmosphere.whenQuiet(this.atmosphere.owner).then((quiet: boolean) => {
      if (revision !== this.audioRevision || !this.current()) { return; }
      if (!quiet) { this.musicWanted = false; this.playback.muted = true; }
      this.soundReady = true;
      this.updateMusic();
    });
  }

  private updateMusic(): void {
    if (this.current()) {
      this.music?.update(this.presentationId.toString(), this.letter.bgmUrl, true, !this.uncovered(), this.musicWanted);
      if (this.musicWanted && this.uncovered()) { this.music?.retry(); }
    }
  }

  @Monitor('eligible', 'model.closing', 'model.owner')
  private visibilityChanged(): void {
    this.syncSound();
    if (!this.current()) {
      this.playback.detachPlayer();
      this.media.clearMedia();
    }
  }

  private releaseMedia(): void {
    this.audioRevision++;
    this.music?.release();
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
    this.syncSound();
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
      onAppear: () => this.model.coverAppeared(this.presentationId),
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

  private viewImage(index: number, origins: StarwardImageOrigins): void {
    if (!this.uncovered()) { return; }
    this.playback.pause();
    if (!this.media.openRichImage(this.blocks, index, () => this.current(), origins)) { this.resumeAfterFailedHandoff(); }
  }

  private viewVideo(block: JourneyNotificationBlock, hero: boolean): void {
    if (!this.uncovered() || block.kind !== 'video') { return; }
    this.playback.pause();
    this.viewerMuted = hero && !this.letter.bgmUrl && this.playback.muted;
    if (!this.media.openRichVideo(block, '', this.cacheDir(), () => this.current())) { this.resumeAfterFailedHandoff(); }
  }

  @Builder
  private dialogContent() {
    Stack() {
      WithTheme({ colorMode: this.mode() }) {
        StarwardHomeLetterPanel({ letter: this.letter, blocks: this.blocks, widthVp: this.widthVp, maxHeight: this.maxHeight,
          owner: this.model.owner, motion: this.model.motion,
          accessibleTitle: homeLetterAccessibleTitle(this.letter.title, this.model.queueIndex, this.model.queueTotal),
          active: this.current(), heroActive: this.uncovered() && (this.letter.heroType !== 'video' || this.soundReady),
          current: () => this.current(), imageCache: this.media.imageCache,
          musicWanted: this.musicWanted, toggleMusic: () => { if (this.uncovered()) { this.musicWanted = !this.musicWanted; } },
          playback: this.playback, narrativeFont: this.narrativeFont, reducedMotion: this.reducedMotion,
          dismiss: () => { if (this.uncovered() && this.model.closeButton(this.presentationId)) { this.releaseMedia(); } },
          acknowledge: () => { if (this.uncovered()) { this.accept('cta'); } },
          previewHero: (origins: StarwardImageOrigins) => {
            if (this.uncovered()) { this.media.image.open([this.letter.heroUrl], 0, () => this.current(), undefined, origins); }
          },
          fullscreen: () => this.viewVideo(new LegacyRichBlock('video', [], this.letter.heroUrl, this.letter.heroPosterUrl), true),
          openImage: (index: number, origins: StarwardImageOrigins) => this.viewImage(index, origins), openVideo: (index: number) => {
            const block: JourneyNotificationBlock | undefined = this.blocks[index];
            if (block !== undefined) { this.viewVideo(block, false); }
          }, openLink: (href: string) => { if (this.uncovered()) { this.openLink(href); } } })
      }
      StarwardMediaCover({ model: this.media.image, insideHomeLetter: true, acceptsPresentation: this.current(), active: this.current(),
        reducedMotion: this.reducedMotion })
      StarwardMediaCover({ model: this.media.video, insideHomeLetter: true, acceptsPresentation: this.current(), active: this.current(),
        muted: this.viewerMuted, reducedMotion: this.reducedMotion })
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
  @Require @Param atmosphere: AssignmentAtmosphereState;
  @Param lobby: boolean = false;
  @Param stacked: boolean = false;
  @Param widthVp: number = 0;
  @Param maxHeight: number = 0;
  @Param eligible: boolean = false;
  @Param appTheme: 'dark' | 'light' = 'light';
  @Param reducedMotion: boolean = true;
  @Param narrativeFont: string = 'serif';
  @Event openLink: (href: string) => void = () => {};

  aboutToAppear(): void { this.syncEligibility(); }

  aboutToDisappear(): void {
    this.model.setGlobalPolling(false);
    this.model.setEligible(false);
  }

  private canPresent(): boolean {
    return this.eligible && this.widthVp > 80 && this.maxHeight > 140 &&
      (this.lobby || !this.model.current || this.model.nextScope() !== 'lobby');
  }

  @Monitor('eligible', 'lobby', 'stacked', 'model.owner', 'model.current', 'widthVp', 'maxHeight')
  private syncEligibility(): void {
    this.model.setEligible(this.canPresent(), this.lobby);
    this.model.setGlobalPolling(this.stacked && this.canPresent());
  }

  build() {
    if (this.model.current !== null) {
      ForEach([this.model.current], (letter: HomeLetter) => {
        HomeLetterPresentation({ model: this.model, atmosphere: this.atmosphere, letter: letter, presentationId: this.model.presentationId,
          widthVp: this.widthVp, maxHeight: this.maxHeight, eligible: this.canPresent(),
          appTheme: this.appTheme, reducedMotion: this.reducedMotion, narrativeFont: this.narrativeFont,
          openLink: (href: string) => this.openLink(href) })
      }, (_letter: HomeLetter) => this.model.presentationId.toString())
    }
  }
}
