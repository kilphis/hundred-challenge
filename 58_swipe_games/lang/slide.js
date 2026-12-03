// JavaScript: びよーん。ばねで指につながっていて、勢いで行きすぎる
let x = 0, v = 0;
require("readline").createInterface({ input: process.stdin }).on("line", (line) => {
  const [finger, down, dt] = line.split(" ").map(Number);
  const goal = down === 1 ? finger : 0;
  v += ((goal - x) * 300 - v * 6) * dt;
  x += v * dt;
  if (x < 0) { x = 0; v *= -0.5; }
  if (down === 2) x = v = 0;
  console.log(x.toFixed(5));
});
