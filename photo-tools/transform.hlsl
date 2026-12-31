#include "addon/gt7.hlsl"
float4 transform(float3 src:TEXCOORD0,float3 dst:TEXCOORD1):SV_Target {
 return float4(GT7(exposeGT7(gradeMix(src,dst,float3(gradeWeight,satWeight,hueWeight)))),1);
}
