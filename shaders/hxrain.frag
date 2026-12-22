#version 440
// Дождь шестнадцатеричных цифр HEX (HxRain.qml): клетки cell, по 24 строки на экран и больше; в каждом столбце капля
// бежит своей скоростью, голова яркая, хвост гаснет, отдельные цифры хвоста меняются. Цифры — лента atlas (16 знаков
// 0…f, hex-atlas.png). Время t идёт шагами: между шагами кадр не меняется. Сборка: just shaders-wallpaper.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    vec2 cell;
    float t;      // секунды
    float shine;
    vec4 bg;
    vec4 ink;
    vec4 hot;
};
layout(binding = 1) uniform sampler2D atlas;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    vec2 c = floor(p / cell), f = fract(p / cell);
    float rows = ceil(size.y / cell.y), light = 0.0, head = 0.0;
    // две капли в столбце: разной длины и скорости, у каждого прохода — своё случайное начало
    for (int i = 0; i < 2; i++) {
        float id = c.x * 2.0 + float(i);
        float speed = 5.0 + 11.0 * hash(vec2(id, 1.0));
        float len = 10.0 + 24.0 * hash(vec2(id, 2.0));
        float span = rows + len + 30.0 * hash(vec2(id, 3.0));
        float y = floor(mod(t * speed + span * hash(vec2(id, 4.0)), span));
        float k = y - c.y;
        if (k >= 0.0 && k < len) {
            light = max(light, pow(1.0 - k / len, 1.6) * 0.8 + 0.04);
            if (k < 0.5) head = 1.0;
        }
    }
    // цифра: меняется у своей клетки раз в 0.4 … 4 с
    float beat = floor(t * (0.25 + 2.2 * hash(c + 7.0)) + 9.0 * hash(c));
    float n = floor(hash(vec2(c.x + beat * 17.0, c.y)) * 16.0);
    float glyph = texture(atlas, vec2((n + f.x) / 16.0, f.y)).r;
    vec3 col = mix(ink.rgb, hot.rgb, head);
    float a = glyph * max(light, head) + light * 0.05 * shine;
    fragColor = vec4(mix(bg.rgb, col, clamp(a, 0.0, 1.0)), 1.0) * qt_Opacity;
}
