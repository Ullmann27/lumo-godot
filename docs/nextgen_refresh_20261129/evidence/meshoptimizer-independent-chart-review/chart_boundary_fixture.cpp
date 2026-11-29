#include <cstdio>
#include <cstdlib>
#include "simplifier.chart.cpp"
using namespace meshopt;

static int checks=0;
static void check(const char* label, bool actual, bool expected) {
    if (actual != expected) { std::fprintf(stderr, "FAIL %s expected=%d actual=%d\n", label, expected, actual); std::exit(1); }
    ++checks; std::printf("PASS %s reject=%d\n", label, actual);
}
int main() {
    Vector3 uv[8]={{0,1,0},{-1,0,0},{1,0,0},{1,1,0},{0,0,0},{-1,3,0},{0,1,0},{0,1,0}};
    unsigned int map[8], loop[8], back[8];
    for(unsigned int i=0;i<8;++i) {map[i]=i;loop[i]=~0u;back[i]=~0u;}
    loop[0]=2; back[0]=1;
    unsigned int offsets[9]={0,1,1,1,1,1,1,1,1};
    EdgeAdjacency::Edge edges[1]={{3,4}};
    EdgeAdjacency adj={offsets,edges};
    auto rejected=[&]() { return hasUvBoundaryExpansion(adj,uv,map,loop,back,0); };
    check("clockwise-convex-shrink",rejected(),false);
    map[1]=5;
    check("same-pass-remapped-neighbor-causes-expansion",rejected(),true);
    map[1]=1;
    uv[0]={0,0,0};uv[3]={1,0,0};uv[4]={0,-1,0};
    check("clockwise-collinear-boundary",rejected(),false);
    uv[0]={0,-1,0};uv[3]={1,-1,0};uv[4]={0,-2,0};
    check("clockwise-concave-expansion",rejected(),true);
    edges[0]={4,3};
    check("counterclockwise-convex-shrink",rejected(),false);
    uv[0]={0,1,0};uv[3]={1,1,0};uv[4]={0,0,0};
    check("counterclockwise-concave-expansion",rejected(),true);
    back[0]=~0u;
    check("missing-boundary-neighbor-fails",rejected(),true);
    back[0]=1;map[1]=2;
    check("collapsed-boundary-neighbors-fail",rejected(),true);
    map[1]=1;map[3]=6;map[4]=7;
    check("all-incident-orientations-degenerate-fail",rejected(),true);
    std::printf("BOUNDARY GUARD FIXTURE PASS checks=%d; synthetic helper fixtures only, no LOD acceptance\n",checks);
    return 0;
}

