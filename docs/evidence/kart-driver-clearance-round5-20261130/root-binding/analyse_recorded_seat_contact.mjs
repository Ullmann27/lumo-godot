import {readFileSync,writeFileSync,existsSync} from "node:fs";
import {createHash} from "node:crypto";
import {gunzipSync} from "node:zlib";

function analyseRecordedSeatContact(measurements,spec) {
 const rawSha="a0278e379de3fcc8631be66f70c5dd629b5a03ec65506ef51d4c46abfa4a22eb";
 const originalSpecSha="1ae19d982da95a83d42580f979ef710df14e4adc2a1abb3831032cbaead56c00";
 const seated=measurements.observations.filter(r=>r.phase==="seated"),cheer=measurements.observations.filter(r=>r.phase==="celebrate");
 if(seated.length!==1||cheer.length!==1)throw Error("Missing or duplicated recorded phase");
 const base=seated[0],celebrate=cheer[0],lookup=new Map(base.samples.map(r=>[r.source_vertex,r]));
 if(lookup.size!==base.samples.length)throw Error("Duplicate source sample");
 const paired=celebrate.samples.filter(r=>lookup.has(r.source_vertex)).map(r=>{
  const b=lookup.get(r.source_vertex);if(b.dominant_bone!==r.dominant_bone)throw Error("Original anatomical label changed");
  if(![...r.skin_position,...b.skin_position].every(Number.isFinite))throw Error("Nonfinite source position");
  return {source_vertex:r.source_vertex,bone:r.dominant_bone,seated:b.skin_position,celebrate:r.skin_position,
   delta:r.skin_position.map((v,i)=>v-b.skin_position[i]),seated_distance_m:b.distance_m,celebrate_distance_m:r.distance_m};
 });
 const stats={};
 for(const bone of ["Root","Thigh.L","Thigh.R"]){
  const a=paired.filter(r=>r.bone===bone);if(!a.length)throw Error("Missing original sample group");
  stats[bone]={count:a.length,min:[0,1,2].map(i=>Math.min(...a.map(r=>r.delta[i]))),
   max:[0,1,2].map(i=>Math.max(...a.map(r=>r.delta[i]))),
   mean:[0,1,2].map(i=>a.reduce((s,r)=>s+r.delta[i],0)/a.length),
   max_horizontal_displacement_m:Math.max(...a.map(r=>Math.hypot(r.delta[0],r.delta[2])))};
 }
 const groups=Object.fromEntries(spec.platform_volumes.comet.map(r=>[r.id,r]));
 const lookupGroup={Root:"seat_and_controls","Thigh.L":"left_footwell","Thigh.R":"right_footwell"};
 const dirs=[];for(const x of [-1,0,1])for(const y of [-1,0,1])for(const z of [-1,0,1]){
  if(!x&&!y&&!z)continue;const n=Math.hypot(x,y,z);dirs.push({raw:[x,y,z],normal:[x/n,y/n,z/n]});
 }
 const witnesses=paired.map(point=>{
  const g=groups[lookupGroup[point.bone]];if(!g)throw Error("Original body clearance group missing");
  const down=g.downward_gap_m,side=g.side_gap_m;
  if((point.bone==="Root"&&(down!==.008||side!==.025))||(point.bone!=="Root"&&(down!==.006||side!==.020)))throw Error("Original margins changed");
  const gaps=[down,.020],endpoints=gaps.map(gap=>[point.delta[0],point.delta[1]-gap,point.delta[2]]);
  let worst=-Infinity,violated=0;
  for(const q of endpoints)for(const d of dirs){
   const margin=d.raw[0]===0&&d.raw[1]===-1&&d.raw[2]===0?down:side;
   const signed=d.normal.reduce((sum,v,i)=>sum+v*q[i],0)-margin;worst=Math.max(worst,signed);if(signed>0)violated++;
  }
  return {source_vertex:point.source_vertex,bone:point.bone,source_point_delta_m:point.delta,contact_gap_interval_m:gaps,
   source_r03_side_m:side,source_r03_down_m:down,entire_vertical_contact_band_inside_original_point_clearance:violated===0,
   min_inward_plane_slack_m:-worst};
 });
 const counts={};for(const bone of ["Root","Thigh.L","Thigh.R"]){const a=witnesses.filter(r=>r.bone===bone);counts[bone]={paired:a.length,fully_forbidden_band:a.filter(r=>r.entire_vertical_contact_band_inside_original_point_clearance).length};}
 const supports=base.samples.filter(r=>r.error_from_existing_8mm_target_m<.012&&r.signed_normal_gap_m>0&&r.vertical_gap_m>=0).map(r=>r.source_vertex);
 const sourceFormula={time_seconds:.6,duration_seconds:2,ease:Math.sin(Math.PI*.6/2)**.7,actor_uniform_scale:1.15};
 sourceFormula.model_root_lift_m=sourceFormula.ease*(.018+.020*Math.abs(Math.sin(.6*7)));
 sourceFormula.scaled_root_lift_m=sourceFormula.model_root_lift_m*sourceFormula.actor_uniform_scale;
 return {
  schema:"lumo.kart.recorded-seat-contact-analysis/v1",
  status:"READ_ONLY_SOURCE_AND_PREVIOUS_SAMPLE_ANALYSIS_NO_NEW_ENGINE_RUN",
  native_commit:"9616e292c468cea6022351d0eae527248b30d3bf",
  source_raw_sha256:rawSha,source_r03_sha256:originalSpecSha,
  paired_source_samples:paired.length,
  sample_selection:"Only the previously recorded low Root/Thigh anatomical proposal; not a complete skin/BVH analysis.",
  observed_source_vertex_deltas_m:stats,
  analytic_authoring_curve:sourceFormula,
  analytic_curve_scope:"The 0.6-second source formula is not the exported GLB channel or actual sampled animation time; the numeric discrepancy with skin displacement is not hidden.",
  pointwise_witness_counts:counts,current_v6_near_support_ids:supports,
  current_v6_support_witnesses:supports.map(id=>witnesses.find(r=>r.source_vertex===id)),
  witness_method:"At each identical original seated skin vertex, construct the original 26-direction support-offset polytope. Test both endpoints of the celebration contact interval at the actual celebration XZ position. Convexity covers the whole interval. The offset polytope around this single source vertex lies inside that original group's measured support-offset hull.",
  witness_scope:"This establishes a pointwise conflict for the listed contacts under unchanged margins. It does not establish global impossibility of all alternative contact locations or all static seat geometries.",
  all_pairs:paired,all_point_witnesses:witnesses,
  original_models_or_poses_changed:false,production_registered:false,whole_fleet_or_general_geometric_impossibility_proved:false,
  actual_clip_binary_reparsed:false,new_engine_or_bvh_executed:false
 };
}

