"""Helpers shared by the review cuts of the Riftweave's parts sheets."""
from PIL import Image


def columns_of(picture: Image.Image) -> list:
    """The picture split where fully transparent columns part its pieces, each cropped to itself."""
    alpha = picture.getchannel("A")
    filled = [alpha.crop((x, 0, x + 1, picture.height)).getbbox() is not None for x in range(picture.width)]
    pieces, start = [], None
    for x, on in enumerate(filled + [False]):
        if on and start is None:
            start = x
        if not on and start is not None:
            piece = picture.crop((start, 0, x, picture.height))
            pieces.append(piece.crop(piece.getbbox()))
            start = None
    return pieces
