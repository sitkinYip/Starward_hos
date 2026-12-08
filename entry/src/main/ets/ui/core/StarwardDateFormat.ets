const SHORT_DATE = new Intl.DateTimeFormat('zh-CN', {
  year: 'numeric', month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit'
});
const SHORT_DATE_24_HOUR = new Intl.DateTimeFormat('zh-CN', {
  year: 'numeric', month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit', hour12: false
});

function localDate(value: string): Date | null {
  if (value.length === 0) { return null; }
  const date: Date = new Date(value);
  return Number.isNaN(date.getTime()) ? null : date;
}

function monthDayTime(date: Date): string {
  const hour: string = date.getHours().toString().padStart(2, '0');
  const minute: string = date.getMinutes().toString().padStart(2, '0');
  return `${date.getMonth() + 1}月${date.getDate()}日 ${hour}:${minute}`;
}

export function formatMonthDayTime(value: string): string {
  const date: Date | null = localDate(value);
  return date === null ? value : monthDayTime(date);
}

export function formatYearMonthDayTime(value: string): string {
  const date: Date | null = localDate(value);
  return date === null ? value : `${date.getFullYear()}年${monthDayTime(date)}`;
}

/** 来信显式使用 24 小时制，奖品时间沿用区域默认值。 */
export function formatShortDateTime(value: string, use24Hour: boolean = false, fallback?: string): string {
  const date: Date | null = localDate(value);
  if (date === null) { return fallback ?? value; }
  return (use24Hour ? SHORT_DATE_24_HOUR : SHORT_DATE).format(date);
}
