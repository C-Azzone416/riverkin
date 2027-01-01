#!/usr/bin/env python3
"""Draw original Riverkin study PNGs. Python standard library only; no downloads."""

from pathlib import Path
import struct
import zlib

WIDTH, HEIGHT, SCALE = 180, 320, 2
PALETTE = {
    'sky': '#f3dfb4', 'cloud': '#fff0ce',
    'mountain_far': '#b6c3a0', 'mountain': '#8fa68a',
    'mountain_shade': '#738c76', 'grass': '#a9bd79',
    'grass_light': '#bfd18b', 'grass_dark': '#819d68',
    'leaf_dark': '#3e6854', 'leaf': '#62875b', 'leaf_light': '#8faa63',
    'water_dark': '#477f87', 'water': '#69a5a5', 'water_light': '#a5d1bd',
    'bank': '#d3ca91', 'path': '#e7d3a0', 'path_light': '#f2dfb3',
    'ink': '#493d3b', 'wood_dark': '#725043', 'wood': '#a27351',
    'wood_light': '#c99a67', 'plaster': '#f0d6a2', 'plaster_shade': '#d8b880',
    'roof_dark': '#985146', 'roof': '#c26c4b', 'roof_light': '#df925e',
    'window': '#537278', 'glow': '#f8c875', 'soil': '#8f664c',
    'flower': '#e7a44d', 'cream': '#fff0ce', 'berry': '#ae5c67',
    'skin_warm': '#cf946b', 'skin_deep': '#98694f',
    'shirt_blue': '#6fabb0', 'shirt_rose': '#d68c82',
}
RGB = {key: tuple(bytes.fromhex(value[1:])) for key, value in PALETTE.items()}


class Canvas:
    def __init__(self, width=WIDTH, height=HEIGHT, background='grass'):
        self.width, self.height = width, height
        self.rows = [[RGB[background]] * width for _ in range(height)]

    def pixel(self, x, y, color):
        if 0 <= x < self.width and 0 <= y < self.height:
            self.rows[y][x] = RGB[color]

    def rect(self, x, y, width, height, color):
        for yy in range(max(0, y), min(self.height, y + height)):
            for xx in range(max(0, x), min(self.width, x + width)):
                self.pixel(xx, yy, color)

    def polygon(self, points, color):
        # Scanline fill: all edges remain aligned to the logical pixel grid.
        for y in range(max(0, min(p[1] for p in points)),
                       min(self.height, max(p[1] for p in points) + 1)):
            crossings = []
            for (x1, y1), (x2, y2) in zip(points, points[1:] + points[:1]):
                if min(y1, y2) <= y < max(y1, y2):
                    crossings.append(x1 + (y - y1) * (x2 - x1) / (y2 - y1))
            crossings.sort()
            for left, right in zip(crossings[::2], crossings[1::2]):
                for x in range(round(left), round(right) + 1):
                    self.pixel(x, y, color)

    def oval(self, x, y, width, height, color):
        for yy in range(y, y + height):
            for xx in range(x, x + width):
                if ((xx + .5 - x - width / 2) / (width / 2)) ** 2 + \
                   ((yy + .5 - y - height / 2) / (height / 2)) ** 2 <= 1:
                    self.pixel(xx, yy, color)

    def line(self, x1, y1, x2, y2, color, thickness=1):
        steps = max(abs(x2 - x1), abs(y2 - y1), 1)
        for step in range(steps + 1):
            x = round(x1 + (x2 - x1) * step / steps)
            y = round(y1 + (y2 - y1) * step / steps)
            self.rect(x, y, thickness, thickness, color)

    def save(self, path, scale=SCALE):
        # PNG truecolor, filter 0, exact nearest-neighbor integer replication.
        raw = b''.join(
            (b'\0' + b''.join(bytes(pixel) * scale for pixel in row)) * scale
            for row in self.rows
        )

        def chunk(kind, data):
            return (struct.pack('>I', len(data)) + kind + data +
                    struct.pack('>I', zlib.crc32(kind + data) & 0xffffffff))

        header = struct.pack('>IIBBBBB', self.width * scale,
                             self.height * scale, 8, 2, 0, 0, 0)
        path.write_bytes(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header) +
                         chunk(b'IDAT', zlib.compress(raw, 9)) + chunk(b'IEND', b''))


