interface CanvasStar {
  x: string;
  y: string;
  radius: number;
  distant: boolean;
}

const CANVAS_STARS: CanvasStar[] = [
  { x: '14%', y: '18%', radius: 1.5, distant: false },
  { x: '29%', y: '11%', radius: 1.2, distant: false },
  { x: '78%', y: '15%', radius: 1.5, distant: false },
  { x: '88%', y: '28%', radius: 1.2, distant: true },
  { x: '18%', y: '46%', radius: 1.4, distant: true },
  { x: '84%', y: '58%', radius: 1.4, distant: true },
  { x: '36%', y: '74%', radius: 1.2, distant: false },
  { x: '66%', y: '84%', radius: 1.4, distant: true }
];

@ComponentV2
export struct StarwardCanvasBackdrop {
  @Local private radius: number = 1;
  @Local private verticalScale: number = 1;

  private resize(area: Area): void {
    const width: number = Number(area.width);
    const height: number = Number(area.height);
    if (width > 0 && height > 0 && Number.isFinite(width) && Number.isFinite(height)) {
      this.radius = width * 0.92;
      this.verticalScale = height * 0.46 / this.radius;
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      ForEach(CANVAS_STARS, (star: CanvasStar) => {
        Row().width(star.radius * 2).height(star.radius * 2)
          .position({ x: star.x, y: star.y }).markAnchor({ x: star.radius, y: star.radius })
          .radialGradient({ center: [star.radius, star.radius], radius: star.radius,
            colors: [[star.distant ? $r('app.color.star_dot_soft') : $r('app.color.star_dot'), 0],
              [Color.Transparent, 1]] })
      }, (star: CanvasStar) => star.x)
      // 横纵半轴分别取视口的 92% 和 46%。
      Row().width('100%').height(this.radius).position({ x: 0, y: 0 })
        .radialGradient({ center: ['50%', 0], radius: this.radius,
          colors: [[$r('app.color.canvas_ambient'), 0], [Color.Transparent, 0.72]] })
        .scale({ y: this.verticalScale, centerY: 0 })
    }.width('100%').height('100%').backgroundColor($r('app.color.canvas'))
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
      .onAreaChange((_previous: Area, area: Area) => this.resize(area))
  }
}
