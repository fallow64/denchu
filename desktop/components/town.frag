#version 440
// Colours the street. Compile with desktop/components/build-shader.sh after changing anything.
//
// The pictures it works from are masks, drawn by street/ (see the top of street/main.cpp for what is in them).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform Uniforms {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 crop;                // the part of the picture that is on the screen: x, y, width, height
    vec2 resolution;
    vec2 floodOrigin;
    float flood;              // radius of the dark that spreads from floodOrigin
    float tick;               // time: goes up by 8 in a second
    float sunBlend;           // from sunMaskBefore (0) to sunMaskAfter (1)
    float night;
    float dusk;
    float dawn;
};
layout(binding = 1) uniform sampler2D baseMask;
layout(binding = 2) uniform sampler2D emissionMask;
layout(binding = 3) uniform sampler2D sunMaskBefore;
layout(binding = 4) uniform sampler2D sunMaskAfter;
layout(binding = 5) uniform sampler2D lampMask;
layout(binding = 6) uniform sampler2D windowShadows;
layout(binding = 7) uniform sampler2D insideShadows;   // green = program names, red and blue = the girl

const vec3 INK = vec3(.060, .052, .082);
const vec3 PALE = vec3(.80, .87, .80);

// ---------------------------------------------------------------- noise

float random(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * .1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
    vec2 cell = floor(p), f = fract(p);
    f = f * f * (3. - 2. * f);
    float top = mix(random(cell), random(cell + vec2(1, 0)), f.x);
    float bottom = mix(random(cell + vec2(0, 1)), random(cell + vec2(1, 1)), f.x);
    return mix(top, bottom, f.y);
}

float cloudyNoise(vec2 p) {
    return .52 * noise(p) + .27 * noise(p * 2.13 + 7.1) + .14 * noise(p * 4.31 + 3.7) + .07 * noise(p * 9.1);
}

// ---------------------------------------------------------------- the parts of the picture

vec3 skyColor(float down) {   // 0 at the top of the screen, 1 near the horizon
    vec3 day = mix(vec3(.068, .070, .105), vec3(.175, .165, .200), pow(down, 1.9));
    vec3 evening = mix(vec3(.080, .068, .098), vec3(.400, .235, .150), pow(down, 2.4));
    vec3 morning = mix(vec3(.078, .078, .112), vec3(.300, .235, .270), pow(down, 2.2));
    vec3 midnight = mix(vec3(.047, .050, .080), vec3(.135, .115, .135), pow(down, 2.4));
    return mix(mix(mix(day, evening, dusk * .85), morning, dawn * .8), midnight, night);
}

// A surface that the light reaches. It is always after dark here: a moon does the sun's rounds, so that the shadows still
// tell the time.
vec3 litColor(float tone, float glass, float red) {
    vec3 moonlight = mix(vec3(.420, .455, .520), vec3(.560, .440, .360), max(dusk * .8, dawn * .5));
    vec3 color = moonlight * (.30 + .72 * min(tone, 1.12));
    color = mix(color, vec3(.13, .16, .20), glass);
    color = mix(color, vec3(.46, .10, .14), smoothstep(.75, .95, red));
    float warningStripe = smoothstep(.3, .45, red) * (1. - smoothstep(.6, .75, red));   // stored as half red
    return mix(color, vec3(.62, .49, .06), warningStripe);
}

// The dark inside of a shadow, with two tones of slowly crawling red blotches. `deep` is the colour without them.
vec3 blotches(vec2 p, vec3 deep, float speckle) {
    vec2 q = p * 5.6;
    float time = tick * .011;
    vec2 warp = vec2(cloudyNoise(q * .9 + time), cloudyNoise(q * .9 + 9. - time));
    float height = cloudyNoise(q + warp * 1.9 + vec2(time * .7, -time * .4));
    float large = noise(p * 1.1 + 3.);

    float outer = smoothstep(.592, .600, height + (speckle - .5) * .24 + (large - .5) * .20);
    float inner = smoothstep(.708, .716, height + (speckle - .5) * .30 + (large - .5) * .20);
    vec3 darkRed = mix(vec3(.205, .050, .090), vec3(.180, .042, .080), night);
    vec3 brightRed = mix(vec3(.430, .110, .145), vec3(.400, .095, .125), night);
    return mix(mix(deep, darkRed, outer), brightRed, inner * .85);
}

