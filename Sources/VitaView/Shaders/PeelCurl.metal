#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Renders a film sheet curled around a cylinder. See PeelGeometry.swift for the
// model; this runs the inverse mapping: for each screen pixel, which parts of
// the film (if any) are on top of it?

// Signed distance to a rounded rectangle at the origin. Negative inside.
// radii: top left, top right, bottom right, bottom left.
static float roundedRectDistance(float2 p, float2 size, float4 radii) {
    float2 halfSize = size * 0.5;
    float2 c = p - halfSize;
    // Pick the radius of the quadrant that p is in.
    float2 side = c.x < 0.0 ? radii.xw : radii.yz; // (top, bottom)
    float r = c.y < 0.0 ? side.x : side.y;
    r = clamp(r, 0.0, min(halfSize.x, halfSize.y));
    float2 q = abs(c) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Antialiased inside-ness from a signed distance in points.
static float coverage(float distance) {
    return saturate(0.5 - distance * 1.5);
}

// Premultiplied "source over destination".
static half4 over(half4 source, half4 destination) {
    return source + destination * (1.0h - source.a);
}

[[ stitchable ]] half4 vitaPeelCurl(
    float2 position,
    SwiftUI::Layer layer,
    float2 inset,          // film origin within the (padded) layer
    float2 size,           // film size
    float4 cornerRadii,    // top left, top right, bottom right, bottom left
    float2 foldPoint,      // a point on the fold line, in film coordinates
    float2 normal,         // unit normal of the fold line, toward the peeled side
    float radius,          // curl radius
    float cornerArcLength, // distance along the film from fold line to corner
    half4 backColor,
    float showThrough,
    float shadowOpacity,
    float shininess,       // 0 matte, 0.5 default, 1 very glossy
    float overflowOpacity  // fades the parts hanging outside the film's bounds
) {
    float2 p = position - inset;
    float r = max(radius, 0.001);
    // Signed distance past the fold line, on screen.
    float d = dot(p - foldPoint, normal);
    float here = roundedRectDistance(p, size, cornerRadii);
    // How lifted the film is; shadows grow with it.
    float lift = saturate(r / 14.0);
    // Strength of every highlight, relative to the default.
    float gloss = saturate(shininess) * 2.0;

    half4 result = half4(0.0h);

    // 1. Shadow cast by the curl onto whatever is revealed underneath.
    if (d > 0.0) {
        float reach = r * 1.7 + 6.0;
        float falloff = 1.0 - smoothstep(r * 0.35, r + reach, d);
        float alpha = shadowOpacity * lift * falloff * falloff * coverage(here);
        result = half4(0.0h, 0.0h, 0.0h, half(alpha));
    }

    // 2. The front of the film: flat, or rising up the first half of the curl.
    if (d < r + 1.0) {
        float s = d;
        float theta = 0.0;
        if (d > 0.0) {
            theta = asin(saturate(d / r));
            s = r * theta;
        }
        float2 q = p + (s - d) * normal;
        float alpha = coverage(roundedRectDistance(q, size, cornerRadii)) * saturate(r - d + 0.5);
        if (alpha > 0.0) {
            half4 color = layer.sample(q + inset);
            if (d > 0.0) {
                // A soft sheen as the surface turns toward the light, then
                // shade as it turns away.
                float sheen = 0.07 * gloss * exp(-pow((theta - 0.55) / 0.28, 2.0));
                float shade = 1.0 - 0.45 * smoothstep(0.7, 1.5708, theta);
                color.rgb = color.rgb * half(shade) + half(sheen * lift) * color.a;
            }

            // Shadow of the folded-back flap on the film below it. It fades out
            // up the curl, so there is no seam at the fold line.
            float2 under = p + (3.14159265 * r - 2.0 * d) * normal;
            float outside = max(roundedRectDistance(under, size, cornerRadii), 0.0);
            float spread = r * 0.9 + 4.0;
            float edge = 1.0 - smoothstep(0.0, spread, outside);
            float fade = 1.0 - smoothstep(-0.25 * r, 0.85 * r, d);
            float shadow = shadowOpacity * 0.75 * lift * edge * edge * fade;
            color.rgb *= half(1.0 - shadow);
            // Where the film itself is transparent, the shadow still shows.
            color.a += half(shadow) * (1.0h - color.a) * 0.5h;
            result = over(color * half(alpha), result);
        }
    }

    // 3. The underside: the top half of the curl and the flap folded back.
    if (d < r + 1.0) {
        float theta = 3.14159265;
        float s = 3.14159265 * r - d;
        if (d > 0.0) {
            theta = 3.14159265 - asin(saturate(d / r));
            s = r * theta;
        }
        float2 q = p + (s - d) * normal;
        float edgeDistance = roundedRectDistance(q, size, cornerRadii);
        float alpha = coverage(edgeDistance) * saturate(r - d + 0.5);
        if (alpha > 0.0) {
            // Brightest just past the curl, darkening toward the tip.
            float flapLength = max(cornerArcLength - 3.14159265 * r, 1.0);
            float t = saturate((s - 3.14159265 * r) / flapLength);
            float brightness = t < 0.25 ? mix(1.30, 1.02, t / 0.25)
                             : t < 0.65 ? mix(1.02, 0.74, (t - 0.25) / 0.40)
                                        : mix(0.74, 0.56, (t - 0.65) / 0.35);

            half4 front = layer.sample(q + inset);
            half3 rgb = mix(backColor.rgb, front.rgb, half(showThrough) * front.a);
            rgb *= half(brightness);

            // Cylinder lighting: a glossy band along the curl, dim at the
            // silhouette where the surface is edge-on.
            float turn = saturate((theta - 1.5708) / 1.5708); // 0 edge-on, 1 flat
            rgb *= half(mix(0.55, 1.0, smoothstep(0.0, 0.55, turn)));
            float glint = exp(-pow((theta - 2.30) / 0.22, 2.0));
            float bloom = exp(-pow((theta - 2.35) / 0.55, 2.0));
            rgb += half((0.34 * glint + 0.10 * bloom) * gloss * lift);

            // A thin bright rim where light catches the cut edge of the film.
            float rim = smoothstep(-1.8, -0.6, edgeDistance);
            rgb = mix(rgb, half3(0.82h), half(saturate(rim * 0.55 * gloss)));

            half a = backColor.a;
            result = over(half4(saturate(rgb) * a, a) * half(alpha), result);
        }
    }

    // Anything hanging off the film's footprint fades out as the film leaves.
    result *= half(mix(overflowOpacity, 1.0, coverage(here)));
    return result;
}
