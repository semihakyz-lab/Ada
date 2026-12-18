// Runtime compilation also works with the command-line installer.
enum WeatherShader {
    static let source = """
#include <metal_stdlib>
using namespace metal;
struct Frame { float4 scene, air, mouse, config; };
struct Drop { float4 pos, vel; };
struct Hits { atomic_uint count; float4 points[256]; };
float rnd(uint seed) {
    seed ^= seed >> 16; seed *= 0x7feb352du; seed ^= seed >> 15;
    seed *= 0x846ca68bu; seed ^= seed >> 16;
    return float(seed & 0xffffffu)/16777216.f;
}
kernel void integrate(device Drop *drops [[buffer(0)]], constant Frame& f [[buffer(1)]],
                      device const float4 *surfaces [[buffer(2)]],device Hits &hits [[buffer(3)]],
                      uint i [[thread_position_in_grid]]) {
    float2 size=f.scene.xy;
    float dt=f.scene.z, t=f.scene.w;
    bool snow=f.air.z>0.5f;
    Drop d={float4(0.f),float4(0.f)};
    if(i<uint(f.config.x))d=drops[i];
    if(d.pos.w<=0.f || i>=uint(f.config.x)) {
        uint k=i+uint(t*1300.f)*13007u;
        d.pos=float4(size.x*rnd(k+7u), i>=uint(f.config.x)?size.y*rnd(k+13u):-10.f,(.03f+.39f*float(i%3u)+.16f*rnd(k+17u)),1.f);
        d.vel=float4(f.air.x,0.f,0.f,rnd(k+31u)*6.28f);
    }
    float2 old=d.pos.xy;
    float z=d.pos.z;
    float phi=d.vel.w;
    float gust=sin(old.y*.013f+t*1.6f+phi)+cos(old.x*.009f-t);
    float2 delta=old-f.mouse.xy;
    float dist=max(1.f,length(delta));
    float2 push=delta/dist*max(0.f,1.f-dist/180.f)*f.mouse.z*1250.f;
    uint first=0,limit=uint(f.air.w);
    while(first<limit) {
        uint mid=(first+limit)/2;
        if(surfaces[mid*2].z<old.y-6.f)first=mid+1;
        else limit=mid;
    }
    if(d.pos.w==1.f){
        float fall=f.air.y*(.57f+z*.73f);
        float2 target=float2(f.air.x*(.8f+z*.4f)+gust*(snow?24.f:10.f),fall);
        // Flow separates near the two upper corners of a ledge.
        for(uint j=first;j<uint(f.air.w);++j){
            float4 e=surfaces[j*2];
            if(e.z<old.y-6.f) continue;
            if(e.z>old.y+85.f) break;
            if(z>e.w || old.x<e.x-38.f || old.x>e.y+38.f) continue;
            float2 ends=surfaces[j*2+1].xy;
            if(ends.x+ends.y==0.f)continue;
            float side=(ends.y==0.f || (ends.x>0.f && old.x<(e.x+e.y)*.5f))?-1.f:1.f;
            float edge=side<0.f?e.x:e.y;
            float w=max(0.f,1.f-length(old-float2(edge,e.z))/70.f);
            if(snow){
                float incident=max(0.f,-side*f.air.x);
                float q=w*incident/(incident+55.f);
                target.x*=1.f-.72f*q;
                target.y*=1.f-.32f*q;
            }else{
                target.x+=side*w*48.f;
                target.y*=1.f-w*.48f;
            }
        }
        d.vel.xy+= (target+push-d.vel.xy)*min(1.f,dt*(snow?5.f:14.f));
        float band=.39f*float(i%3u);d.pos.z=clamp(z+dt*.038f*sin(phi+t),band+.03f,band+.19f);
    } else {
        d.vel.y+=dt*880.f;
        d.vel.z-=dt;
        if(d.vel.z<=0.f)d.pos.w=0.f;
    }
    d.pos.xy+=d.vel.xy*dt;
    if(d.pos.w==1.f && d.pos.y>old.y){
        for(uint j=first;j<uint(f.air.w);++j){
            float4 e=surfaces[j*2];
            if(e.z<old.y || z>e.w)continue;
            if(e.z>d.pos.y)break;
            float x=mix(old.x,d.pos.x,(e.z-old.y)/(d.pos.y-old.y));
            if(x<e.x || x>e.y)continue;
            // Additional storm instances add detail without accelerating accumulation.
            if(i<uint(f.config.z)) {
            uint n=atomic_fetch_add_explicit(&hits.count,1u,memory_order_relaxed);
            if(n<256u)hits.points[n]=float4(x,e.z,float(j),z);
            }
            d.pos.xy=float2(x,e.z-1.f);
            if(snow)d.pos.w=0.f;
            else if(min(x-e.x,e.y-x)<12.f || rnd(i+uint(t*100.f))<.16f){
                d.pos.w=3.f; d.vel.xyz=float3(0.f,34.f,.27f);
            } else {
                d.pos.w=2.f; d.vel.xyz=float3(cos(phi)*102.f,-54.f-90.f*z,.25f);
            }
            break;
        }
    }
    if(d.pos.y>size.y+20.f || d.pos.y< -90.f)d.pos.w=0.f;
    if(d.pos.x>size.x+10.f)d.pos.x = -9.f;
    if(d.pos.x< -10.f)d.pos.x=size.x+9.f;
    drops[i]=d;
}
struct Out { float4 position [[position]]; float3 normal; float4 param; };
float2 rotateSky(float2 p,float a) {
    return float2(p.x*cos(a)-p.y*sin(a),p.x*sin(a)+p.y*cos(a));
}
vertex Out crystal(device const float4 *mesh [[buffer(0)]],device const Drop *drops [[buffer(1)]],
                   constant Frame& f [[buffer(2)]],uint v [[vertex_id]],uint i [[instance_id]]) {
    Drop d={float4(0.f),float4(0.f)};
    if(i<uint(f.config.x))d=drops[i]; float3 p=mesh[2*v].xyz,n=mesh[2*v+1].xyz;
    bool snow=f.air.z>.5f;
    float z=d.pos.z,phase=d.vel.w,angle=f.scene.w+phase;
    float zoom=1.f/(1.86f-z*1.26f);
    float radius=(snow?4.1f:1.45f)*zoom;
    radius+=.44f*(1.f-smoothstep(.05f,.45f,z));
    float stretch=1.f;
    if(snow) {
        float tilt=1.28f*sin(angle*1.7f);
        float shape=.48f+fract(phase)*.7f;
        p.z*=shape;n.z/=shape;
        if(fract(phase*3.f)>.58f && length(p.xy)>.7f){
            p.xy*=.74f;
        }
        p.yz=rotateSky(p.yz,tilt);n.yz=rotateSky(n.yz,tilt);
        p.xy=rotateSky(p.xy,angle);n.xy=rotateSky(n.xy,angle);
    } else {
        stretch=d.pos.w==3.f?6.f:clamp(length(d.vel.xy)*.009f,1.f,8.f);
        if(d.pos.w==2.f)radius*=.6f;
        p.y*=stretch;n.y/=stretch;
        float a=-atan2(d.vel.x,d.vel.y+.0001f);
        p.xy=rotateSky(p.xy,a);n.xy=rotateSky(n.xy,a);
    }
    float2 xy=d.pos.xy+p.xy*radius;
    Out o;
    o.position=float4(xy/f.scene.xy*float2(2.f,-2.f)+float2(-1.f,1.f),.96f-z*.9f-p.z*.002f,1.f);
    o.normal=normalize(n);
    o.param=float4(z,snow?1.f:0.f,d.pos.w==0.f?0.f:f.config.y,mesh[2*v].y);
    return o;
}
vertex Out ridge(device const float4 *lines [[buffer(0)]],constant Frame& f [[buffer(2)]],
                 uint v [[vertex_id]],uint i [[instance_id]]) {
    float4 line=lines[i*2];
    float endHeight=lines[i*2+1].x;
    uint k=v%6;
    float u=(k==1 || k==4 || k==5)?1.f:0.f;
    float stepIndex=float(v/6)+((k==2 || k==3 || k==5)?1.f:0.f);
    float angle=stepIndex*1.5707963f/5.f;
    float h=mix(line.w,endHeight,u);
    float2 p=float2(line.x+u*line.z,line.y+u*lines[i*2+1].y-h*cos(angle));
    Out o;
    o.position=float4(p/f.scene.xy*float2(2.f,-2.f)+float2(-1.f,1.f),.2f-.15f*sin(angle)*h/(h+15.f),1.f);
    o.normal=normalize(float3(mix(lines[i*2+1].z,lines[i*2+1].w,u),-cos(angle),sin(angle)));
    o.param=float4(cos(angle),h,-1.f,p.x);
    return o;
}
fragment float4 frost(Out in [[stage_in]]) {
    float3 n=normalize(in.normal);
    float3 light=normalize(float3(-.45f,-.75f,1.f));
    float diffuse=abs(dot(n,light));
    float rim=pow(1.f-abs(n.z),3.f);
    float spec=pow(abs(dot(n,normalize(light+float3(0,0,1)))),18.f);
    float3 refracted=refract(float3(0,0,-1),faceforward(n,float3(0,0,-1),n),.752f);
    float3 water=mix(float3(.28f,.53f,.81f),float3(.88f,.97f,1.f),.5f+.5f*refracted.y);
    float3 ice=float3(.65f,.81f,1.f)*(.7f+.48f*diffuse);
    float3 rgb=mix(water,ice,in.param.y)+spec*.65f+rim*.33f;
    float softness=mix(.24f,1.f,smoothstep(0.f,.5f,in.param.x));
    float coverage=mix(smoothstep(-1.f,.45f,in.param.w),1.f,in.param.y);
    if(in.param.z<0.f) {
        // Contact occlusion at the sill, a soft shoulder and a granular sunlit crest.
        float elevation=in.param.x;
        float contact=exp(-max(0.f,elevation*in.param.y)*.42f);
        float grain=fract(52.982f*fract(dot(floor(in.position.xy),float2(.06711f,.00584f))))-.5f;
        float slopeLight=saturate(dot(n,normalize(float3(-.52f,-.85f,.36f))));
        float3 ambient=mix(float3(.56f,.70f,.83f),float3(.94f,.98f,1.f),smoothstep(.03f,.92f,elevation));
        float3 bank=ambient+float3(.105f,.081f,.059f)*slopeLight;
        bank+=grain*.052f+.04f*spec;
        bank*=1.f-.23f*contact;
        return float4(saturate(bank)*.97f,.97f);
    }
    float alpha=in.param.z*(.2f+.68f*in.param.x)*softness*coverage;
    float focus=smoothstep(.05f,.45f,in.param.x);
    float blur=1.f-smoothstep(.12f,.99f,abs(in.param.w));
    alpha*=mix(blur,1.f,focus);
    return float4(rgb*alpha,alpha);
}
"""
}
