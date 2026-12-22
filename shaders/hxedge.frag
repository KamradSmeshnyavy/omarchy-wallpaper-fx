#version 440
// Ребро карты сети HEX (HxNetMap.qml): тонкая линия вдоль прямоугольника и импульсы по ней. up — от начала к концу,
// down — обратно; 0 — трафика нет и импульсов тоже, до 1 — чем больше байт, тем гуще. Прямоугольник узкий, поэтому
// рисуется только сама линия, а не весь экран. Сборка: just shaders-wallpaper.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;    // px
    float t;      // путь импульсов, px
    float up;
    float down;
    float dash;   // 1 — пунктир (Tailscale)
    float thick;  // толщина линии, px
    float shine;  // свечение профиля, 0 … 1
    float strength; // непрозрачность линии
    vec4 ink;
    vec4 hot;
};

float disc(float d, float r) { return 1.0 - smoothstep(r - 0.5, r + 0.5, d); }

// ближайший импульс потока: x — расстояние до него; густота меняет шаг между ними
vec2 flow(vec2 p, float level, float dir) {
    float gap = mix(300.0, 46.0, level);
    float x = mod(p.x - dir * t, gap);
    float d = length(vec2(min(x, gap - x), p.y));
    return vec2(disc(d, 3.6), exp(-d * d / 60.0) * (0.35 + shine)) * step(0.001, level);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    p.y -= size.y * 0.5;
    float line = disc(abs(p.y), thick * 0.5) * strength;
    line *= mix(1.0, step(fract(p.x / 17.0), 0.55), dash);
    line += exp(-p.y * p.y / 30.0) * 0.12 * shine;
    vec2 a = flow(p, up, 1.0), b = flow(p, down, -1.0);
    float ring = max(a.x, b.x), halo = max(a.y, b.y);
    // сердцевина импульса — ярче линии
    float gapU = mix(300.0, 46.0, up), gapD = mix(300.0, 46.0, down);
    float xu = mod(p.x - t, gapU), xd = mod(p.x + t, gapD);
    float core = max(step(0.001, up) * disc(length(vec2(min(xu, gapU - xu), p.y)), 1.8),
                     step(0.001, down) * disc(length(vec2(min(xd, gapD - xd), p.y)), 1.8));
    float alpha = clamp(max(max(line, ring), halo), 0.0, 1.0);
    vec3 col = mix(ink.rgb, hot.rgb, core);
    fragColor = vec4(col * alpha, alpha) * qt_Opacity;
}
