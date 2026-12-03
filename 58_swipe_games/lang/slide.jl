# Julia: 向かい風。押し戻されるので、風がやんだ隙に運びきる
function main()
    x = t = 0.0
    for line in eachline(stdin)
        finger, down, dt = parse.(Float64, split(line))
        t += dt
        wind = max(0, sin(2.5t))
        goal = down == 1 ? finger * (1 - 0.3wind) : 0.0
        x += (goal - x) * min(1, 14dt)
        down == 2 && (x = 0.0)
        println(round(x, digits = 5))
        flush(stdout)
    end
end
main()
