export type WidgetEvent = 'deadline';

// API 26 echoes params both at the top level and inside the message envelope.
export function readWidgetEvent(message: string): WidgetEvent | null {
  if (message.length > 128) { return null; }
  try {
    const packet = JSON.parse(message) as Record<string, Object>;
    const event = packet['widgetEvent'];
    if (event !== 'deadline') { return null; }
    const size = Object.keys(packet).length;
    if (size === 1) { return event as WidgetEvent; }
    const params = packet['params'] as Record<string, Object>;
    if (size === 3 && packet['action'] === 'message' && params && Object.keys(params).length === 1 &&
      params['widgetEvent'] === event) { return event as WidgetEvent; }
  } catch {
    // Only deadline requests are supported.
  }
  return null;
}
