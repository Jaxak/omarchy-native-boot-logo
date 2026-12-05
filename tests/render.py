#!/usr/bin/python3
"""Render the real patched surfaces on private Wayland; use only synthetic input/art."""
import json
import os
from pathlib import Path
import selectors
import shutil
import socket
import struct
import subprocess as sp
import sys
import tempfile
import threading
import time

REPO = Path(__file__).resolve().parents[1]
OMARCHY = Path('/usr/share/omarchy')
STOCK = OMARCHY / 'default/splash/ui'
W, H = 1440, 900


def capture():
    data = sp.check_output(['grim', '-o', 'HEADLESS-1', '-t', 'ppm', '-'])
    header, size, depth, pixels = data.split(b'\n', 3)
    assert (header, size, depth, len(pixels)) == (b'P6', b'1440 900', b'255', W*H*3)
    return pixels


def until(predicate, seconds=5):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        result = predicate()
        if result:
            return result
        time.sleep(.03)
    raise AssertionError(f'Timed out waiting for {predicate}')


def span(frame, y, minimum=8):
    return [x for x in range(500, 940) if frame[(y*W+x)*3] >= minimum]


def metadata_server(directory):
    # Quickshell asks Hyprland for the panel DPI. Sway provides the real
    # headless display and a tiny read-only fixture supplies its matching IPC.
    directory.mkdir(parents=True)
    mux = selectors.DefaultSelector()
    for name in ('.socket.sock', '.socket2.sock'):
        s = socket.socket(socket.AF_UNIX)
        s.bind(str(directory / name)); s.listen(); mux.register(s, selectors.EVENT_READ, name)
    events = []
    monitor = dict(id=0, name='HEADLESS-1', description='Virtual panel', width=W, height=H,
                   physicalWidth=350, physicalHeight=219, scale=1, x=0, y=0, transform=0,
                   focused=True, activeWorkspace={'id': 1, 'name': '1'})
    while True:
        for key, _ in mux.select():
            client, _ = key.fileobj.accept()
            if key.data == '.socket2.sock':
                events.append(client); continue
            with client:
                query = client.recv(8192).decode().strip().split('/')[-1]
                value = [monitor] if query.startswith('monitors') else []
                client.sendall(json.dumps(value).encode())


def inside(work):
    run = Path(os.environ['XDG_RUNTIME_DIR']); run.mkdir(mode=0o700)
    home = Path(os.environ['HOME']); home.mkdir()
    (work/'sway.conf').write_text('output * mode 1440x900\nseat seat0 hide_cursor 1\nxwayland disable\n')
    def logproc(argv, name, **kw):
        with (work/name).open('wb') as log:
            return sp.Popen(argv, stdout=log, stderr=sp.STDOUT, **kw)
    sway = logproc(['sway', '-c', str(work/'sway.conf')], 'sway.log')
    try:
        display = until(lambda: next((p for p in run.glob('wayland-*') if p.is_socket()), None))
        os.environ['WAYLAND_DISPLAY'] = display.name
        os.environ['SWAYSOCK'] = str(run/f'sway-ipc.{os.getuid()}.{sway.pid}.sock')
        early = logproc(['quickshell', '-p', str(work/'ui/preview.qml')], 'early.log')
        try:
            until(lambda: 'Configuration Loaded' in (work/'early.log').read_text())
            until(lambda: len(span(capture(), 600)) == 240)
            # One virtual keyboard, kept attached across samples (a hotplug can
            # consume the first input event). Capture by pixel state, not sleeps.
            keys = sp.Popen(['wtype', '-s', '300', 'a', '-s', '650', 'bcd', '-s', '700', '-k', 'Return'])
            try:
                for count in (1, 4):
                    def centered():
                        frame = capture(); line = span(frame, 600); dots = span(frame, 583)
                        groups = sum(i == 0 or x != dots[i-1]+1 for i, x in enumerate(dots))
                        return len(line) == 240 and groups == count and abs(line[0]+line[-1]-dots[0]-dots[-1]) <= 2
                    until(centered)
                assert keys.wait(timeout=4) == 0
            finally:
                if keys.poll() is None: keys.kill(); keys.wait()
            def at_progress():
                frame = capture(); return frame if len(span(frame, 600)) == 150 else None
            first = until(at_progress)
            assert len(span(first, 600, 128)) == 98  # 65% rounded in the stock units
        finally:
            early.terminate(); early.wait(timeout=4)
        instance = run/'hypr/preview'
        threading.Thread(target=metadata_server, args=(instance,), daemon=True).start()
        until(lambda: (instance/'.socket.sock').is_socket())
        os.environ['HYPRLAND_INSTANCE_SIGNATURE'] = 'preview'
        # Run the shipped launcher. Replace only the journal transport and stop
        # the *main* shell branch so no desktop services or plugins can start.
        path = work/'bin'; path.mkdir(); transport = path/'systemd-cat'
        transport.write_text('#!/bin/sh\ncase "$2" in omarchy-startup-cover) shift 3; exec "$@";; omarchy-shell) exit 0;; *) exit 2;; esac\n')
        transport.chmod(0o755)
        os.environ['PATH'] = f'{path}:/usr/bin:/usr/share/omarchy/bin'
        Path('/run/omarchy-splash-progress').write_text('0.65\n')
        p = logproc([REPO/'session/launch-shell'], 'late.log'); assert p.wait(timeout=4) == 0
        sock = instance/'startup-cover.sock'; until(sock.is_socket)
        last = until(at_progress)
        assert first[:570*W*3] == last[:570*W*3] and any(first[:570*W*3]), 'logo changed at handoff'
        for dy in range(-8, 9):
            assert span(first, 600+dy) == span(last, 600+dy), 'bar moved at handoff'
        assert len(span(last, 600, 128)) >= 98, 'progress restarted'
        with socket.socket(socket.AF_UNIX) as client:
            client.connect(str(sock)); client.sendall(b'reveal\n')
        until(lambda: not sock.exists(), 3)
        print('PASS: centered 1/4 dots, 240px underline at y=600, 150px progress, identical logo and handoff, reveal.')
    finally:
        sway.terminate(); sway.wait(timeout=4)


