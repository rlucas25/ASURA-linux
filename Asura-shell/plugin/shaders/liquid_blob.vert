#version 440

layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_pixel;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 fillColor;
    vec4 borderColor;
    vec4 surfaceParams;
    vec4 borderParams;
    vec4 bar0Rect;
    vec4 bar0Radii;
    vec4 bar1Rect;
    vec4 bar1Radii;
    vec4 bar2Rect;
    vec4 bar2Radii;
    vec4 card0Rect;
    vec4 card0Radii;
    vec4 card0InvDeform;
    vec4 card0Pivot;
    vec4 card1Rect;
    vec4 card1Radii;
    vec4 card1InvDeform;
    vec4 card1Pivot;
    vec4 wall0Rect;
    vec4 wall1Rect;
    vec4 wall2Rect;
};

void main() {
    v_pixel = qt_Vertex.xy;
    gl_Position = qt_Matrix * qt_Vertex;
}
