import { JsapiRegistry } from './JsapiRegistry';
import { registerUiJsapiHandlers } from './UiJsapiHandlers';

export function createDefaultMinigameJsapiRegistry(): JsapiRegistry {
  const registry = new JsapiRegistry();
  registerUiJsapiHandlers(registry);
  return registry;
}
