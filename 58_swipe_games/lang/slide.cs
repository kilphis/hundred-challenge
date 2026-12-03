// C#: 磁石。7割まで運ぶと、残りは勝手に吸い込まれる
using System.Globalization;
CultureInfo.CurrentCulture = CultureInfo.InvariantCulture;
double x = 0, v = 0;
while (Console.ReadLine() is string line)
{
    var n = line.Split(' ').Select(double.Parse).ToArray();
    var (finger, down, dt) = (n[0], n[1], n[2]);
    if (down == 2) { x = 0; v = 0; }
    else if (x > 0.7) { v += 12 * dt; x += v * dt; }
    else if (down == 1) x = finger;
    else x -= x * Math.Min(1, 12 * dt);
    Console.WriteLine(x.ToString("F5"));
}
