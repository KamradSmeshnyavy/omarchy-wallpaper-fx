#version 440
// Вид обоев (wallpaper-look.json) — из glyph-rice, components/shaders/wall.frag (GPL-3.0), без волны смены: её
// играет переход dotwave в transition.frag. Картинка матрицей точек-светодиодов (dots 1) или фото (dots 0),
// mono — в тон темы (lo…hi), иначе цвет; bright — от фона до картинки.
// ascii 1 (своё, райс Wired): картинка символами CaskaydiaCove — клетка pitch × 2·pitch, символ из лестницы ramp
// (16 глифов от пустого к плотному, cells.py ramp) по яркости клетки, цвет — картинки или тон темы (mono).
// Сборка: just shaders-wallpaper.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;    // px
    vec4 lo;      // тёмный конец тона
    vec4 hi;      // светлый
    vec4 bg;
    float pitch;  // шаг точек, px
    float dots;   // 0 фото … 1 точки
    float mono;   // 0 цвет … 1 тон
    float bright; // 0 … 1
    float ascii;  // 0 — точки / фото, 1 — символы
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D ramp;

vec4 asciiLook(vec2 p) {
    vec2 cell = vec2(pitch, pitch * 2.0);
    vec2 c = floor(p / cell);
    vec4 t = texture(source, (c + 0.5) * cell / size);
    vec3 rgb = t.rgb + bg.rgb * (1.0 - t.a);
    float l = dot(rgb, vec3(0.299, 0.587, 0.114));
    // кривая: тёмные и средние тона — пусто или точки, символы плотнеют только к свету (иначе фон фото — сплошной шум)
    float idx = floor(clamp(smoothstep(0.10, 0.92, l), 0.0, 0.999) * 16.0);
    vec2 f = fract(p / cell);
    float ink = texture(ramp, vec2((idx + f.x) / 16.0, f.y)).r;
    // цвет символа: картинка, слегка поднятая к свету (на тёмном фоне иначе тускло), или тон темы
    vec3 col = mix(min(rgb * 1.35 + 0.05, vec3(1.0)), mix(lo.rgb, hi.rgb, clamp(l * 1.2, 0.0, 1.0)), mono);
    col = mix(bg.rgb, col, bright);
    return vec4(mix(bg.rgb, col, ink), 1.0) * qt_Opacity;
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    if (ascii > 0.5) { fragColor = asciiLook(p); return; }
    vec2 c = (floor(p / pitch) + 0.5) * pitch;
    // между своим пикселем и центром клетки — плавная пикселизация при смене вида
    vec2 uv = mix(p, c, dots) / size;
    vec4 t = texture(source, uv);
    vec3 rgb = t.rgb + bg.rgb * (1.0 - t.a);
    float l = dot(rgb, vec3(0.299, 0.587, 0.114));
    vec3 col = mix(bg.rgb, mix(rgb, mix(lo.rgb, hi.rgb, l), mono), bright);
    // точка: радиус от «вся клетка» (фото) до .3 шага
    float r = pitch * mix(0.75, 0.3, dots);
    float m = 1.0 - smoothstep(r - 0.6, r + 0.6, distance(p, c));
    fragColor = vec4(mix(bg.rgb, col, m), 1.0) * qt_Opacity;
}
