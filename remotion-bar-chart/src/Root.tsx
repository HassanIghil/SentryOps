import {Composition} from 'remotion';
import {BarChart} from './BarChart';

export const RemotionRoot = () => {
  return (
    <Composition
      id="BarChart"
      component={BarChart}
      durationInFrames={150}
      fps={30}
      width={1080}
      height={1080}
      defaultProps={{
        title: 'Quarterly Growth',
        subtitle: 'Five regions, measured by contribution',
        bars: [
          {label: 'North', value: 68, color: '#1fb6a6'},
          {label: 'West', value: 82, color: '#f2b84b'},
          {label: 'Central', value: 54, color: '#e85d75'},
          {label: 'South', value: 91, color: '#5f7ce3'},
          {label: 'East', value: 73, color: '#7ac45b'}
        ]
      }}
    />
  );
};
