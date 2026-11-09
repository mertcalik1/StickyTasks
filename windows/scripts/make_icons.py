"""Draws the StickyTasks icon (a yellow sticker with a check mark) as PNGs, no libraries needed."""
import struct, sys, zlib, math, os

def png(path, size):
    S = 4  # supersampling for smooth edges
    def inside(x, y):
        r = 0.18 * size
        m = 0.06 * size
        lo, hi = m, size - m
        cx = min(max(x, lo + r), hi - r)
        cy = min(max(y, lo + r), hi - r)
        return (x - cx) ** 2 + (y - cy) ** 2 <= r * r and lo <= x <= hi and lo <= y <= hi
    def near_check(x, y):
        pts = [(0.27, 0.52), (0.43, 0.68), (0.74, 0.34)]
        w = 0.085 * size
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            ax, ay, bx, by = ax * size, ay * size, bx * size, by * size
            dx, dy = bx - ax, by - ay
            t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
            if math.hypot(x - (ax + t * dx), y - (ay + t * dy)) <= w / 2:
                return True
        return False
    rows = []
    for y in range(size):
        row = bytearray([0])
        for x in range(size):
            acc = [0, 0, 0, 0]
            for sy in range(S):
                for sx in range(S):
                    px, py = x + (sx + 0.5) / S, y + (sy + 0.5) / S
                    if inside(px, py):
                        c = (40, 40, 40, 255) if near_check(px, py) else (255, 214, 64, 255)
                        for i in range(4): acc[i] += c[i]
            row += bytes(int(v / (S * S)) for v in acc)
        rows.append(bytes(row))
    raw = zlib.compress(b''.join(rows), 9)
    chunk = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d) & 0xffffffff)
    data = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 6, 0, 0, 0)) + chunk(b'IDAT', raw) + chunk(b'IEND', b'')
    open(path, 'wb').write(data)

out = sys.argv[1]
png(os.path.join(out, 'icon.png'), 256)
png(os.path.join(out, 'tray.png'), 32)
