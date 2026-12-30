#!/usr/bin/env python3
"""Drive terminal mouse reporting, OSC 52, or redraws without remote GUI tools."""

import argparse
import base64
import contextlib
import os
import select
import sys
import termios
import time
import tty


@contextlib.contextmanager
def raw_input():
    fd = sys.stdin.fileno()
    previous = termios.tcgetattr(fd)
    try:
        tty.setraw(fd)
        yield fd
    finally:
        termios.tcsetattr(fd, termios.TCSANOW, previous)


def mouse(mode):
    enable = f'\x1b[?{mode}h\x1b[?1006h'.encode()
    disable = f'\x1b[?{mode}l\x1b[?1006l'.encode()
    line = b'Select this line locally. Incoming input is printed in hex. Press q or Ctrl+C to exit.\r\n'
    os.write(sys.stdout.fileno(), line)
    with raw_input() as fd:
        try:
            os.write(sys.stdout.fileno(), enable)
            while True:
                received = os.read(fd, 1024)
                if not received or received in (b'q', b'\x03'):
                    break
                os.write(sys.stdout.fileno(), ('Input: ' + received.hex(' ') + '\r\n').encode())
        finally:
            os.write(sys.stdout.fileno(), disable)


def clipboard(text, size, st):
    payload = base64.b64encode(text.encode() * size)
    terminator = b'\x1b\\' if st else b'\x07'
    sys.stdout.buffer.write(b'\x1b]52;c;' + payload + terminator)
    print('Sent an OSC 52 clipboard write. Check the local terminal for approval.')


def redraw(seconds, interval):
    end = time.monotonic() + seconds
    frame = 0
    with raw_input() as fd:
        try:
            os.write(sys.stdout.fileno(), b'\x1b[?1049h')
            while time.monotonic() < end:
                frame += 1
                lines = '\r\n'.join(f'{frame:08d}  output row {row:02d}  UTF-8: café 雪' for row in range(18))
                os.write(sys.stdout.fileno(), ('\x1b[H' + lines + '\r\nPress q to exit.').encode())
                if select.select([fd], [], [], interval)[0] and os.read(fd, 1024) in (b'q', b'\x03'):
                    break
        finally:
            os.write(sys.stdout.fileno(), b'\x1b[?1049l')
    print(f'Completed {frame} redraws.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    mouse_cmd = commands.add_parser('mouse')
    mouse_cmd.add_argument('--mode', type=int, choices=(1000, 1002, 1003), default=1003)
    clipboard_cmd = commands.add_parser('clipboard')
    clipboard_cmd.add_argument('--text', default='Hello from SSH\n')
    clipboard_cmd.add_argument('--repeat', type=int, default=1, choices=range(1, 65537), metavar='1..65536')
    clipboard_cmd.add_argument('--st', action='store_true')
    redraw_cmd = commands.add_parser('redraw')
    redraw_cmd.add_argument('--seconds', type=float, default=1800)
    redraw_cmd.add_argument('--interval', type=float, default=0.1)
    args = parser.parse_args()
    if args.command == 'mouse':
        mouse(args.mode)
    elif args.command == 'clipboard':
        clipboard(args.text, args.repeat, args.st)
    else:
        redraw(args.seconds, args.interval)


if __name__ == '__main__':
    main()
