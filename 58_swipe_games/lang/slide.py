# Python: 最初が重い。じわじわ動きだして、最後にスッと抜ける
import sys

x = 0.0
for line in sys.stdin:
    finger, down, dt = map(float, line.split())
    if down == 1:
        x = finger**2.2
    else:
        x -= x * min(1, 12 * dt)
    if down == 2:
        x = 0.0
    print(f"{x:.5f}", flush=True)
