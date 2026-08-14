from pathlib import Path

from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
RES = ROOT / "android" / "app" / "src" / "main" / "res"
SIZES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}


def bubble(draw, box, tail, fill):
    draw.ellipse(box, fill=fill)
    draw.polygon(tail, fill=fill)


def make_icon(size):
    scale = 4
    canvas = Image.new("RGBA", (size * scale, size * scale), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)
    s = size * scale

    # A clean green chat icon with two overlapping white bubbles. Keep the
    # silhouette simple so it remains recognizable at launcher size.
    radius = int(s * 0.225)
    draw.rounded_rectangle((0, 0, s - 1, s - 1), radius=radius, fill="#07C160")

    bubble(
        draw,
        (int(s * .13), int(s * .17), int(s * .66), int(s * .57)),
        [(int(s * .23), int(s * .52)), (int(s * .17), int(s * .69)), (int(s * .37), int(s * .58))],
        "#FFFFFF",
    )
    bubble(
        draw,
        (int(s * .38), int(s * .38), int(s * .87), int(s * .73)),
        [(int(s * .71), int(s * .68)), (int(s * .82), int(s * .84)), (int(s * .79), int(s * .66))],
        "#FFFFFF",
    )

    eye = int(s * .026)
    for x in (.31, .50):
        draw.ellipse((int(s*x-eye), int(s*.37-eye), int(s*x+eye), int(s*.37+eye)), fill="#264C38")
    for x in (.56, .72):
        draw.ellipse((int(s*x-eye), int(s*.57-eye), int(s*x+eye), int(s*.57+eye)), fill="#264C38")

    return canvas.resize((size, size), Image.Resampling.LANCZOS)


for folder, size in SIZES.items():
    output = RES / folder / "ic_launcher.png"
    output.parent.mkdir(parents=True, exist_ok=True)
    make_icon(size).save(output, "PNG", optimize=True)

preview = ROOT / "artifacts" / "wechat-launcher-icon.png"
preview.parent.mkdir(parents=True, exist_ok=True)
make_icon(512).save(preview, "PNG", optimize=True)
print(preview)
