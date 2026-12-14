#version 440
// ASCII-обои (райс Wired): экран — сетка ячеек 8×16. Текстура cells хранит в каждой ячейке код символа (R),
// роль цвета символа (G) и роль фона (B), кадры анимации — друг под другом; atlas — 95 символов по 8×16.
// Роли красятся текущей палитрой (c0…c15), поэтому одна анимация рисуется в любой теме.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float frame;      // номер кадра
    vec2 grid;        // столбцы, строки
    vec2 view;        // доля сетки, видимая на экране (cover-обрезка), и смещение — в offset
    vec2 offset;
    vec4 c0; vec4 c1; vec4 c2; vec4 c3; vec4 c4; vec4 c5; vec4 c6; vec4 c7;
    vec4 c8; vec4 c9; vec4 c10; vec4 c11; vec4 c12; vec4 c13; vec4 c14; vec4 c15;
};
layout(binding = 1) uniform sampler2D cells;
layout(binding = 2) uniform sampler2D atlas;

vec4 role(int i) {
    vec4 p[16] = vec4[16](c0, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14, c15);
    return p[clamp(i, 0, 15)];
}

void main() {
    vec2 uv = offset + qt_TexCoord0 * view;           // точка на сетке в долях 0..1
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) { fragColor = role(0) * qt_Opacity; return; }
    vec2 pos = uv * grid;
    ivec2 cell = ivec2(clamp(floor(pos), vec2(0.0), grid - 1.0));
    ivec2 px = ivec2(fract(pos) * vec2(8.0, 16.0));
    ivec3 d = ivec3(texelFetch(cells, ivec2(cell.x, cell.y + int(frame) * int(grid.y)), 0).rgb * 255.0 + 0.5);
    float ink = texelFetch(atlas, ivec2((d.r - 32) * 8 + px.x, px.y), 0).r;
    fragColor = mix(role(d.b), role(d.g), ink) * qt_Opacity;
}
