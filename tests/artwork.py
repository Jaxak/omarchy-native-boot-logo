#!/usr/bin/python -I
"""Exercise the prepare helper on synthetic firmware and installed, read-only Omarchy QML."""

from pathlib import Path
import hashlib
import shutil
import struct
import subprocess
import tempfile
import unittest


PREPARE = Path(__file__).resolve().parents[1] / 'artwork/prepare'
STOCK = Path('/usr/share/omarchy')
SPLASH = 'default/splash/ui/Splash.qml'
COVER = 'shell/startup-cover.qml'
LAUNCHER = 'bin/omarchy-launch-shell'
AUTOSTART = 'default/hypr/autostart.lua'


def bitmap(w, h, bits=24):
    pixel = b'\x22\x88\xff' if bits == 24 else b'\x22\x88\xff\x00'
    stride = (w * len(pixel) + 3) & ~3
    size = stride * h
    header = struct.pack('<2sIII IiiHHIIiiII', b'BM', 54 + size, 0, 54, 40, w, h, 1, bits, 0, size, 0, 0, 0, 0)
    return header + (pixel * w + bytes(stride - w * len(pixel))) * h


class ArtworkTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.out = self.root / 'out'
        self.bgrt = self.root / 'sys/firmware/acpi/bgrt'
        self.bgrt.mkdir(parents=True)
        for key, val in dict(status=1, type=0, version=1, xoffset=303, yoffset=245).items():
            (self.bgrt / key).write_text(str(val))
        self.image = bitmap(23, 11)
        (self.bgrt / 'image').write_bytes(self.image)
        self.fb = self.root / 'sys/class/graphics/fb0'
        self.fb.mkdir(parents=True)
        (self.fb / 'virtual_size').write_text('901,733')
        self.omarchy = self.root / 'omarchy'
        for path in (SPLASH, COVER, LAUNCHER, AUTOSTART):
            (self.omarchy / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(STOCK / path, self.omarchy / path)

    def prepare(self, expected=0):
        p = subprocess.run([PREPARE, self.omarchy / SPLASH, self.omarchy, self.root / 'sys', self.out], capture_output=True)
        self.assertEqual(expected, p.returncode, p.stderr.decode())
        self.assertEqual(self.out.exists(), expected == 0)

    def test_phases_and_stock_hashes_match(self):
        self.prepare()
        self.assertEqual((self.out / 'firmware-logo.bmp').read_bytes(), self.image)
        hashes = (self.out / 'stock.sha256').read_text().splitlines()
        self.assertEqual(hashes, [f'{hashlib.sha256((STOCK / path).read_bytes()).hexdigest()}  {path}' for path in [COVER, LAUNCHER]])
        for staged, src in [('Splash.qml', SPLASH), ('startup-cover.qml', COVER)]:
            self.assertNotEqual((self.out / staged).read_bytes(), (STOCK / src).read_bytes())
            self.assertEqual((self.omarchy / src).read_bytes(), (STOCK / src).read_bytes())

    def test_preferred_panel_mode_without_framebuffer(self):
        (self.bgrt / 'image').write_bytes(bitmap(25, 12, bits=32))
        shutil.rmtree(self.fb)
        for name, res in [('eDP-2', '1400x951'), ('DP-3', '640x480')]:
            port = self.root / f'sys/class/drm/card2-{name}'
            port.mkdir(parents=True)
            (port / 'status').write_text('connected\n')
            (port / 'modes').write_text(res + '\n800x600\n')
        (self.bgrt / 'yoffset').write_text('900')  # Cannot fit on the external display.
        self.prepare()

    def test_incompatible_layout_or_launcher_leaves_no_output(self):
        for file in [SPLASH, COVER, LAUNCHER, AUTOSTART]:
            with self.subTest(file=file):
                (self.omarchy / file).write_text('updated upstream interface\n')
                self.prepare(1)
                shutil.copyfile(STOCK / file, self.omarchy / file)

    def test_invalid_firmware_leaves_no_output(self):
        for name, value in [('type', b'1'), ('version', b'0'), ('status', b'0'), ('status', b'3'),
                            ('yoffset', b'-1'), ('xoffset', b'900'), ('image', self.image[:-1]),
                            ('image', self.image + b'extra'), ('image', self.image[:28] + b'\x01' + self.image[29:])]:
            with self.subTest(file=name):
                path = self.bgrt / name
                before = path.read_bytes()
                path.write_bytes(value)
                self.prepare(1)
                path.write_bytes(before)
        (self.bgrt / 'image').unlink()
        self.prepare(1)

    def test_missing_rotated_or_unusable_display(self):
        mode = self.fb / 'virtual_size'
        for value in ['900,-1', '0,0', 'unknown']:
            mode.write_text(value)
            self.prepare(1)
        mode.unlink()
        self.prepare(1)
        mode.write_text('1920,1080')
        (self.fb / 'rotate').write_text('2')
        self.prepare(1)


if __name__ == '__main__':
    unittest.main()