def tree(c, x, y, size=1):
    """Whole rounded broadleaf crown, trunk and ground contact; no stippling."""
    c.oval(x - 13 * size, y + 14 * size, 28 * size, 9 * size, 'grass_dark')
    c.rect(x - 2 * size, y, 5 * size, 20 * size, 'wood_dark')
    c.rect(x + size, y + 3 * size, 2 * size, 15 * size, 'wood')
    c.line(x, y + 9 * size, x - 7 * size, y + 2 * size, 'wood_dark', size)
    c.oval(x - 16 * size, y - 13 * size, 33 * size, 26 * size, 'leaf_dark')
    c.oval(x - 14 * size, y - 20 * size, 29 * size, 27 * size, 'leaf')
    c.oval(x - 11 * size, y - 20 * size, 21 * size, 14 * size, 'leaf_light')


def shrub(c, x, y, width=15):
    c.oval(x, y + 5, width, 7, 'leaf_dark')
    c.oval(x, y, width, 10, 'leaf')
    c.oval(x + 2, y, width - 5, 5, 'leaf_light')


def backdrop(c):
    c.rect(0, 0, WIDTH, 59, 'sky')
    c.oval(112, 10, 36, 9, 'cloud')
    c.oval(125, 6, 17, 11, 'cloud')
    c.polygon([(0, 38), (24, 15), (39, 29), (65, 7), (95, 35),
               (123, 12), (155, 32), (172, 18), (180, 29), (180, 65), (0, 65)], 'mountain_far')
    c.polygon([(0, 54), (29, 28), (57, 51), (81, 30), (108, 56),
               (139, 29), (180, 54), (180, 75), (0, 75)], 'mountain')
    c.polygon([(29, 28), (37, 48), (57, 51), (29, 58)], 'mountain_shade')
    c.polygon([(139, 29), (151, 52), (180, 54), (147, 62)], 'mountain_shade')
    c.polygon([(0, 66), (21, 60), (51, 63), (86, 59), (124, 65),
               (161, 60), (180, 67), (180, 94), (0, 94)], 'grass_dark')
    c.polygon([(0, 79), (30, 70), (84, 74), (121, 78), (160, 71),
               (180, 80), (180, 110), (0, 110)], 'grass')
    # River banks are terrain that intentionally continues beyond the viewport.
    river = [(149, 62), (142, 91), (145, 119), (128, 149), (119, 174),
             (121, 204), (138, 232), (146, 264), (138, 294), (127, 320),
             (180, 320), (180, 273), (165, 235), (144, 203), (142, 177),
             (150, 147), (174, 119), (169, 90), (174, 62)]
    c.polygon([(x - 4 if i < 10 else x + 4, y)
               for i, (x, y) in enumerate(river)], 'bank')
    c.polygon(river, 'water_dark')
    c.polygon([(154, 62), (148, 92), (151, 121), (135, 150), (127, 178),
               (129, 203), (146, 234), (154, 264), (146, 294), (135, 320),
               (180, 320), (180, 277), (160, 239), (139, 205), (137, 177),
               (145, 145), (169, 118), (164, 88), (168, 62)], 'water')
    for x, y, width in [(151, 99, 12), (140, 143, 15), (130, 170, 10),
                         (145, 219, 11), (154, 253, 15), (150, 286, 12),
                         (140, 305, 15)]:
        c.rect(x, y, width, 1, 'water_light')
        c.rect(x + 3, y + 2, width - 6, 1, 'water_light')
    # Broad linked paths leave quiet areas for the two restoration silhouettes.
    c.polygon([(49, 135), (85, 135), (89, 161), (117, 178),
               (125, 191), (110, 199), (78, 180), (67, 200), (42, 205),
               (48, 183), (63, 168)], 'path')
    c.polygon([(47, 263), (63, 260), (78, 289), (105, 307),
               (103, 320), (88, 320), (62, 296)], 'path')
    c.oval(18, 272, 50, 20, 'grass_light')
    c.oval(82, 259, 43, 16, 'grass_light')
    # A complete far bank: the landing path bends upward to an inland lookout.
    c.polygon([(144, 183), (158, 183), (158, 164), (153, 156),
               (160, 151), (166, 161), (166, 188), (159, 194),
               (144, 194)], 'path')
    c.oval(152, 149, 14, 11, 'path')
    shrub(c, 164, 137, 12)


