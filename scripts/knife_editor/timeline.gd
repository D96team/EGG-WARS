extends Control
signal scrubbed(time: float)
signal selected(index: int)
signal drag_started
signal moved(index: int,time: float)
var frames: Array=[]
var cursor:=0.0
var hit:=-1.0
var active:=0
var dragging:=-1
var duration:=0.4
func _ready() -> void:
	custom_minimum_size=Vector2(100,75)
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
func _x(t: float) -> float:
	return 22+(size.x-44)*t/maxf(duration,0.00001)
func _time(x: float) -> float:
	return clampf((x-22)/maxf(1,size.x-44)*duration,0,duration)
func _draw() -> void:
	draw_style_box(get_theme_stylebox("panel","Panel"),Rect2(Vector2.ZERO,size))
	for i in 9:
		var x:=_x(duration*i/8)
		draw_line(Vector2(x,30),Vector2(x,55),Color(0.32,0.35,0.39))
		draw_string(ThemeDB.fallback_font,Vector2(x-9,20),"%d"%roundi(duration*i/8*1000),HORIZONTAL_ALIGNMENT_LEFT,-1,12)
	if hit>=0:
		draw_line(Vector2(_x(hit),25),Vector2(_x(hit),70),Color(1,0.4,0.3),2)
		draw_string(get_theme_font("font","Label"),Vector2(_x(hit)+5,68),"命中",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color(1,0.65,0.55))
	for i in frames.size():
		draw_circle(Vector2(_x(frames[i]["time"]),45),7,Color(1,0.76,0.3) if i==active else Color(0.5,0.65,0.8))
	draw_line(Vector2(_x(cursor),23),Vector2(_x(cursor),72),Color(0.6,1,0.8),2)
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			dragging=-1
			for i in frames.size():
				if absf(_x(frames[i]["time"])-event.position.x)<11 and absf(event.position.y-45)<17:
					dragging=i;selected.emit(i);drag_started.emit();break
			if dragging<0: scrubbed.emit(_time(event.position.x))
		else: dragging=-1
		accept_event()
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		if dragging>0 and dragging<frames.size()-1: moved.emit(dragging,_time(event.position.x))
		elif dragging<0: scrubbed.emit(_time(event.position.x))
		accept_event()
