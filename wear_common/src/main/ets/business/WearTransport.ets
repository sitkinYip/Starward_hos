import { WearP2pPacket } from './WearCompanionModels';

export interface WearTransport {
  connect(receive: (packet: WearP2pPacket) => void, changed: () => void, launch: boolean,
    manual: boolean): Promise<string>;
  send(packet: WearP2pPacket): Promise<boolean>;
  close(): void;
}

export interface WearAccess {
  available(): boolean;
  authorized(): boolean;
  authorize(): Promise<boolean>;
  discover(changed: () => void): void;
  stop(): void;
}

export interface WearAccountStore {
  scope(owner: string): string;
  enabled(scope: string): boolean;
  enable(scope: string, value: boolean): void;
  claim(scope: string, key: string): string;
  pending(scope: string): string[];
  confirm(scope: string, key: string): void;
  completed(scope: string, key: string): boolean;
  complete(scope: string, key: string): void;
}
