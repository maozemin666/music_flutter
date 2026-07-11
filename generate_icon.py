"""
生成应用图标: 1024x1024 音乐主题 PNG.
需要 Pillow: pip install Pillow
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


OUTPUT = Path(__file__).parent / "assets" / "app_icon.png"
SIZE = 1024
CENTER = SIZE / 2


def create_icon():
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)

    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # ── 1. 圆角矩形背景 ──────────────────────────────
    # 蓝紫渐变 (从上到下)
    for y in range(SIZE):
        ratio = y / SIZE
        r = int(41 + (103 - 41) * ratio)   # 41 → 103
        g = int(98 + (58 - 98) * ratio)    # 98 → 58
        b = int(255 + (180 - 255) * ratio)  # 255 → 180
        draw.line([(0, y), (SIZE, y)], fill=(r, g, b, 255))

    # 圆角遮罩
    radius = 180
    mask = Image.new("L", (SIZE, SIZE), 0)
    mask_draw = ImageDraw.Draw(mask)
    mask_draw.rounded_rectangle([0, 0, SIZE - 1, SIZE - 1], radius=radius, fill=255)
    img.putalpha(mask)

    # ── 2. 装饰圆形 ──────────────────────────────
    # 半透明大圆
    overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    odraw = ImageDraw.Draw(overlay)
    # 右上角装饰圆
    odraw.ellipse([SIZE * 0.55, -SIZE * 0.2, SIZE * 1.1, SIZE * 0.35],
                  fill=(255, 255, 255, 30))
    # 左下角装饰圆
    odraw.ellipse([-SIZE * 0.15, SIZE * 0.65, SIZE * 0.4, SIZE * 1.2],
                  fill=(255, 255, 255, 25))
    img = Image.alpha_composite(img, overlay)

    # ── 3. 绘制音符 ♫ ──────────────────────────────
    draw = ImageDraw.Draw(img)

    # 两个八分音符
    note_color = (255, 255, 255, 240)
    dark_note = (255, 255, 255, 160)

    cx, cy = SIZE * 0.42, SIZE * 0.52  # 音符组中心
    note_scale = SIZE * 0.16

    def draw_eighth_note(x, y, scale, color, flip=False):
        """绘制一个八分音符"""
        pts = [
            (x, y - scale * 1.6),           # 符头左上
            (x + scale * 0.55, y - scale * 1.1),  # 符头右上
            (x + scale * 0.55, y),           # 符干连接
            (x + scale * 0.2, y),            # 符干底部
            (x + scale * 0.2, y - scale * 2.0),  # 符干顶部
            (x - scale * 0.08, y - scale * 2.0),  # 符干顶部左
            (x - scale * 0.08, y - scale * 1.1),  # 旗子开始
            (x + scale * 0.45, y - scale * 1.6),  # 旗子右上
        ]
        # 简化为椭圆符头 + 矩形符干
        # 符头 (椭圆)
        head_x1 = x - scale * 0.5
        head_y1 = y - scale * 1.6
        head_x2 = x + scale * 0.55
        head_y2 = y - scale * 0.6
        draw.ellipse([head_x1, head_y1, head_x2, head_y2], fill=color,
                     outline=None)

        # 旋转处理: 符头逆时针倾斜约 20 度不太容易, 保持原样

        # 符干 (矩形)
        stem_x1 = x + scale * 0.2
        stem_y1 = y - scale * 2.0
        stem_x2 = x + scale * 0.45
        stem_y2 = y
        draw.rectangle([stem_x1, stem_y1, stem_x2, stem_y2], fill=color)

        # 旗子 (小三角形)
        flag_pts = [
            (stem_x2, stem_y1),
            (stem_x2 + scale * 0.9, stem_y1 + scale * 0.7),
            (stem_x2, stem_y1 + scale * 0.4),
        ]
        draw.polygon(flag_pts, fill=color)

        # 符头高光
        hl_x1 = x - scale * 0.25
        hl_y1 = y - scale * 1.35
        hl_x2 = x + scale * 0.1
        hl_y2 = y - scale * 0.9
        draw.ellipse([hl_x1, hl_y1, hl_x2, hl_y2],
                     fill=(255, 255, 255, 80), outline=None)

    # 绘制第一个音符 (左侧, 稍大)
    draw_eighth_note(cx - note_scale * 0.15, cy + note_scale * 0.15,
                     note_scale, note_color)
    # 绘制第二个音符 (右侧)
    draw_eighth_note(cx + note_scale * 1.0, cy + note_scale * 0.15,
                     note_scale * 0.9, dark_note)

    # ── 4. 底部文字 "QQ音乐" ──────────────────────
    try:
        # 尝试使用系统字体
        font_paths = [
            "C:/Windows/Fonts/msyh.ttc",       # 微软雅黑
            "C:/Windows/Fonts/msyhbd.ttc",     # 微软雅黑 Bold
            "C:/Windows/Fonts/simhei.ttf",     # 黑体
            "C:/Windows/Fonts/STZHONGS.TTF",   # 华文中宋
        ]
        font = None
        for fp in font_paths:
            if Path(fp).exists():
                font = ImageFont.truetype(fp, size=80)
                break
        if font is None:
            font = ImageFont.load_default()
    except Exception:
        font = ImageFont.load_default()

    text = "QQ 音乐"
    bbox = draw.textbbox((0, 0), text, font=font)
    tw = bbox[2] - bbox[0]
    th = bbox[3] - bbox[1]
    tx = (SIZE - tw) / 2
    ty = SIZE * 0.78
    # 文字阴影
    draw.text((tx + 2, ty + 2), text, font=font, fill=(0, 0, 0, 60))
    # 文字本体
    draw.text((tx, ty), text, font=font, fill=(255, 255, 255, 230))

    # ── 5. 保存 ──────────────────────────────────
    img.save(OUTPUT, "PNG")
    print(f"Icon saved to: {OUTPUT.resolve()}")


if __name__ == "__main__":
    create_icon()
