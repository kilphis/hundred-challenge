# Nim: 戻らない。離しても止まったままなので、何回かに分けて運べる
import std/strutils
var x = 0.0
for line in stdin.lines:
  let n = line.split(' ')
  if n[1] == "1": x = parseFloat(n[0])
  if n[1] == "2": x = 0
  echo x
  flushFile(stdout)