def inn(c):
    # Roof and front plane give a shallow overhead angle, without isometric tiles.
    c.oval(17, 136, 101, 22, 'grass_dark')
    c.rect(23, 103, 86, 40, 'wood_dark')
    c.rect(27, 105, 78, 34, 'plaster')
    c.rect(95, 106, 10, 33, 'plaster_shade')
    for x in (28, 54, 91, 103):
        c.rect(x, 105, 3, 34, 'wood')
    c.rect(26, 129, 79, 3, 'wood')
    # Tall bay windows with substantial frames, not tiny repeated holes.
    for x in (34, 78):
        c.rect(x, 109, 18, 17, 'wood_dark')
        c.rect(x + 2, 111, 14, 12, 'window')
        c.rect(x + 3, 112, 10, 4, 'glow')
        c.rect(x + 8, 111, 2, 13, 'wood_light')
        c.rect(x - 1, 125, 20, 3, 'wood_light')
    c.rect(59, 111, 15, 30, 'wood_dark')
    c.rect(62, 113, 9, 25, 'wood')
    c.rect(63, 115, 7, 9, 'window')
    c.rect(69, 129, 2, 2, 'glow')
    # Roof: continuous warm planes and sparse long courses instead of tile dots.
    c.polygon([(15, 103), (32, 72), (106, 72), (121, 103), (115, 110),
               (21, 110)], 'roof_dark')
    c.polygon([(19, 100), (34, 73), (104, 73), (116, 100)], 'roof')
    c.polygon([(34, 73), (103, 73), (108, 82), (29, 82)], 'roof_light')
    for y, x, width in [(85, 27, 83), (93, 23, 91), (101, 19, 98)]:
        c.rect(x, y, width, 2, 'roof_dark')
        c.rect(x + 2, y + 2, width - 4, 1, 'roof_light')
    c.rect(29, 70, 78, 3, 'wood_dark')
    c.rect(31, 69, 74, 2, 'roof_light')
    # Entire chimney remains visible, including its top cap.
    c.rect(87, 59, 10, 22, 'plaster_shade')
    c.rect(87, 59, 4, 18, 'plaster')
    c.rect(85, 57, 14, 4, 'wood_dark')
    c.rect(86, 56, 12, 2, 'wood_light')
    c.rect(27, 139, 78, 8, 'wood')
    c.rect(26, 139, 80, 2, 'wood_light')
    c.rect(30, 143, 15, 1, 'wood_dark')
    c.rect(75, 143, 10, 1, 'wood_dark')
    c.rect(50, 147, 35, 4, 'wood_light')
    c.rect(47, 151, 41, 3, 'bank')
    # Guestbook on a low porch table, a readable book silhouette at this scale.
    c.rect(89, 136, 2, 7, 'wood_dark')
    c.rect(101, 136, 2, 7, 'wood_dark')
    c.rect(87, 131, 18, 6, 'wood_light')
    c.polygon([(90, 129), (95, 128), (97, 130), (102, 129), (102, 133),
               (97, 134), (95, 132), (90, 133)], 'cream')
    c.line(96, 130, 96, 133, 'wood')
    # One hanging lantern and wave-sign give the inn an original identity.
    c.rect(108, 113, 7, 2, 'wood_dark')
    c.rect(112, 113, 2, 5, 'wood_dark')
    c.rect(109, 118, 8, 11, 'wood_dark')
    c.rect(111, 120, 4, 7, 'glow')
    c.rect(37, 96, 21, 12, 'wood_dark')
    c.rect(39, 97, 17, 9, 'plaster')
    c.line(41, 103, 45, 101, 'water_dark')
    c.line(45, 101, 49, 103, 'water_dark')
    c.line(49, 103, 53, 101, 'water_dark')
    shrub(c, 16, 136, 14)


