"""Export the watch renderer's still frame for the phone's native icon menu.

Run with Node 24 and Playwright for Python when the watch artwork changes.
The committed thumbnails need no browser or additional drawing code at runtime.
"""
import base64
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'artifacts/private/python-playwright'))
from playwright.sync_api import sync_playwright

SOURCE = ROOT / 'wearable/src/main/ets/ui'
MEDIA = ROOT / 'entry/src/main/resources/base/media'
MARKS = ('orbit', 'heart', 'moon', 'rings', 'bloom', 'compass', 'comet', 'planet', 'letter', 'gem')


def module_url(name, modules):
    code = (SOURCE / (name + '.ets')).read_text()
    js = subprocess.check_output([
        'node', '--disable-warning=ExperimentalWarning', '-e',
        "process.stdout.write(require('node:module').stripTypeScriptTypes(require('node:fs').readFileSync(0,'utf8')))"
    ], input=code, text=True)
    for module, url in modules.items():
        js = js.replace("'./" + module + "'", "'" + url + "'")
    return 'data:text/javascript;base64,' + base64.b64encode(js.encode()).decode()


def main():
    modules = {}
    for name in ('WearPalette', 'WearEmblems', 'WearArtwork'):
        modules[name] = module_url(name, modules)
    with sync_playwright() as runner:
        browser = runner.chromium.launch(channel='chrome', headless=True)
        page = browser.new_page()
        images = page.evaluate("""async ([url, marks]) => {
          const { paintWearMark, WATCH_SPACE } = await import(url)
          return marks.map(mark => {
            const canvas = document.createElement('canvas')
            canvas.width = canvas.height = 128
            const pen = canvas.getContext('2d')
            paintWearMark(pen, 128, mark, '')
            pen.globalCompositeOperation = 'destination-over'
            pen.fillStyle = WATCH_SPACE
            pen.beginPath()
            pen.arc(64, 64, 64, 0, Math.PI * 2)
            pen.fill()
            return canvas.toDataURL().split(',')[1]
          })
        }""", [modules['WearArtwork'], MARKS])
        browser.close()
    for mark, png in zip(MARKS, images, strict=True):
        (MEDIA / ('watch_mark_' + mark + '.png')).write_bytes(base64.b64decode(png))


if __name__ == '__main__':
    main()
