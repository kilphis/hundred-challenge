// C: カチカチ。8段に吸いつきながら進む
#include <math.h>
#include <stdio.h>
int main(void) {
    double finger, dt, x = 0;
    int down;
    while (scanf("%lf %d %lf", &finger, &down, &dt) == 3) {
        double goal = down == 1 ? round(finger * 8) / 8 : 0;
        x += (goal - x) * fmin(1, (down == 1 ? 45 : 12) * dt);
        if (down == 2) x = 0;
        printf("%f\n", x);
        fflush(stdout);
    }
}
