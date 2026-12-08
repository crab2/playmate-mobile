"""Export the Origin Esports mark for each launcher. Requires Pillow."""

import json
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
BACKGROUND = "#070B10"
FOREGROUND = "#50E8C1"

# The eight-sided O has a break cut on the diagonal. The central diamond is
# the origin point. Keep the design inside the safe area of circular masks.
RING = (
    (390, 226), (634, 226), (745, 337), (672, 410), (590, 328),
    (432, 328), (340, 420), (340, 604), (432, 696), (592, 696),
    (684, 604), (684, 502), (787, 399), (787, 646), (634, 798),
    (390, 798), (237, 646), (237, 378),
)
ORIGIN = ((512, 451), (573, 512), (512, 573), (451, 512))


def render(size, background="square", mark_scale=1):
    canvas = size * 4
    inset = canvas // 64
    image = Image.new("RGBA", (canvas, canvas))
    draw = ImageDraw.Draw(image)
    if background == "square":
        draw.rectangle((0, 0, canvas - 1, canvas - 1), fill=BACKGROUND)
    elif background == "rounded":
        draw.rounded_rectangle(
            (inset, inset, canvas - inset - 1, canvas - inset - 1),
            radius=canvas * 0.22,
            fill=BACKGROUND,
        )

    for shape in (RING, ORIGIN):
        draw.polygon(
            [
                tuple(round(canvas * (0.5 + (coord / 1024 - 0.5) * mark_scale))
                      for coord in point)
                for point in shape
            ],
            fill=FOREGROUND,
        )
    image = image.resize((size, size), Image.Resampling.LANCZOS)
    return image.convert("RGB") if background == "square" else image


def write_png(path, size, background="square", mark_scale=1):
    render(size, background, mark_scale).save(ROOT / path, optimize=True)


def main():
    write_png("assets/icons/origin_brand.png", 240, "rounded")
    write_png("web/favicon.png", 32, "rounded")
    for size in (192, 512):
        write_png(f"web/icons/Icon-{size}.png", size, "rounded")
        write_png(f"web/icons/Icon-maskable-{size}.png", size)

    res = Path("android/app/src/main/res")
    for density, launcher, adaptive in (
        ("mdpi", 48, 108), ("hdpi", 72, 162), ("xhdpi", 96, 216),
        ("xxhdpi", 144, 324), ("xxxhdpi", 192, 432),
    ):
        write_png(res / f"mipmap-{density}/ic_launcher.png", launcher, "rounded")
        write_png(res / f"mipmap-{density}/ic_launcher_foreground.png", adaptive,
                  "transparent", 2 / 3)

    ios_assets = Path("ios/Runner/Assets.xcassets")
    app_icons = ios_assets / "AppIcon.appiconset"
    catalogue = json.loads((ROOT / app_icons / "Contents.json").read_text())
    for icon in catalogue["images"]:
        points = float(icon["size"].split("x")[0])
        scale = int(icon["scale"].removesuffix("x"))
        write_png(app_icons / icon["filename"], round(points * scale))
    splash = ios_assets / "LaunchImage.imageset"
    for scale in (1, 2, 3):
        suffix = "" if scale == 1 else f"@{scale}x"
        write_png(splash / f"LaunchImage{suffix}.png", 136 * scale, "transparent")

    render(256, "rounded").save(
        ROOT / "windows/runner/resources/app_icon.ico",
        sizes=[(size, size) for size in (16, 24, 32, 48, 64, 128, 256)],
    )


if __name__ == "__main__":
    main()
