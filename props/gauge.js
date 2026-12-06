'use strict';

// 정상 범위는 examples/server/inspector-prompt.js의 gauges와 맞춘다.
const specifications = {
  'P-1': { unit: 'bar', scaleMax: 6, majorStep: 0.5, normal: [2, 4], initial: 3.1 },
  'P-2': { unit: 'bar', scaleMax: 6, majorStep: 0.5, normal: [2, 4], initial: 4.6 },
  'T-1': { unit: '°C', scaleMax: 120, majorStep: 10, normal: [0, 80], initial: 92 },
};

const id = document.body.dataset.gauge;
const { unit, scaleMax, majorStep, normal, initial } = specifications[id];
const input = new URLSearchParams(location.search).get('value');
const requested = input?.trim() ? Number(input) : initial;
const value = Number.isFinite(requested) ? Math.min(scaleMax, Math.max(0, requested)) : initial;
const dial = document.querySelector('#dial');
const ctx = dial.getContext('2d');
dial.dataset.value = String(value);
dial.setAttribute(
  'aria-label',
  `${id} 현재값 ${value} ${unit}, 정상 범위 ${normal[0]}부터 ${normal[1]} ${unit}`,
);

const faceSize = 600;
const center = faceSize / 2;
const ink = '#1f2123';
const needleColor = '#b51d17';
const scaleAngle = (reading) => (0.75 + (reading / scaleMax) * 1.5) * Math.PI;
const point = (radius, angle) => [
  center + radius * Math.cos(angle),
  center + radius * Math.sin(angle),
];

function arc(radius, start, end, color, width) {
  ctx.beginPath();
  ctx.arc(center, center, radius, start, end);
  ctx.strokeStyle = color;
  ctx.lineWidth = width;
  ctx.stroke();
}

function drawDial() {
  const size = Math.round(dial.getBoundingClientRect().width * window.devicePixelRatio);
  dial.width = dial.height = size;
  ctx.scale(size / faceSize, size / faceSize);
  arc(291, 0, Math.PI * 2, ink, 8);
  arc(245, scaleAngle(normal[0]), scaleAngle(normal[1]), '#24654b', 8);

  const subdivisions = 5;
  const tickCount = Math.round(scaleMax / majorStep) * subdivisions;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.font = '700 26px system-ui, sans-serif';
  ctx.fillStyle = ink;
  ctx.strokeStyle = ink;
  for (let index = 0; index <= tickCount; index++) {
    const reading = (index / tickCount) * scaleMax;
    const angle = scaleAngle(reading);
    const major = index % subdivisions === 0;
    ctx.beginPath();
    ctx.moveTo(...point(277, angle));
    ctx.lineTo(...point(major ? 253 : 264, angle));
    ctx.lineWidth = major ? 4 : 2;
    ctx.stroke();
    if (major) ctx.fillText(String((index / subdivisions) * majorStep), ...point(210, angle));
  }

  ctx.font = '600 34px system-ui, sans-serif';
  ctx.fillText(unit, center, center + 132);

  const direction = scaleAngle(value);
  ctx.beginPath();
  ctx.moveTo(...point(191, direction));
  ctx.lineTo(...point(10, direction + Math.PI / 2));
  ctx.lineTo(...point(31, direction + Math.PI));
  ctx.lineTo(...point(10, direction - Math.PI / 2));
  ctx.closePath();
  ctx.fillStyle = needleColor;
  ctx.fill();
  ctx.beginPath();
  ctx.arc(center, center, 12, 0, 2 * Math.PI);
  ctx.fillStyle = ink;
  ctx.fill();
}

new ResizeObserver(drawDial).observe(dial);
