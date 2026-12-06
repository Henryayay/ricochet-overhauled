class_name FocusRingDrawer
extends Node2D

var _orbit_angle: float = 0.0
var _pulse_time: float = 0.0
var _last_ticks_usec: int = 0


func _ready() -> void:
	z_index = 22
	_last_ticks_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now_usec := Time.get_ticks_usec()
	var real_delta := clampf(float(now_usec - _last_ticks_usec) / 1_000_000.0, 0.0, 0.05)
	_last_ticks_usec = now_usec

	var player := get_parent()
	var tier: int = int(player.get("charge_tier")) if player != null else 0
	_orbit_angle += real_delta * (2.4 + float(tier) * 1.35)
	_pulse_time += real_delta
	queue_redraw()


func _draw() -> void:
	var player := get_parent()
	if player == null:
		return

	var is_focus: bool = bool(player.get("is_focus_active"))
	var is_dragging: bool = bool(player.get("is_dragging"))
	var is_overdrive: bool = bool(player.get("is_overdrive_active"))
	var focus_energy: float = float(player.get("focus_energy"))
	var focus_max: float = maxf(float(player.get("focus_max")), 0.01)
	var focus_ratio := clampf(focus_energy / focus_max, 0.0, 1.0)
	var charge_tier: int = int(player.get("charge_tier"))
	var max_tier: int = RunManager.get_max_charge_tier()
	var vel: Vector2 = player.get("velocity")
	var speed := vel.length()

	# 1. Ram-speed wind-arc indicator (>=210 px/s)
	if speed >= 210.0 and not is_dragging:
		var fwd := vel.normalized()
		var base_ang := fwd.angle()
		var ram_col := _tier_color(charge_tier)
		ram_col.a = 0.72
		draw_arc(Vector2.ZERO, 17.5, base_ang - 0.68, base_ang + 0.68, 16, ram_col, 2.4)

	# 2. Chrono Surge bullet-eating overdrive aura
	if is_overdrive:
		var ov_pulse := 0.72 + 0.28 * sin(_pulse_time * 24.0)
		draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 32, Color(1.0, 0.90, 0.35, 0.85 * ov_pulse), 2.5)
		draw_circle(Vector2.ZERO, 22.0, Color(1.0, 0.88, 0.30, 0.14 * ov_pulse))

	# 2b. Vael Shadow Phase phantom ghost aura (passes cleanly through enemy bullets!)
	var is_shadow_phase := player.has_method("is_shadow_phasing") and bool(player.call("is_shadow_phasing"))
	if is_shadow_phase:
		var sp_pulse := 0.65 + 0.35 * sin(_pulse_time * 18.0)
		draw_circle(Vector2.ZERO, 19.0, Color(0.24, 0.94, 1.0, 0.15 * sp_pulse))
		var spin := _pulse_time * 5.5
		draw_arc(Vector2.ZERO, 18.5, spin, spin + 2.0, 18, Color(0.36, 0.96, 1.0, 0.86 * sp_pulse), 2.0)
		draw_arc(Vector2.ZERO, 18.5, spin + PI, spin + PI + 2.0, 18, Color(0.75, 1.0, 1.0, 0.78 * sp_pulse), 1.6)
		if speed > 20.0:
			var ghost_off := -vel.normalized() * 6.5
			draw_circle(ghost_off, 10.5, Color(0.28, 0.92, 1.0, 0.18 * sp_pulse))

	# 3. Orbiting Charge Chevron Pips (3 or 4 tiers)
	var pip_radius := 21.0
	for i in range(max_tier):
		var ang := _orbit_angle + float(i) * (TAU / float(max_tier))
		var pos := Vector2.from_angle(ang) * pip_radius
		var lit := i < charge_tier
		if lit:
			var col := _tier_color(i + 1)
			draw_circle(pos, 4.8, Color(col.r, col.g, col.b, 0.34))
			_draw_diamond(pos, 3.3, col, ang)
			draw_circle(pos, 1.3, Color.WHITE)
		else:
			_draw_diamond(pos, 2.2, Color(0.55, 0.65, 0.82, 0.28), ang)

	# Electric crackle halo at Tier 3+ MAX charge
	if charge_tier >= 3:
		var c_col := _tier_color(charge_tier)
		var ring_r := 15.5 + sin(_pulse_time * 22.0) * 1.5
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 24, Color(c_col.r, c_col.g, c_col.b, 0.55), 1.6)

	# 3b. Launch-gated Hero Ammo Pips beneath hero (1 cyan bolt for Vael, 2 brass shells for Torin)
	var hero_id_str := str(player.get("hero_id"))
	var shots_left: int = int(player.get("launch_shots_left")) if player.get("launch_shots_left") != null else int(player.get("torin_shots_left"))
	if hero_id_str == "bramble":
		_draw_torin_shells(shots_left)
	else:
		_draw_vael_bolt_pip(shots_left, speed > 25.0)

	# 4. Circular Focus Ring Arc (flashes red < 25%!)
	if is_focus or focus_ratio < 0.99:
		var ring_radius := 28.0 if is_focus else 25.5
		var bg_alpha := 0.38 if is_focus else 0.16
		draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 40, Color(0.08, 0.12, 0.22, bg_alpha), 3.6)

		var ring_col := Color(0.32, 0.92, 1.0, 0.95)
		if focus_ratio < 0.25:
			var warn := 0.5 + 0.5 * sin(_pulse_time * 28.0)
			ring_col = Color(1.0, 0.22, 0.28, 0.95).lerp(Color(1.0, 0.82, 0.72, 1.0), warn * 0.55)
		elif not is_focus:
			ring_col = Color(0.38, 0.85, 0.98, 0.45)

		var start_ang := -PI * 0.5
		var end_ang := start_ang + TAU * focus_ratio
		draw_arc(Vector2.ZERO, ring_radius, start_ang, end_ang, 40, ring_col, 3.0 if is_focus else 2.0)

	# 5. Full-Room 360-Degree Dashed Trajectory Preview + Wall Reflection + Target Reticle
	if is_dragging:
		var pts: PackedVector2Array = player.get("preview_points")
		var aim_dir: Vector2 = player.get("drag_aim_dir")
		var power: float = float(player.get("drag_power_ratio"))
		var enemy_hit: Variant = player.get("preview_enemy_hit_pos")

		# Tactile slingshot pull-back tension bow behind hero
		var pull_len := lerpf(16.0, 44.0, power)
		var pull_end := -aim_dir * pull_len
		var tension_col := Color(0.86, 0.80, 0.68).lerp(Color(0.98, 0.45, 0.16), power)
		draw_line(Vector2.ZERO, pull_end, Color(0.06, 0.05, 0.06, 0.85), 4.2)
		draw_line(Vector2.ZERO, pull_end, Color(tension_col.r, tension_col.g, tension_col.b, 0.90), 2.4)
		draw_circle(pull_end, 4.4, Color(0.08, 0.06, 0.07))
		draw_circle(pull_end, 3.1, tension_col)

		if pts.size() >= 2:
			var p0 := to_local(pts[0])
			var p1 := to_local(pts[1])
			# Subtle dark backing for high contrast over stone & torches
			_draw_dashed_line(p0, p1, Color(0.04, 0.04, 0.06, 0.72), 9.0, 5.0, 4.0)
			_draw_dashed_line(p0, p1, Color(0.98, 0.94, 0.84, 0.95), 9.0, 5.0, 2.1)
			if pts.size() >= 3:
				var p2 := to_local(pts[2])
				# Glowing ember-gold marker at wall bounce point
				draw_circle(p1, 6.8, Color(0.96, 0.56, 0.18, 0.35))
				_draw_diamond(p1, 4.2, Color(1.0, 0.78, 0.32, 0.98), 0.0)
				_draw_dashed_line(p1, p2, Color(0.04, 0.04, 0.06, 0.55), 7.5, 5.5, 3.4)
				_draw_dashed_line(p1, p2, Color(0.98, 0.68, 0.24, 0.84), 7.5, 5.5, 1.8)
				draw_circle(p2, 3.2, Color(0.98, 0.68, 0.24, 0.78))

		# Crisp crimson target reticle where the aim line intersects an enemy
		if enemy_hit is Vector2 and (enemy_hit as Vector2) != Vector2.INF:
			var ep := to_local(enemy_hit as Vector2)
			var r := 7.5 + sin(_pulse_time * 16.0) * 1.2
			draw_arc(ep, r, 0.0, TAU, 20, Color(0.96, 0.24, 0.22, 0.92), 1.8)
			draw_line(ep + Vector2(-r - 3.0, 0), ep + Vector2(-r + 2.0, 0), Color(1.0, 0.86, 0.72, 0.95), 1.5)
			draw_line(ep + Vector2(r - 2.0, 0), ep + Vector2(r + 3.0, 0), Color(1.0, 0.86, 0.72, 0.95), 1.5)
			draw_line(ep + Vector2(0, -r - 3.0), ep + Vector2(0, -r + 2.0), Color(1.0, 0.86, 0.72, 0.95), 1.5)
			draw_line(ep + Vector2(0, r - 2.0), ep + Vector2(0, r + 3.0), Color(1.0, 0.86, 0.72, 0.95), 1.5)


