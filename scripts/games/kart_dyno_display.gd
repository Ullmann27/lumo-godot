extends Control
## Painted behind the transparent 3D viewport. No additional render target.
const UI = preload("res://scripts/games/kart_ui_theme.gd")
const DISPLAY = preload("res://assets/fonts/BarlowSemiCondensed-ExtraBoldItalic.ttf")
var model := ""
var peak := 0.0
var speed := 0
var active := false
var braking := false
var accent := Color("58f3ff")


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)


func readout(mps: float, running: bool, stopping: bool) -> void:
	var reading := roundi(mps*3.6)
	if reading == speed and active == running and braking == stopping:
		return
	active = running
	braking = stopping
	speed = reading
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 32 or h < 32:
		return
	var edge := Color("081528")
	var sky := Color("18324a").lerp(accent,0.12)
	draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(w,0),size,Vector2(0,h)]),
		PackedColorArray([sky,Color("141932"),edge,Color("080f20")]))
	var horizon := Vector2(w*0.5,h*0.65)
	for i in range(-9,10):
		draw_line(horizon, Vector2(w*(0.5+0.125*i),h), Color(accent,0.17),1.0,true)
	for i in range(1,8):
		var y := horizon.y + h*0.35*pow(i/8.0,2.0)
		draw_line(Vector2(0,y),Vector2(w,y),Color(accent,0.16),1.0,true)
	for side in [-1,1]:
		for i in 4:
			var end := horizon+Vector2(side*w*(0.30+i*0.055),0)
			var start := end+Vector2(side*w*0.19,-h*0.75)
			draw_line(start,end,Color(accent,0.06),w*0.036,true)
			draw_line(start,end,Color(accent,0.46),maxf(1.0,w*0.003),true)
	var title := model.to_upper()
	var px := int(minf(h*0.35,w*0.84/maxf(1,DISPLAY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,100).x)*100))
	draw_string(DISPLAY,Vector2(0,px*0.91),title,HORIZONTAL_ALIGNMENT_CENTER,w,px,Color("daefff",0.13))
	var color := Color("ff826e") if braking else accent
	var k := minf(w/540.0,h/290.0)
	if k < 0.56:
		return
	var value := speed if active else roundi(peak)
	var label := ("BREMSEN" if braking else "PRÜFLAUF") if active else "SPITZE"
	draw_string(UI.HEADING,Vector2(14,32)*k,label,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(k*13),color)
	draw_string(DISPLAY,Vector2(14,71)*k,str(value),HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(k*42),Color.WHITE)
	draw_string(UI.BODY,Vector2(14,91)*k,"km/h",HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(k*14),Color.WHITE)
	if active:
		for i in 24:
			var x := w*(0.07+i*0.036)
			draw_rect(Rect2(x,h-12*k,w*0.029,6*k),color if i*peak<value*24 else Color("20374c"))
