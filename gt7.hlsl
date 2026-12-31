// SDR ICtCp port of Polyphony Digital's SIGGRAPH 2025 sample.
// https://blog.selfshadow.com/publications/s2025-shading-course/pdi/supplemental/gt7_tone_mapping.cpp
// Copyright (c) 2025 Polyphony Digital Inc. See licenses/Polyphony-GT7.txt.
float3 pq(float3 x) {
    float3 y = pow(max(x,0)*0.01,0.1593017578125);
    return exp2(78.84375*(log2(0.8359375+18.8515625*y)-log2(1+18.6875*y)));
}
float3 fromPQ(float3 x) {
    float3 y = pow(saturate(x),1.0/78.84375);
    return 100*pow(max(y-0.8359375,0)/(18.8515625-18.6875*y),1.0/0.1593017578125);
}
float3 ictcp(float3 rgb) {
    float3 lms = mul(float3x3(1688,2146,262,683,2951,462,99,309,3688),rgb)/4096;
    return mul(float3x3(2048,2048,0,6610,-13613,7003,17933,-17390,-543),pq(lms))/4096;
}
float3 fromICtCp(float3 v) {
    float3 lms=fromPQ(mul(float3x3(1,.00860904,.11103,1,-.00860904,-.11103,1,.560031,-.320627),v));
    return max(0,mul(float3x3(3.43661,-2.50645,.0698454,-.79133,1.9836,-.192271,-.0259499,-.0989137,1.12486),lms));
}
float3 GT7(float3 scene709) {
    // Match linear display white to the reference SDR target of 250 nits.
    const float peak=2.5, k=(1-.444)/.75;
    float3 x=max(0,mul(float3x3(.627404,.329283,.043313,.069097,.91954,.011363,.016391,.088013,.895596),scene709)*peak);
    float3 toe=lerp(.538*pow(x/.538,1.28),x,smoothstep(0,.538,x));
    float3 shoulder=peak*(.444+k-k*exp((.444-x/peak)/k));
    float3 mapped=select(x<.444*peak,toe,shoulder);
    float3 v=ictcp(x);
    v.yz*=1-smoothstep(.98,1.16,v.x/pq(peak.xxx).x);
    v.x=ictcp(mapped).x;
    float3 result=min(peak,lerp(mapped,fromICtCp(v),.6))/peak;
    return saturate(mul(float3x3(1.660491,-.587641,-.07285,-.12455,1.1329,-.00835,-.018151,-.100579,1.11873),result));
}
Texture2D<float4> layers[18]:register(t0,space79);
Texture3D<float4> grades[11]:register(t0,space2);
SamplerState filters[14]:register(s0);
cbuffer Controls:register(b0,space4095){float inputGain,gradeWeight,satWeight,hueWeight,nightEV;}
cbuffer GameView:register(b0,space1){
    float sceneExposure:packoffset(c159.w);
    float particleScale:packoffset(c161.z);
}
// Empirical lighting gates from PIX, not a clock. Retain the game's adaptation.
float3 exposeGT7(float3 graded) {
    float lightGate=smoothstep(2.0,6.0,log2(max(sceneExposure,1e-5)));
    float nightGate=1.0-smoothstep(0.125,0.75,particleScale);
    float3 c=graded*inputGain;
    float peak=max(0,max(c.r,max(c.g,c.b)));
    float rolloff=rcp(1+4*peak);
    return c*(1+(exp2(nightEV*lightGate*nightGate)-1)*rolloff*rolloff);
}
cbuffer Composite:register(b1){float4 display,encoding,offsets,stepSize,detail,overlay;}
cbuffer Mode:register(b4,space1){uint4 flags[2];}
// Separate luminance from relative chroma in the Rec.709 constant-luminance plane.
float3 gradeMix(float3 src, float3 dst, float3 weights) {
    const float3 Y=float3(.2126,.7152,.0722);
    float y0=max(dot(src,Y),0), y1=max(dot(dst,Y),0);
    float3 c0=src-y0, c1=dst-y1;
    float r0=length(c0), r1=length(c1);
    float3 u=c0/max(r0,1e-7), v=c1/max(r1,1e-7);
    u=r0<1e-6?v:u;
    v=r1<1e-6?u:v;
    float3 dir=lerp(u,v,weights.z);
    dir=select(dot(dir,dir)<1e-9,v,dir*rsqrt(max(dot(dir,dir),1e-9)));
    float amount=lerp(r0/max(y0,1e-6),r1/max(y1,1e-6),weights.y);
    // Reduce chroma only when a mixed direction would create negative RGB.
    amount=min(amount,rcp(max(1e-6,-min(dir.x,min(dir.y,dir.z)))));
    float3 mixed=lerp(y0,y1,weights.x)*(1+dir*amount);
    return select(all(weights==weights.xxx),lerp(src,dst,weights.x),mixed);
}
float4 readLayer(uint index,float2 uv){return layers[index].SampleLevel(filters[8],uv,0);}
float contrast(float g){return g>1?g:pow(max(0,g),1/2.2);}
float4 main(float4 pos:SV_Position,float2 uv:TEXCOORD0):SV_Target {
    // b1[4].y contains the integer history selector shared by scene and depth.
    uint history=asuint(detail.y);
    uint sceneIndex=4+history;
    float3 color=readLayer(sceneIndex,uv).rgb;
    if(detail.x>0){
        float2 d=stepSize.xy;
        float3 a=readLayer(sceneIndex,uv-d.x*float2(1,0)).rgb,b=readLayer(sceneIndex,uv+d.x*float2(1,0)).rgb;
        float3 c=readLayer(sceneIndex,uv-d.y*float2(0,1)).rgb,e=readLayer(sceneIndex,uv+d.y*float2(0,1)).rgb;
        float4 z=layers[10+history].GatherRed(filters[8],uv);
        float w=min(min(z.x,z.y),min(z.z,z.w))*stepSize.z+stepSize.w;
        if(w>0){
            float g=contrast(color.g);
            float hi=contrast(max(max(a.g,b.g),max(c.g,e.g)));
            float lo=contrast(min(min(a.g,b.g),min(c.g,e.g)));
            w*=saturate(1.25/(1+3*max(abs(g-hi),abs(g-lo)))-.25);
        }
        color+=detail.x*w*(color-.25*(a+b+c+e));
    }
    float4 fx=readLayer(16,uv);
    color=(color*(1-fx.a)+fx.rgb)*display.w;
    if(flags[1].y==0)color+=readLayer(1,uv).rgb;
    [branch] if (max(gradeWeight,max(satWeight,hueWeight)) > 0) {
        float3 scale=max(1,color);
        float3 graded=grades[5].SampleLevel(filters[8],(31*color/scale+.5)/32,0).rgb*scale;
        color=gradeMix(color,graded,float3(gradeWeight,satWeight,hueWeight));
    }
    color=exposeGT7(color);
    float4 ui=readLayer(17,uv);
    float2 shift=float2(offsets.z*overlay.y,0);
    ui.r=readLayer(17,uv-shift).r;
    ui.b=readLayer(17,uv+shift).b;
    return float4(pow(max(0,GT7(color)*(1-ui.a)+overlay.w*ui.rgb),encoding.x),1);
}

