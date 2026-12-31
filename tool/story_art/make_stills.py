"""The Lore Book's small pictures, cut from the movies' own:
    flutter test --dart-define=STILLS=true tool/chapter_movies_shots_test.dart
    python tool/story_art/make_stills.py
"""
from PIL import Image

LOWER = {5: 44, 8: 44, 9: 44}  # so nobody loses their shoes

for i in range(10):
    im = Image.open(f"build/story/still_{i}.png").convert("RGB")
    k = im.width / 411
    top = int((388 + LOWER.get(i, 0)) * k)
    im = im.crop((0, top, im.width, top + int(411 * k * 0.8))).resize((400, 320), Image.LANCZOS)
    im.save(f"assets/story/still_{i}.webp", quality=84, method=6)
