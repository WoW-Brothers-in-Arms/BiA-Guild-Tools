# Draws the hatching of the reputation tracker's bars (32x32, 32-bit TGA, white: the addon tints it)
# without any image library. It repeats seamlessly in both directions.
# Run: python3 scripts/make-hatch.py BiAGuildTools/Media
import struct, sys
N, PERIOD, LINE, SS = 32, 8, 3.5, 4  # texture size, distance and width of the lines (pixels), samples per axis
GROUND, STROKE = 0.25, 0.95          # opacity between and on the lines

pixels = bytearray()
for y in range(N):
    for x in range(N):
        on = sum((x + (i + 0.5) / SS + y + (j + 0.5) / SS) % PERIOD < LINE for i in range(SS) for j in range(SS))
        pixels += bytes((255, 255, 255, round(255 * (GROUND + (STROKE - GROUND) * on / SS ** 2))))
with open(sys.argv[1] + "/Hatch.tga", "wb") as f:
    f.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, N, N, 32, 0x28) + pixels)
