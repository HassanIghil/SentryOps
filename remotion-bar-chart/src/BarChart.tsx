import React from 'react';
import {
  AbsoluteFill,
  Easing,
  interpolate,
  useCurrentFrame,
  useVideoConfig
} from 'remotion';

type BarDatum = {
  label: string;
  value: number;
  color: string;
};

type BarChartProps = {
  title: string;
  subtitle: string;
  bars: BarDatum[];
};

const clamp = {
  extrapolateLeft: 'clamp' as const,
  extrapolateRight: 'clamp' as const
};

export const BarChart: React.FC<BarChartProps> = ({title, subtitle, bars}) => {
  const frame = useCurrentFrame();
  const {fps} = useVideoConfig();
  const maxValue = Math.max(...bars.map((bar) => bar.value));

  const titleOpacity = interpolate(frame, [0, fps], [0, 1], {
    ...clamp,
    easing: Easing.bezier(0.16, 1, 0.3, 1)
  });

  const chartOpacity = interpolate(frame, [18, 40], [0, 1], {
    ...clamp,
    easing: Easing.bezier(0.16, 1, 0.3, 1)
  });

  return (
    <AbsoluteFill
      style={{
        backgroundColor: '#0f1218',
        color: '#f7f2e8',
        fontFamily:
          'Inter, ui-sans-serif, system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif',
        padding: 92,
        overflow: 'hidden'
      }}
    >
      <div
        style={{
          position: 'absolute',
          inset: 0,
          background:
            'radial-gradient(circle at 22% 18%, rgba(31, 182, 166, 0.18), transparent 28%), radial-gradient(circle at 82% 72%, rgba(242, 184, 75, 0.14), transparent 32%)'
        }}
      />

      <div
        style={{
          position: 'relative',
          display: 'flex',
          flexDirection: 'column',
          height: '100%',
          gap: 64
        }}
      >
        <header
          style={{
            opacity: titleOpacity,
            translate: `0 ${interpolate(frame, [0, fps], [28, 0], {
              ...clamp,
              easing: Easing.bezier(0.16, 1, 0.3, 1)
            })}px`
          }}
        >
          <div
            style={{
              fontSize: 36,
              lineHeight: 1.1,
              color: '#a8b2c0',
              textTransform: 'uppercase',
              letterSpacing: 0,
              marginBottom: 18
            }}
          >
            2026 Performance
          </div>
          <h1
            style={{
              fontSize: 92,
              lineHeight: 0.98,
              margin: 0,
              maxWidth: 760
            }}
          >
            {title}
          </h1>
          <p
            style={{
              fontSize: 42,
              lineHeight: 1.2,
              color: '#c9d0db',
              margin: '22px 0 0'
            }}
          >
            {subtitle}
          </p>
        </header>

        <section
          style={{
            opacity: chartOpacity,
            flex: 1,
            display: 'grid',
            gridTemplateColumns: `repeat(${bars.length}, 1fr)`,
            gap: 30,
            alignItems: 'end',
            paddingTop: 18,
            borderBottom: '3px solid rgba(247, 242, 232, 0.22)'
          }}
        >
          {bars.map((bar, index) => {
            const delay = 28 + index * 9;
            const progress = interpolate(frame, [delay, delay + 42], [0, 1], {
              ...clamp,
              easing: Easing.bezier(0.16, 1, 0.3, 1)
            });
            const barHeight = interpolate(
              progress,
              [0, 1],
              [18, (bar.value / maxValue) * 560]
            );
            const valueOpacity = interpolate(frame, [delay + 24, delay + 44], [0, 1], {
              ...clamp,
              easing: Easing.bezier(0.16, 1, 0.3, 1)
            });

            return (
              <div
                key={bar.label}
                style={{
                  display: 'flex',
                  flexDirection: 'column',
                  alignItems: 'center',
                  justifyContent: 'flex-end',
                  height: '100%',
                  minWidth: 0
                }}
              >
                <div
                  style={{
                    opacity: valueOpacity,
                    fontSize: 42,
                    lineHeight: 1,
                    fontWeight: 700,
                    marginBottom: 18
                  }}
                >
                  {Math.round(bar.value * progress)}
                </div>
                <div
                  style={{
                    width: '100%',
                    height: barHeight,
                    minHeight: 18,
                    borderRadius: '8px 8px 0 0',
                    background: `linear-gradient(180deg, ${bar.color}, rgba(255,255,255,0.16))`,
                    boxShadow: `0 0 36px ${bar.color}55`
                  }}
                />
                <div
                  style={{
                    width: '100%',
                    fontSize: 32,
                    lineHeight: 1.1,
                    color: '#d9dfeb',
                    textAlign: 'center',
                    marginTop: 22,
                    minHeight: 40
                  }}
                >
                  {bar.label}
                </div>
              </div>
            );
          })}
        </section>
      </div>
    </AbsoluteFill>
  );
};