func _draw_torin_shells(shots_left: int) -> void:
	var max_shells := 2
	var shell_w := 4.0
	var shell_h := 7.0
	var gap := 4.0
	var total_w := float(max_shells) * shell_w + float(max_shells - 1) * gap
	var start_x := -total_w * 0.5
	var sy := 20.0
	var glow_pulse := 0.5 + 0.5 * sin(_pulse_time * 8.0)

	for i in range(max_shells):
		var sx := roundf(start_x + float(i) * (shell_w + gap))
		var loaded := i < shots_left
		if loaded:
			# Warm blazing amber-gold aura behind loaded brass shell
			draw_rect(Rect2(sx - 2.0, sy - 2.0, shell_w + 4.0, shell_h + 4.0), Color(1.0, 0.64, 0.16, 0.18 + 0.10 * glow_pulse))
			# Crisp 1px dark iron outline
			draw_rect(Rect2(sx - 1.0, sy - 1.0, shell_w + 2.0, shell_h + 2.0), Color(0.05, 0.04, 0.06, 0.94))
			# Blazing amber-gold shell body
			draw_rect(Rect2(sx, sy, shell_w, 5.0), Color(1.0, 0.72, 0.18, 1.0))
			# 1px specular left highlight + warm forge right shading
			draw_rect(Rect2(sx, sy, 1.0, 5.0), Color(1.0, 0.96, 0.70, 1.0))
			draw_rect(Rect2(sx + shell_w - 1.0, sy, 1.0, 5.0), Color(0.86, 0.42, 0.10, 1.0))
			# Polished brass base cap & rim
			draw_rect(Rect2(sx, sy + 5.0, shell_w, 1.0), Color(0.98, 0.86, 0.38, 1.0))
			draw_rect(Rect2(sx, sy + 6.0, shell_w, 1.0), Color(0.68, 0.46, 0.14, 1.0))
		else:
			# Dark hollow iron spent shell casing (subtle pulse if both barrels empty)
			var frame_col := Color(0.32, 0.33, 0.38, 0.90)
			if shots_left <= 0:
				frame_col = frame_col.lerp(Color(0.85, 0.38, 0.18, 0.95), glow_pulse * 0.45)
			draw_rect(Rect2(sx - 1.0, sy - 1.0, shell_w + 2.0, shell_h + 2.0), Color(0.04, 0.04, 0.06, 0.88))
			draw_rect(Rect2(sx, sy, shell_w, shell_h), frame_col)
			draw_rect(Rect2(sx + 1.0, sy + 1.0, shell_w - 2.0, shell_h - 3.0), Color(0.06, 0.06, 0.08, 0.94))
			draw_rect(Rect2(sx, sy + 6.0, shell_w, 1.0), Color(0.36, 0.28, 0.18, 0.88))