// 1 where the flood has arrived, with a ragged edge
float floodAt(vec2 screen, vec2 p, float speckle) {
    if (flood <= 0.) return 0.;
    float distance = length((screen - floodOrigin) * vec2(resolution.x / resolution.y, 1.));
    distance += (cloudyNoise(p * 2.6 + tick * .033) - .5) * .55 + (speckle - .5) * .05;
    return 1. - smoothstep(flood - .012, flood + .004, distance);
}

void main() {
    vec2 screen = qt_TexCoord0;                   // 0 to 1
    vec2 picture = screen * crop.zw + crop.xy;    // 0 to 1
    vec2 p = screen * resolution / 1080.;         // the same scale both ways

    vec3 base = texture(baseMask, picture).rgb;
    float ink = base.r, tone = base.g / .8, nearness = base.b;
    vec3 emission = texture(emissionMask, picture).rgb;
    float light = emission.r, glass = emission.g, red = emission.b;
    float notSky = smoothstep(.02, .1, nearness);
    float sunShadow = mix(texture(sunMaskBefore, picture).r, texture(sunMaskAfter, picture).r, sunBlend);
    float lampLight = (1. - texture(lampMask, picture).r) * night * notSky;
    vec4 inside = texture(insideShadows, screen);

    float speckle = .6 * noise(p * 74.) + .4 * noise(p * 150.);   // roughens edges. It never changes, or they would all jump
    vec3 deep = mix(vec3(.066, .055, .092), vec3(.043, .038, .066), night);
    vec3 dark = blotches(p, deep, speckle);

    // --- the street
    float shadow = mix(sunShadow, 1., night) * notSky;
    vec3 shade = mix(dark, mix(deep, dark, .55), night);
    shade = mix(shade, PALE, inside.g * .10);
    vec3 color = mix(litColor(tone, glass, red), shade, shadow * .955);
    color = mix(color, vec3(.70, .74, .56) * (.35 + .7 * tone), clamp(lampLight * 1.15, 0., 1.));

    // outlines are dark on what is lit, and light in the dark
    float brightness = max(clamp(lampLight * 1.6, 0., 1.), (1. - sunShadow) * (1. - night));
    color = mix(color, mix(vec3(.225, .222, .310), INK, brightness), ink * .88);

    // lit windows are warm, lamps and vending machines are cold
    float glow = light * (.35 + .65 * smoothstep(.1, .7, night + dusk * .6));
    vec3 glowColor = mix(vec3(.98, .83, .50), vec3(.93, .97, .90), step(.85, light)) * (.55 + .45 * tone);
    color = mix(color, glowColor, glow * (1. - ink * .7));

    float clearness = pow(clamp(nearness, 0., 1.), .45);
    color = mix(skyColor(clamp(screen.y * 1.25, 0., 1.)), color, notSky * clearness);

    // --- the holes in it: windows' shadows, and the flood
    float flooded = floodAt(screen, p, speckle);
    float hole = max(texture(windowShadows, screen).r, flooded);
    vec3 below = mix(dark, PALE, inside.g * .80);
    below = mix(below, vec3(.36, .30, .42), ink * .55 * notSky * (1. - inside.g));   // the street, as a faint drawing
    below *= 1. - .28 * .6 * flooded;
    color = mix(color, below, hole * .985);

    vec3 girl = mix(INK * .6, vec3(.95, .97, .94), inside.r / max(inside.b, .001));
    color = mix(color, girl, hole * step(.01, inside.b) * inside.b);

    float grain = random(floor(screen * resolution) + floor(tick) * .37) - .5;
    fragColor = vec4(color + grain * .020, 1.) * qt_Opacity;
}
