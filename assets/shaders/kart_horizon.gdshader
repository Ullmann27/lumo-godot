shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec4 sky : source_color = vec4(0.10,0.08,0.35,1.0);
uniform vec4 rim : source_color = vec4(1.0,0.32,0.19,1.0);
uniform vec4 neon : source_color = vec4(0.1,0.91,1.0,1.0);
uniform float drift = 0.0;
float ridge(float x) {
 return 0.07*sin(12.0*x)+0.035*sin(27.0*x)+0.012*sin(61.0*x);
}
void fragment(){
 vec2 p=vec2(UV.x,1.0-UV.y);
 vec2 d=(p-vec2(0.72,0.61))*vec2(1.69,1.0);
 float r=length(d);
 vec3 col=mix(rim.rgb,sky.rgb,smoothstep(0.39,1.0,p.y));
 col+=rim.rgb*0.35*exp(-6.0*r);
 col=mix(col,vec3(1.0,0.84,0.44),1.0-smoothstep(0.144,0.147,r));
 float x=p.x+drift;
 col=mix(col,mix(sky.rgb,rim.rgb,0.30),1.0-smoothstep(0.48,0.484,p.y-ridge(x)));
 col=mix(col,sky.rgb*0.7,1.0-smoothstep(0.39,0.394,p.y-ridge(1.4*x+0.5)));
 float tower=floor(x*39.0);
 float roof=0.23+0.15*fract(sin(tower*12.3)*73.1);
 if(p.y<roof){
  col=sky.rgb*0.22;
  vec2 windows=fract(vec2(x*117.0,p.y*60.0));
  col+=neon.rgb*0.38*step(0.62,windows.x)*step(0.61,windows.y);
 }
 if(p.y<0.21){
  float z=0.045/(0.26-p.y);
  vec2 grid=fract(vec2((p.x-0.5)*z*20.0,z*8.0+drift*15.0));
  col=sky.rgb*0.26+neon.rgb*0.43*(1.0-smoothstep(0.0,0.08,min(grid.x,grid.y)));
 }
 ALBEDO=col;
}
