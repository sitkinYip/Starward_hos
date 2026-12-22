import { describe, expect, it } from '@ohos/hypium';
import { INVITE_ORIGINS, NfcInvite, parseNfcInvite } from '../main/ets/platform/routing/NfcInviteParser';
import vectors from './fixtures/nfc-entry-v1.fixtures.json';

interface LegacyFields {
  account: string;
  initialPassword: string;
  assignmentId: string;
}

interface ValidVector {
  id: string;
  url: string;
  fields: LegacyFields;
}

interface InvalidVector {
  id: string;
  url: string;
}

export default function nfcInviteParserTests(): void {
  describe('NfcInviteParser', () => {
    it('validatesCloudAndLetterFieldsWithoutRelaxingPasswordRules', 0, () => {
      const uri: string = 'starward://invite?v=1&';
      const full = parseNfcInvite(uri + 'code=Card_1&account=abc&initialPassword=ExamplePass42&assignmentId=A&letterId=Note-1');
      expect(full?.code).assertEqual('Card_1');
      expect(full?.letterId).assertEqual('Note-1');
      expect(parseNfcInvite(uri + 'code=Card_1&initialPassword=ExamplePass42')?.initialPassword).assertEqual('');
      const bound = uri + 'code=Card_1&initialPassword=ExamplePass42&loginRevision=';
      expect(parseNfcInvite(bound + '2&account=abc&assignmentId=A&letterId=B')?.loginRevision).assertEqual(2);
      for (const version of ['0', '-1', '01', '1.2', '9007199254740992', '2&loginRevision=2']) {
        expect(parseNfcInvite(bound + version) === null).assertTrue();
      }
      expect(parseNfcInvite(uri + 'code=Card_1&loginRevision=1') === null).assertTrue();
      for (const query of ['code=short', 'code=' + 'a'.repeat(33), 'code=Card_1&code=Card_2', 'letterId=bad%2Fpath',
        'letterId=X&letterId=Y', 'letterId=' + 'x'.repeat(101), 'letterId=A&initialPassword=ExamplePass42']) {
        expect(parseNfcInvite(uri + query) === null).assertTrue();
      }
    });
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

    const deepLink: string = 'starward://invite';
    const password: string = 'Virtual+&=#2026';
    const credentials: string = '&account=%20ALICE%20&initialPassword=' + encodeURIComponent(password);
    const target: string = '&assignmentId=Goal-A';
    const deepLinkCombinations: ValidVector[] = [
      { id: 'LaunchOnly', url: '?v=1', fields: { account: '', initialPassword: '', assignmentId: '' } },
      { id: 'TargetOnly', url: '?v=1' + target, fields: { account: '', initialPassword: '', assignmentId: 'Goal-A' } },
      { id: 'AccountOnly', url: '?v=1&account=alice', fields: { account: 'alice', initialPassword: '', assignmentId: '' } },
      { id: 'AccountTarget', url: '?v=1&account=alice' + target,
        fields: { account: 'alice', initialPassword: '', assignmentId: 'Goal-A' } },
      { id: 'AccountPassword', url: '?v=1' + credentials,
        fields: { account: 'alice', initialPassword: password, assignmentId: '' } },
      { id: 'Full', url: '?v=1' + credentials + target,
        fields: { account: 'alice', initialPassword: password, assignmentId: 'Goal-A' } }
    ];
    for (const vector of deepLinkCombinations) {
      it('DeepLink' + vector.id, 0, () => {
        const result = parseNfcInvite(deepLink + vector.url);
        expect(result !== null && result.account === vector.fields.account &&
          result.initialPassword === vector.fields.initialPassword && result.assignmentId === vector.fields.assignmentId)
          .assertTrue();
      });
    }

    it('DeepLinkAcceptsMixedCaseAndSingleTrailingSlash', 0, () => {
      for (const prefix of ['STARWARD://InViTe', 'StArWaRd://INVITE/']) {
        const result = parseNfcInvite(prefix + '?assignmentId=Goal-A&v=1');
        expect(result !== null && result.assignmentId === 'Goal-A').assertTrue();
      }
    });

    const rejectedDeepLinks: InvalidVector[] = [
      { id: 'Userinfo', url: 'starward://user@invite?v=1' },
      { id: 'Port', url: deepLink + ':443?v=1' },
      { id: 'ExtraPath', url: deepLink + '/extra?v=1' },
      { id: 'DotPath', url: deepLink + '/./?v=1' },
      { id: 'DoubleSlash', url: deepLink + '//?v=1' },
      { id: 'EncodedSlash', url: deepLink + '%2F?v=1' },
      { id: 'Fragment', url: deepLink + '?v=1#section' },
      { id: 'EmptyFragment', url: deepLink + '?v=1#' },
      { id: 'MissingQuery', url: deepLink },
      { id: 'LegacyAssignment', url: 'starward://assignment/legacy' },
      { id: 'PasswordWithoutAccount', url: deepLink + '?v=1&initialPassword=VirtualPass2026' },
      { id: 'TargetAndPasswordWithoutAccount', url: deepLink + '?v=1&initialPassword=VirtualPass2026' + target }
    ];
    for (const vector of rejectedDeepLinks) {
      it('DeepLinkRejects' + vector.id, 0, () => {
        expect(parseNfcInvite(vector.url) === null).assertTrue();
      });
    }

    it('DeepLinkRejectsInvalidVersionAndFields', 0, () => {
      for (const query of ['', 'account=alice', 'v=2', 'v=1&v=1', 'v=1&account=', 'v=1&account=ab',
        'v=1&%61ccount=alice', 'v=1&unknown=1', 'v=1&assignmentId=Goal%2FA',
        'v=1&account=alice&initialPassword=Short']) {
        expect(parseNfcInvite(deepLink + '?' + query) === null).assertTrue();
      }
    });

    it('DeepLinkRejectsRawAndDecodedInvalidCharacters', 0, () => {
      const prefix: string = deepLink + '?v=1&account=alice&initialPassword=VirtualPass2026';
      for (const invalid of [' ', '\\', '\n', '\u007f', '\u0085', String.fromCharCode(0xd800),
        String.fromCharCode(0xdc00), '%00', '%7F', '%C2%85', '%ED%A0%80', '%C0%AF', '%F4%90%80%80', '%']) {
        expect(parseNfcInvite(prefix + invalid) === null).assertTrue();
      }
    });

    it('DeepLinkEnforcesExact2048UnitLimit', 0, () => {
      const prefix: string = deepLink + '?v=1&account=alice';
      const remaining: number = 2048 - prefix.length;
      const uri: string = prefix + 'a'.repeat(remaining % 3) + '%20'.repeat(Math.floor(remaining / 3));
      expect(uri.length).assertEqual(2048);
      expect(parseNfcInvite(uri) !== null).assertTrue();
      expect(parseNfcInvite(uri + 'a') === null).assertTrue();
    });
  });
}
