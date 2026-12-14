"""Replay DualSense evdev frames through the real remote into a private Wayland peer."""
import array
import os
from pathlib import Path
import runpy
import socket
import struct
import subprocess
import sys
import tempfile
import unittest
from types import SimpleNamespace
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
PAD = runpy.run_path(ROOT / "bin/omarchy-tv-gamepad")


def replay():
    # Use the inherited socketpair, with no connection to a desktop or /dev/input.
    w = PAD["WaylandRemote"]()
    try:
        b = PAD["Bridge"](w)
        pad = SimpleNamespace(axes={n: (0, 255) for n in range(6)}, stick={0: 0, 1: 0},
                              raw={}, trigger={}, norm=lambda axis, v: v / 255)
        b.pads["fixture"] = pad
        def frame(*events):
            b.read_events(pad, b"".join(PAD["EVENT"].pack(0, 0, *e) for e in events + ((0, 0, 0),)))

        # Right, repeat once, release. Cross, Circle, PS, Options, left stick.
        frame((3, 16, 1))
        b.held[106] = 0
        b.tick()
        frame((3, 16, 0))
        for code in (304, 305, 316, 315):
            frame((1, code, 1))
            frame((1, code, 0))
        frame((3, 1, 0))
        frame((3, 1, 128))
        # R2 button and analog reports should emit exactly one volume step.
        frame((1, 313, 1), (3, 5, 255))
        frame((1, 313, 0), (3, 5, 0))

        Path(PAD["MODE_FILE"]).write_text("pointer")
        b.mode_checked = 0
        frame((3, 0, 255), (3, 4, 255), (1, 304, 1))
        b.last_tick -= 0.02
        b.tick()
        Path(PAD["MODE_FILE"]).write_text("gamepad")
        b.mode_checked = 0
        frame((1, 304, 0), (1, 304, 1), (3, 17, 1))
        assert not b.held and not b.pointer_down
    finally:
        w.close()


def packet(obj, opcode, body):
    return struct.pack("=II", obj, (len(body) + 8) << 16 | opcode) + body


def uints(*args):
    return struct.pack("=" + "I" * len(args), *args)


class Remote(unittest.TestCase):
    def test_detect_dualsense(self):
        # Linux capabilities from the Bluetooth DualSense, IMU and touchpad.
        masks = ["7fdb000000000000 0 0 0 0", "0", "2420 10000 0 0 0 0"]
        def read_bits(fd, request, buf):
            self.assertEqual(request, PAD["EVIOCGBIT"](1, len(buf)))
            words = reversed(masks[fd].split())
            bits = sum(int(v, 16) << (64 * i) for i, v in enumerate(words))
            buf[:] = bits.to_bytes(len(buf), "little")
        with patch.object(PAD["fcntl"], "ioctl", read_bits):
            self.assertEqual([PAD["is_gamepad"](i) for i in range(3)], [True, False, False])

    def test_wayland(self):
        server, client = socket.socketpair()
        with tempfile.TemporaryDirectory() as tmp, server, client:
            env = dict(os.environ, XDG_CACHE_HOME=tmp, OMARCHY_TV_STATE=tmp,
                       WAYLAND_SOCKET=str(client.fileno()), WAYLAND_DISPLAY="test-only")
            with subprocess.Popen([sys.executable, __file__, "--replay"], env=env,
                                  pass_fds=[client.fileno()]) as proc:
                client.close()
                try:
                    self.receive(server)
                    self.assertEqual(proc.wait(timeout=5), 0)
                finally:
                    if proc.poll() is None:
                        proc.kill()

    def receive(self, server):
        server.settimeout(15)
        # Respond to get_registry and sync. Inspect the raw v1 wire messages
        # independently of the XML from which the client was generated.
        data, keys, mouse = b"", [], []
        reg = kb = ptr = None
        fds = array.array("i")
        keymap = None
        while True:
            chunk, ancillary, _, _ = server.recvmsg(65536, socket.CMSG_SPACE(4))
            if not chunk:
                break
            for level, kind, raw in ancillary:
                if level == socket.SOL_SOCKET and kind == socket.SCM_RIGHTS:
                    fds.frombytes(raw)
            data += chunk
            while len(data) >= 8:
                obj, header = struct.unpack_from("=II", data)
                size, op = header >> 16, header & 65535
                if len(data) < size:
                    break
                body, data = data[8:size], data[size:]
                args = struct.unpack("=" + "I" * (len(body) // 4), body)
                if obj == 1 and op == 1:
                    reg = args[0]
                    for i, name in enumerate((b"wl_seat", b"zwp_virtual_keyboard_manager_v1",
                                              b"zwlr_virtual_pointer_manager_v1"), 1):
                        padded = name + bytes(4 - len(name) % 4)
                        os.write(server.fileno(), packet(reg, 0, uints(i, len(name) + 1) + padded + uints(1)))
                elif obj == 1 and op == 0:
                    os.write(server.fileno(), packet(args[0], 0, uints(1)) + packet(1, 1, uints(args[0])))
                elif obj == reg:
                    if args[0] == 1: seat = args[-1]
                    if args[0] == 2: km = args[-1]
                    if args[0] == 3: pm = args[-1]
                elif obj == km and op == 0:
                    self.assertEqual(args[0], seat)
                    kb = args[1]
                elif obj == pm and op == 0:
                    self.assertEqual(args[0], seat)
                    ptr = args[1]
                elif obj == kb and op == 0:
                    self.assertEqual(args[0], 1)
                    with os.fdopen(fds.pop(), "rb") as f:
                        keymap = f.read()
                    self.assertEqual(len(keymap), args[1])
                elif obj == kb and op == 1:
                    keys.append(args[1:])
                elif obj == ptr:
                    mouse.append((op, args))
        self.assertIn(b"xkb_keymap", keymap)
        self.assertTrue(keymap.endswith(b"\0"))
        self.assertEqual(keys, [(code, v) for code in (106, 106, 28, 1, 172, 127, 103, 115) for v in (1, 0)])
        self.assertEqual([a[1:] for op, a in mouse if op == 2], [(272, 1), (272, 0)])
        self.assertTrue(any(op == 0 and a[1] > 0 for op, a in mouse))
        self.assertTrue(any(op == 7 and a[1] == 0 and a[3] == 1 for op, a in mouse))
        self.assertTrue(any(op == 4 for op, a in mouse))
        self.assertFalse(data)


if __name__ == "__main__":
    if "--replay" in sys.argv:
        replay()
    else:
        unittest.main(verbosity=2)