def garden(c, restored):
    # Neat lawn and bench before: an inviting place, with no debris or dead crops.
    c.oval(11, 205, 98, 64, 'grass_dark')
    c.oval(13, 205, 94, 59, 'bank')
    c.oval(17, 208, 86, 51, 'grass_light')
    if restored:
        # Staggered earth footprints, with exposed soil and wide walking gaps.
        # No vertical timber faces or repeated shelf-like horizontal bands.
        c.polygon([(49, 207), (59, 208), (65, 236), (96, 237),
                   (97, 244), (63, 245), (53, 257), (45, 253),
                   (56, 239)], 'path')
        for footprint in (
            [(27, 218), (49, 215), (54, 233), (29, 237)],
            [(66, 214), (89, 218), (94, 234), (70, 232)],
            [(40, 248), (77, 244), (88, 256), (49, 262)],
        ):
            c.polygon(footprint, 'soil')
        # Broad leafy rosettes; substantial leaf planes rather than stippling.
        for x, y in ((29, 222), (39, 229)):
            c.oval(x, y - 3, 13, 9, 'leaf_dark')
            c.polygon([(x, y), (x + 1, y - 7), (x + 6, y - 3),
                       (x + 10, y - 8), (x + 13, y - 1),
                       (x + 7, y + 4)], 'leaf')
            c.line(x + 6, y - 2, x + 7, y + 3, 'leaf_light', 2)
        # Taller flowering stems in the east bed, distinct from the low greens.
        for x, y in ((72, 223), (83, 228)):
            c.rect(x, y - 8, 2, 12, 'leaf_dark')
            c.polygon([(x + 1, y + 1), (x - 5, y - 5), (x - 6, y),
                       (x, y + 4), (x + 7, y), (x + 7, y - 4)], 'leaf')
            c.polygon([(x - 4, y - 8), (x - 3, y - 13),
                       (x, y - 11), (x + 3, y - 14),
                       (x + 6, y - 9), (x + 3, y - 5),
                       (x - 1, y - 5)], 'flower')
        # Low squash vine with two large fruits, a third ground-level silhouette.
        c.polygon([(47, 251), (53, 246), (60, 249), (67, 245),
                   (77, 249), (80, 254), (70, 257), (60, 255),
                   (54, 259)], 'leaf_dark')
        c.polygon([(48, 250), (54, 246), (60, 250), (67, 246),
                   (74, 249), (68, 253), (57, 253)], 'leaf')
        c.oval(54, 250, 10, 7, 'flower')
        c.oval(73, 249, 9, 7, 'roof_light')
        c.rect(58, 248, 2, 3, 'leaf_dark')
        c.rect(76, 247, 2, 3, 'leaf_dark')
        # Small shade trellis over the leafy bed, with visible ground-level posts.
        c.rect(38, 205, 3, 14, 'wood')
        c.rect(61, 205, 3, 14, 'wood')
        c.rect(35, 202, 32, 4, 'wood_dark')
        c.oval(32, 196, 37, 9, 'leaf_dark')
        c.oval(35, 194, 30, 8, 'leaf')
        c.oval(39, 194, 17, 4, 'leaf_light')
    else:
        # A crescent of shorter mown grass keeps this deliberately quiet.
        c.oval(29, 220, 57, 26, 'grass')
        c.oval(33, 219, 52, 21, 'grass_light')
    # Shared bench, set aside from the restoration footprint.
    c.rect(9, 239, 3, 15, 'wood_dark')
    c.rect(19, 239, 3, 15, 'wood_dark')
    c.rect(7, 234, 17, 5, 'wood')
    c.rect(7, 241, 17, 5, 'wood_light')