export {analyseRecordedSeatContact};

if(process.argv[1]&&import.meta.url===new URL("file:"+process.argv[1]).href){
 const [input,specPath,output]=process.argv.slice(2);
 if(!input||!specPath||!output)throw Error("Usage: node analyse_recorded_seat_contact.mjs contact-distances-v6.json.gz r03_driver_clearance.json fresh-output.json");
 if(existsSync(output))throw Error("Read-only analysis needs a fresh output file");
 const raw=gunzipSync(readFileSync(input)),spec=readFileSync(specPath);
 const hash=bytes=>createHash("sha256").update(bytes).digest("hex");
 if(hash(raw)!=="a0278e379de3fcc8631be66f70c5dd629b5a03ec65506ef51d4c46abfa4a22eb")throw Error("Original contact JSON changed");
 if(hash(spec)!=="1ae19d982da95a83d42580f979ef710df14e4adc2a1abb3831032cbaead56c00")throw Error("Original R03 specification changed");
 const result=analyseRecordedSeatContact(JSON.parse(raw.toString("utf8")),JSON.parse(spec.toString("utf8")));
 writeFileSync(output,JSON.stringify(result,null,2)+"\n",{flag:"wx"});
 console.log(JSON.stringify({status:result.status,paired_source_samples:result.paired_source_samples,pointwise_witness_counts:result.pointwise_witness_counts}));
}
