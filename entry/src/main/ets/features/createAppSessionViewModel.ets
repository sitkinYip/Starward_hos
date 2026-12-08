import { HttpsGameRepository } from '../data/HttpsGameRepository';
import { MockGameRepository } from '../data/MockGameRepository';
import { UnavailableGameRepository } from '../data/UnavailableGameRepository';
import { AppEnvironment } from '../platform/AppEnvironment';
import { AssetCredentialStore } from '../platform/storage/AssetCredentialStore';
import { HttpTransport, NativeHttpTransport } from '../platform/network/HttpTransport';
import { ProductionTransport } from '../platform/network/ProductionTransport';
import { AppSessionViewModel } from './AppSessionViewModel';

export function createAppSessionViewModel(): AppSessionViewModel {
  if (AppEnvironment.configurationError.length > 0) {
    const unavailable: AppSessionViewModel =
      new AppSessionViewModel(new UnavailableGameRepository(AppEnvironment.configurationError));
    unavailable.error = AppEnvironment.configurationError;
    unavailable.errorCode = 'CONFIG_ERROR';
    return unavailable;
  }
  if (AppEnvironment.endpoint.length === 0) {
    return new AppSessionViewModel(new MockGameRepository());
  }
  const native: NativeHttpTransport = new NativeHttpTransport(AppEnvironment.caData, AppEnvironment.timeoutMs);
  const transport: HttpTransport = AppEnvironment.production ?
    new ProductionTransport(native, AppEnvironment.productionReadOnly) : native;
  return new AppSessionViewModel(new HttpsGameRepository(AppEnvironment.endpoint, transport,
    AppEnvironment.probeTls, new AssetCredentialStore(AppEnvironment.endpoint, AppEnvironment.caData)));
}