def crossing(c, repaired):
    # Before: two complete grassy lookout landings, never broken bridge stubs.
    for x, y in ((111, 191), (148, 191)):
        c.oval(x - 6, y - 8, 15, 18, 'bank')
        c.oval(x - 4, y - 8, 11, 14, 'grass_light')
    c.polygon([(146, 185), (157, 184), (161, 188), (157, 194),
               (146, 194)], 'path')
    if not repaired:
        return
    # One broad amber span changes an uninterrupted teal river into a connection.
    c.polygon([(109, 190), (149, 190), (153, 201), (114, 201)], 'water_dark')
    c.rect(109, 182, 42, 18, 'wood_dark')
    c.rect(108, 179, 43, 17, 'wood_light')
    for x in range(113, 151, 8):
        c.rect(x, 181, 1, 14, 'wood')
    c.rect(107, 176, 45, 3, 'wood_dark')
    c.rect(107, 175, 45, 2, 'wood_light')
    c.rect(107, 193, 45, 3, 'wood_dark')
    for x in (108, 129, 149):
        c.rect(x, 170, 3, 11, 'wood_dark')
        c.rect(x, 188, 3, 12, 'wood_dark')
        c.rect(x - 1, 168, 5, 3, 'wood_light')
        c.rect(x - 1, 186, 5, 3, 'wood_light')
    # Two broad cloth pennants are celebratory, not noisy bunting strings.
    c.polygon([(111, 172), (120, 172), (120, 179), (115, 176), (111, 179)], 'berry')
    c.polygon([(140, 172), (149, 172), (149, 179), (145, 176), (140, 179)], 'berry')


def avatar(c, x, y, rose=False):
    """Two cosmetic variants; fully drawn hands and separate boot silhouettes."""
    c.oval(x - 6, y + 17, 15, 5, 'grass_dark')
    c.rect(x - 3, y + 15, 3, 5, 'ink')
    c.rect(x + 3, y + 15, 3, 5, 'ink')
    c.rect(x - 4, y + 19, 4, 2, 'wood_dark')
    c.rect(x + 3, y + 19, 4, 2, 'wood_dark')
    c.rect(x - 4, y + 8, 11, 8, 'shirt_rose' if rose else 'shirt_blue')
    c.rect(x - 6, y + 9, 2, 5, 'shirt_rose' if rose else 'shirt_blue')
    c.rect(x + 7, y + 9, 2, 5, 'shirt_rose' if rose else 'shirt_blue')
    c.rect(x - 6, y + 14, 3, 3, 'skin_deep' if rose else 'skin_warm')
    c.rect(x + 7, y + 14, 3, 3, 'skin_deep' if rose else 'skin_warm')
    c.rect(x - 3, y + 1, 9, 8, 'skin_deep' if rose else 'skin_warm')
    c.rect(x - 4, y, 11, 3, 'ink' if rose else 'wood_dark')
    c.rect(x - 4, y + 2, 2, 5, 'ink' if rose else 'wood_dark')
    c.rect(x - 1, y + 4, 1, 2, 'ink')
    c.rect(x + 4, y + 4, 1, 2, 'ink')
    if not rose:
        c.rect(x - 4, y - 3, 11, 4, 'bank')
        c.rect(x - 6, y, 15, 2, 'wood_light')
    else:
        c.rect(x - 6, y - 1, 4, 5, 'ink')
        c.rect(x - 6, y + 2, 4, 2, 'berry')


def scene(garden_restored=False, crossing_repaired=False):
    c = Canvas()
    backdrop(c)
    tree(c, 19, 98)
    inn(c)
    shrub(c, 12, 170, 21)
    shrub(c, 94, 155, 18)
    garden(c, garden_restored)
    crossing(c, crossing_repaired)
    # Foreground specimens remain wholly inside the viewport.
    tree(c, 20, 288)
    tree(c, 113, 288)
    shrub(c, 81, 305, 19)
    return c


def main():
    output = Path(__file__).resolve().parent
    states = {
        'before': scene(),
        'garden-restored': scene(garden_restored=True),
        'crossing-repaired': scene(crossing_repaired=True),
        'both-done': scene(garden_restored=True, crossing_repaired=True),
    }
    for name, canvas in states.items():
        canvas.save(output / f'{name}.png')
    for name, rose in [('mica', False), ('brindle', True)]:
        sprite = Canvas(24, 30, 'sky')
        avatar(sprite, 11, 5, rose)
        sprite.save(output / f'{name}.png', scale=1)
    comparison = Canvas(WIDTH * 2 + 8, HEIGHT, 'cream')
    for offset, canvas in ((0, states['before']), (WIDTH + 8, states['both-done'])):
        for y, row in enumerate(canvas.rows):
            comparison.rows[y][offset:offset + WIDTH] = row
    comparison.save(output / 'before-after.png')
    print('Wrote four 360×640 scenes and one 736×640 before/after; 180×320 at 2×.')


if __name__ == '__main__':
    main()
