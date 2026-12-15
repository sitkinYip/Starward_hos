import { PathShape } from '@kit.ArkUI';
import { NarrativeLetterVariant } from '../../../business/NarrativeModels';
import { STARWARD_RADIUS_CONTROL } from '../../../ui/core/StarwardRadii';
import { LetterDesign } from './NarrativeLetterPalette';

const STAR_PATH = 'M 50 3 Q 53 43 94 50 Q 53 57 50 97 Q 47 57 6 50 Q 47 43 50 3 Z';
const ORBIT_TILT = -14;

export function letterArtPath(commands: string, widthPx: number): string {
  const scale: number = widthPx / 100;
  return commands.replace(/\d+/g, (coordinate: string): string => (Number(coordinate) * scale).toFixed(3));
}

@ComponentV2
export struct NarrativeLetterStar {
  @Require @Param diameter: number;
  @Require @Param tint: string;
  @Param highlight: string = '';

  private path(): string {
    return letterArtPath(STAR_PATH, this.getUIContext().vp2px(this.diameter));
  }

  build() {
    Stack() {
      if (this.highlight.length > 0) {
        Column().width('100%').height('100%').linearGradient({ direction: GradientDirection.Bottom,
          colors: [[this.highlight, 0], [this.tint, 0.72], [this.tint, 1]] })
          .clipShape(new PathShape({ commands: this.path() }))
      } else {
        Path({ width: this.diameter, height: this.diameter }).commands(this.path())
          .fill(this.tint).stroke(Color.Transparent).strokeWidth(0)
      }
    }.width(this.diameter).height(this.diameter).hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct NarrativeLetterOrbitalSeal {
  @Require @Param diameter: number;
  @Require @Param design: LetterDesign;
  @Param golden: boolean = false;

  @Builder
  private cardinalPoint(x: number, y: number) {
    Circle().width(3).height(3).fill(this.design.accent)
      .position({ x: this.diameter * x - 1.5, y: this.diameter * y - 1.5 })
  }

  build() {
    Stack() {
      Column().width('100%').height('100%').radialGradient({ center: ['50%', '48%'], radius: '50%',
        colors: [[this.design.glow, 0], [Color.Transparent, 1]] })
      if (this.golden) {
        Circle().width('88%').height('88%').fill('#12151C').stroke(this.design.highlight).strokeWidth(1.2)
        Circle().width('75%').height('75%').fill(Color.Transparent).stroke(this.design.highlight).strokeWidth(0.9).opacity(0.65)
      }
      Ellipse().width(this.golden ? '83%' : '96%').height(this.golden ? '23%' : '36%')
        .fill(Color.Transparent).stroke(this.design.highlight).strokeWidth(this.golden ? 1 : 1.5)
        .opacity(this.golden ? 0.72 : 0.62).rotate({ angle: ORBIT_TILT })
      NarrativeLetterStar({ diameter: this.diameter * (this.golden ? 0.55 : 0.87),
        tint: this.design.accent, highlight: this.golden ? '#FFF0C9' : '#F4F8FF' })
      if (this.golden) {
        this.cardinalPoint(0.5, 0.06)
        this.cardinalPoint(0.94, 0.5)
        this.cardinalPoint(0.5, 0.94)
        this.cardinalPoint(0.06, 0.5)
        Circle().width(5).height(5).fill('#FFF6DD')
      }
    }.width(this.diameter).height(this.diameter).hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct NarrativeLetterOrbitEtching {
  @Require @Param diameter: number;
  @Require @Param tint: string;
  @Param cover: boolean = false;

  build() {
    Stack() {
      Circle().width('88%').height('88%').fill(Color.Transparent).stroke(this.tint).strokeWidth(1)
      Ellipse().width('100%').height('31%').fill(Color.Transparent).stroke(this.tint).strokeWidth(1)
        .rotate({ angle: ORBIT_TILT })
      if (this.cover) {
        Circle().width('70%').height('70%').fill(Color.Transparent).stroke(this.tint).strokeWidth(1).strokeDashArray([2, 5])
        Column().width('88%').height(1).backgroundColor(this.tint).opacity(0.62)
        Column().width(1).height('88%').backgroundColor(this.tint).opacity(0.62)
      }
    }.width(this.diameter).height(this.diameter).opacity(this.cover ? 0.68 : 0.42)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct NarrativeLetterRegistrationRow {
  @Require @Param tint: string;

  @Builder
  private mark() {
    Stack() {
      Column().width(9).height(1).backgroundColor(this.tint)
      Column().width(1).height(9).backgroundColor(this.tint)
    }.width(9).height(9).opacity(0.62)
  }

  build() {
    Row() {
      this.mark()
      this.mark()
    }.width('100%').justifyContent(FlexAlign.SpaceBetween)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct NarrativeLetterBezel {
  @Require @Param design: LetterDesign;
  @Require @Param frame: string;
  @Param golden: boolean = false;
  @Param inset: number = 9;

  build() {
    Column() {
      Column() {
        if (this.golden) {
          NarrativeLetterRegistrationRow({ tint: this.design.highlight })
          Blank()
          NarrativeLetterRegistrationRow({ tint: this.design.highlight })
        } else {
          Column().width('72%').height(1).linearGradient({ direction: GradientDirection.Right,
            colors: [[Color.Transparent, 0], [this.design.highlight, 0.5], [Color.Transparent, 1]] }).opacity(0.65)
        }
      }.width('100%').height('100%').padding(this.golden ? 9 : 0)
        .border({ width: 1, radius: STARWARD_RADIUS_CONTROL, color: this.frame })
    }.width('100%').height('100%').padding(this.inset)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

@ComponentV2
export struct NarrativeLetterLiterarySky {
  @Require @Param variant: NarrativeLetterVariant;

  build() {
    Stack() {
      if (this.variant === 'nocturne') {
        Column().width('100%').height('100%').radialGradient({ center: ['50%', '0%'], radius: '85%',
          colors: [['#241D26', 0], ['#110F13', 1]] })
      } else {
        Column().width('100%').height('100%').linearGradient({ direction: GradientDirection.Bottom,
          colors: this.variant === 'celadon' ? [['#E8EFEA', 0], ['#EEF3EF', 0.5], ['#E5ECE7', 1]] :
            [['#E3E7ED', 0], ['#EAECEF', 0.5], ['#E0E4EA', 1]] })
      }
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}

interface SkyStar {
  x: string;
  y: string;
  diameter: number;
  opacity: number;
}

const SKY_STARS: SkyStar[] = [
  { x: '13%', y: '16%', diameter: 1, opacity: 0.36 }, { x: '39%', y: '9%', diameter: 1, opacity: 0.20 },
  { x: '69%', y: '12%', diameter: 1, opacity: 0.28 }, { x: '86%', y: '15%', diameter: 2, opacity: 0.27 },
  { x: '23%', y: '24%', diameter: 1, opacity: 0.22 }, { x: '92%', y: '29%', diameter: 1, opacity: 0.24 },
  { x: '12%', y: '64%', diameter: 1, opacity: 0.28 }, { x: '89%', y: '71%', diameter: 1, opacity: 0.22 },
  { x: '24%', y: '84%', diameter: 1, opacity: 0.32 }, { x: '59%', y: '89%', diameter: 2, opacity: 0.19 },
  { x: '41%', y: '92%', diameter: 1, opacity: 0.22 }, { x: '83%', y: '82%', diameter: 1, opacity: 0.33 }
];

@ComponentV2
export struct NarrativeLetterNightSky {
  @Require @Param design: LetterDesign;

  build() {
    Stack() {
      Column().width('100%').height('100%').radialGradient({ center: ['52%', '44%'], radius: '56%',
        colors: [[this.design.sheen, 0], [Color.Transparent, 1]] })
      ForEach(SKY_STARS, (star: SkyStar) => {
        Circle().width(star.diameter).height(star.diameter).fill(this.design.highlight).opacity(star.opacity)
          .position({ x: star.x, y: star.y })
      }, (star: SkyStar) => star.x)
    }.width('100%').height('100%').hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
  }
}
