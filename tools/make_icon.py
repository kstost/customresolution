"""꽉 찬 정사각형 그림을 macOS 앱 아이콘 모양으로 다듬고 .icns를 만든다.

사용법: python3 tools/make_icon.py [원본.png]   (기본값: icon.png)
결과물: Resources/AppIcon.png (1024×1024 원본), Resources/AppIcon.icns

macOS(Big Sur 이후) 아이콘 규격을 따른다:
1024×1024 캔버스 가운데 824×824 둥근 사각형, 바깥 100px 여백, 아래쪽 옅은 그림자.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

CANVAS = 1024
SHAPE = 824
MARGIN = (CANVAS - SHAPE) // 2
RADIUS = round(SHAPE * 0.2237)  # Apple 아이콘 모서리 곡률에 가까운 값
SUPERSAMPLE = 4  # 모서리를 매끄럽게 하려고 4배로 그린 뒤 줄인다


def rounded_mask(size: int, radius: int) -> Image.Image:
    big = Image.new("L", (size * SUPERSAMPLE, size * SUPERSAMPLE), 0)
    ImageDraw.Draw(big).rounded_rectangle(
        (0, 0, big.width - 1, big.height - 1), radius=radius * SUPERSAMPLE, fill=255
    )
    return big.resize((size, size), Image.LANCZOS)


def make_icon(source: Path) -> Image.Image:
    art = Image.open(source).convert("RGB")
    # 정사각형이 아니면 가운데를 잘라 정사각형으로 만든다
    side = min(art.size)
    left = (art.width - side) // 2
    top = (art.height - side) // 2
    art = art.crop((left, top, left + side, top + side)).resize((SHAPE, SHAPE), Image.LANCZOS)

    mask = rounded_mask(SHAPE, RADIUS)
    icon = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))

    # 그림자: 둥근 사각형 모양을 흐리게 해서 살짝 아래에 깐다
    shadow = Image.new("RGBA", (CANVAS, CANVAS), (0, 0, 0, 0))
    shadow_alpha = Image.new("L", (CANVAS, CANVAS), 0)
    shadow_alpha.paste(mask.point(lambda a: a * 0.30), (MARGIN, MARGIN + 10))
    shadow.putalpha(shadow_alpha.filter(ImageFilter.GaussianBlur(14)))
    icon.alpha_composite(shadow)

    shaped = art.convert("RGBA")
    shaped.putalpha(mask)
    icon.alpha_composite(shaped, (MARGIN, MARGIN))
    return icon


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    source = Path(sys.argv[1]) if len(sys.argv) > 1 else root / "icon.png"
    out_dir = root / "Resources"

    icon = make_icon(source)
    icon.save(out_dir / "AppIcon.png")
    icon.save(
        out_dir / "AppIcon.icns",
        sizes=[(16, 16), (32, 32), (64, 64), (128, 128), (256, 256), (512, 512), (1024, 1024)],
    )
    print(f"완료: {out_dir / 'AppIcon.png'}, {out_dir / 'AppIcon.icns'}")


if __name__ == "__main__":
    main()
