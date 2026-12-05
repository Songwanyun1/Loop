"""Prepare supplied PNG sequences without changing source files.

Usage: python Tools/ImportPlayerAnimations.py WALK_FOLDER RUN_FOLDER
Requires Pillow and numpy. Output frames share a canvas and face right.
"""
from collections import deque
from pathlib import Path
import json
import sys

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "Art/Imported/Player"


def remove_white_background(image):
    pixels = np.array(image.convert("RGBA"))
    # The run sequence has an opaque white matte. Keep the main connected
    # silhouette, excluding the detached grey ground shadow.
    mask = (pixels[:, :, :3].min(axis=2) < 225) & (pixels[:, :, 3] > 8)
    visited = np.zeros(mask.shape, dtype=bool)
    largest = []
    height, width = mask.shape
    for y, x in zip(*np.where(mask)):
        if visited[y, x]:
            continue
        queue = deque([(int(y), int(x))])
        visited[y, x] = True
        component = []
        while queue:
            cy, cx = queue.popleft()
            component.append((cy, cx))
            for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
                if 0 <= ny < height and 0 <= nx < width and mask[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    queue.append((ny, nx))
        if len(component) > len(largest):
            largest = component
    if not largest:
        raise ValueError("No character silhouette found")
    keep = np.zeros(mask.shape, dtype=bool)
    yy, xx = zip(*largest)
    keep[yy, xx] = True
    pixels[:, :, 3] = np.where(keep, pixels[:, :, 3], 0)
    return Image.fromarray(pixels)


def prepare(folder, name):
    paths = sorted(Path(folder).rglob("*.png"), key=lambda p: int(p.stem))
    if not paths:
        raise ValueError(f"No PNG frames in {folder}")
    frames = [Image.open(path).convert("RGBA") for path in paths]
    if name == "run":
        frames = [remove_white_background(frame) for frame in frames]
    boxes = [frame.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox() for frame in frames]
    bounds = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
    # One crop for the whole clip retains movement between frames; individual
    # crops would make character width and centre change with every pose.
    ratio = min(480 / (bounds[2] - bounds[0]), 600 / (bounds[3] - bounds[1]))
    size = (round((bounds[2] - bounds[0]) * ratio), round((bounds[3] - bounds[1]) * ratio))
    output = DEST / name
    output.mkdir(parents=True, exist_ok=True)
    for i, frame in enumerate(frames, 1):
        cropped = frame.crop(bounds).resize(size, Image.Resampling.LANCZOS)
        canvas = Image.new("RGBA", (512, 640))
        canvas.alpha_composite(cropped, ((512 - size[0]) // 2, 632 - size[1]))
        canvas.transpose(Image.Transpose.FLIP_LEFT_RIGHT).save(output / f"{i:02}.png")
    return {"animation": name, "source": str(Path(folder).resolve()), "frames": len(frames), "source_bounds": bounds, "canvas": [512, 640], "foot_baseline": 632}


def write_resource(clips):
    lines = ['[gd_resource type="SpriteFrames" format=3]', '']
    for clip in clips:
        for i in range(1, clip["frames"] + 1):
            lines.append(f'[ext_resource type="Texture2D" path="res://Art/Imported/Player/{clip["animation"]}/{i:02}.png" id="{clip["animation"]}_{i}"]')
    lines += ['', '[resource]', 'animations = [{', '"frames": [{"duration": 1.0, "texture": ExtResource("walk_5")}],', '"loop": true, "name": &"idle", "speed": 1.0', '}']
    for clip in clips:
        name = clip["animation"]
        lines += [', {', '"frames": [']
        lines += [f'{{"duration": 1.0, "texture": ExtResource("{name}_{i}")}}' + (',' if i < clip['frames'] else '') for i in range(1, clip['frames'] + 1)]
        lines += [f'], "loop": true, "name": &"{name}", "speed": {24.0 if name == "walk" else 20.0}', '}']
    lines += [']', '']
    target = ROOT / 'Data/Player/PlayerAnimations.tres'
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text('\n'.join(lines), encoding='utf-8')


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    clips = [prepare(sys.argv[1], 'walk'), prepare(sys.argv[2], 'run')]
    write_resource(clips)
    (DEST / 'manifest.json').write_text(json.dumps(clips, ensure_ascii=False, indent=2), encoding='utf-8')
    print('Imported', sum(clip['frames'] for clip in clips), 'animation frames')
