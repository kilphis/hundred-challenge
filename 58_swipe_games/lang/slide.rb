# Ruby: 最後が重い。軽く出だして、あと少しがなかなか進まない
$stdout.sync = true
x = 0.0
while line = gets
  finger, down, dt = line.split.map(&:to_f)
  if down == 1
    x = 1 - (1 - finger)**2
  else
    x -= x * [1, 12 * dt].min
  end
  x = 0.0 if down == 2
  puts x.round(5)
end