func _draw_vael_bolt_pip(shots_left: int, is_moving: bool) -> void:
	var cy := 23.0
	var center := Vector2(0.0, cy)
	var glow_pulse := 0.5 + 0.5 * sin(_pulse_time * 9.0)
	if shots_left > 0:
		# Crisp glowing steel-cyan rail-bolt diamond pip
		draw_circle(center, 6.2, Color(0.24, 0.92, 1.0, 0.22 + 0.12 * glow_pulse))
		_draw_diamond(center, 4.6, Color(0.05, 0.06, 0.10, 0.95), 0.0)
		_draw_diamond(center, 3.6, Color(0.30, 0.94, 1.0, 1.0), 0.0)
		_draw_diamond(center, 1.8, Color(0.92, 0.99, 1.0, 1.0), 0.0)
		# Tiny side fletching ticks
		draw_line(center + Vector2(-6.0, 0.0), center + Vector2(-4.0, 0.0), Color(0.45, 0.96, 1.0, 0.88), 1.2)
		draw_line(center + Vector2(4.0, 0.0), center + Vector2(6.0, 0.0), Color(0.45, 0.96, 1.0, 0.88), 1.2)
	else:
		# Dimmed spent bolt socket (subtle pulse if moving so Vael knows to drag again)
		var rim_col := Color(0.32, 0.38, 0.48, 0.82)
		if is_moving:
			rim_col = rim_col.lerp(Color(0.35, 0.85, 0.98, 0.90), glow_pulse * 0.40)
		_draw_diamond(center, 4.2, Color(0.05, 0.06, 0.09, 0.88), 0.0)
		_draw_diamond(center, 3.1, rim_col, 0.0)
		_draw_diamond(center, 1.7, Color(0.07, 0.08, 0.12, 0.94), 0.0)


func _draw_dashed_line(a: Vector2, b: Vector2, col: Color, dash_len: float, gap_len: float, width: float) -> void:
	var delta := b - a
	var total := delta.length()
	if total < 2.0:
		return
	var dir := delta / total
	var dist := 6.0
	var step := dash_len + gap_len
	while dist < total:
		var seg_end := minf(dist + dash_len, total)
		var fade := clampf(1.0 - (dist / maxf(total, 1.0)) * 0.35, 0.3, 1.0)
		var c := col
		c.a *= fade
		draw_line(a + dir * dist, a + dir * seg_end, c, width)
		dist += step


func _draw_diamond(center: Vector2, radius: float, col: Color, angle: float) -> void:
	var pts := PackedVector2Array()
	for k in range(4):
		var a := angle + float(k) * PI * 0.5
		pts.append(center + Vector2.from_angle(a) * radius)
	draw_colored_polygon(pts, col)


func _tier_color(tier: int) -> Color:
	if tier <= 1:
		return Color(0.32, 0.94, 1.0)
	if tier == 2:
		return Color(1.0, 0.84, 0.25)
	if tier == 3:
		return Color(1.0, 0.46, 0.24)
	return Color(1.0, 0.95, 0.65)
