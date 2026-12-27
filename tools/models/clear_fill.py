"""The hidden colour of a picture's clear pixels: the nearest painted one's (Textures.md, "Bleeding edges"). Left black, it shows as a dashed line round
every shape: the graphics card reads a little past a pixel's edge. Nothing that is seen changes: the alpha is the same."""
import numpy as np


def fill(picture, joins=False):
    """`picture`: rows of RGBA. `joins`: its left and right ends meet (a globe's map)."""
    out, known = picture.copy(), picture[..., 3] > 0
    if not known.any():
        return out
    while not known.all():
        was, colours = known.copy(), out[..., :3].copy()
        for step, axis in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            near, colour = np.roll(was, step, axis), np.roll(colours, step, axis)
            if axis == 0:
                near[0 if step == 1 else -1] = False
            elif not joins:
                near[:, 0 if step == 1 else -1] = False
            new = near & ~known
            out[..., :3][new] = colour[new]
            known |= new
    return out
