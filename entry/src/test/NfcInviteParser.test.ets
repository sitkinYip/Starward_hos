import { describe, expect, it } from '@ohos/hypium';
import { INVITE_ORIGINS, NfcInvite, parseNfcInvite } from '../main/ets/platform/NfcInviteParser';
import vectors from './fixtures/nfc-entry-v1.fixtures.json';

interface ValidVector {
  id: string;
  url: string;
  fields: NfcInvite;
}

interface InvalidVector {
  id: string;
  url: string;
}

export default function nfcInviteParserTests(): void {
  describe('NfcInviteParser', () => {
    const origins: string[] = [vectors.origin];
    const basic: string = vectors.valid[0].url;
    vectors.valid.forEach((vector: ValidVector) => {
      it(vector.id, 0, () => {
        const result: NfcInvite | null = parseNfcInvite(vector.url, origins);
        // Use boolean assertions so even a failing test report contains no URI or password.
        expect(result !== null && result.account === vector.fields.account &&
          result.initialPassword === vector.fields.initialPassword && result.assignmentId === vector.fields.assignmentId)
          .assertTrue();
      });
    });
    vectors.invalid.forEach((vector: InvalidVector) => {
      it(vector.id, 0, () => { expect(parseNfcInvite(vector.url, origins) === null).assertTrue(); });
    });
    it('P01ControlledOriginsAndExplicitDefaultPort', 0, () => {
      expect(parseNfcInvite(basic) === null).assertTrue();
      expect(parseNfcInvite(basic, vectors.origin) !== null).assertTrue();
      expect(parseNfcInvite(basic.replace('.com/', '.co/'), vectors.origin) === null).assertTrue();
      INVITE_ORIGINS.forEach((origin: string) => {
        expect(parseNfcInvite(basic.replace(vectors.origin, origin)) !== null).assertTrue();
        expect(parseNfcInvite(basic.replace(vectors.origin, origin.toUpperCase() + ':443')) !== null).assertTrue();
      });
    });
    it('P01ReorderedFieldsNormalizeOnlyAccount', 0, () => {
      const result = parseNfcInvite(vectors.origin + '/nfc/invite?assignmentId=Goal-A&v=1' +
        '&initialPassword=Test+Pass2026&account=%20DEMO_GUEST%20', origins);
      expect(result !== null && result.account === 'demo_guest' && result.initialPassword === 'Test+Pass2026' &&
        result.assignmentId === 'Goal-A').assertTrue();
    });
    it('P05LiteralKeysAndRawUriCharacters', 0, () => {
      for (const replacement of ['Demo Pass2026', 'Demo\\Pass2026', 'Demo\rPass2026', 'Demo%C2%85Pass2026']) {
        expect(parseNfcInvite(basic.replace('DemoPass2026', replacement), origins) === null).assertTrue();
      }
      expect(parseNfcInvite(basic.replace('&account=', '&%61ccount='), origins) === null).assertTrue();
    });
    it('P05RejectsEmptyUnknownAndRepeatedFieldsEvenWithinTheFourPairLimit', 0, () => {
      const prefix: string = vectors.origin + '/nfc/invite?v=1&';
      for (const query of ['v=1', 'account=alice&account=alice', 'assignmentId=A&assignmentId=B',
        'account=alice&initialPassword=TestPass2026&initialPassword=TestPass2026',
        'account=', 'account=alice&initialPassword=', 'assignmentId=', 'redirect=home', '']) {
        expect(parseNfcInvite(prefix + query, origins) === null).assertTrue();
      }
    });
    it('P06RejectsDecodedControlsBeforeTrimmingAccount', 0, () => {
      const prefix: string = vectors.origin + '/nfc/invite?v=1&account=';
      for (const control of ['%00', '%09', '%0A', '%0D', '%1F', '%7F', '%C2%80', '%C2%85', '%C2%9F']) {
        expect(parseNfcInvite(prefix + control + 'alice', origins) === null).assertTrue();
        expect(parseNfcInvite(basic.replace('demo_guest', 'demo_guest' + control), origins) === null).assertTrue();
      }
    });
    it('P06UnpairedRawSurrogates', 0, () => {
      for (const unit of [0xd800, 0xdc00]) {
        expect(parseNfcInvite(basic.replace('DemoPass2026', 'ExamplePass' + String.fromCharCode(unit)), origins) === null)
          .assertTrue();
      }
    });
    it('P06Exact2048UnitLimit', 0, () => {
      let uri: string = basic;
      while ((2048 - uri.length) % 3 !== 0) { uri += 'x'; }
      uri = uri.replace('demo_guest', '%20'.repeat((2048 - uri.length) / 3) + 'demo_guest');
      expect(uri.length).assertEqual(2048);
      expect(parseNfcInvite(uri, origins) !== null).assertTrue();
      expect(parseNfcInvite(uri + 'x', origins) === null).assertTrue();
    });
  });
}
