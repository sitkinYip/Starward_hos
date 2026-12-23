#!/usr/bin/env bash
set -euo pipefail

STARWARD_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
STARWARD_STUDIO=/Applications/DevEco-Studio.app
export DEVECO_CLI_STUDIO_PATH="$STARWARD_STUDIO"
export NODE_HOME="$STARWARD_STUDIO/Contents/tools/node"
export JAVA_HOME="$STARWARD_STUDIO/Contents/jbr/Contents/Home"
export DEVECO_SDK_HOME="$STARWARD_STUDIO/Contents/sdk"
export PATH="$NODE_HOME/bin:$JAVA_HOME/bin:$STARWARD_STUDIO/Contents/tools/ohpm/bin:$DEVECO_SDK_HOME/default/openharmony/toolchains:$PATH"
STARWARD_HVIGOR="$STARWARD_STUDIO/Contents/tools/hvigor/bin/hvigorw"
STARWARD_VALIDATION_DIR="${STARWARD_VALIDATION_DIR:-artifacts/validation}"
cd -- "$STARWARD_ROOT"
if [[ ! -f build-profile.json5 ]]; then
  cp -- build-profile.example.json5 build-profile.json5
fi

case "${1:-help}" in
  doctor)
    python3 - <<'PY'
import json
import pathlib
import subprocess

studio = pathlib.Path('/Applications/DevEco-Studio.app/Contents')
info = json.loads((studio / 'Resources/product-info.json').read_text())
sdk = json.loads((studio / 'sdk/default/sdk-pkg.json').read_text())['data']
print('DevEco Studio:', info['version'])
print('HarmonyOS SDK:', sdk['version'], 'API', sdk['apiVersion'])
for label, command in [
    ('Node', [str(studio / 'tools/node/bin/node'), '--version']),
    ('ohpm', [str(studio / 'tools/ohpm/bin/ohpm'), '--version']),
    ('DevEco CLI', ['devecocli', '--version']),
    ('hdc', [str(studio / 'sdk/default/openharmony/toolchains/hdc'), '-v']),
]:
    result = subprocess.run(command, capture_output=True, text=True, check=True)
    print(label + ':', result.stdout.strip())
result = subprocess.run([str(studio / 'sdk/default/openharmony/toolchains/hdc'), 'list', 'targets'], capture_output=True, text=True, check=True)
devices = [line for line in result.stdout.splitlines() if line.strip() and '[Empty]' not in line]
print('Connected devices:', len(devices), '(identifiers omitted)')
print('Signing, installation, network, and UI acceptance require separate verification.')
PY
    ;;
  install)
    ohpm install --all
    ;;
  build)
    devecocli build --product default --modules entry --build-mode debug
    ;;
  wear-build)
    devecocli build --product default --modules wearable --build-mode debug
    ;;
  wear-app)
    devecocli build --product default --build-mode debug
    ;;
  wear-invite)
    python3 - <<'PY'
import json
from pathlib import Path

snapshot = json.loads(Path('../source-snapshot.json').read_bytes())
profile = json.loads(Path('build-profile.json5').read_bytes())
mode = json.loads(Path('entry/src/main/resources/rawfile/production-smoke.json').read_bytes())
if (snapshot.get('wearable') is not True or profile['app']['signingConfigs'] or
        {item['name'] for item in profile['modules']} != {'entry', 'wear_common', 'wearable'} or
        mode != {'mode': 'production-invite-push'}):
    raise SystemExit('Use an unsigned project from prepare-invite-candidate.py --wearable.')