def run():
    with tempfile.TemporaryDirectory(prefix='nbl-') as d:
        work = Path(d); fs = work/'sys'; bgrt = fs/'firmware/acpi/bgrt'; bgrt.mkdir(parents=True)
        for name, value in dict(version=1, status=1, type=0, xoffset=680, yoffset=380).items():
            (bgrt/name).write_text(f'{value}\n')
        fb = fs/'class/graphics/fb0'; fb.mkdir(parents=True); (fb/'virtual_size').write_text('1440,900\n')
        panel = fs/'class/drm/card0-eDP-1'; panel.mkdir(parents=True); (panel/'status').write_text('connected\n'); (panel/'modes').write_text('1440x900\n')
        pixels = bytes((230,230,230))*80*24
        (bgrt/'image').write_bytes(struct.pack('<2sIHHI', b'BM', 54+len(pixels), 0, 0, 54)+struct.pack('<IiiHHIIiiII',40,80,24,1,24,0,len(pixels),0,0,0,0)+pixels)
        built = work/'prepared'; sp.run([REPO/'artwork/prepare', STOCK/'Splash.qml', OMARCHY, fs, built], check=True)
        ui = work/'ui'; shutil.copytree(STOCK, ui)
        for name in ('Splash.qml','NativeBootFace.qml','firmware-logo.bmp'): shutil.copy2(built/name, ui/name)
        (ui/'preview.qml').write_text('''import QtQuick
import Quickshell
ShellRoot {
  id: root
  property string phase: "password"
  property real progress: 0.65
  property string message: ""
  property Password password: Password { editable: root.phase === "password" }
  property Layouts layouts: Layouts {}
  function showPointer() {}
  function dismiss() { Qt.quit() }
  function submit() { password.clear(); phase = "progress" }
  Variants { model: Quickshell.screens; Splash { required property var modelData; screen: modelData; shell: root } }
}''')
        cmd = ['bwrap','--unshare-all','--die-with-parent','--ro-bind','/','/','--dev','/dev','--proc','/proc','--tmpfs','/run','--tmpfs','/tmp','--bind',d,d,'--ro-bind',str(built),'/run/omarchy-native-boot-logo','--clearenv']
        env = dict(HOME=str(work/'home'),PATH='/usr/bin',XDG_RUNTIME_DIR=str(work/'w'),QT_QPA_PLATFORM='wayland',QT_QUICK_BACKEND='software',WLR_BACKENDS='headless',WLR_RENDERER='pixman',WLR_HEADLESS_OUTPUTS='1',WLR_LIBINPUT_NO_DEVICES='1',OMARCHY_PATH=str(OMARCHY),DBUS_SESSION_BUS_ADDRESS='unix:path=/run/no-bus')
        for k,v in env.items(): cmd.extend(['--setenv',k,v])
        try: sp.run(cmd+['--',sys.executable,__file__,'--inside',d],check=True)
        except sp.CalledProcessError:
            for log in sorted(work.glob('*.log')): print(log.name,log.read_text()[-3000:],file=sys.stderr)
            raise

if __name__=='__main__':
    if len(sys.argv)==3 and sys.argv[1]=='--inside': inside(Path(sys.argv[2]))
    else: run()
