"""動画の区間を1コマずつ RTMPose にかけて、関節の座標を out/pose.npz に保存する。"""
import time
from pathlib import Path

import cv2
import numpy as np
from rtmlib import BodyWithFeet

from defs import END, POSE, START, VIDEO


def main():
    cap = cv2.VideoCapture(VIDEO)
    fps = cap.get(cv2.CAP_PROP_FPS)
    first, last = int(START * fps), int(END * fps)
    cap.set(cv2.CAP_PROP_POS_FRAMES, first)
    model = BodyWithFeet(mode="performance", backend="onnxruntime", device="cpu")

    points, scores, t0 = [], [], time.time()
    for i in range(first, last):
        ok, frame = cap.read()
        if not ok:
            break
        kp, sc = model(frame)
        best = int(np.argmax(sc.mean(axis=1)))  # 1人の動画なので一番確かな人
        points.append(kp[best])
        scores.append(sc[best])
        if len(points) % 100 == 0:
            print(f"{len(points)}/{last - first} コマ  {len(points) / (time.time() - t0):.1f} fps", flush=True)

    Path(POSE).parent.mkdir(exist_ok=True)
    np.savez_compressed(POSE, points=np.array(points), scores=np.array(scores), fps=fps, first=first)
    print(f"{len(points)} コマを {time.time() - t0:.0f} 秒で処理 → {POSE}")


if __name__ == "__main__":
    main()