PY
    devecocli build --product default --build-mode release
    ;;
  wear-preview)
    scene="${2:-home}"
    case "$scene" in
      home|waiting|ready|pending|pulse|radar|finale) ;;
      *) echo 'Unknown watch preview scene.' >&2; exit 2 ;;
    esac
    icon=none tone=amethyst milestone=default halo=auto
    if [[ $# -gt 4 ]]; then echo 'Too many watch preview options.' >&2; exit 2; fi
    for option in "${@:3}"; do
      case "$scene:$option" in
        radar:idle|radar:aurora|radar:amethyst|radar:gold) tone="$option" ;;
        home:empty|home:future) milestone="$option" ;;
        *:none|*:orbit|*:heart|*:moon|*:rings|*:compass|*:comet|*:planet|*:letter|*:gem|*:bloom) icon="$option" ;;
        finale:*)
          halo="${option#\#}"
          if [[ ! "$halo" =~ ^[[:xdigit:]]{6}$ ]]; then echo 'Expected a six-digit RGB color.' >&2; exit 2; fi ;;
        *) echo 'Unknown option for this watch preview scene.' >&2; exit 2 ;;
      esac
    done
    target=$(hdc list targets -v | awk '$2=="TCP" && $3=="Connected" && $1~/^127[.]0[.]0[.]1:[0-9]+$/ {print $1}')
    if [[ -z "$target" || "$target" == *$'\n'* ||
          "$(hdc -t "$target" shell param get const.product.devicetype | tr -d '[:space:]')" != wearable ||
          "$(hdc -t "$target" shell param get const.product.model | tr -d '[:space:]')" != emulator ]]; then
      echo 'Start exactly one local wearable emulator.' >&2
      exit 1
    fi
    devecocli build --product default --modules wearable --build-mode debug
    bundle=$(python3 - <<'PY'
import json
from zipfile import ZipFile

with ZipFile('wearable/build/default/outputs/default/wearable-default-signed.hap') as hap:
    meta = json.loads(hap.read('module.json'))
    if (not meta['app']['debug'] or meta['module']['deviceTypes'] != ['wearable'] or
            meta['module']['mainElement'] != 'HiWearMainAbility' or
            meta['app']['bundleName'] not in ('com.sitkin.starward', 'com.sitkin.starward.preview')):
        raise SystemExit('Unexpected debug watch package.')
    print(meta['app']['bundleName'])
PY
)
    devecocli run --module wearable --device "$target" --ability HiWearMainAbility --product default --build-mode debug --skip-build
    hdc -t "$target" shell aa start -b "$bundle" -a HiWearMainAbility -m wearable --ps wearScene "$scene" \
      --ps wearRank 星辰旅人 --ps wearRadar 黑魔仙靠近 --ps wearLine 嫁给我好吗 --ps wearIcon "$icon" \
      --ps wearTone "$tone" --ps wearDate "$milestone" --ps wearHalo "$halo"
    ;;
  run)
    STARWARD_RUN_ARGS=(--module entry --product default --build-mode debug)
    if [[ "$#" -eq 2 && "${2-}" == --skip-build ]]; then
      STARWARD_RUN_ARGS+=(--skip-build)
    elif [[ "$#" -ne 1 ]]; then
      echo 'Usage: scripts/hm.sh run [--skip-build]' >&2
      exit 2
    fi
    devecocli run "${STARWARD_RUN_ARGS[@]}"
    ;;
  lint)
    mkdir -p -- "$STARWARD_VALIDATION_DIR"
    rm -f -- "$STARWARD_VALIDATION_DIR"/lint{,-wear_common,-wearable}.json
    for module in entry wear_common wearable; do
      report=lint.json
      if [[ "$module" != entry ]]; then report="lint-$module.json"; fi
      devecocli check lint "$module/src/main/ets" --config-path code-linter.json5 --product default --format json --output-path "$STARWARD_VALIDATION_DIR/$report"
    done
    ;;
  test)
    STARWARD_RESULT=entry/.test/default/intermediates/test/coverage_data/test_result.txt
    mkdir -p -- "$STARWARD_VALIDATION_DIR"
    rm -f -- "$STARWARD_RESULT" "$STARWARD_VALIDATION_DIR/local-test-summary.json"
    if [[ -n "${2:-}" ]]; then
      "$STARWARD_HVIGOR" test -p module=entry -p coverage=false -p "scope=$2" --no-daemon
    else
      "$STARWARD_HVIGOR" test -p module=entry -p coverage=false --no-daemon
    fi
    python3 scripts/verify-test-result.py "$STARWARD_RESULT" "$STARWARD_VALIDATION_DIR/local-test-summary.json"
    ;;
  *)
    echo 'Usage: scripts/hm.sh {doctor|install|build|wear-build|wear-app|wear-invite|wear-preview [home|waiting|ready|pending|pulse|radar|finale] [icon] [home: empty|future, radar: idle|aurora|amethyst|gold, finale: RRGGBB]|run [--skip-build]|lint|test [SuiteName#methodName]}'
    if [[ "${1:-help}" != help ]]; then exit 2; fi
    ;;
esac
